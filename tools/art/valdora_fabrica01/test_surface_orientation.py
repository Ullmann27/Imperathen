"""Real Blender regressions for generated surface winding and source safety.

blender --background --factory-startup --python-exit-code 1 --python \
  tools/art/valdora_fabrica01/test_surface_orientation.py
"""
from __future__ import annotations

from pathlib import Path
import sys
import unittest

import bmesh
import bpy
from mathutils import Vector

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
sys.path.insert(0, str(HERE.parents[2] / "art/architecture/valdora_family"))
from family_kit import Ageing, Mesh, Z, _tile_prism, tegula_profile
from surface_orientation import collapse_duplicate_face_corners, orient_generated_faces


def make_bmesh(source):
    mesh = bpy.data.meshes.new("orientation_regression")
    mesh.from_pydata(source.verts, [], source.faces)
    mesh.update()
    uv = mesh.uv_layers.new(name="OriginalCorners")
    for loop, value in zip(uv.data, source.uv):
        loop.uv = value
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bm.normal_update()
    bpy.data.meshes.remove(mesh)
    return bm


def corners(bm):
    uv = bm.loops.layers.uv.active
    return sorted((tuple(loop.vert.co), tuple(loop[uv].uv)) for face in bm.faces for loop in face.loops)


def ordered_faces(bm):
    uv = bm.loops.layers.uv.active
    return [tuple((tuple(loop.vert.co), tuple(loop[uv].uv)) for loop in face.loops) for face in bm.faces]


