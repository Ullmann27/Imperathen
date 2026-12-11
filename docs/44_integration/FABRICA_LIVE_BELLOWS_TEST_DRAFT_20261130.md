# Live bellows: separate uncompiled test draft after executor outage

This revision is a source draft, not a passed runtime change. It follows the exact compiled-source recovery snapshot 7ac04df86a763e4208fe345528245f3822982990. That earlier revision remains unchanged and separately addressable.

## Scope of this follow-up

1. The runtime import guard now rejects CollisionObject3D at the imported root as well as in descendants. The original source check only enumerated descendants.
2. The new prototype/tests/authored_workplace_bellows_test.gd is a focused native test using the real baked workplace scenes and original R4 standalone. It exercises live SceneTree activation, inactive/hidden/paused behavior, actual native morphs and grip motion over the full original clip, all four existing quality profiles, stable placement, exact unchanged collision geometry, idempotence and teardown.
3. Negative fixtures cover known R3 static fallback without R4 resources, missing R4 resources, changed geometry, missing grip, unsupported revision, missing clip, and a valid original imported subtree wrapped in a root collision object. The R3 check is a revision-selection fixture, not a claim of an independently imported R3 model.

The test changes only its isolated native fixture and one temporary user:// scene used by the root-collider negative case. It neither creates a save ledger nor changes production source assets. It must run with IMPERATHEN_ISOLATED_TEST=1 in an isolated data directory.

## Not yet executed

The executor became unavailable before this follow-up was authored. Neither the new guard nor the new test has been compiled or run. There is no fabricated log or pass receipt. The earlier compiler success belongs only to the preserved source at 7ac04df8.

The architecture index remains pending regeneration from the complete integrated source. The separately owned R4 catalog, original asset staging, manifest and baker integration are required inputs and must be combined on a review branch before this test can run. A source-only R3 base must fail this R4 test explicitly.

## Required command and report

    IMPERATHEN_ISOLATED_TEST=1 godot --headless --path <fresh-fixture>/prototype --script res://tests/authored_workplace_bellows_test.gd -- --report <output>/live-bellows.json

The test must exit 0 and report AUTHORED_WORKPLACE_BELLOWS PASS. Its JSON must have schema_version 1, scope fabrica_r4_placed_original_bellows, passed true, an empty failures array and real checks/metrics. render_accepted, full_world_accepted, android_accepted and release_approved remain false even when this focused test passes.

This draft does not change the canonical ref, main, product quality thresholds, original meshes, authoritative gameplay, or the existing full-world/render/Android/device acceptance requirements.
