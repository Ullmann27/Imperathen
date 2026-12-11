# Guarded IMPERATHEN QA registry retention

## Scope and preserved publication policy

This backend manages only GitLab project `89577832`, generic package
`imperathen-qa-apk`, and versions `<full GitHub source commit>-<positive GitLab job ID>`.
The fixed limit is five fully verified successful versions. It never changes the
production Motion540 gates, the APK release decision, repository branches, assets,
source archives, permissions, signer keys, or any other package name.

The preserved GitHub Release backend in `tools/apk_retention.py`, the managed local
store in `tools/ci/apk_retention.py`, and this registry adapter implement the same
admission-before-eviction rule for their explicitly owned storage. Their independent
counts must not be presented as a verified global total of five. This backend always
reports `global_storage_limit_verified: false`; old unadopted release assets and
Library files are outside its deletion authority. Cross-provider inventory and
deduplication remain necessary before asserting a global storage limit.

These QA snapshots deliberately use an isolated signing certificate per build.
Every downloaded APK must match its own freshly verified certificate, complete
build report, manifest, and publication receipt. Equal certificates across separate
QA versions are not assumed. This does not grant production update compatibility
or dual-platform release approval.

## Actual event order

1. The controller builds the pinned GitHub source, validates the complete APK,
   verifies its signature and binds the build/validation reports to its SHA-256 and
   byte count.
2. `gitlab_candidate_package.publish` uploads the APK and six small receipts,
   fully downloads each file, publishes `REGISTRY_MANIFEST.json` last, then fully
   downloads that manifest and binds all eight exact package-file IDs and hashes.
3. The controller passes that successful publication receipt to `guard`.
   The guard independently downloads all eight files again, streams each to EOF,
   verifies its byte count and SHA-256, reruns the actual APK signature verifier,
   and validates the full builder/validator/publication joins. Each already-owned
   candidate undergoes the same readback before it can be counted or deleted.
4. The canonical GitHub commit API confirms the recorded source tree. The exact
   workflow at that commit is downloaded and hashed. GitLab package-pipeline
   metadata confirms the recorded CI control commit and project. The original
   job receipt is joined to the version and pipeline. The pipeline API does not
   expose a CI tree, so that recorded tree is explicitly labelled as a receipt
   value rather than an independently fetched tree.
5. Versions are ordered by verified build `created_utc`, package creation time,
   then package ID. A sixth verified successor permits deletion of the APK file
   of the oldest exact owned package; seven permit the two oldest, in order. All five survivors
   and each victim are rechecked for exact IDs, names, hashes, sizes, manifest,
   project, version, status and CI binding immediately before deletion.
6. A durable atomic journal records the precise intent before `DELETE`. Only
   HTTP 204 followed by APK GET 404, a still readable original package whose
   manifest and every receipt read back byte-identically, an unchanged fresh
   namespace inventory, and unchanged surviving files confirms a removal. A
   package-level 404 is a failure, never successful retention. A rejected,
   ambiguous or unconfirmed delete stops the sequence. The final report marks
   `rotation_complete` only for the audited managed namespace.

Failures during upload, readback, verification or journal persistence preserve
the older verified candidates. A crash after the server accepted a deletion is
recovered by auditing the actual current inventory; it does not cause a blind
second eviction. The local journal uses an exclusive file lock, same-directory
atomic replacement and fsync. Remote metadata is rechecked around each mutation;
the API offers no transactional compare-and-delete against an external concurrent
writer. The CI controller must serialize this owned publication path. Detected
concurrent changes block further deletion.

## Exact ownership and transport constraints

The client exposes GET plus DELETE on the fixed project's individual
package-file endpoint, limited to the exact manifested APK file ID. It has no
upload, package-level DELETE, PUT, permission or project-setting operation; the
original manifest and receipts remain in the retired package.
The server's fuzzy package-name filter is checked again for an exact name match.
All status inventories and file/pipeline lists are paginated. Unknown, unfinished,
unmarked or nondefault entries stay untouched and prevent a blanket completion
claim. A manifest-bearing package with an extra file, missing receipt, duplicate
file ID/name, changed checksum or inconsistent source evidence blocks deletion.

