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
