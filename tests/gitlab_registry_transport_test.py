import importlib.util
from pathlib import Path
import types
import unittest

spec = importlib.util.spec_from_file_location('transport', Path(__file__).resolve().parents[1] / 'tools/ci/gitlab_registry_transport.py')
transport = importlib.util.module_from_spec(spec)
spec.loader.exec_module(transport)

class RegistryError(ValueError):
    pass

class RegistryStatus(RegistryError):
    def __init__(self, status):
        self.status = status

class Base:
    def __init__(self, token, connection_factory):
        self.connect = connection_factory
        self.put_count = 0
        self.read_count = 0
        self.read_values = []
        self.meta_values = []

    def put(self, *args):
        self.put_count += 1
        raise TimeoutError()

    def readback(self, *args, **kwargs):
        self.read_count += 1
        value = self.read_values.pop(0)
        if isinstance(value, Exception):
            raise value
        return value

    def json_get(self, path):
        value = self.meta_values.pop(0)
        if isinstance(value, Exception):
            raise value
        return value

class TransportTest(unittest.TestCase):
    def make(self):
        module = types.SimpleNamespace(RegistryClient=Base, RegistryError=RegistryError, RegistryStatus=RegistryStatus)
        return transport.reliable_client(module, sleep=lambda _: None)('masked')

    def test_timeout_after_server_acceptance_recovers_without_reupload(self):
        client = self.make()
        client.read_values = [None, {'verified': True}]
        client.put('https://gitlab.com/fixed', Path('IMPERATHEN.apk'), {'bytes': 100})
        self.assertEqual((client.put_count, client.read_count), (1, 2))

    def test_missing_bytes_never_causes_blind_second_upload(self):
        client = self.make()
        client.read_values = [None, None, None]
        with self.assertRaises(RegistryError):
            client.put('https://gitlab.com/fixed', Path('IMPERATHEN.apk'), {'bytes': 100})
        self.assertEqual(client.put_count, 1)

    def test_mismatched_bytes_are_not_accepted(self):
        client = self.make()
        client.read_values = [RegistryError('hash differs')]
        with self.assertRaises(RegistryError):
            client.put('https://gitlab.com/fixed', Path('IMPERATHEN.apk'), {'bytes': 100})
        self.assertEqual(client.put_count, 1)

    def test_transient_metadata_failure_retried_without_weakening_identity(self):
        client = self.make()
        client.meta_values = [TimeoutError(), RegistryStatus(503), ({'id': 42}, None)]
        self.assertEqual(client.json_get('/api/v4/job'), ({'id': 42}, None))

    def test_forbidden_metadata_is_not_retried(self):
        client = self.make()
        client.meta_values = [RegistryStatus(403), ({'id': 42}, None)]
        with self.assertRaises(RegistryStatus):
            client.json_get('/api/v4/job')
        self.assertEqual(len(client.meta_values), 1)

if __name__ == '__main__':
    unittest.main()
