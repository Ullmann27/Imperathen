# Valdora market R01 runtime candidate

Based on immutable Grok integration revision 90a477e2f1e06f06460e666f63007d3f9ac7266a. Scope: five decorative market jars and one vegetable crate only. Original visuals are preserved for low quality, missing assets or structurally rejected imported scenes. Candidate visuals contain no collider, animation, script or gameplay state. Runtime quality switching leaves both model resources resident; low visibility alone is not a GPU-memory reduction. The jar uses uniform floor-centred fit within the existing envelope; the crate uses exact envelope scaling to retain the current produce positions. All collision and mission/quest code remains untouched.

## Staging and acceptance

Use the existing privately held R01 full or Android LOD1 ZIP (or the two-member R01 market integration archive) from an authorized source. The two exact GLB hashes and sizes are pinned in the staging utility. Do not copy unverified replacement binaries into the source tree.

```sh
python tools/art/stage_valdora_market_r01.py /path/to/IMPERATHEN_Market_Integration_R01.zip
godot --headless --path prototype --editor --import
godot --headless --path prototype --script res://tests/market_r01_visual_test.gd
```

Local Python staging tests in the delivered private package: 8/8 pass using the actual GLBs, including identical re-run, missing/corrupt/duplicate archive members, preservation of existing files and symlink rejection. The Godot test is authored, not executed here. The engine is unavailable in the current container and no source binary is committed. Real import, visual comparison, market clearance and Fold7 performance review remain required. No runtime-ready flag, merge to main, or APK claim. The asset/texture upload does not use any new credits. Rokoko/articy native exports remain absent; do not claim new source animations or native story modifications.

## 02.12.2026: native continuation on the #251 source

The complete two-commit PR #245 range, from its base `90a477e2f1e06f06460e666f63007d3f9ac7266a`
through `357cf784cbde9909853a09e30d8e39baa4fab604`, applied cleanly to the #251 head
`44ceb2b5c81ad61ab620604a8400e6ddf50d7809`. Godot rejected the original test's inferred
profile comparison. The repaired test explicitly types its profile and result and verifies
the unstaged case through a distinct opt-in mode. Missing resources fail the default test.

Official Godot 4.7.2, exact project resources needed by the isolated test:

| Check | Result |
| --- | --- |
| Two staged, hash-pinned original GLBs, repeated profile changes | 258/258 |
| Neither .glb nor its imported remap staged, all profiles retain original visuals | 182/182 |
| Negative control: neither original GLB staged in normal acceptance mode | Rejected, exit 1 |
| Desktop Compatibility renderer, isolated tabletop fixture | Low and high 1280 × 720 frames recorded |

The normal asset path tests collision ownership, support layers, quality switching and
the original fallback geometry's preservation. The separate fallback command is
`godot --headless --path prototype --script res://tests/market_r01_visual_test.gd -- --fallback-only`.
No change to the original Android export filters, existing 45 groups, or package validator.
The existing all-resources export will pick up staged imported files but the unmodified
snapshot and production recipes do not automatically stage this optional private archive.
The new capture and acceptance scripts are in the already excluded `tests/*` path.
Generated GLB/image import files remain outside Git. Only source and QA code are staged here.

Capture with `IMPERATHEN_MARKET_CAPTURE_DIR=/path/to/output godot --rendering-method gl_compatibility --path prototype --script res://tests/market_r01_capture.gd`.
The renders use actual market dressing/texture data and a fixture table, light and camera.
They do not represent the complete Valdora market, world traversal, visual acceptance on
Fold7 or APK validation. The archive's exact file bytes are proven, but it does not supply a
standalone redistribution permission receipt. No model binaries were made public.
