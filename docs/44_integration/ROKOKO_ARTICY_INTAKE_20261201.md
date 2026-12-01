# IMPERATHEN – Rokoko / articy intake handoff

Stand: 2026-12-01. Separate additive review branch from PR #235, commit ede93ee7e4c66aae502bc0461a072d9374a112e1. No runtime code, motion profile, scene, mission, save index or asset changed.

## Verified baseline

- articy:draft X single-user license active; browser shop authentication previously verified. No server/API entitlement observed. The complete Final Draft import and Drive backups are recorded in [ARTICY_DESKTOP_IMPORT_HANDOFF_20261201.md](ARTICY_DESKTOP_IMPORT_HANDOFF_20261201.md). Do not reconstruct or duplicate them.
- Use the existing articy flow import in the licensed Windows/macOS client, then Generic Engine ZIP. The existing `tools/story/stage_articy_generic_export.py` is the intake gate; no genuine articy export is confirmed.
- Rokoko Create browser authentication previously verified. A separate Marcus natural-walk reference was requested via browser with no extra paid charges, no overwrite of LUMO jobs, within included allowance; no actual generated/exported clip is confirmed at this checkpoint.
- Official sources: https://create.rokoko.com/ ; https://support.rokoko.com/hc/en-us/articles/18877624744721-Rokoko-Studio-Export-options-and-file-formats ; https://support.rokoko.com/hc/en-us/articles/48797807090449-Using-Rokoko-Studio-after-generating-an-animation-in-Rokoko-Create ; https://www.articy.com/help/adx/Exports_GenericEngine.html ; https://www.articy.com/en/support/frequently-asked-questions/ .

## New intake

Use an original, binary FBX 2011–2017 from Rokoko Studio, not a preview video, with an independently recorded source SHA-256 and a stable non-secret clip identifier. Do not copy raw user-owned animation or author sources into the public repository. Keep them in authorized storage. Create a new staging directory outside prototype.

```sh
python3 tools/characters/stage_rokoko_fbx.py --source /path/to/original.fbx --destination /existing/staging/new-clip --expected-sha256 ORIGINAL_FILE_SHA256 --clip-id marcus_walk_v01
python3 -m unittest discover -s tests -p rokoko_fbx_intake_test.py -v
```

The staging tool verifies file type, bounded binary header, SHA-256 and exact readback; it does not prove provider provenance or parse the full FBX graph. The original bytes and receipt are staged without overwriting existing files. All animation and runtime approvals remain false. Local regression: 8/8 synthetic intake tests, Python compilation passed. Synthetic fixtures are not source animation.

## Required next motion work

1. Obtain actual Rokoko output (browser job / Studio clip ID, included quota, original FBX, independently recorded SHA-256).
2. Inspect real armature, bone names, rest pose, action ranges, time base, axes and scale in Blender. Manually resolve any ambiguous mapping. Do not copy donor skeleton lengths or assume the 35-bone youth rig matches.
3. Compare the source with the existing ACCAD-derived shared gait profile, the current locomotion authority, foot locking and heading behavior. Preserve CharacterMotion physics ownership: no double root travel. Retarget to target proportions; analyze walk loops, heel strike, gait phase and head orientation before changing existing assets.
4. Prioritize Valdora: walking NPC child, child at well, Marcus walk/jog transitions, water pickup and carry, then separate paired combat contacts. No claim that a single generated clip fixes these systems.
5. Existing motion quality gate remains authoritative: actual engine tests, source-bound visual recordings, numeric contact/loop measurements, target-specific anatomy, separate approved family reviews, and physical Android checks. No change to quality/motion_reviews.json and no build bypass.

## Story/animation link

Only after a genuine articy export is inspected, map original story IDs and dialogue/condition edges to existing Godot domain IDs, preserving save compatibility. Attach separately verified animation cues to already-authorized mission actions, not to untrusted exported code. The scene action and animation clip contracts must remain independently testable. Missing genuine exports are explicit integration blockers. No new APK or native app installation is claimed.
