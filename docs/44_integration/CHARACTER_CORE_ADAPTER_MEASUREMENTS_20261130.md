# CharacterCore scene measurements — 2026-11-30

## Scope and acceptance

`prototype/tests/motion_character_core_adapters.gd` implements the registered
`character_core_adapters` family for the three original scenes in
`quality/motion_contract.json`. The central `motion_quality_measurement.gd`
dispatcher now calls this producer. Its report is evidence for the existing
motion gate; the producer test marker `CHARACTER_CORE_ADAPTER_PASS` means that
the recorder's positive and negative controls ran correctly. It does not mean
that the measured character, equipment, visuals, APK or device passed.

No runtime controller, original model, scene, equipment catalog or numerical
acceptance limit is changed by this adapter. Actual product failures remain in
the measured scenario and family errors. The unchanged `human_world` limits
are evaluated by the existing motion gate.

## Real sources and clock

The producer instantiates each exact shipped PackedScene independently:

- `scenes/character_core/equipment_character.tscn`;
- `scenes/character_core/imperathen_character.tscn`;
- `scenes/character_core/phase1_review.tscn`.

It verifies the live scene path, original `frontier_legionary_0.glb`, actual
CharacterCore script and active native AnimationTree. SHA-256 receipts bind
the scene, original model, inherited scene, review driver, core controller,
graph, foot/body modifiers, equipment component, skin observer and shared
transition observer to their loaded source bytes. Missing or different sources
are errors. These local receipts supplement the enclosing Git provenance;
they do not assert that a different checkout or prior artifact was tested.

The adapter disables automatic physics only to call the existing public
`advance_external_tick` once per real 60 Hz physics frame. It keeps the native
animation and skeleton modifiers active and samples after
`Skeleton3D.skeleton_updated`. The Phase 1 review's keyboard driver is disabled
because otherwise it would overwrite the explicit scenario commands. Both
physical floor/capsule collision and the actual production movement API remain
active. Ninety real settling ticks precede each independent scenario.

The report retains actual frame IDs, world root coordinates, speeds, state,
native locking and independent contact flags. Frames must be consecutive; a
declared sample count alone is insufficient.

| Scenario | Actual recorded frames per scene | Conditions observed |
|---|---:|---|
| World displacement and walk/run/stop | 360 | 120 walk, 120 run, 120 stop; both classifications explicitly refer to this same trace |
| Collision | 180 | Approach to a physical wall, actual contacts and blocked stop |
| Terrain slope | 120 | 60 stationary plus 60 moving ticks on the physical 12-degree review slope |
| Terrain step | 240 | Actual traversal of the existing 18 cm review step |
| Equipment component diagnostic | 120, equipment scene only | Real catalog gladius and scutum; explicit test-owned socket marker, with missing production hookup retained as an error |

## Independent foot and collision measurements

The skin observer evaluates the original mesh's actual weighted foot vertices
after native modifiers. Each vertex is ray-tested against the physical floor,
slope or stair beneath it. A fixed zero-height plane is not substituted for
terrain. The body collision overlap is measured with the actual capsule and
Godot collision queries, independently of the controller's claimed state.

The recorder retains three separate geometric contact observations per foot:

1. The existing 2 cm near-ground band, independent of native `locked` or
   `grounded`. Its complete per-vertex tangential drift is retained as
   `near_ground_max_drift_m` diagnostics; proximity is not actual support.
2. The subset with geometric support at or below the unchanged body
   `safe_margin` (currently 1 mm), with its own drift, sample counts, frame
   counts and longest episode. Its independent tangential drift supplies
   `max_support_slip_m` against the unchanged 15 mm limit; early unlocking
   cannot remove this physical support observation.
3. Near-ground vertices for which the native solver also reports grounded and
   locked, with separate native drift and duration receipts.

These are geometric observations, not contact-force measurements. Per-vertex
anchors persist while that vertex stays in the relevant band on the same
physical surface. A change of surface or genuine departure from the band ends
the episode. The source-bound trace must contain at least six consecutive
frames (0.1 seconds) per foot for actual proximity, geometric support and native
locking separately. This minimum establishes recorder coverage; it does not
raise a movement, penetration or slip acceptance threshold. The validator
recomputes the counts and longest durations from the retained frame flags.

The negative control explicitly disables the production IK through its public
API while retaining real walking, skin evaluation and collisions. Independent
near-ground observations and their sliding trace must remain; fabricated
locked contact is rejected.

A second negative control seeds actual geometric sole anchors on a native
frame, then deliberately moves the actual actor, skeleton and skinned vertices
25 mm along the real physical floor. The independent support observer must
measure the 25 mm displacement and reject it against the unchanged 15 mm
limit. This injected post-native geometry probe is reported separately; it is
never inserted as a production frame or successful scenario.

## Transitions and equipment ownership

