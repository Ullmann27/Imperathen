# IMPERATHEN – Offline authoring review (2026-12-01)

No browser automation used in this continuation. No desktop application access or authentic new provider export was available. All runtime sources, original assets, quality thresholds and save indices remain unchanged. The source branch is PR #236.

## New executable checks

`tools/integration/authoring_review.py` has three read-only source review commands:

- `inventory --band-dir prototype/assets/story/missions/band1 --output <new-report.json>`: preserve current index order, distinguish regular steps, bridges and slice steps, retain choice IDs, bind exact target file SHA-256 values.
- `mapping --band-dir prototype/assets/story/missions/band1 --source <original-package.json> --mapping <explicit-bindings.json> --output <new-report.json>`: verify actual exported source IDs through explicit JSON pointers, source hash and current target hashes, reject duplicate bindings, changed target bytes and changed save order. Input binding document fields: source_sha256, save_order_sha256, target_files_sha256 (from inventory), bindings (each source_id, id_pointer, target). No invented mapping, no condition execution, no runtime approval.
- `bvh --source <original-motion.bvh> --meters-per-unit <verified-export-unit-scale> --output <new-report.json>`: inspect hierarchy, finite samples, all frame/channel counts, FPS, channel ranges and raw root displacement/path. This is not forward kinematics, foot-contact analysis, retargeting or a Godot test.

Use an existing output parent outside prototype; output never overwrites an existing file. Obtain authentic exports first. Use the existing FBX intake and articy Generic Engine ZIP staging tools for original bytes; inspect staged JSON packages individually before supplying mapping entries.

## Evidence

Local Python regression run: 15/15 passed (synthetic fixtures); first run 14/15 had a 1.2e-7 FPS comparison discrepancy from a rounded fixture frame time, corrected only in the new fixture assertion (6 decimal places). Existing project quality gates were not changed. Python compilation passed. The two tested source Git blob hashes are 65f4b472d63ad995af1ffaed63a58e91e894f3de and 9dccb4dfd3d214f251826bce1b85405508749e9b.

Independent connector read of actual band1 mission index and all 14 referenced files at source 282645ccc203d4f98f7f3ead17e74c0f25451246: 35 save-indexed steps, 9 bridges, 21 slice steps, 26 choice IDs, 65 distinct target keys. This is inventory verification, not the execution of the Python tool against the full repository. The native articy export is absent, so zero actual articy bindings have been verified.

## External blockers and workflow

Google Drive returned the existing combined FDX metadata (1,023,244 bytes) but the targeted export search returned no authentic Rokoko FBX/BVH or articy Generic Engine export. The earlier browser report showed an accepted Rokoko Create cloud save to the default scene, not a downloaded skeletal file; no independent cloud-state proof in this session. Official workflow: open the Rokoko Create scene in Studio, reopen/refresh as needed, export FBX or BVH with documented units and skeleton. The Single-User articy license supports client MDK, not server automation entitlement. Import the original combined FDX in desktop and export Generic Engine ZIP. Do not copy secrets or private original payloads into public GitHub.

GitLab did not have 282645ccc203d4f98f7f3ead17e74c0f25451246 (HTTP 404). The local shell cannot resolve github.com and has no Godot/Blender executables on PATH. Do not create a divergent mirror commit, bypass gates or claim fresh Android production. No main merge.

Manufacturer references:
- https://support.rokoko.com/hc/en-us/articles/18877624744721-Rokoko-Studio-Export-options-and-file-formats
- https://support.rokoko.com/hc/en-us/articles/48797807090449-Using-Rokoko-Studio-after-generating-an-animation-in-Rokoko-Create
- https://www.articy.com/help/adx/Integrations_DevKit.html
- https://www.articy.com/en/support/frequently-asked-questions/