File names and versions cannot contain traversal. Local receipt/journal paths
reject symlinks, hardlinks and nonregular files. The APK stream must be a complete
HTTP 200 response, not a range or partial body. HTTPS is required throughout;
redirects drop the job token even on the same host. Provider error bodies and
tokens are not written into the audit report.

The official GitLab [job-token documentation](https://docs.gitlab.com/ci/jobs/ci_job_token/)
lists Packages API access, while [fine-grained permissions](https://docs.gitlab.com/ci/jobs/fine_grained_permissions/)
distinguish package administration and pipeline reads. Actual project/token
permissions remain authoritative. HTTP 401/403 returns `blocked_permissions`;
the guard never changes permissions. A first successful owned candidate needs
no DELETE call. See the official [Packages API](https://docs.gitlab.com/api/packages/)
for file identities, pagination and package-file deletion, and
[generic package documentation](https://docs.gitlab.com/user/packages/generic_packages/)
for the concrete download route.

## Controller API and command line

The controller calls the guard in its own process. The API token is used only by
that process for HTTP requests. Supply the verified bootstrap JDK explicitly;
the runner's global `JAVA_HOME` may point to a different installation.

```python
result = retention.guard(
    receipt_path,
    verified_apksigner_path,
    report_path,
    apply=True,
    token=ci_job_token,
    signer_environment={
        "JAVA_HOME": verified_toolchain_java_home,
        "PATH": os.defpath,
        "LANG": "C.UTF-8",
    },
)
require(result.get("rotation_complete") is True, "Registry retention incomplete")
```

The explicit signing environment is preserved without merging the global
environment, then scrubbed of job/registry tokens and values containing them.
It is passed through the existing local report validator to every actual
`apksigner` subprocess. When omitted, the inherited environment is scrubbed.
The caller's dictionary and process environment are not mutated.

```sh
python3 tools/ci/apk_registry_retention.py \
  --receipt /absolute/path/registry-receipt.json \
  --apksigner /verified/sdk/build-tools/35.0.1/apksigner \
  --report /absolute/path/registry-retention.json
```

That command audits and plans. Add `--apply` to perform the guarded rotations.
CLI authentication comes from `CI_JOB_TOKEN`, never a command-line token.
For the CLI, set the pinned `JAVA_HOME` in the launching environment.
Exit 2 denotes a blocked audit; exit 3 denotes an applied but incomplete result.
A report is retained even when an API operation is rejected. A report path that
contains unrelated data is refused.

## Verification and boundaries

```sh
python3 tests/apk_registry_retention_test.py
python3 tests/apk_registry_retention_test.py --with-publisher
python3 tests/apk_retention_local_test.py
```

The registry suite has 41 tests, including full-stream corruption/truncation,
HTTP partial bodies, source/tree/workflow/CI mismatches, duplicate/foreign files,
fuzzy-name and pagination responses, file identity races, HTTPS redirects,
token-free pinned-JDK forwarding, permissions failure, 6-to-5 and 7-to-5
rotation, unconfirmed deletion, and three actual child-process crash boundaries.
The `--with-publisher` pass constructs the manifests with the real publisher's
`prepare_manifest` function, testing producer/consumer compatibility.

The attached source-bound original log records 30/0 independently constructed
protocol tests, 30/0 tests using publisher commit
`5b77377c3d9a0a874ef5dab308254b9ed34da72d`, and 29/0 local-store tests.
The HTTPS provider, APK bytes and signature replies in these unit tests are
explicit synthetic fixtures. Actual Python filesystem operations, streaming,
report joins, lock/journal writes, subprocess deaths and guard code are executed.
These results do not claim a live remote DELETE, a real APK signature, product
Motion540 acceptance, physical device validation, or a globally verified
five-version storage count. The first real cloud publication must produce its
own live upload/readback/retention receipts.

After the consolidation of 10 December 2026 (APK-file-only deletion merged into
the integration line) the current suites ran 41/0, 41/0 with `--with-publisher`
and 33/0 local-store tests in a local container; these are not CI receipts.

This module depends on the signer-environment-capable local helper from
`bab7dcca1a68825eb16764a7c0511413e74ac874`. It does not replace the preserved
GitHub Release retention module or its `tests/apk_retention_test.py`.