The adapter uses the shared `motion_core_observer.gd::transition_sample`
implementation. Each command boundary uses two actual pre-command poses and
the first actual post-command pose on three consecutive 60 Hz physics frames.
It measures the additional position/rotation discontinuity against continuation
of the immediately preceding native motion and preserves both raw adjacent
deltas and all three poses. Normal within-cycle movement is therefore explicit
in the evidence. Missing history, repeated/skipped frames, differing pose sizes
or nonfinite transforms produce errors, never a zero-valued successful sample.

Bone and equipment transforms use actor-relative coordinates. Actual world
travel is measured separately. Equipment attachments use the same transition
helper on their real prop transforms, retaining the exact slot and frame.

Two registered scenes currently have no EquipmentComponent. The existing
`CHARACTER_CORE_PHASE1.md` defines them as the movement/IK base and its review;
`CHARACTER_EQUIPMENT_PHASE2A.md` adds the component only to the derived
equipment scene. Component absence on the Phase 1 scenes is therefore not,
by itself, proof of a runtime bug. The generic family currently requires an
equipment transition for all three resources; this remains an unresolved
owner/scope mapping and an explicit coverage failure until the authoritative
contract is reconciled. The adapter does not remove that requirement, attach
substitute components or grant gear to the twelve-year-old campaign character.

Separately, the equipment scene's original rig has no certified draw/stow
animation-marker owner or completed production layer arbitration. Its actual
component infrastructure cannot stand in for that missing production hookup.
The adapter's explicitly labelled Phase 2 component diagnostic uses the existing adult domain fixture,
catalog purchase/equip APIs and original props, then calls the test-owned
socket marker at frame 30. This probes the existing component and its actual
transform discontinuity; it cannot certify a production animation hookup.

## Regression and current execution status

`motion_character_core_adapters_test.gd` exercises the actual scenes and checks
empty output, one/two/60/359-frame truncation, false declared counts, a missing
stair segment, single-probe contact, duplicate physics frames, missing native
transition history, incorrect live scene/model/runtime bindings, wrong model
checksums and an inactive AnimationTree. Its artifact explicitly records
`product_accepted: false` and `visual_review_accepted: false`.

Run the isolated producer with the real contract path in
`IMPERATHEN_MOTION_CONTRACT`, `IMPERATHEN_ISOLATED_TEST=1` and an explicit
`IMPERATHEN_CHARACTER_ADAPTER_REPORT` output path. The central runner registers
this producer in addition to the existing CharacterCore Phase 1/2 checks.

The original pre-outage 29/29 console observation and lost raw-trace limitation
are retained in `CHARACTER_CORE_MEASUREMENT_CHECKPOINT_20261130.md`. They are
superseded for this recorder by the following fresh combined-source execution.

## Fresh combined-source baseline before support-metric correction

The shared bounded fixture ran the actual three original scenes with Godot
`4.7.2.stable.official.ed1daf0bf`, the current native foot/retiming changes and
the independently tested stair-continuity controller. The controller bytes had
SHA-256 `45292630f1480931fc504580a017e297a4dea1532d649499be7c13be249d7516`.
The process exited 0 with **42/42 producer controls**, no script/parse errors,
16 scenario samples and 3900 subject/scenario observations. The shared trace
classification described above is included in that observation count. No
second asset download or fresh parallel project import was used.

The unchanged family gate rejected the result with 27 messages. The producer
retains 13 explicit contact-coverage, missing-hookup and scene-scope findings;
these are not converted into producer crashes or hidden by its PASS marker.

| Observation | Fresh value | Existing limit or interpretation |
|---|---:|---|
| Maximum world root step | 0.063334465 m | 0.12 m limit |
| Actual 18 cm stair root step, all three scenes | 0.038609624 m | 0.12 m limit; earlier instant lift corrected by the shared runtime change |
| Maximum actual capsule overlap | 0.008621454 m | 0.01 m limit |
| Walk/run/stop transition residual | 0.018526206 m / 2.726347 degrees | 0.06 m / 20 degrees limits |
| Explicit equipment test-marker discontinuity | 0.339176863 m / 169.188649 degrees | Exceeds 0.06 m / 20 degrees; still no production marker owner |
| Maximum independent near-ground drift | 2.224729061 m | Exceeds the unchanged 0.015 m support-slip gate; proximity scope retained |
| Maximum independently observed geometric support drift | 1.642531633 m | At or below the unchanged 1 mm safe margin; separate physical geometry confirms a real sliding problem |

Native locked drift in walk/run/stop was only 0.000353619 m. That smaller number
does not supersede the independent observation: the step and equipment samples
had only one consecutive left locked-contact frame while geometric support
lasted 36 frames. The independent channels expose contact that an early unlock
would hide. Actual stair sole clearance reached -0.129135758 m; this is retained
as a measured diagnostic, without changing the existing metric schema.

The 2 cm proximity channel must not be described as contact force or exact
support. On the slope its drift was 1.263674 m, while geometric support drift
was only about 0.00000569 m. The channels therefore remain separate; the
geometric 1.642532 m sliding result on the flat motion trace independently
establishes the remaining physical defect.

