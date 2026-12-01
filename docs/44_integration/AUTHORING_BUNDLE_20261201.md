# IMPERATHEN – combined articy / Rokoko authoring overlay

2026-12-01. Continues PR #236 from `4bda6e13f07762fb23fda6c5910d78ce53cdb619`. Offline candidate integration only: no TinyFish automation, no live-game changes, no new paid production.

## Executable handoff

The new tools/integration/authoring_bundle.py assembles an isolated overlay from authentic articy Generic Engine ZIP packages and/or original BVH exports. Explicit mappings bind actual object IDs, speakers, source and target hashes, units, bone roles and chosen frame intervals. Multiple narrative packages merge only permitted dialogue fields; cross-package duplicate targets, IDs and incompatible speaker bindings fail closed. Existing quest/save indices, choices, conditions, events and carried-item logic are not changed. The exact-text/speaker audio and viseme identity check reports gaps, not acoustic or lip-sync approval. Up to one BVH per march/run gait is converted into the existing shared profile; the other clip and underlying physics authority are retained. The receipt contains source, mapping, baseline and output hashes and all provider/runtime/APK approval flags remain false.

Run with Python 3.11+ (NumPy and SciPy for motion conversion):

    python tools/integration/authoring_bundle.py --checkout /authorized/checkout --manifest /exports/bundle.json --destination /new/review
    python -W error::ResourceWarning -m unittest discover -s tests -p '*authoring*_test.py' -v

Manifest schema imperathen.authoring-bundle/v1. Optional story: archive (relative original ZIP), archive_sha256, packages (array of member and mapping relative JSON paths). Optional motions: array of at most two entries with source (relative original BVH) and mapping (relative JSON). At least one real input. All input paths are relative to the manifest directory. Existing candidate mapping contracts: story source_sha256, save_order_sha256, target_files_sha256, bindings with object_pointer/id_pointer/speaker_pointer/text_pointer/source_id/source_speaker_id/target/target_npc/old_text_sha256; gait source_sha256, baseline_sha256, up_axis, meters_per_unit, clip, start_frame, end_frame, bones. Review output overlay/prototype/... and receipt.json in a new directory outside the checkout; do not auto-promote. The original source and full engine gates remain authoritative.

## Fresh verification

Local synthetic combined suite: 87/87 initial pass; 92/92 in two subsequent passes; final 93/93 with ResourceWarning treated as an error and successful Python compilation. 41 new bundle tests plus 52 earlier authoring tests. Tested source blob 9a5ca93afc8964907d08acdaa1107bd032c4e13f and test blob 001f1b6f5a2b56a79401a2dbce5991f79c1eaf72. No provider file or engine test executed.

Direct GitHub source read at the above parent: 113 catalogue missions (32/25/25/31 by band), 14 indexed childhood mission files, 35 save-indexed steps, 9 bridges, 21 slice nodes and 26 choices. Of 34 eligible NPC text fields, 7 had an exact speaker/text and nonambiguous ID match in the existing 45-entry voice manifest; 27 did not. This does not establish audible coverage, text-key hash or asset validity. Existing ACCAD gait: 61 march and 47 run samples; all 648 required vector/quaternion fields finite with correct dimensions and closed loops; maximum squared norm error 1.3985980995556702e-7. This is not a new Rokoko result or a foot-contact test.

## Remaining production gates

Authentic articy desktop Generic Engine export and authentic Rokoko Studio skeletal export have not been obtained. The browser reported one generated walk preview and accepted cloud save, but no file bytes or native Studio readback. The existing FDX is an import source. Inspect real exported IDs/conditions, complete dialogue/choice bindings and approved audio; retarget to real rigs and separately verify contacts, head/arm motion, transitions, well/arena/work animations and other families. Then perform existing native/visual/audio/Android gates on a common exact revision. Earlier PR #235 native tests precede new provider integration. GitLab lacks the parent commit (404) and the project import was canceled. Direct local Git transport failed DNS and no Godot/Blender executables were available. No APK, no main merge, no visual acceptance, no separate divergent GitLab commit.

Manufacturer references: https://support.rokoko.com/hc/en-us/articles/48797807090449-Using-Rokoko-Studio-after-generating-an-animation-in-Rokoko-Create ; https://support.rokoko.com/hc/en-us/articles/18877624744721-Rokoko-Studio-Export-options-and-file-formats ; https://www.articy.com/help/adx/Exports_GenericEngine.html .
