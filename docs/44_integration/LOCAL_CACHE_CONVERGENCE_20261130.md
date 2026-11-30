# Local cache convergence — 2026-11-30

The extra GitHub branch `integration/github-gitlab-quality-local-apk-20261130`
at `9d91f9d20a87213b051153daf7221f4961c13789` is a previous five-parent
consolidation of the already preserved Core, assets, Android, cloud and release
retention lines. It contains no additional independent game runtime function.

One narrow conflict needed an explicit semantic merge. Its local helper blob
`ca5418fb5ce649bb56e520a13dedb08344716ab0` defines a local APK cache and transport
receipt, not the authoritative published-version inventory. The newer shared
helper blob `bb47de33e67188c8a006be25054e57f6cd5838b4` preserves the necessary
`signer_environment` handoff for the Registry's pinned Java installation.

The merged helper keeps both: the explicit `imperathen.apk-local-cache/v1`
scope and the exact fresh signature-verification environment API. Each artifact
still needs complete matching build/validator/signature/readback evidence.
Distinct individually verified package/certificate variants can coexist in the
local cache without implying update compatibility. Legacy store schemas fail
closed with no automatic migration or deletion. Global Release and QA Registry
cohort/rotation rules are unchanged; the result explicitly cannot verify the
global storage limit or grant release approval.

The two existing retention CI definitions gain only the original extra
`tools/ci/apk_retention.py` change trigger. Their checks, permissions and
mandatory publication guards are unchanged. The renamed local test remains
`tests/apk_retention_local_test.py`, compatible with the Registry fixture
import and separate from the strict release test module.

Executed controls: 33 local cache, 30 Registry guard, 14 Registry publisher,
29 strict release retention and 13 strict release publication: 119 total.
The tests use synthetic APK/signature/provider fixtures; real local streams,
locks, journal writes, rename/unlink operations and process-death recovery
run in isolated temporary directories. No product build, original binary,
provider upload/delete or device acceptance is claimed.

The previous collector fix remains unchanged. Its independent post-fix four-
control reproduction is preserved alongside its earlier evidence, bound to
commit `6519795711368085deba1b745058bb76e80572c2`.
