# AETERNA Evolution: Locomotion and physical character presence

## Scope and evidence

The campaign's existing `VillagePerson` / `CharacterMotion` driver remains the
pose authority. Its enclosing `CharacterBody3D` remains the only movement and
collision authority. This change does not replace the specialized military
CharacterCore driver or imported original-youth animations.

Measurements were made with Godot 4.7.2 (`ed1daf0bf`) on the integration worktree
based on `bd4b711560ca798d6163f2f30682d41ebef2606a`. Root integration pins the final
commit. Raw logs and a machine-readable summary are in
`artifacts/evolution/locomotion/`. These are native headless measurements, not
visual approval or a physical Android test.

## Causes corrected

1. **NPC gait was a different motion family.** The player used the original
   youth's captured ACCAD gait, while supported civilians used symmetric
   procedural arm/torso cycles and a fixed 1.04 m walking stride at 1.5 m height.
   A reproducible 31,096-byte profile now provides the existing verified ACCAD
   capture's body rotations and arm directions. CharacterMotion applies each
   target skeleton's own rest axes and limb lengths. Stride is measured as
   1.952788309 walking / 3.401133025 running times target leg length. Actual Marcus
   has 0.730626762 m model-space legs: 1.426759399 / 2.484958809 m full cycles before
   speed, scale and curvature adjustment. This is directional retargeting with
   physical stance solving, not copied adult bone translations.
2. **Foot swing changed velocity discontinuously.** Smoothstep swing positions
   had zero local velocity at both endpoints, while stance and root continued
   moving. Hermite swing endpoint tangents now match stance velocity. Maximum
   measured boundary difference is 0.00477 m/cycle for walking and 0.00328 for
   running on the actual Marcus rig. Foot lift has a smooth vertical contact
   derivative; the original solver preserves segment lengths.
3. **Gait crossfades froze the outgoing body.** Moving transitions now decay a
   captured residual relative to the advancing destination pose. Non-locomotion
   transitions retain their existing crossfade. Actual initial arm/torso velocity
   relative to the moving target was 1.0108 on the authored skin and 0.9944 on the
   original civil youth. Phase and compatible LOD state remain continuous.
4. **Standing starts used a forward heel-strike phase.** The outgoing standing
   foot was under the hip, but phase zero held it for an entire stance. Entering
   at mid-stance preserves the true support distance. Tight curves shorten the
   stride with coupled cadence, and full stride recovers gradually after the
   turn. NPC angular speed is observed from the completed body rotation when a
   controller supplies only linear speed. No presentation code rotates the
   collision body.
5. **Ambient gaze displaced travel gaze.** Ambient glances and opportunistic
   pass-by focus now belong to idle/talk. Explicit conversational gaze still
   works while walking. Running smoothly returns to the route even if an old
   dialog target remains registered. Combat continues to suspend the reversible
   gaze layer. This was tested on the actual 35-joint civil youth and 17-joint
   Marcus with independently weighted eyes.
6. **The unmet Marcus never reached the physics controller.** The party-state
   early return also skipped gravity before acquaintance. The same existing
   Follow controller now keeps him at the authored lane station before I-03.
   Acquaintance and party membership remain unchanged. Close-player attention
   uses the existing range/occlusion-gated gaze system.
7. **Foot locks could remain in the air as the capsule fell.** Contacts are now
   released while the actual collision owner lacks floor support. A real Valdora
   regression fixture raised the unmet Marcus 0.25 m: previously the skinned
   sole remained at +0.244556 m while the physical ground was -0.010000 m.
8. **Capsule and model origins disagreed.** Marcus' 1.72 m capsule at y=0.9 has its
   bottom 0.04 m above the actor root; the old Figure/Model offsets placed the
   skin's sole at the root. Supported civilian/original-youth presentation now
   derives its attachment from the actual capsule bottom after callers position
   Figure. Military AuthoredGround calibration is unchanged. The real Valdora
   skin sole now measures -0.00944445 m against ground -0.00999999 m, a 0.556 mm
   separation. Root movement and capsule dimensions were not altered.

## Validation and caught regressions

