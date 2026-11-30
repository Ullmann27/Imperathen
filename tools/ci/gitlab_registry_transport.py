#!/usr/bin/env python3
"""Run the unchanged candidate controller with bounded registry I/O recovery.

Only RegistryClient transport is adapted. Source identity, recipe, APK, signing,
publication, complete readback and retention contracts remain in their original
modules. The actual controller commit records this external transport adapter.
"""
from __future__ import annotations

import argparse
import hashlib
import http.client
import importlib.util
import json
import os
from pathlib import Path
import re
import sys
import time

READ_DELAYS = (1, 3, 7)

def load_module(name, path):
    spec = importlib.util.spec_from_file_location(name, path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module

def reliable_client(module, *, sleep=time.sleep, connection_factory=http.client.HTTPSConnection):
    def transient(error):
        return isinstance(error, (TimeoutError, ConnectionError, http.client.RemoteDisconnected,
                                  http.client.IncompleteRead)) or (
            isinstance(error, module.RegistryStatus) and error.status in (429, 500, 502, 503, 504))

    class ReliableClient(module.RegistryClient):
        def __init__(self, token):
            super().__init__(token, connection_factory=lambda host, timeout=60:
                             connection_factory(host, timeout=max(300, timeout)))

        def retry_read(self, action, phase):
            for attempt in range(len(READ_DELAYS) + 1):
                try:
                    return action()
                except Exception as error:
                    if not transient(error) or attempt == len(READ_DELAYS):
                        raise
                    print('REGISTRY_READ_RETRY', phase, attempt + 1, type(error).__name__, flush=True)
                    sleep(READ_DELAYS[attempt])

        def json_get(self, path):
            return self.retry_read(lambda: super(ReliableClient, self).json_get(path), 'metadata')

        def _download(self, url, expected, authenticated):
            return self.retry_read(lambda: super(ReliableClient, self)._download(url, expected, authenticated), 'full_readback')

        def put(self, url, path, expected):
            # A failed acknowledgement can follow a successful upload. Never
            # issue a second PUT for that filename until this job is inspected.
            print('REGISTRY_UPLOAD_BEGIN', path.name, expected['bytes'], flush=True)
            try:
                super().put(url, path, expected)
            except Exception as error:
                if not transient(error):
                    raise
                for delay in (1, 3, 7):
                    sleep(delay)
                    print('REGISTRY_UPLOAD_READBACK_RECOVERY', path.name, type(error).__name__, flush=True)
                    recovered = self.readback(url, expected, allow_missing=True)
                    if recovered is not None:
                        print('REGISTRY_UPLOAD_ACKNOWLEDGEMENT_RECOVERED', path.name, flush=True)
                        return
                raise module.RegistryError('Upload transport failed; verified local candidate retained; no second PUT') from None
            print('REGISTRY_UPLOAD_ACKNOWLEDGED', path.name, flush=True)

    return ReliableClient

def preflight(here, incoming):
    module = load_module('preflight_registry_publisher', here / 'gitlab_candidate_package.py')
    client = reliable_client(module)(incoming.get('CI_JOB_TOKEN', ''))
    module.actual_job(client, {'job_id': incoming['CI_JOB_ID'],
                              'pipeline_id': incoming['CI_PIPELINE_ID'],
                              'ci_control_commit': incoming['CI_COMMIT_SHA']})
    packages = client.list_all(module.API_ROOT, {'package_type': 'generic', 'package_name': module.PACKAGE_NAME})
    output = Path(incoming['CI_PROJECT_DIR']) / 'artifacts/gitlab/registry-transport-preflight.json'
    output.parent.mkdir(parents=True, exist_ok=True)
    payload = {'schema': 'imperathen.registry-transport-preflight/v1', 'passed': True,
               'job_id': incoming['CI_JOB_ID'], 'pipeline_id': incoming['CI_PIPELINE_ID'],
               'ci_control_commit': incoming['CI_COMMIT_SHA'],
               'adapter_sha256': hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
               'socket_timeout_seconds': 300, 'bounded_read_retries': 3,
               'blind_upload_retries': 0, 'existing_package_count': len(packages),
               'scope': 'authenticated registry connectivity only; no APK acceptance'}
    module.write_json(output, payload)
    print('REGISTRY_PREFLIGHT_PASS', json.dumps(payload), flush=True)

def build(here, incoming):
    canonical = load_module('unchanged_canonical_controller', here / 'canonical_source.py')
    original_loader = canonical.CI._module
    product_publisher = (Path(incoming['CI_PROJECT_DIR']) / 'canonical-job-source/tools/ci/gitlab_candidate_package.py').resolve()
    def transport_loader(name, path):
        module = original_loader(name, path)
        if Path(path).resolve() == product_publisher and name == 'imperathen_registry_publisher':
            module.RegistryClient = reliable_client(module)
            print('REGISTRY_TRANSPORT_ADAPTER', hashlib.sha256(Path(__file__).read_bytes()).hexdigest(), flush=True)
        return module
    canonical.CI._module = transport_loader
    try:
        return canonical.execute('candidate', incoming)
    finally:
        canonical.CI._module = original_loader

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('mode', choices=('preflight', 'build'))
    args = parser.parse_args()
    incoming = dict(os.environ)
    assert incoming.get('CI_PROJECT_ID') == '89577832', 'Only the fixed IMPERATHEN project is supported'
    assert re.fullmatch(r'[0-9a-f]{40}', incoming.get('CI_COMMIT_SHA', '')), 'Missing actual controller commit'
    here = Path(__file__).resolve().parent
    try:
        if args.mode == 'preflight':
            preflight(here, incoming)
            return 0
        return build(here, incoming)
    except Exception as error:
        print('REGISTRY_TRANSPORT_BLOCKED', type(error).__name__, file=sys.stderr, flush=True)
        return 1

if __name__ == '__main__':
    raise SystemExit(main())
