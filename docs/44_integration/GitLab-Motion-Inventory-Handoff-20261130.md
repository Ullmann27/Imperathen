# Motion inventory and narrow static parser handoff — 2026-11-30

## Outcome and limits

The 253 actual pre-existing inventory problems in the d9cad750 source have been resolved by explicit resource/script audit and narrow structural parser support. No unclassified runtime resource/script, invalid procedural owner, or rejected declared-static resource remains in the current read-only inventory check.

The current check still fails on **33 expected staging outputs**: the four original Marcus quality LODs and 29 verified original A/B/C static derivatives. The twenty additional character GLBs have been installed by the parent task since registration. Missing outputs have not been waived. The unchanged original staging steps must install/build them before the final inventory can pass.

**This is source/inventory completion, not motion, visual, physical Fold7 or release approval.** This agent did not start Godot, Blender, a remote pipeline or a remote commit during the inventory work. Other agents' native results are not claimed as these tests.

## Edited scope

Only these three shared source files were edited:

- `quality/motion_contract.json`
- `tools/motion_quality_gate.py`
- `tests/motion_quality_gate_test.py`

The inventory now has 24 families, 347 explicit resource paths, 318 explicit runtime scripts and 66 documented procedural-owner mappings. Source hashes and the exact current missing-file list are in `GitLab-Motion-Inventory-Current-20261130.json`.

## Baseline accounting

| Original category | Count | Resolution |
| --- | ---: | --- |
| Declared-static GLBs rejected by the old parser | 17 | Independently inspected. Only exact scalar material factors and local PNG dependencies required narrow support. No skins or animations were reclassified as static. |
| Unclassified runtime resources | 123 | 116 individually registered; seven exact Blender authoring originals excluded only when every actual export preset excludes them and no runtime/scene literal refers to them. |
| Unclassified runtime scripts | 113 | Every path reviewed for actual responsibility and calls, then explicitly registered. Actual pose, attachment, world-motion, wind and camera-visibility owners documented separately from pure data/UI/import support. |
| Missing registered resources | 4 | Marcus LOD 0–3 remain mandatory original Blender staging outputs. |

The 257-item baseline evidence distinguishes original byte identity from subsequent workspace changes. The classification evidence includes 117 resource decisions: 116 new registrations plus moving the already registered well to its actual articulated profile.

## Active resources and authorities

Six Germanic rigged LODs join `battle_rigs`; their three original far silhouettes join `distant_ranks`. These use the real ValleyTribalSoldier family and TroopCatalog role, plus mandatory `tribal_lod_contract` and `formation_stride_contact` checks. They are not generic Soldier filename guesses.

Twenty-five additional live market equipment derivatives join `meshy_gear`, keeping socket, action, clearance and LOD requirements. The existing two-identity equipment producer does not yet cover those 25 exact paths.

Eight actual handheld story objects have their own `held_story_objects` attached profile. The original two `service_gear` weapon resources and scenarios remain unchanged.

The existing wagon body, wheel and grain load activate `rolling_machines`: production RegionalWaystation actually moves the wagon, follows ground and rotates wheels by travelled distance. The original well activates `articulated_equipment`: production I01WaterMotion moves its axle, crank, bucket and rope. These were not legitimate motion-free static classifications.

Three shipped CharacterCore scenes are added under `character_core_adapters` with the existing human-world profile. The original empty-resource `village_navigation` family sentinel is preserved; VillagePerson world evidence cannot silently stand in for CharacterCore collision/AnimationTree/foot-modifier evidence.

Two exact Workplace scripts are registered as catalog/initial presentation support, not new movement authorities. Their six resource paths have all passed the final strict graph check.

## Original staged payloads

The parent supplied the exact pinned archive outputs. This agent independently read every selected GLB and recomputed every complete-file SHA-256 and size.

- **20 character GLBs:** five families × LOD 0–3, each one skin, 15 joints and the 11 original clips. Sextus blacksmith and Vibius tunic villager use their real named VillagePerson owners. Mail soldier, segmentata and gladiator require the existing MeshyCore EquipmentCharacter adapter. `meshy_people` now has 28 exact resources and additionally requires owner-story and CharacterCore phase checks.
- **26 static review specimens:** thirteen families × two LODs. The unchanged stager marks them `review_only_not_an_npc`; CityExploration places them once on labelled plinths. Their original humanoid/horse silhouettes are not represented as accepted NPCs or mounts.
- **3 temple LODs:** stationary world placement and actual lowest-LOD static collision.
- **6 obsolete unrigged military predecessors:** intentionally absent from the contract because the original stager skips them in favor of the R rigs.