| Fixture | Assertions | Result |
| --- | ---: | --- |
| Existing `character_motion_test.gd` | 637 | Passed, unchanged thresholds |
| Existing `natural_motion_test.gd` | 124 | Passed, shared imported clips unchanged |
| `evolution_locomotion_test.gd` including real head-focus checks | 48 | Passed |
| Existing `companion_turn_motion_test.gd` | 72 | Passed at 30/60/120 Hz, both turn directions |
| `unmet_companion_ground_test.gd` | 8 | Focused physical/skin assertions passed |
| Existing `marcus_character_test.gd` | 63 | Model/head assertions passed |
| Existing `locomotion_regression_test.gd` | 24 | Player input/motion assertions passed |
| Existing `youth_mocap_test.gd` | 171,039 | Both actual outfits, all four LODs passed |

The longer straight-line step initially exposed up to 206 mm support drift in
the demanding actual Follow-controller turn test. That intermediate result was
rejected. Curvature-coupled stride and correct step-off phase resolved the
underlying reach problem. The final six-case maximum is **1.888 mm**, below the
unchanged 15 mm gate. Intermediate failures are retained in the evidence folder;
passing local pose tests alone was insufficient.

World-based runs logged missing offline Taberna/Fabrica scene bakes at that
time. Their narrow assertions passed, but those logs do **not** certify a complete
world. Production must finish the existing workplace bake and repeat affected
world checks. Native X11 rendering was unavailable; no visual acceptance is
claimed. The well camera, source mesh deformations, terrain/stair contact, combat
support, and an actual Fold7 remain separate acceptance work.

## Original-youth combat support: measured intermediate work

The actual 35-joint civil and armoured youth clips bypassed the stance solver.
The newly measured original profiles exposed 73--137 mm of support drift in
punches. Their captured upper-body motion must remain intact; substituting the
older authored hero attack would conceal the integration problem.

The support solve now preserves each sampled ankle's vertical movement and
roll. It minimally swings the current thigh and shin bases toward their actual
anatomical targets, retaining the imported twist instead of reconstructing
every limb from its rest basis. The striking foot releases support according
to its height relative to the other foot, which also avoids LOD-specific ground
offsets changing contact classification. A bounded shared pelvis correction
precedes the leg solve. Moving only the standing leg left the cloth stretched
between the two thighs: intermediate severe-edge counts reached two on the
civil outfit and fourteen on the armoured outfit. Twist preservation reduced
that regression, and shared pelvis support removed the remaining violations
at the measured frames without changing skin weights or gate thresholds.

`youth_authored_support_test.gd` passed **338 assertions across 64 cases**
(two original outfits, four LODs, eight captured actions) on the imported assets
**before the separate source-heading correction**. The preserved evidence is
named `support-pre-heading-*`; these results do not approve the subsequently
regenerated assets. Observed maxima were 0.000286 mm support displacement,
0.000238 mm segment-length error, 0.000443 mm raised-foot displacement relative
to the pelvis, and 1.20e-7 local quaternion-component change in the upper body.
No additional severe skin edges appeared at the five sampled frames per LOD0
action. This is a limited deformation sample, not a visual motion review.

The largest horizontal pelvis correction was **120.220 mm**. The current
intermediate implementation captures support anchors from the real incoming
pose. Entering an attack from locomotion can therefore translate its hands
differently from the stationary bake. The gameplay body also continues braking
after the action begins. A stationary support pass does **not** close the
frame-exact hit-geometry requirement. The next acceptance step compares the
actual `PlayerActionWorld.sync` path against the same strike capsules measured
by the authoritative bake, including moving entry and root braking. Any
correction must share a deterministic reference with the existing combat
authority; it must not create another damage resolver or report the stationary
result as complete combat acceptance.

## Reproduction and packaging

Generate the shared profile from the existing pinned source archive:

```sh
python tools/characters/build_shared_gait_profile.py --source /path/to/accad-male2.zip
godot --headless --path prototype --script tests/evolution_locomotion_test.gd
godot --headless --path prototype --script tests/companion_turn_motion_test.gd
godot --headless --path prototype --script tests/unmet_companion_ground_test.gd
```

The generator rejects any archive whose SHA-256 differs from
`f30dc56f8557d4b9f1bd6b8b0c4218c076471de0a9c1a20f3bc4a8b776cc14b1`.
The JSON records source filenames, frame ranges, file hashes and ACCAD credit.
`assets/animations/shared_humanoid_gaits.json` must be included in every relevant
export preset and verified inside the produced package. A source-only fallback
remains available if the profile is absent; production acceptance must reject
that omission instead of silently claiming the improved gait is packaged.