class SurfaceOrientationTests(unittest.TestCase):
    def test_only_exact_redundant_corners_inside_same_polygon_are_collapsed(self):
        source = Mesh("local_pole", Ageing())
        source.face([(0,0,0),(1,0,0),(1,0,0),(0,1,0)], "tegula", outward=Z)
        source.face([(0,0,0),(1,0,0),(0,1,0)], "tegula", outward=-Z)
        bm = make_bmesh(source)
        try:
            self.assertEqual(collapse_duplicate_face_corners(bm)["collapsed_corners_within_same_polygon"],1)
            self.assertEqual(len(bm.verts),6)
            self.assertEqual(len(bm.faces),2)
            self.assertTrue(all(len(face.verts)==3 for face in bm.faces))
        finally:
            bm.free()

    def test_meaningful_distinct_uvs_are_rejected_before_mutation(self):
        source = Mesh("uv_seam", Ageing())
        source.face([(0,0,0),(1,0,0),(1,0,0),(0,1,0)], "tegula",
                    uv=[(0,0),(1,0),(1,1),(0,1)], outward=Z)
        bm = make_bmesh(source)
        try:
            old = ordered_faces(bm)
            with self.assertRaisesRegex(RuntimeError,"different UVs"):
                collapse_duplicate_face_corners(bm, allow_degenerate_uv_projection=True)
            self.assertEqual(ordered_faces(bm),old)
        finally:
            bm.free()

    def test_degenerate_planar_pole_uv_requires_explicit_projection(self):
        source = Mesh("pole_uv", Ageing())
        source.face([(0,0,0),(1,0,0),(1,0,0),(0,1,0)], "tegula",
                    uv=[(0,0),(.3,0),(.7,0),(1,0)], outward=Z)
        bm = make_bmesh(source)
        try:
            old = ordered_faces(bm)
            with self.assertRaisesRegex(RuntimeError,"different UVs"):
                collapse_duplicate_face_corners(bm)
            self.assertEqual(ordered_faces(bm),old)
            report=collapse_duplicate_face_corners(bm,allow_degenerate_uv_projection=True)
            self.assertEqual(report["degenerate_planar_pole_uv_faces_reprojected"],1)
            self.assertEqual(report["collapsed_corners_within_same_polygon"],1)
            self.assertEqual(len(bm.verts),3)
            uv=bm.loops.layers.uv.active
            self.assertTrue(all(tuple(loop[uv].uv)==tuple(loop.vert.co[:2]) for face in bm.faces for loop in face.loops))
        finally:
            bm.free()

    def test_open_tile_keeps_exact_authored_winding_and_uvs(self):
        source = Mesh("tile", Ageing())
        _tile_prism(source, tegula_profile(.45), Vector((-4.75, 0, 3.12)),
                    Vector((-4.16, 0, 3.29)), Vector((-.276, 0, .961)).normalized(), "tegula", .4)
        bm = make_bmesh(source)
        try:
            old = ordered_faces(bm)
            report = orient_generated_faces(bm)
            self.assertEqual(ordered_faces(bm), old)
            self.assertEqual(report["flipped_faces"], 0)
            self.assertGreater(report["preserved_open_or_ambiguous_components"], 0)
            self.assertFalse(any(face.normal.z < -.5 for face in bm.faces))
        finally:
            bm.free()

    def test_closed_inverted_solid_becomes_outward_without_welding_uv_seams(self):
        source = Mesh("solid", Ageing())
        source.chamfer_box(Vector((4.7, -3.1, 2.4)), (1, 2, 3), "oak_brown", chamfer=.04)
        bm = make_bmesh(source)
        try:
            bmesh.ops.reverse_faces(bm, faces=list(bm.faces))
            before = corners(bm)
            vertex_count = len(bm.verts)
            report = orient_generated_faces(bm)
            self.assertEqual(report["closed_components"], 1)
            self.assertEqual(report["flipped_faces"], len(bm.faces))
            self.assertGreater(report["components"][0]["signed_volume_after_m3"], 5.9)
            self.assertEqual(report["production_vertices_merged"], 0)
            self.assertEqual(vertex_count, len(bm.verts))
            self.assertEqual(corners(bm), before)
            again = orient_generated_faces(bm)
            self.assertEqual(again["flipped_faces"], 0)
        finally:
            bm.free()

    def test_one_inverted_closed_face_is_repaired(self):
        source = Mesh("solid", Ageing())
        source.chamfer_box(Vector(), (1, 1, 1), "oak_brown", chamfer=.02)
        bm = make_bmesh(source)
        try:
            bm.faces.ensure_lookup_table()
            bmesh.ops.reverse_faces(bm, faces=[bm.faces[3]])
            report = orient_generated_faces(bm)
            self.assertEqual(report["flipped_faces"], 1)
            self.assertEqual(orient_generated_faces(bm)["flipped_faces"], 0)
        finally:
            bm.free()

    def test_non_manifold_touching_solids_keep_original_corners(self):
        source = Mesh("touching", Ageing())
        # Unbevelled solids share a complete face; four faces meet each rim
        # edge in the analysis graph. There is no safe combined outside.
        for centre in ((0, 0, 0), (1, 0, 0)):
            source.chamfer_box(Vector(centre), (1, 1, 1), "oak_brown", chamfer=0)
        bm = make_bmesh(source)
        try:
            old = ordered_faces(bm)
            report = orient_generated_faces(bm)
            self.assertEqual(ordered_faces(bm), old)
            self.assertEqual(report["closed_components"], 0)
            self.assertEqual(report["flipped_faces"], 0)
            self.assertTrue(any(row["non_manifold_edges"] > 0 for row in report["components"]))
        finally:
            bm.free()

    def test_vertex_touch_does_not_merge_independent_solids(self):
        source = Mesh("corner_touch", Ageing())
        for centre in ((0, 0, 0), (1, 1, 1)):
            source.chamfer_box(Vector(centre), (1, 1, 1), "oak_brown", chamfer=0)
        bm = make_bmesh(source)
        try:
            old = ordered_faces(bm)
            report = orient_generated_faces(bm)
            self.assertEqual(report["closed_components"], 2)
            self.assertEqual(report["production_vertices_merged"], 0)
            self.assertEqual(ordered_faces(bm), old)
        finally:
            bm.free()

    def test_nearby_opposing_sheets_do_not_merge_or_face_global_up(self):
        source = Mesh("thin_sheets", Ageing())
        for z, outward in ((0, -Z), (1e-8, Z)):
            source.face([(0, 0, z), (1, 0, z), (1, 1, z), (0, 1, z)], "tegula", outward=outward)
        bm = make_bmesh(source)
        try:
            old = ordered_faces(bm)
            report = orient_generated_faces(bm)
            self.assertEqual(ordered_faces(bm), old)
            self.assertEqual(report["closed_components"], 0)
            self.assertEqual(report["preserved_open_or_ambiguous_components"], 2)
            self.assertEqual(sum(face.normal.z < -.99 for face in bm.faces), 1)
        finally:
            bm.free()


if __name__ == "__main__":
    result = unittest.TextTestRunner(verbosity=2).run(unittest.defaultTestLoader.loadTestsFromTestCase(SurfaceOrientationTests))
    raise SystemExit(0 if result.wasSuccessful() else 1)