The deliberate disabled-IK negative control recorded 120 actual ticks,
independent left/right near-ground contacts in 93/88 frames, geometric contacts
in 80/75 frames and zero fabricated locked contacts. Its sliding observation
remained present after native locking was disabled.

The full raw JSON, log, exact input hashes, compact summary and deterministic
gzip are retained in the work-session evidence directory
`audit/character_adapter_final/`. The raw JSON SHA-256 is
`cb9daa78fab844d8937ade3f2317c6f4369df9c3d890c8f15f5a1e6a72db9785`;
its gzip has 211056 bytes. These are local source-bound baseline measurements,
not a successful remote platform run or visual review. The slope counterexample
led to the subsequent correction described above: the formal support-slip
metric now uses independently geometric support, and the entire 2 cm channel
remains diagnostic. The producer also gained its own actual 25 mm sliding
negative control. A fresh run of these changes alongside the next foot-runtime
revision is pending; the old 42/42 result is not transferred to the changed
recorder. The enclosing final full-source, APK/signature and actual-device
checks remain required.

## Subsequent geometric-support run: 46/46 producer controls

The serial combined-source regression subsequently ran the corrected geometric
recorder with the final military-foot revision, on the same bounded original
Frontier fixture. Godot exited 0 with **46/46 producer controls** and no engine
script/parse errors. This is a fresh recorder result, not a product pass.
The actual 25 mm post-native physical displacement was remeasured as
0.024999998510 m of geometric support drift; left/right support points were
present. The disabled-IK control still measured 1.600267172 m with zero native
locked-contact frames. No fabricated pass value was injected into either
negative control.

| Input | SHA-256 |
|---|---|
| Geometric adapter | `fe7b31cc2f76c498aef6363628bf43f84ec4abfa1666cf91dcd351825be4d655` |
| Adapter regression | `93b2b406e59d377d916baf29a892ee8ef35558f0e6488aafcae493fca1fcdd50` |
| Foot placement | `9e25ea712a245554a3a8bc778a960ebc8601acde4f6be11dd5d978885d36409c` |
| Locomotion graph | `be8887a338141b055c20c1955e8a00ff5cbb89e546eb5d73233dfbc8c7434c85` |
| CharacterCore | `45292630f1480931fc504580a017e297a4dea1532d649499be7c13be249d7516` |
| Original Frontier model | `03d36a8b00838c43017aaafd31c9ff5d73955e95f3125da33968f513b47c4d31` |
| Complete uncompressed report | `b56a56c36a8bef01483918249a8def3c3b506b15e54c15bbdfe5962bb5991181` |

The unchanged family limits still reject actual Frontier observations:

| Observation | Measured value | Existing limit / scope |
|---|---:|---|
| Root step | 0.063334465 m | 0.12 m |
| Step-scenario root step | 0.038609624 m | 0.12 m |
| Capsule overlap | 0.008621454 m | 0.01 m |
| Geometric support drift, flat motion | 0.557303548 m | 0.015 m |
| Geometric support drift, slope | 0.592558146 m | 0.015 m |
| Walk/run/stop residual | 0.035306722 m / 143.133663 degrees | 0.06 m / 20 degrees |
| Explicit equipment test-marker residual | 0.339392632 m / 169.188649 degrees | Component diagnostic; production draw/stow hookup still absent |

The rotation witness retains all three real poses. Bone index 9 already turns
165.322113 degrees between the two pre-command frames; the next raw turn is
52.467264 degrees. Its 143.133663-degree continuation residual must therefore
be investigated together with the native preceding gait/IK instability, not
described as an isolated command-blending diagnosis. The original GLB joint
list names index 9 `Thigh_R`; native rig ordering and the cause require the
runtime investigation.

The equipment discontinuity is precisely the explicit fixture's main-hand
socket event at frame 30 (physics frames 1696–1698). At that event the rig's
own residual is only 0.002730429 m / 0.176939 degrees and the shield residual
is 0.002629945 m / 0 degrees. This distinguishes the component API's measured
socket change from a production draw/stow animation that does not yet exist.
The five remaining family messages preserve that missing owner and the two
unresolved Phase 1 equipment subject/scenario mappings.

The new worst-clearance context also localizes actual stair penetration:
left foot, mesh surface 0, vertex 3754, scenario frame 162, world position
`[-2.913266897, -0.009543907, -5.097498894]`, against the actual step surface
at height `0.180000007`. Clearance is `-0.189543918 m`; the body is airborne
at `[-3, 0.056899276, -5.374849796]`, and the foot is not natively locked.
The report includes the ray endpoints, actual hit normal, animated/solved
ankles and target. This is a measured geometric intersection; it is not a
claim that a contact force was measured or that the earlier -129 mm event
was reconstructed.

The durable raw report is in
`audit/gitlab/core-final-regression-20261130/character-core-adapters.json.gz`;
the bounded pose and surface witnesses are in
`audit/character_adapter_geometric_final/frontier_witnesses.json`.
All measurements in this section apply only to the exact listed inputs.
Further Frontier runtime changes require a new run. Numerical measurements
and producer controls still do not provide visual or device approval.
