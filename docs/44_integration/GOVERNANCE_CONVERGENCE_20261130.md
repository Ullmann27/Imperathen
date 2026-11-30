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


## Independent counterexamples and technical closure

Independent review of checkpoint `424236126a82324ab2401adfe03c90a24f998034`
reproduced two false-positive control paths using synthetic archives and mocked
external boundaries. No real provider/game/APK acceptance was demonstrated.

A visual archive containing only `source-commit.txt` could reach a collector
result without a framebuffer, renderer report or visual-check evidence. The
current collector is now **technically quarantined before source/API/download
or proof output**, even with a project-correct plan. Implementing and validating
the complete original visual evidence contract is required before that block
can be removed. The unchanged separate QA-candidate build does not use this
collector.

The existing actual motion producer fingerprint was previously checked only
inside each build/motion/engine receipt group. Two individually consistent but
different groups could survive the provider-pair comparison. The binder now
preserves that actual hash as both `materialized_source_fingerprint` and
`motion_source_fingerprint`, with an explicit method scope. These two names
refer to **one existing measurement**, not two independently measured hashes:
`tools/motion_quality_gate.py:source_fingerprint` includes actual staged
prototype files, textures, tests and its declared source helpers, not only
Git-tracked source inventory.

For IMPERATHEN, the single-record verifier and provider-pair verifier now require
that binding, its exact source/package/scope, both complete hashes and the
original receipt/signing identities. Different or missing materialized inputs
cannot pass even when the tracked Git inventory is identical. The acceptance
result retains the common input identity and each provider's distinct receipt
hashes. Original independent counterexamples and new regression logs are kept
in the adjacent evidence directory; this closes the false-positive paths
without granting full release or visual acceptance.

The fail-closed follow-up passed 139 actual local controls: 74 governance/collector,
11 publisher, 42 strict release-retention and 12 canonical-controller tests.
The original logs and the pre-fix independent counterexamples are preserved in
`evidence/collector_fail_closed_20261130/`. They are small synthetic contract tests;
no provider pipeline, APK build, renderer or physical device was executed by them.
