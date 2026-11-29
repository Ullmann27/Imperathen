"""Original standalone Fabrica01 authoring using the existing Valdora mesh kit.

All dimensions are metres in Blender Z-up. Meshes remain semantic assemblies;
interactive tools and moving bellows parts never join the building shell.
"""
from __future__ import annotations

import math
from pathlib import Path
import random
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

from surface_orientation import collapse_duplicate_face_corners, orient_generated_faces

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "art/architecture/valdora_family"))
from family_kit import Ageing, LAYERS, Mesh, Z, ridge_line, roof_slope, stone_course
from family_forge import Forge, HEARTH

ASSET_ID = "valdora_fabrica_01"
COLLECTIONS = ("01_Foundation", "02_Front", "03_Back", "04_Left", "05_Right",
               "06_Structure", "07_Roof", "08_Hot_Work", "09_Cold_Work",
               "10_Storage", "11_Tools", "12_Lighting", "13_Interaction")
LAYERS_TO_MATERIAL = {
    "plaster_lime": "plaster", "plaster_aged": "plaster_aged", "opus_incertum": "stone",
    "rubble_socle": "stone", "ashlar": "stone", "flagstone": "stone",
    "daub": "clay", "oak_grey": "oak", "oak_brown": "oak", "tegula": "tile",
    "tegula_old": "tile_old", "mortar": "mortar", "iron": "iron",
    "paint_red": "clay", "paint_ochre": "linen", "cocciopesto": "mortar",
}