Each of the 29 static GLBs passes the existing strict graph proof without adding any new GLB exception for these payloads. Exact paths, bytes, hashes and receipt hashes appear in `GitLab-Motion-Classification-20261130.json`.

## Narrow parser behavior

### Godot text scene output

Numeric positive signed-32-bit `unique_id` is accepted only on node headers, without duplicates or resource/type relaxation.

The actual new Taberna bake contains 18 `index="44"` through `index="61"` child transform overrides, followed by an editable-instance marker. The parser verifies the index/name against the original flat GLB root ordering. It accepts only finite transform properties on those existing children. It does not infer mappings for nested imports, duplicate names, new nodes or altered types.

The three observed root metadata fields are accepted only together as literal source proof: `source_sha256`, `source_triangles`, `layout_transform_count`. The complete-file hash, actual reachable triangle count and actual override count must agree. Unknown metadata, expressions, resource-valued fields, missing fields and forged counts fail. Fabrica's zero-override output is checked by the same source binding. The six real Workplace resources pass, including the native Taberna scene with 75,818 original triangles and 18 overrides.

`BoxShape3D` subresources remain limited to the observed positive finite size and valid CollisionShape3D reference. Scripts, connections, animations, skeletons, moving body types and foreign fields still fail.

### GLB dependencies

Only the reviewed scalar fields from `KHR_materials_specular`, `KHR_materials_ior` and `KHR_materials_transmission` are accepted at real material-extension positions with valid declarations and numeric ranges. Texture/animation/node extension payloads remain rejected.

Only regular project-local PNG image URIs are allowed, with lexical traversal bounded inside the project, component-wise symlink rejection and PNG header/dimension checks. External buffers, URLs, encoded paths and resource substitutions remain rejected.

### Blender originals

The exact seven previously audited authoring files remain on disk and in the source fingerprint. Quarantine requires the exact path in every real export preset. An absent preset/filter, wildcard-only exclusion, duplicate filter, unknown new `.blend`, or actual runtime/scene reference prevents quarantine.

## Fresh verification

`PYTHONDONTWRITEBYTECODE=1 python3 -B -m unittest tests.motion_quality_gate_test -q` completed with **40 tests, zero failures**, after the final parser edit. These include positive observed-export fixtures and negatives for script/animation substitution, metadata, indices, links, traversal and quarantine.

The actual six Workplace resources were independently passed through the final parser. The full current inventory has only the 33 staging-missing failures described above. `git diff --check` passed for the three owned files.

An AST comparison against d9cad confirms all numerical limit dictionaries and all pre-existing mandatory-family/profile definitions are unchanged. A semantic contract comparison confirms no original required check, review scenario or open requirement was removed. The original village-navigation sentinel remains intact.

## Remaining real acceptance work

The updated inventory intentionally exposes previously omitted motion. Complete source-bound production measurement/review remains required for:

- the 20 newly staged Meshy rigs, on the correct named-owner or CharacterCore adapter;
- the 25 additional live market attachments;
- `held_story_objects`, `rolling_machines`, `articulated_equipment` and `character_core_adapters`;
- all pre-existing open requirements, including the actual Fold7 Marcus acceptance.

At this handoff, the production measurement dispatcher has no complete family producer for the four newly exposed family IDs. The equipment producer still instantiates only the two original Meshy loadouts. Required profile metrics, scenario coverage and visual evidence remain enforced; registration does not manufacture a passing record. The parent/motion agent owns any subsequent producer repairs and the real combined GitLab run.

## Evidence bundle

- `GitLab-Motion-Inventory-Audit-20261130.json`: original 257-item inventory with exact baseline byte identity.
- `GitLab-Motion-Classification-20261130.json`: individual script/resource reasons, consumers, graph facts and pinned staged input hashes.
- `GitLab-Motion-Inventory-Current-20261130.json`: final owned-source hashes, exact native-resource hashes, current inventory failures and the 40-test result.

The source hashes bind an uncommitted shared workspace on local HEAD e651910b48ad314c94a16dfe3539c4ecd1b214ed. They are not a claim about a later GitLab commit or pipeline.
