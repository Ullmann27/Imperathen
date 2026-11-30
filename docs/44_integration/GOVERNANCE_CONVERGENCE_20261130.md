# Governance convergence — 30 November 2026

## Source and scope

This change joins the actual target branch
`75b2eed6e233e38282d21e6da80cfe8a16733b08` with the newer release-retention
work at `aedf9eec9823a6acf975ba32d15e2effe4895b17` and the supplemental
controller checkpoint `5d7b272c1dd487a1d6403135784d4774e4ec4859`.
The target ref was read independently through Git transport and the GitHub
Git-ref API. The older PR base metadata `e5e1ae6b356655cd76c1e8cfd09aa74cb9b923eb`
is an ancestor, not the current target ref.

No gameplay, scene, asset, model, texture, animation, voice, numerical motion
limit or original full Fold7 workflow is changed here.

## Resolved overlaps

The newer retention versions of the existing publisher, release precondition,
Android workflow and their tests are preserved byte for byte from `aedf9eec`.
The precondition retains the complete live-provider verification and adds its
exclusive fresh acceptance-output file. The publisher retains that fresh proof,
actual artifact/signing binding and verified five-version retention.

The GitLab root CI receives the retention include additively. Its original
strict source-identity dependencies and the two explicit manual canonical-source
jobs remain present. The actual controller and its test remain byte-identical
to `5d7b272c`; the root integration owns subsequent controller changes.

The current source-identity standard document is retained. The older target
document does not replace a newer standard or override the user's explicitly
authorized, separately labelled QA-candidate path.

## Restored full-release gates

The target supplied the missing manual completion workflow, the independent
publication-guard regression workflow, the completion orchestrator, its original
regressions and the integration-status record. Completion still requires two
finished successful provider runs for exactly the same source, the original
provider archives, the actual artifact bytes and the original accepted signer.
The dispatch input `publish` remains false by default.

The original collector in the IMPERATHEN target contained host-specific Flutter
and foreign APK assumptions. Those assumptions were removed from this repository's
collector. It now accepts only:

- repository `Ullmann27/Imperathen`, GitLab project `89577832`, Godot `4.7.2`;
- the actual full `fold7-city-apk.yml` build and visual job identities;
- the three actual Fold7 archive-name families bound to the real run number;
- original archives created during the actual producing job's execution;
- the original `at.heinz.imperathen` ARM64 APK and accepted signing certificate;
- the existing Godot build and APK-validator receipt shapes, exact source/hash/size,
  a successful source-bound motion/engine receipt and all 15 original release-gate rows.

An isolated `verified_test_snapshot_apk`, the separate QA package, missing coverage,
a red motion result or a skipped required step cannot become full-release evidence.
The final APK signature and compiled Android package/ABI are checked afresh using
a token-free subprocess environment. The completion command also rejects a foreign
repository/project or a foreign publication mode before source/provider access.
No other repository, artifact or credential was read or transferred for this change.

## Actual remaining wiring status

The full Fold7 workflow is unchanged and currently has **no**
`imperathen-dual-proof-collector` job. A reviewed committed
`ci/dual-platform-policy.json` and `ci/github-proof-plan.json` are also absent.
The collector therefore does not represent an operational proof connection.
Missing configuration fails before an acceptance record is produced.

In addition, the older constrained release publisher explicitly selects
`android-prototype.yml` and its reviewed branches. The new Fold7 collector has
not been connected to that publication path. This change preserves that existing
restriction. A manual completion definition is not evidence that full-release
publication works.

The separate canonical-source QA-candidate job does not use this release
collector or claim full or dual-platform approval. Its source, functional,
measurement-producer, package and Registry guards remain in force.

## Verification

The evidence directory `evidence/governance_merge_20261130/` contains original
local unit-test logs and a byte-bound receipt. The tests use real tiny Git/source
fixtures and synthetic transfer/HTTP/Android-tool boundaries. They do not claim
an engine run, real APK verification, provider pipeline success, signing-key
availability, device validation, upload or publication.

The additional collector controls cover foreign repositories/packages, stale
run/job/source identities, earlier-attempt artifacts, required-step and gate-table
omissions, failed motion/engine/validator evidence, changed APK bytes, ambiguous
packages, unsafe receipts and token-free native-tool invocation. Existing
governance, original archive, publisher and retention regressions are retained.