class Workshop:
    def __init__(self, materials: dict) -> None:
        self.materials = materials
        self.rng = random.Random(580102)
        self.age = Ageing(seed=580102, moss=.14, damp_height=.34)
        self.age.soot_points = [(Vector((-2.75, 2.55, 1.8)), 1.7)]
        self.collections = {}
        for name in COLLECTIONS:
            collection = bpy.data.collections.new(name)
            bpy.context.scene.collection.children.link(collection)
            self.collections[name] = collection
        self.objects = []
        self.tools = []
        self.markers = []
        self.repairs = []
        self.orientation = []
        self.moving = []
        self.bellows_root = None

    def mesh(self, name: str) -> Mesh:
        return Mesh(name, self.age)

    def empty(self, name: str, at=(0, 0, 0), *, parent=None, col="13_Interaction"):
        if bpy.data.objects.get(name):
            raise RuntimeError("Duplicate authored object name: " + name)
        obj = bpy.data.objects.new(name, None)
        self.collections[col].objects.link(obj)
        obj.empty_display_type = "ARROWS"
        obj.empty_display_size = .12
        obj.parent = parent
        obj.location = at
        obj["building_id"] = ASSET_ID
        return obj

    def marker(self, name: str, at, parent=None, role="interaction"):
        # Blender datablock names must be globally unique; the export clone
        # restores the existing EquipmentComponent socket name per tool asset.
        label = name if parent is None else parent.name + "__" + name
        obj = self.empty(label, at, parent=parent)
        obj["canonical_marker"] = name
        obj["marker_role"] = role
        self.markers.append(obj)
        return obj

    def emit(self, source: Mesh, col: str, *, override=None, pivot=None, parent=None):
        if not source.faces:
            raise RuntimeError("Empty authored mesh: " + source.name)
        if bpy.data.objects.get(source.name):
            raise RuntimeError("Duplicate mesh ID: " + source.name)
        if pivot is None:
            low = Vector(tuple(min(v[i] for v in source.verts) for i in range(3)))
            high = Vector(tuple(max(v[i] for v in source.verts) for i in range(3)))
            pivot = Vector(((low.x + high.x) / 2, (low.y + high.y) / 2, low.z))
        else:
            pivot = Vector(pivot)
        mesh = bpy.data.meshes.new(source.name + "_Mesh")
        mesh.from_pydata([tuple(v - pivot) for v in source.verts], [], source.faces)
        mesh.update()
        uv = mesh.uv_layers.new(name="MetricUV")
        for loop, value in zip(uv.data, source.uv):
            loop.uv = value
        names = []
        offset = 0
        for poly in mesh.polygons:
            layer = LAYERS[int(source.layer[offset][0])]
            name = override or LAYERS_TO_MATERIAL[layer]
            if override is None and name == "stone":
                damp = sum(source.col[i][0] for i in range(offset, offset + poly.loop_total)) / poly.loop_total
                if damp > .54:
                    name = "stone_damp"
            if name not in names:
                names.append(name)
                mesh.materials.append(self.materials[name])
            poly.material_index = names.index(name)
            offset += poly.loop_total
        bm = bmesh.new()
        bm.from_mesh(mesh)
        corner_repair = collapse_duplicate_face_corners(
            bm, allow_degenerate_uv_projection=source.name == "fabrica01_hearth_and_hood")
        redundant_corners = corner_repair["collapsed_corners_within_same_polygon"]
        degenerate = [face for face in bm.faces if face.calc_area() < 1e-12]
        if degenerate:
            bmesh.ops.delete(bm, geom=degenerate, context="FACES_ONLY")
        orientation = orient_generated_faces(bm)
        self.orientation.append({"object": source.name, **orientation})
        bmesh.ops.triangulate(bm, faces=list(bm.faces), quad_method="BEAUTY", ngon_method="BEAUTY")
        bm.normal_update()
        for face in bm.faces:
            face.smooth = True
        for edge in bm.edges:
            edge.smooth = len(edge.link_faces) == 2 and edge.calc_face_angle(0) < math.radians(35)
        bm.to_mesh(mesh)
        bm.free()
        mesh.update()
        repaired = 0
        uv = mesh.uv_layers.active.data
        for face in mesh.polygons:
            ids = list(face.loop_indices)
            a, b, c = [uv[i].uv for i in ids]
            u, v = b - a, c - a
            if abs(u.x * v.y - u.y * v.x) < 1e-12:
                axis = max(range(3), key=lambda i: abs(face.normal[i]))
                ij = [i for i in range(3) if i != axis]
                for index in ids:
                    co = mesh.vertices[mesh.loops[index].vertex_index].co
                    uv[index].uv = (co[ij[0]], co[ij[1]])
                repaired += 1
        mesh.calc_loop_triangles()
        mesh.calc_tangents(uvmap="MetricUV")
        if any(not all(math.isfinite(v) for v in loop.tangent) or loop.tangent.length < .5 for loop in mesh.loops):
            raise RuntimeError("Invalid tangent frame: " + source.name)
        mesh.free_tangents()
        obj = bpy.data.objects.new(source.name, mesh)
        self.collections[col].objects.link(obj)
        obj.parent = parent
        obj.location = pivot
        obj["asset_id"] = source.name
        obj["building_id"] = ASSET_ID
        obj["uv_contract"] = "metric_repeat_not_unique_bake_atlas"
        self.objects.append(obj)
        if degenerate or repaired or redundant_corners:
            self.repairs.append({"object": source.name, "degenerate_faces_removed": len(degenerate),
                                 "redundant_corners_collapsed_within_same_polygon": redundant_corners,
                                 "degenerate_planar_pole_uv_faces_reprojected": corner_repair["degenerate_planar_pole_uv_faces_reprojected"],
                                 "cap_uv_triangles_reprojected": repaired})
        return obj

    def box(self, mesh, at, size, layer="oak_brown", chamfer=.008, **kwargs):
        mesh.chamfer_box(Vector(at), size, layer, chamfer=chamfer, rnd=self.rng.random(), **kwargs)

    def beam(self, mesh, a, b, width=.08, depth=.08, layer="oak_brown", **kwargs):
        mesh.beam(Vector(a), Vector(b), width, depth, layer, rnd=self.rng.random(), **kwargs)

    def build(self) -> dict:
        self.floor()
        self.walls()
        self.roof()
        self.hearth()
        self.bellows()
        self.anvil()
        self.water()
        self.bench_and_rack()
        self.storage()
        self.grindstone()
        self.lamps_and_pottery()
        self.tools_and_goods()
        bpy.context.view_layer.update()
        return {"building_id": ASSET_ID, "floor_plan_m": [8.8, 8.4],
                "wall_thickness_m": .30, "eave_height_m": 3.12, "ridge_height_m": 4.5,
                "clear_doors_m": {"front": 1.80, "rear": 1.60},
                "central_aisle_min_design_width_m": 1.8,
                "roof": "separate tegula/imbrices assemblies with open raised smoke vent",
                "assemblies": len(self.objects), "reusable_tool_assets": len(self.tools),
                "moving_components": self.moving, "geometry_repairs": self.repairs,
                "surface_orientation": self.orientation,
                "existing_world_replaced": False, "historical_acceptance": "REQUIRES_SPECIALIST_REVIEW",
                "original_geometry_sources": ["family_kit.Mesh/chamfer_box/beam/lathe", "family_kit.roof_slope/ridge_line", "family_forge.Forge.hearth"],
                "authored_here": "building layout, openings, furniture, independent tools, bellows mechanism, storage and placement"}

    def floor(self):
        foundation = self.mesh("fabrica01_foundation")
        self.box(foundation, (0, 0, -.24), (9.20, 8.80, .34), "rubble_socle", .025)
        self.emit(foundation, "01_Foundation", pivot=(0, 0, 0))
        floor = self.mesh("fabrica01_working_floor")
        self.box(floor, (0, 0, -.065), (8.50, 8.10, .06), "cocciopesto", .006)
        # Broad fitted working slabs, not a uniform chessboard. The top is at
        # Z=0 throughout the main circulation route; contents use that datum.
        for row in range(8):
            y = -3.69 + row * 1.035
            x = -4.20
            while x < 4.15:
                width = min(self.rng.uniform(.65, 1.28), 4.20 - x)
                if width < .04:
                    break
                self.box(floor, (x + width / 2, y, -.025), (width - .012, 1.013, .05),
                         "flagstone", .004, jitter=.001, rng=self.rng)
                x += width
        self.emit(floor, "01_Foundation", pivot=(0, 0, 0))
        apron = self.mesh("fabrica01_threshold_aprons")
        for y, width in ((-4.50, 2.2), (4.50, 2.0)):
            self.box(apron, (0, y, -.04), (width, .65, .08), "flagstone", .006)
        self.emit(apron, "01_Foundation", pivot=(0, 0, 0))

    def wall_run(self, name, col, axis, fixed, lo, hi, openings):
        masonry, lower, frames = self.mesh(name), self.mesh(name + "_socle"), self.mesh(name + "_frames")
        edges = sorted({lo, hi, *(value for opening in openings for value in opening[:2])})
        for a, b in zip(edges, edges[1:]):
            mid = (a + b) / 2
            gap = next((o for o in openings if o[0] <= mid <= o[1]), None)
            spans = [(0, 3.0)] if gap is None else [(0, gap[2]), (gap[3], 3.0)]
            for bottom, top in spans:
                if top - bottom < .01:
                    continue
                z = (bottom + top) / 2
                at = (mid, fixed, z) if axis == "x" else (fixed, mid, z)
                size = (b - a, .30, top - bottom) if axis == "x" else (.30, b - a, top - bottom)
                self.box(masonry, at, size, "plaster_lime", .006)
                if bottom < .58:
                    height = min(top, .58) - bottom
                    if height > .01:
                        count = max(1, math.ceil((b - a) / .46))
                        for i in range(count):
                            centre = a + (i + .5) * (b - a) / count
                            for side in (-1, 1):
                                at = (centre, fixed + side * .158, bottom + height / 2) if axis == "x" else (fixed + side * .158, centre, bottom + height / 2)
                                size = ((b - a) / count - .012, .065, height - .015) if axis == "x" else (.065, (b - a) / count - .012, height - .015)
                                self.box(lower, at, size, "rubble_socle", .016, jitter=.003, rng=self.rng)
        for a, b, sill, head in openings:
            for u in (a - .045, b + .045):
                at = (u, fixed, (sill + head) / 2) if axis == "x" else (fixed, u, (sill + head) / 2)
                size = (.09, .39, head - sill) if axis == "x" else (.39, .09, head - sill)
                self.box(frames, at, size, grain=2)
            at = ((a + b) / 2, fixed, head + .055) if axis == "x" else (fixed, (a + b) / 2, head + .055)
            size = (b - a + .18, .40, .11) if axis == "x" else (.40, b - a + .18, .11)
            self.box(frames, at, size)
            if sill > .2:
                at = ((a + b) / 2, fixed, sill - .035) if axis == "x" else (fixed, (a + b) / 2, sill - .035)
                size = (b - a + .14, .46, .07) if axis == "x" else (.46, b - a + .14, .07)
                self.box(frames, at, size, "flagstone")
        for mesh in (masonry, lower, frames):
            self.emit(mesh, col, pivot=(0, 0, 0))

    def walls(self):
        self.wall_run("fabrica01_front", "02_Front", "x", -4.2, -4.4, 4.4,
                      [(-.90, .90, 0, 2.50), (-3.35, -2.15, 1.40, 2.30), (2.15, 3.35, 1.40, 2.30)])
        self.wall_run("fabrica01_back", "03_Back", "x", 4.2, -4.4, 4.4,
                      [(-.80, .80, 0, 2.40), (-3.35, -2.0, 1.50, 2.45), (2.1, 3.4, 1.50, 2.45)])
        for x, name, col in ((-4.4, "left", "04_Left"), (4.4, "right", "05_Right")):
            self.wall_run("fabrica01_" + name, col, "y", x, -4.05, 4.05,
                          [(-3.10, -1.80, 1.45, 2.35), (1.40, 2.90, 1.45, 2.45)])
        for y, col, name in ((-4.2, "02_Front", "front"), (4.2, "03_Back", "rear")):
            gable = self.mesh("fabrica01_" + name + "_gable")
            front = [Vector((-4.4, y - .15, 3.0)), Vector((4.4, y - .15, 3.0)), Vector((0, y - .15, 4.47))]
            back = [p + Vector((0, .3, 0)) for p in front]
            gable.face(front, "plaster_aged", outward=Vector((0, -1, 0)))
            gable.face(back, "plaster_aged", outward=Vector((0, 1, 0)))
            for i in range(3):
                j = (i + 1) % 3
                gable.face([front[i], front[j], back[j], back[i]], "plaster_aged")
            self.emit(gable, col, pivot=(0, 0, 0))
        ties = self.mesh("fabrica01_wall_plates_and_ties")
        for x in (-4.24, 4.24):
            self.beam(ties, (x, -4.15, 3.01), (x, 4.15, 3.01), .18, .18)
        for y in (-3.85, 0, 3.85):
            self.beam(ties, (-4.22, y, 2.94), (4.22, y, 2.94), .17, .19)
        self.emit(ties, "06_Structure", pivot=(0, 0, 0))
        # Door leaves open outside the authored 1.80/1.60 m clearance.
        for label, x, y, width, angle in (("front_left", -.94, -4.18, .88, math.pi / 2),
                                          ("front_right", .94, -4.18, .88, -math.pi / 2),
                                          ("rear", .84, 4.22, 1.54, -math.pi / 2)):
            root = self.empty("fabrica01_door_" + label, (x, y, 0), col="02_Front" if label.startswith("front") else "03_Back")
            leaf = self.mesh(root.name + "_leaf")
            direction = 1 if label == "front_left" else -1
            for i in range(5):
                self.box(leaf, (direction * (i + .5) * width / 5, 0, 1.19), (width / 5 - .005, .06, 2.38), grain=2)
            for z in (.3, 1.95):
                self.box(leaf, (direction * width / 2, -.046, z), (width - .08, .035, .10))
                self.box(leaf, (direction * .12, -.075, z), (.24, .015, .055), "iron", .003)
            self.emit(leaf, "02_Front" if label.startswith("front") else "03_Back", pivot=(0, 0, 0), parent=root)
            root.rotation_euler.z = angle
            self.marker("Handle_Grip", (direction * (width - .13), -.065, 1.10), root)

    def roof(self):
        roof, details, rafters = self.mesh("fabrica01_tiled_roof"), self.mesh("fabrica01_roof_edges"), self.mesh("fabrica01_roof_rafters")
        def height(x):
            return 4.5 - abs(x) * (1.38 / 4.75)
        def slope(x0, x1, y0, y1):
            if x0 < x1:
                corners = ((x0, y0, height(x0)), (x0, y1, height(x0)), (x1, y0, height(x1)), (x1, y1, height(x1)))
            else:
                corners = ((x0, y1, height(x0)), (x0, y0, height(x0)), (x1, y1, height(x1)), (x1, y0, height(x1)))
            roof_slope(roof, details, *corners, self.rng, tile_w=.46, tile_l=.60,
                       layer_mix=.24, sag=.014, missing=0, antefix=False)
        # A real roof aperture sits above the hot-work zone. No tile plane
        # spans it. The raised cap leaves a 0.30 m vent on four sides.
        slope(-4.75, 0, -4.55, 1.10)
        slope(-4.75, 0, 3.55, 4.55)
        slope(-4.75, -3.85, 1.10, 3.55)
        slope(-1.35, 0, 1.10, 3.55)
        slope(4.75, 0, -4.55, 4.55)
        ridge_line(details, Vector((0, -4.58, 4.56)), Vector((0, 4.58, 4.56)), self.rng, radius=.14, sag=.01)
        for y in (-4.25, -3.15, -2.05, -.95, .15, 1.15, 3.55, 4.25):
            for side in (-1, 1):
                self.beam(rafters, (side * 4.72, y, 2.99), (0, y, 4.37), .11, .14)
        self.beam(rafters, (0, -4.5, 4.36), (0, 4.5, 4.36), .19, .21)
        for x in (-4.50,-3.30,-2.10,-.90,.90,2.10,3.30,4.50):
            runs=((-4.48,1.10),(3.55,4.48)) if -3.85<x<-1.35 else ((-4.48,4.48),)
            for a,b in runs:
                self.beam(rafters,(x,a,height(x)-.078),(x,b,height(x)-.078),.10,.08)
        cap = self.mesh("fabrica01_raised_smoke_vent")
        cap_details = self.mesh("fabrica01_vent_caps")
        def cap_height(x):
            return 4.48+(x+4.05)*(.27/2.93)
        for x in (-3.85, -1.35):
            for y in (1.1, 3.55):
                self.beam(cap_details, (x, y, height(x) -.10), (x, y, cap_height(x)-.11), .11, .12)
        for y in (1.10,2.32,3.55):
            self.beam(cap_details,(-4.02,y,cap_height(-4.02)-.10),(-1.15,y,cap_height(-1.15)-.10),.10,.12)
        roof_slope(cap, cap_details, Vector((-4.05, 1.00, 4.48)), Vector((-4.05, 3.65, 4.48)),
                   Vector((-1.12, 1.00, 4.75)), Vector((-1.12, 3.65, 4.75)), self.rng,
                   tile_l=.60, tile_w=.46, sag=.005, layer_mix=.30)
        # The reused tile primitive deliberately omits its hidden underside.
        # Closed timber planks provide the actual interior-facing roof; the
        # four rectangle layout keeps the real smoke opening unobstructed.
        boarding = self.mesh("fabrica01_roof_boarding")
        vent_boarding = self.mesh("fabrica01_vent_boarding")
        def boards(target, x0, x1, y0, y1, z_at):
            count = max(1, math.ceil((y1-y0)/.235))
            width = (y1-y0)/count
            first_uv = len(target.uv)
            for i in range(count):
                y = y0+(i+.5)*width
                a = Vector((x0,y,z_at(x0)-.025))
                b = Vector((x1,y,z_at(x1)-.025))
                target.beam(a,b,width-.002,.026,"oak_brown",chamfer=.002,
                            rnd=((i*17+len(target.faces)*3)%97)/97)
            # Existing oak image grain follows U; family_kit beam grain is V.
            target.uv[first_uv:] = [(v,u) for u,v in target.uv[first_uv:]]
        for rectangle in ((-4.75,0,-4.55,1.10),(-4.75,0,3.55,4.55),
                          (-4.75,-3.85,1.10,3.55),(-1.35,0,1.10,3.55),
                          (0,4.75,-4.55,4.55)):
            boards(boarding,*rectangle,height)
        boards(vent_boarding,-4.05,-1.12,1.00,3.65,cap_height)
        for source in (roof, details, rafters, cap, cap_details, boarding, vent_boarding):
            self.emit(source, "07_Roof", pivot=(0, 0, 0))

    def hearth(self):
        old = Forge(seed=580102)
        old.hearth()
        offset = Vector((-2.75, 2.55, 0)) - HEARTH
        hearth, charcoal = self.mesh("fabrica01_hearth_and_hood"), self.mesh("fabrica01_hearth_charcoal")
        source = old.fixtures["Hearth"]
        corner = 0
        for face in source.faces:
            layer = LAYERS[int(source.layer[corner][0])]
            colors = source.col[corner:corner + len(face)]
            coal = layer == "iron" and min(c[2] for c in colors) > .9
            target = charcoal if coal else hearth
            target.face([source.verts[index] + offset for index in face], layer,
                        uv=source.uv[corner:corner + len(face)], colors=colors)
            corner += len(face)
        self.emit(hearth, "08_Hot_Work", pivot=(-2.75, 2.55, 0))
        self.emit(charcoal, "08_Hot_Work", override="coal", pivot=(-2.75, 2.55, .67))
        self.marker("fabrica01_hearth_Stand_Target", (-1.25, 2.05, 0))
        self.marker("fabrica01_hearth_Interaction_Target", (-2.30, 2.30, .75))

    def bellows(self):
        root = self.empty("fabrica01_bellows", (-2.75, 1.30, 0), col="08_Hot_Work")
        root["asset_id"] = "fabrica01_double_bellows"
        self.bellows_root = root
        stand = self.mesh("fabrica01_bellows_stand")
        for x in (-.49, .49):
            for y in (-.42, .35):
                self.beam(stand, (x, y, .04), (x, y, .70), .085, .09)
            self.beam(stand, (x, -.50, .65), (x, .48, .65), .10, .09)
        self.emit(stand, "08_Hot_Work", parent=root, pivot=(0, 0, 0))
        outline = [(-.18, -.62),(.18, -.62),(.26, -.34),(.25,.02),(.16,.32),(.065,.48),(-.065,.48),(-.16,.32),(-.25,.02),(-.26,-.34)]
        for index, x in enumerate((-.28, .28)):
            bottom = self.mesh(f"fabrica01_bellows_{index}_base")
            for z, outward in ((.69, -Z), (.745, Z)):
                bottom.face([Vector((px + x, y, z)) for px, y in outline], "oak_brown", outward=outward)
            for i, (px, y) in enumerate(outline):
                qx, qy = outline[(i + 1) % len(outline)]
                bottom.face([(px+x,y,.69),(qx+x,qy,.69),(qx+x,qy,.745),(px+x,y,.745)], "oak_brown")
            self.emit(bottom, "08_Hot_Work", parent=root, pivot=(0, 0, 0))
            hinge = self.empty(f"fabrica01_bellows_{index}_hinge", (x, .48, .77), parent=root, col="08_Hot_Work")
            plate = self.mesh(f"fabrica01_bellows_{index}_top")
            for z, out in ((-.02, -Z), (.02, Z)):
                plate.face([(px, y-.48, z) for px, y in outline], "oak_brown", outward=out)
            for i, (px, y) in enumerate(outline):
                qx, qy = outline[(i + 1) % len(outline)]
                plate.face([(px,y-.48,-.02),(qx,qy-.48,-.02),(qx,qy-.48,.02),(px,y-.48,.02)], "oak_brown")
            self.beam(plate, (0,-1.08,0), (0,-1.35,0), .065, .07)
            self.emit(plate, "08_Hot_Work", parent=hinge, pivot=(0, 0, 0))
            vertices, faces, open_vertices = [], [], []
            for ring in range(5):
                t = ring / 4
                bulge = 1 + .10 * math.sin(math.pi * t) * (1 if ring % 2 else .65)
                for px, y in outline:
                    p = Vector((x + px * bulge, y, .745))
                    closed_top = Vector((x + px, .48 + (y-.48)*math.cos(.08), .77-(y-.48)*math.sin(.08)))
                    open_top = Vector((x + px, .48 + (y-.48)*math.cos(.31), .77-(y-.48)*math.sin(.31)))
                    vertices.append(tuple(p.lerp(closed_top, t)))
                    open_vertices.append(tuple(p.lerp(open_top, t)))
            n = len(outline)
            for ring in range(4):
                for i in range(n):
                    j=(i+1)%n
                    faces.append((ring*n+i,ring*n+j,(ring+1)*n+j,(ring+1)*n+i))
            mesh = bpy.data.meshes.new(f"fabrica01_bellows_{index}_leather_Mesh")
            mesh.from_pydata(vertices, [], faces)
            mesh.update()
            uv = mesh.uv_layers.new(name="MetricUV")
            for poly in mesh.polygons:
                for li in poly.loop_indices:
                    vi = mesh.loops[li].vertex_index
                    uv.data[li].uv = ((vi % n) / n, (vi // n) / 4)
                poly.use_smooth = True
            mesh.materials.append(self.materials["leather"])
            bag = bpy.data.objects.new(f"fabrica01_bellows_{index}_leather", mesh)
            self.collections["08_Hot_Work"].objects.link(bag)
            bag.parent = root
            bag["asset_id"] = bag.name
            bag["building_id"] = ASSET_ID
            self.objects.append(bag)
            bag.shape_key_add(name="Basis")
            opening = bag.shape_key_add(name="Bellows_Open")
            for point, co in zip(opening.data, open_vertices):
                point.co = co
            for frame in (1, 13, 25, 37, 49):
                value = float(((frame-1)//12 + index) % 2)
                hinge.rotation_euler.x = -(.08 + .23*value)
                hinge.keyframe_insert(data_path="rotation_euler", frame=frame, group="Bellows_Pump")
                opening.value=value
                opening.keyframe_insert(data_path="value", frame=frame, group="Bellows_Pump")
            for data in (hinge, mesh.shape_keys):
                if data.animation_data and data.animation_data.action:
                    data.animation_data.action.name = "Fabrica01_Bellows_Pump"
            self.moving.extend([hinge.name, bag.name])
            self.marker("Handle_Grip" if index == 0 else "Secondary_Grip", (0,-1.30,0), hinge, role="bellows_handle")
        pipe = self.mesh("fabrica01_bellows_tuyeres")
        for x in (-.28,.28):
            self.beam(pipe, (x,.46,.77), (x*.5,.77,.73), .075,.075,"daub",chamfer=.02)
        self.emit(pipe, "08_Hot_Work", parent=root, pivot=(0,0,0))
        bpy.context.scene.frame_start=1
        bpy.context.scene.frame_end=49
        bpy.context.scene.render.fps=24
        bpy.context.scene.frame_set(1)
        self.marker("fabrica01_bellows_Stand_Target", (-1.35,.85,0))

    def anvil(self):
        root=self.empty("fabrica01_anvil",(-1.95,-.30,0),col="08_Hot_Work")
        stump=self.mesh("fabrica01_anvil_stump")
        stump.lathe([(.31,0),(.30,.12),(.28,.42),(.25,.64),(.25,.67)],Vector(),"oak_grey",segments=15)
        self.emit(stump,"08_Hot_Work",parent=root,pivot=(0,0,0))
        block=self.mesh("fabrica01_anvil_block")
        self.box(block,(0,0,.75),(.37,.27,.18),"iron",.012)
        self.box(block,(0,0,.65),(.18,.16,.14),"iron",.008)
        self.emit(block,"08_Hot_Work",parent=root,pivot=(0,0,0))
        self.marker("fabrica01_anvil_Stand_Target",(-1.1,-.30,0))
        self.marker("fabrica01_anvil_Interaction_Target",(-1.95,-.30,.84))

    def water(self):
        trough=self.mesh("fabrica01_quench_trough")
        x,y=-3.0,-2.45
        self.box(trough,(x,y,.055),(.92,1.12,.11),"oak_grey",.008)
        for dx in (-.43,.43):
            self.box(trough,(x+dx,y,.29),(.07,1.12,.47),"oak_grey",.008)
        for dy in (-.525,.525):
            self.box(trough,(x,y+dy,.29),(.84,.07,.47),"oak_grey",.008)
        for dy in (-.36,.36):
            for dx in (-.47,.47):
                self.box(trough,(x+dx,y+dy,.30),(.013,.035,.45),"iron",.002)
        self.emit(trough,"08_Hot_Work",pivot=(x,y,0))
        surface=self.mesh("fabrica01_quench_water")
        surface.face([(x-.39,y-.48,.39),(x+.39,y-.48,.39),(x+.39,y+.48,.39),(x-.39,y+.48,.39)],"daub",outward=Z)
        self.emit(surface,"08_Hot_Work",override="water",pivot=(x,y,0))
        self.marker("fabrica01_quench_Stand_Target",(-2.05,-2.45,0))

    def bench_and_rack(self):
        bench=self.mesh("fabrica01_workbench")
        x,y=3.55,-.20
        for dx in (-.34,.34):
            for dy in (-1.06,1.06):
                self.beam(bench,(x+dx,y+dy,0),(x+dx,y+dy,.84),.13,.13)
        for dx in (-.28,0,.28):
            self.box(bench,(x+dx,y,.89),(.272,2.48,.11),grain=1,chamfer=.009)
        for dy in (-1.04,1.04):
            self.beam(bench,(x-.34,y+dy,.29),(x+.34,y+dy,.29),.08,.10)
        self.beam(bench,(x,y-1.04,.29),(x,y+1.04,.29),.09,.10)
        self.emit(bench,"09_Cold_Work",pivot=(x,y,0))
        rack=self.mesh("fabrica01_tool_rack")
        for z in (1.30,1.87):
            self.box(rack,(4.13,-.20,z),(.08,2.34,.12),grain=1)
            for i in range(8):
                yy=-1.20+i*.29
                self.beam(rack,(4.10,yy,z),(3.91,yy,z+.045),.025,.025,"iron",chamfer=.003)
        self.emit(rack,"09_Cold_Work",pivot=(4.13,-.2,0))
        shelves=self.mesh("fabrica01_store_shelves")
        for y in (1.55,3.45):
            for x in (3.65,4.12):
                self.beam(shelves,(x,y,0),(x,y,2.12),.09,.09)
        for z in (.18,.88,1.58,2.12):
            self.box(shelves,(3.885,2.50,z),(.60,2.02,.065),grain=1)
        self.emit(shelves,"10_Storage",pivot=(3.88,2.5,0))
        self.marker("fabrica01_workbench_Stand_Target",(2.60,-.20,0))
        self.marker("fabrica01_workbench_Interaction_Target",(3.30,-.20,.95))
        stool=self.mesh("fabrica01_stool")
        for angle in (0,2*math.pi/3,4*math.pi/3):
            self.beam(stool,(2.85+math.cos(angle)*.20,-1.72+math.sin(angle)*.20,0),
                      (2.85+math.cos(angle)*.13,-1.72+math.sin(angle)*.13,.45),.055,.055)
        stool.lathe([(.24,.45),(.24,.50)],Vector((2.85,-1.72,0)),"oak_brown",segments=18)
        self.emit(stool,"09_Cold_Work",pivot=(2.85,-1.72,0))

    def storage(self):
        stock=self.mesh("fabrica01_bar_stock")
        for index in range(11):
            x=2.15+(index%6)*.16
            y=2.93+(index//6)*.07
            self.box(stock,(x,y,.11+(index//6)*.08),(.075,.90+self.rng.random()*.45,.07),"iron",.009)
        for x in (2.15,2.95):
            self.box(stock,(x,2.93,.045),(.13,1.45,.09))
        self.emit(stock,"10_Storage",pivot=(2.6,2.93,0))
        blooms=self.mesh("fabrica01_iron_blooms")
        for i in range(7):
            self.box(blooms,(3.83,1.75+i*.24,.985),(.24,.19,.14),"iron",.055,jitter=.02,rng=self.rng)
        self.emit(blooms,"10_Storage",pivot=(3.83,2.5,.915))
        timber=self.mesh("fabrica01_firewood")
        for level in range(3):
            for i in range(5-level):
                x=2.48+i*.20+level*.1
                z=.12+level*.17
                self.beam(timber,(x,-3.10,z),(x+.015,-2.12,z+.015),.15,.16,"oak_grey",chamfer=.045,roll=self.rng.uniform(-.4,.4))
        self.emit(timber,"10_Storage",pivot=(2.9,-2.6,0))
        basket=self.mesh("fabrica01_charcoal_bin")
        cx,cy=-3.80,.0
        for i in range(20):
            angle=i*2*math.pi/20
            self.beam(basket,(cx+math.cos(angle)*.24,cy+math.sin(angle)*.24,.03),
                      (cx+math.cos(angle)*.30,cy+math.sin(angle)*.30,.59),.025,.023,"oak_grey",chamfer=.004)
        for z in (.06,.16,.26,.36,.46,.57):
            radius=.24+z*.1
            basket.lathe([(radius-.012,z-.012),(radius+.012,z-.012),(radius+.012,z+.012),(radius-.012,z+.012)],Vector((cx,cy,0)),"oak_brown",segments=24)
        self.emit(basket,"10_Storage",pivot=(cx,cy,0))
        coals=self.mesh("fabrica01_stored_charcoal")
        for i in range(25):
            angle=self.rng.random()*2*math.pi
            radius=self.rng.random()*.23
            self.box(coals,(cx+math.cos(angle)*radius,cy+math.sin(angle)*radius,.49+self.rng.random()*.12),
                     (.07,.07,.06),"iron",.02,jitter=.009,rng=self.rng)
        self.emit(coals,"10_Storage",override="coal",pivot=(cx,cy,.46))
        apron=self.mesh("fabrica01_spare_leather_apron")
        for side in (-1,1):
            apron.face([(4.15+side*.004,-3.75,.95),(4.13+side*.004,-3.05,.95),
                        (4.09+side*.004,-3.13,1.65),(4.10+side*.004,-3.27,1.94),
                        (4.10+side*.004,-3.53,1.94),(4.09+side*.004,-3.67,1.65)],"daub",
                       outward=Vector((side,0,0)))
        self.emit(apron,"10_Storage",override="leather",pivot=(4.1,-3.4,.95))

    def grindstone(self):
        root=self.empty("fabrica01_grindstone",(1.8,-3.05,0),col="09_Cold_Work")
        frame=self.mesh("fabrica01_grindstone_frame")
        for x in (-.30,.30):
            for y in (-.26,.26):
                self.beam(frame,(x,y,0),(x*.8,0,.65),.08,.08)
        self.beam(frame,(-.34,0,.63),(.52,0,.63),.065,.065,"iron",chamfer=.02)
        self.emit(frame,"09_Cold_Work",parent=root,pivot=(0,0,0))
        wheel=self.mesh("fabrica01_grindstone_wheel")
        wheel.lathe([(.30,-.055),(.34,-.035),(.34,.035),(.30,.055)],Vector(),"flagstone",segments=32)
        transform=Matrix.Translation(Vector((0,0,.64))) @ Matrix.Rotation(math.pi/2,4,"Y")
        wheel.verts=[transform @ v for v in wheel.verts]
        self.emit(wheel,"09_Cold_Work",parent=root,pivot=(0,0,.64))
        crank=self.mesh("fabrica01_grindstone_crank")
        self.beam(crank,(.48,0,.64),(.48,.15,.64),.035,.035,"iron",chamfer=.008)
        self.beam(crank,(.48,.15,.64),(.62,.15,.64),.045,.045,"oak_brown",chamfer=.012)
        self.emit(crank,"09_Cold_Work",parent=root,pivot=(.48,0,.64))

    def vessel(self, name, at, scale=1.0, lamp=False):
        mesh=self.mesh(name)
        profile=[(.10,0),(.13,.025),(.16,.16),(.12,.27),(.085,.31),(.085,.325),(.064,.325),(.065,.29),(.09,.26)]
        if lamp:
            profile=[(.07,0),(.11,.025),(.12,.065),(.075,.092),(.05,.095),(.038,.095),(.038,.065)]
        mesh.lathe([(r*scale,z*scale) for r,z in profile],Vector(),"daub",segments=24)
        if lamp:
            self.box(mesh,(0,-.125*scale,.04*scale),(.065*scale,.13*scale,.05*scale),"daub",.018)
        obj=self.emit(mesh,"12_Lighting" if lamp else "09_Cold_Work",override="clay",pivot=(0,0,0))
        obj.location=at
        return obj

    def lamps_and_pottery(self):
        for i,(x,y,z) in enumerate(((-4.12,-1.05,1.76),(4.10,1.12,1.78))):
            bracket=self.mesh(f"fabrica01_lamp_bracket_{i}")
            inward=1 if x<0 else -1
            self.beam(bracket,(x,y,z-.24),(x,y,z),.035,.04,"iron",chamfer=.005)
            self.beam(bracket,(x,y,z),(x+inward*.26,y,z),.035,.04,"iron",chamfer=.005)
            self.emit(bracket,"12_Lighting",override="bronze",pivot=(x,y,z-.24))
            self.vessel(f"fabrica01_oil_lamp_{i}",(x+inward*.21,y,z+.015),.85,lamp=True)
        for i,(x,y,z,s) in enumerate(((3.8,1.8,1.62,1.1),(3.8,2.4,1.62,.85),(3.8,3.02,1.62,.95),(3.5,.75,.95,.8))):
            self.vessel(f"fabrica01_workshop_jug_{i}",(x,y,z),s)
        cloth=self.mesh("fabrica01_folded_linen")
        self.box(cloth,(3.60,.22,.957),(.40,.28,.025),"paint_ochre",.008)
        self.emit(cloth,"09_Cold_Work",override="linen",pivot=(3.60,.22,.944))

    def tool(self, name, at, rotation, kind):
        root=self.empty(name,at,col="11_Tools")
        root["asset_id"]=name
        root["reusable_prop"]=True
        root["interaction_authority"]="presentation_only_worldmodel_integration_pending"
        root.rotation_euler=rotation
        body=self.mesh(name+"_body")
        if kind in {"hammer","mallet"}:
            self.beam(body,(0,0,-.17),(0,0,.27),.034,.040,"oak_brown",chamfer=.012)
            self.box(body,(0,0,.28),(.24,.075,.075),"iron" if kind=="hammer" else "oak_brown",.012)
            if kind=="hammer":
                self.box(body,(-.145,0,.28),(.06,.042,.040),"iron",.008)
        elif kind=="tongs":
            for side in (-1,1):
                arm=self.mesh(name+("_left_arm" if side<0 else "_right_arm"))
                self.beam(arm,(side*.045,0,-.19),(side*.018,0,.16),.018,.018,"iron",chamfer=.004)
                self.beam(arm,(side*.018,0,.16),(side*.050,0,.31),.018,.018,"iron",chamfer=.004)
                self.beam(arm,(side*.050,0,.31),(side*.018,0,.37),.025,.018,"iron",chamfer=.004)
                self.emit(arm,"11_Tools",parent=root,pivot=(0,0,0))
            self.box(body,(0,0,.16),(.074,.037,.035),"iron",.010)
        elif kind in {"chisel","punch"}:
            self.beam(body,(0,0,-.07),(0,0,.24),.027,.027,"iron",chamfer=.006)
            self.box(body,(0,0,.255),(.048,.014,.036),"iron",.003)
        elif kind=="file":
            self.beam(body,(0,0,-.13),(0,0,.02),.04,.04,"oak_brown",chamfer=.012)
            self.box(body,(0,0,.18),(.037,.013,.30),"iron",.002)
            for i in range(17):
                self.box(body,(0,-.008,.05+i*.015),(.035,.003,.002),"iron",.0005)
        elif kind=="poker":
            self.beam(body,(0,0,-.14),(0,0,.04),.034,.034,"oak_brown",chamfer=.010)
            self.beam(body,(0,0,.03),(0,0,.69),.018,.018,"iron",chamfer=.005)
            self.beam(body,(0,0,.69),(.065,0,.74),.018,.018,"iron",chamfer=.005)
        elif kind=="knife":
            self.beam(body,(0,0,-.09),(0,0,.04),.027,.032,"oak_brown",chamfer=.008)
            left=[(-.022,-.004,.04),(.022,-.004,.04),(.018,-.004,.25),(-.015,-.004,.30)]
            right=[(x,.004,z) for x,y,z in left]
            body.face(left,"iron",outward=Vector((0,-1,0)))
            body.face(right,"iron",outward=Vector((0,1,0)))
            for i in range(4):
                j=(i+1)%4
                body.face([left[i],left[j],right[j],right[i]],"iron")
        else:
            raise ValueError(kind)
        self.emit(body,"11_Tools",parent=root,pivot=(0,0,0))
        self.marker("SOCKET_RIGHT_HAND",(0,0,0),root,role="equipment_component_existing_socket")
        self.marker("Handle_Grip",(0,0,0),root,role="smart_object_candidate_same_frame")
        self.marker("SOCKET_HIP",(0,0,-.08),root,role="equipment_component_existing_socket")
        self.tools.append(root)
        return root

    def tools_and_goods(self):
        self.tool("fabrica01_cross_peen_hammer",(3.45,-.70,.9825),(math.pi/2,0,.25),"hammer")
        self.tool("fabrica01_wooden_mallet",(3.65,-.10,.9825),(math.pi/2,0,-.22),"mallet")
        self.tool("fabrica01_long_tongs",(3.94,-1.06,1.54),(0,0,0),"tongs")
        self.tool("fabrica01_cold_chisel",(3.94,-.50,1.61),(0,0,0),"chisel")
        self.tool("fabrica01_round_punch",(3.94,-.21,1.61),(0,0,0),"punch")
        self.tool("fabrica01_iron_file",(3.94,.08,1.61),(0,0,0),"file")
        self.tool("fabrica01_hearth_poker",(-3.70,2.95,.88),(0,.25,0),"poker")
        self.tool("fabrica01_work_knife",(3.40,.40,.98),(math.pi/2,0,.3),"knife")
        nails=self.mesh("fabrica01_nails_and_fittings")
        for i in range(12):
            x=3.36+self.rng.random()*.32
            y=-.40+self.rng.random()*.24
            self.beam(nails,(x,y,.96),(x+.045,y+.012,.96),.008,.008,"iron",chamfer=.001)
            self.box(nails,(x,y,.96),(.013,.013,.008),"iron",.001)
        self.emit(nails,"09_Cold_Work",pivot=(3.5,-.3,.95))


def engine_contract(binary: dict) -> dict:
    def route(name, start, goals):
        return {"id":name,"start":start,"waypoints":goals}
    return {"schema_version":1,"asset_id":ASSET_ID,
            "oriented_exterior_meshes":[
                {"mesh":"fabrica01_tiled_roof","direction":[0,1,0],"minimum_absolute_dot":.5,"minimum_triangles":100},
                {"mesh":"fabrica01_raised_smoke_vent","direction":[0,1,0],"minimum_absolute_dot":.5,"minimum_triangles":100},
            ],
            "winding_consistency_meshes":["fabrica01_tiled_roof","fabrica01_raised_smoke_vent",
                                           "fabrica01_roof_edges","fabrica01_roof_rafters","fabrica01_vent_caps",
                                           "fabrica01_roof_boarding","fabrica01_vent_boarding"],
            "interior_review":{"position":[0,1.60,2.65],"target":[1.90,3.70,-.80]},
            "roof_underside_probes":[
                {"id":"right_front_boarding","from":[2.50,1.65,2.60],"to":[2.50,5.20,2.60],"allowed_meshes":["fabrica01_roof_boarding"]},
                {"id":"left_front_boarding","from":[-2.50,1.65,2.60],"to":[-2.50,5.20,2.60],"allowed_meshes":["fabrica01_roof_boarding"]},
                {"id":"right_rear_boarding","from":[1.50,1.65,-2.50],"to":[1.50,5.20,-2.50],"allowed_meshes":["fabrica01_roof_boarding"]},
                {"id":"raised_cap_boarding","from":[-2.60,3.70,-2.00],"to":[-2.60,5.20,-2.00],"allowed_meshes":["fabrica01_vent_boarding"]},
            ],
            "roof_opening_probes":[{"id":"smoke_aperture_clear","from":[-2.60,3.45,-2.30],"to":[-2.60,4.25,-2.30]}],
            "expected":{"meshes":binary["meshes"],"surfaces":binary["primitives"],
                        "triangles":binary["triangles"],"materials":binary["materials"]},
            "routes":[
                route("front_to_rear",[0,.15,5.15],[[0,.05,3.55],[0,.05,0],[0,.05,-3.55],[0,.05,-5.05]]),
                route("anvil_work_position",[0,.15,.3],[[-1.1,.05,.3]]),
                route("hearth_and_bellows",[0,.15,-.8],[[-1.30,.05,-.8],[-1.25,.05,-2.05]]),
                route("quench_trough",[0,.15,2.45],[[-2.05,.05,2.45]]),
                route("cold_workbench",[0,.15,.2],[[2.60,.05,.2]]),
                route("stock_access",[0,.15,-2.65],[[1.55,.05,-2.65]]),
            ],
            "wall_control":{"start":[-2.0,.15,3.42],"direction":[0,0,1],"max_displacement_m":.80}}
