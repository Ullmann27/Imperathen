# CC0 source materials — actual production integration

This adapter adds verified Poly Haven source materials to the existing
`tools/art/asset_materials/prepare_pbr.py` workshop. It does not replace the
workshop, terrain streaming, seasons, WorldModel or CharacterCore.

## Inputs and outputs

The source manifest contains downloaded file paths, SHA256, length, author,
license, source page, colour space, normal convention and physical tile width.
The adapter requires the actual files and verifies every consumed hash. Sources
remain unchanged. A user-managed `masters/` symlink is permitted; absolute paths
and `..` path traversal in the manifest are rejected.

```sh
python tools/art/cc0_foundation/stage_materials.py \
  --manifest /path/to/asset_foundation/asset_manifest.json \
  --output /new/cc0_foundation --size 1024
```

The output directory must not exist. Three real source sets are currently in
`prototype/assets/cc0_foundation/`: `forest_floor`, `rock_01` and
`fine_grained_wood`. Their publisher widths are respectively approximately
2.1 m, 1.5 m and 0.6 m per repeat; these are source metadata, not measurements of
the game's geometry. Original source images are 2K. Runtime images are 1K.

Albedo is decoded from sRGB before downsampling and encoded back afterwards.
Normals are averaged as vectors and renormalized, keeping OpenGL +Y. Roughness
is linear. The real 16-bit Rock01 roughness is divided by 65535 before
quantization; conversion directly to 8-bit RGB would clip its values. The wood
maps have near-opaque alpha between 247 and 255 (normal between 250 and 255).
The explicit opaque-material policy records and discards this alpha; source
alpha below 240 is rejected for separate review.

The existing workshop packs ORM: R=neutral AO, G=source roughness, B=0 metallic.
No measured AO is invented. Original source normals are used; height is not
silently substituted. Seam blending is disabled for these authored tileable
sources. A second `terrain_relief.png` keeps the existing land shader's contract:
R=normal X, G=normal Y, B=roughness. It is **not** an ORM texture.

## Real game connection

`prototype/project.godot` selects `imperathen/art/terrain_material_source="cc0"`.
The existing `LandSurface` connects the forest-floor texture to the wooded
slopes of the streamed ground (`litter_color`, near the camera only) and the
rock texture to the existing scree surface. Open land, village and far ground
keep the green meadow turf (`assets/village/look/meadow_sod_*`) in both
selections; until 04.12.2026 the forest floor also covered the meadows. Roads,
terrain heights, collisions, streaming sectors, buildings, saves and simulation
remain authored by their existing owners. Shared metric UV scale prevents a
village/regional source scale mismatch.

The current scope is a source-material foundation: biome-specific distribution,
vegetation placement, terrain sculpting, meshes and a finished cinematic world
are separate tasks. The wood material is available through
`CC0MaterialLibrary.make_material()` and used in the real review scene. Existing
placed buildings are not silently swapped to it.

Rollback: change the setting to `"authored"` or start with
`-- --authored-terrain-materials`. A missing complete terrain source bank falls
back to the authored source selection. `--cc0-terrain-materials` explicitly
selects the new source bank when the default is authored.

## Import, mipmaps and packaging

The committed `.png.import` files originate from the actual Godot importer.
All maps have generated mip chains. Only `normal.png` is assigned normal-map
treatment. Albedo, ORM and terrain relief explicitly disable normal-map
treatment; the relief's blue roughness channel must survive. The source-tier
import is lossless. Existing VRAM/Half packages remain the compression owner;
their actual selector includes all twelve maps and identifies only the three
`normal.png` files as normal maps.

All three existing export presets explicitly include the CC0 catalog and
family JSON manifests. A real exported data pack is booted from a separate
empty directory during the gate, so source-file fallback cannot hide a missing
catalog. This is a data-pack check, not an Android APK build or device test.

```sh
python -m unittest discover -s tools/art/cc0_foundation -p 'test_*.py' -v
python -m unittest discover -s tools/art/asset_materials -p 'test_*.py' -v
python tools/art/cc0_foundation/run_engine_gate.py --output /new/cc0-gate --render
```

For this environment, the installed Xorg dummy driver and Mesa can produce an
actual Compatibility framebuffer. If Unix sockets are unavailable, the gate
supports `--local-xorg --xorg-transport tcp` with a temporary MIT cookie. It
does not use `-ac`; the owned server is terminated and its authorization file
removed afterwards. This desktop software renderer is not Android performance
evidence. No system Blender/Xorg configuration is changed.

The gate tests resource binding, real map pixels, mipmaps, source scale, channel
packing, default source selection, the existing terrain/village connection,
reversion and data-pack boot. A second screenshot uses exactly the same scene
without the texture maps. Its difference from the real material screenshot is
measured. The scene uses technical test geometry; it is not a completed world.

## Provenance

- https://polyhaven.com/a/forest_floor
- https://polyhaven.com/a/rock_01
- https://polyhaven.com/a/fine_grained_wood
- https://polyhaven.com/license — CC0-1.0

Per-file original and derived hashes are in the material manifests. The HDRI
and original source images are separate authoring deliverables. No private
Meshy horse original or new character is bundled with this material module.
