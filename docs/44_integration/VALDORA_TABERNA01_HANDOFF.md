# Valdora – Taberna 01: Asset-Handoff (29.11.2026)

Source base: `fec7bcbdb46213b1b0ab4b9e6e10edb353891441` (AETERNA final integration; PR #218). Isolated asset candidate; no main merge, no change to authoritative world, missions or CharacterCore.

## Atelier source
- [Taberna 01, committed revision 2](https://higgsfield.ai/3d-jutsu/caa4fa14-3e9d-450a-a197-c2e975a8ec5a)
- [Prop atelier, corrected revision 7](https://higgsfield.ai/3d-jutsu/1ad53efa-cbd7-424c-88b0-12e62165db35)

The exact geometry and material generators from the Taberna atelier are in `tools/art/valdora_taberna01/`. The standalone wrapper is a reproduction candidate, not an already tested local Blender build. Source scripts are preserved as returned from the successful Blender revision. The hosted report is historical evidence from revision 2.

## Evidence
116 assembly meshes, 75,818 triangles, 18 materials, 54 embedded texture images. The first detailed export rejected 57 primitives missing tangents. The corrected export verified 146 primitives and zero missing POSITION/NORMAL/TANGENT/TEXCOORD_0 attributes, zero missing material channels, zero incorrect ORM sharing and no external image URIs. 2,240 UV triangles were repaired. Forty-five structural rays through five doors were unobstructed. Not a physical capsule or navigation test.
Original procedural raster image sets up to 1024²; R is an occlusion surface proxy, not a geometric Cycles AO bake. Repeated metric UVs are intentional, not unique bake atlases. Exterior and cutaway renders were generated but not visually inspected by the agent. Room layout and decorative reconstruction are original game art, not archaeological reconstruction certification.

The separate prop atelier corrected four lateral pivots, 5 mm floor clearance on tongs, and rebaked the hearth with a recessed mortar core. Sixteen fresh individual test GLB exports passed; 15,124 triangles total. No automatic deletion of legitimate small islands.

## Reproduce (fresh Blender 5.2)
```sh
blender --background --factory-startup --python-exit-code 1 \
  --python tools/art/valdora_taberna01/build.py -- --output /absolute/new-empty-output
```
Artifacts: valdora_taberna_01.blend, valdora_taberna_01.glb, two renders, build_report.json. The actual GLB/BLEND binary bytes are not committed in this source-only handoff. Reproduce, compare with hosted revision, record checksums, and use the repository's existing asset provenance and package contract before runtime attachment.

## Godot work
`prototype/shaders/valdora_prop_mobile.gdshader` is an opt-in static opaque prop shader candidate: direct ORM channels, no AO multiplication of albedo, relative local Y dirt mask, encoded normal input, optional wet sheen on upward surfaces, three texture samples. No replacement of existing village/terrain/mission materials; rain exposure false and dirt/wetness zero by default. Local units require a metre-scale, bottom-pivoted static mesh. No assertion that this candidate compiles or performs on Fold7 until tested.

Agent A: reproduce assets; compare screenshots, add true AO bake where appropriate, check geometry/contact and texture repetition; separate animation-ready components and establish modular building IDs/LOD.
Agent B: import actual GLB into Godot and bind existing world presentation owner; build door-aware static collision and navmesh, capsule-test access to each room and inspect visual render in Compatibility and Mobile, validate material import and compression. Do not invent duplicate world authority.
Agent C: attach existing trade, food, lodging and NPC presentation systems through current architecture; check collision/physics and save regressions; test profile changes, GPU/thermal cost on device; no APK release until shared-revision gates pass.

Next independently authored buildings: smithy with full workshop; bakery; residential house; trader's shop; stable; storage building; then larger civic typologies. Complete interiors and meaningful wear/detail are the art direction, not a claim of full game integration.
