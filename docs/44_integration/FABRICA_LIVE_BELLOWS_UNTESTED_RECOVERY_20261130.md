# Recovery snapshot: original live Fabrica R4 bellows candidate

Status: UNTESTED RUNTIME CANDIDATE, preserved after the local execution environment became unavailable on 2026-11-30. This branch is not an integrated or accepted release.

## Exact preservation

The two runtime files were reconstructed from the complete GitHub source at 033c143c7049b450bca1e0bc9fd2b57e933f9353 and the exact successful local apply_patch call. The preserved source is the first compiled candidate, without subsequent review changes. The remote parent 554e030a3943301fcb9fc2cbe29c460c99c74463 retains the independently verified Marcus Blender fix; neither that fix nor the canonical source is altered.

The original local branch was feature/fabrica-r4-live-bellows-20261130 in /tmp/imperathen-motion-horse-20261130, based on 774da64a9dee0c9f927ede2570f2b835b943b1ff. The environment failed before the live changes could be committed locally.

## Actual checks before the outage

The affected authored_workplaces.gd and its two exact dependencies were copied into a fresh small source-only project. The real installed Godot 4.7.2.stable.official.ed1daf0bf returned exit 0 for:

    /usr/local/bin/godot --headless --path /tmp/imperathen-live-bellows-check-20261130/project --script res://scripts/world/village/authored_workplaces.gd --check-only

The tool recorded about 0.15 seconds and only the engine version banner. This is a parser/compiler check of that script. The newly planned focused live test had not yet been written or run. No live placement, morph, grip, collision, pause, teardown, render, Android or device acceptance is claimed.

## Preserved behavior

The known R3 source retains its static detail with explicit static_r3 metadata. R4 requires the original standalone resource, one embedded bellows root, matching eight meshes and 744 triangles, matching rest grips, and one original four-track pump clip. It hides only the embedded visual subtree after those checks, preserves all original collision-reference geometry, and places the unchanged standalone hierarchy at the computed original transform. RegionalVillage explicitly forwards its existing active flag. Animation is a visual projection and changes no authoritative world, resident, quest or save state.

## Open review and integration work

- The imported-root CollisionObject3D case is not covered by find_children; check the root explicitly in a separate repair before acceptance. This known review gap is deliberately preserved in this first snapshot rather than silently changing the source that compiled.
- Native source geometry/marker/animation checks have not run against the real R4 imports. They may expose additional product issues.
- Add and run the planned focused authored_workplace_bellows_test.gd with real baked R4 and Taberna scenes, both morphs and grips, full static collision invariance, activation/pause/visibility/quality/teardown, and negative fixtures.
- R4 asset/catalog/baker changes belong to the separate Fabrica integration task and are not present merely because this recovery branch exists.
- Regenerate ARCHITEKTUR_INDEX.md and run its required checks after the execution environment returns. No pull request or integration should treat the unchanged index as current.
- Run the unchanged required full production, rendering, Android, independent-platform and device gates before any release approval.
