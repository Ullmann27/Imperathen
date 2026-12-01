# Valdora R02 – Produktionsübergabe (2026-12-01)

## Status and scope

Isolated authoring branch based on PR #236 at 2f504baff826575b835dd9e341afe421aa140383. No changes to Grok branches, save indices, quest semantics, runtime scripts or existing assets. This handoff is not an APK or visual acceptance. The source packages are retained in the authorized Higgsfield account; no private download URLs, credentials or full screenplay are stored here.

## Verified new GLBs

| Asset | Tripo job | Triangles | Source bytes | Source SHA-256 |
| --- | --- | ---: | ---: | --- |
| roman_handcart | 0526f71a-c9f1-4210-b49c-2ab6ba514212 | 16556 | 10190468 | 9bf5b01b69343412a568ea641a93a99d4a1d2420df36654aa30c379882ce21ad |
| smith_bellows | 86235c62-fe7d-4df1-ba5c-6b0d01360e64 | 15833 | 9630872 | 84ab72f0f557bec860346253c96935659282532c798be70a6cd73778045ceceb |

Both original binary files passed bounded GLB 2.0 chunk/bufferView checks, embedded image decoding, POSITION, NORMAL and TEXCOORD_0 accessor presence and equal counts. Each has one primitive, one material, three 4096x4096 embedded maps (base color, metallic-roughness, normal). No embedded AO, tangent attribute, skin or animation. No claim of full glTF conformance or correct scale. Original package: IMPERATHEN_Valdora_Higgsfield_Props_R02.zip (84739250 bytes, SHA-256 ca2b743b25233033f9b7c9b0194b3b3b6f33aba8de5fa77f56e7adb4ea0b717b). Includes original maps, PNG working copies, validation.json and README.

## Mobile texture variants

| Asset | Bytes | SHA-256 |
| --- | ---: | --- |
| roman_handcart_1k.glb | 3719580 | 1ef9a6c57a2d596a7348b969ca9ebabb092c26058893b998e1b940fff15562c0 |
| smith_bellows_1k.glb | 3613708 | 73f5761213fd42e2cd633e10d2e4574ac71a29a62bd49f3a1739156b5c57ab6e |

Package IMPERATHEN_Valdora_Props_R02_Mobile_1K.zip (6804951 bytes; SHA-256 a12b16d22c93a0c0f44ad3184c12b44f2c0a32ab3d4c77fd152503151c621a78). Embedded PNG maps resized to 1024x1024. Base color averaged in linear light and encoded back to sRGB; metallic/roughness channel meanings unchanged; downsampled normals renormalized. All non-image bufferViews byte-identical; meshes/accessors/nodes/scenes/material/texture bindings unchanged. These are texture variants, not geometry LODs. Both archive uploads confirmed by Higgsfield. Re-import actual archive from authorized storage and verify SHA-256 before staging.

## Motion and story cues, proposed authoring jobs only

Existing I-01 and I-05 IDs were read from the pinned mission JSON files. No invented provider clip IDs or new save indices.

| Existing cue/step | Proposed separate motion source | Contact and completion review |
| --- | --- | --- |
| I-01 / i01_take_jug | youth pick-up from bench | grip to jug socket, lift then carry |
| I-01 / i01_well | two-handed bucket draw and jug fill | feet planted; rim clearance; align hands to rope/bucket; preserve current booking |
| I-01 / i01_pour | controlled jug tilt and return | spout/cup alignment; no duplicated water booking |
| I-01 / i01_take_cups, i01_set_table | shelf reach and cup placement | individual hand/prop contacts and supported final placement |
| I-04 / collect_kindling, deliver_kindling | bundle lift/carry/handoff | loaded carry, exact release/receiver contact |
| I-05 / forge_bellows | bellows push/pull under instruction | stable floor/support, correct handle travel; segmented lever and deformable gusset needed |
| I-05 / forge_anvil, forge_quench | hammer strike / quench | tool/workpiece contact; preserve quest authority |
| Village locomotion | youth natural walk / walk-to-jog / stop | retarget to target proportions; foot contacts, facing, no double root travel |

Handcart is a candidate for market/transport, not an asserted mission dependency. Its static one-primitive source requires visual evaluation, scale normalization, geometry segmentation, axle/wheel pivots and collision before any moving usage. Bellows is a candidate for existing I-05 point `bellows`, not an animated or mechanically functional source yet. Do not replace verified props solely because a new source exists.

## Provider integration status

- Higgsfield Basic: authenticated; two textured 3D generations completed. Quoted 12.5 credits each. No additional generation requested for the 1K variants.
- Rokoko Create: attempted to inspect existing Marcus walk reference with saved browser access, stopped at authentication wall. No new generation, actual FBX/BVH or verified clip status obtained. Renew interactive sign-in, then export original skeletal clip via supported workflow. Use existing stage_rokoko_fbx.py and authoring tools, not synthetic fixtures as provenance.
- articy:draft X: use already prepared 113-scene/1130-dialogue combined FDX in existing handoff. No new authentic Generic Engine export or native desktop access verified. Use existing stage_articy_generic_export.py and authoring_bundle.py only after obtaining genuine export. Preserve story IDs and save ordering.
- Godot acceptance: verify world units/up-axis/pivot, material normal convention, actual textures, collisions, separate geometry LODs if needed, visual quality, retarget contacts, then full engine and physical Android checks. No quality flags elevated, no CI or APK claimed.

See ROKOKO_ARTICY_INTAKE_20261201.md, AUTHORING_BUNDLE_20261201.md and ARTICY_DESKTOP_IMPORT_HANDOFF_20261201.md for existing intake steps. 
