import math
import unittest

from uv_audit import audit_uv_triangles, audit_uv_texel_coverage, intersection_area


class UvAuditTests(unittest.TestCase):
    def test_adjacent_triangles_and_reversed_winding_are_legal(self):
        report = audit_uv_triangles([((0, 0), (1, 0), (0, 1)),
                                     ((0, 1), (1, 1), (1, 0))])
        self.assertTrue(report["ok"], report)
        self.assertAlmostEqual(report["total_area"], 1.0)

    def test_identical_triangles_are_rejected(self):
        triangle = ((0, 0), (1, 0), (0, 1))
        report = audit_uv_triangles([triangle, tuple(reversed(triangle))])
        self.assertEqual(report["overlap_pair_count"], 1)
        self.assertAlmostEqual(report["overlap_pairs"][0]["area"], .5)
        self.assertFalse(report["ok"])

    def test_contained_and_crossing_triangles_are_detected(self):
        a = ((0, 0), (1, 0), (0, 1))
        b = ((.1, .1), (.2, .1), (.1, .2))
        self.assertAlmostEqual(intersection_area(a, b), .005)
        crossing = ((.2, -.1), (.2, .9), (.8, .2))
        self.assertGreater(intersection_area(a, crossing), .1)

    def test_diagnostic_cap_never_weakens_rejection(self):
        triangle = ((0, 0), (1, 0), (0, 1))
        report = audit_uv_triangles([triangle] * 5, max_pairs=2)
        self.assertEqual(report["overlap_pair_count"], 10)
        self.assertEqual(len(report["overlap_pairs"]), 2)
        self.assertTrue(report["overlap_diagnostics_truncated"])

    def test_invalid_and_tiling_uvs_are_not_bake_atlases(self):
        report = audit_uv_triangles([((0, 0), (2, 0), (0, 2)),
                                     ((0, 0), (.5, .5), (1, 1)),
                                     ((math.nan, 0), (0, 0), (1, 1))])
        self.assertFalse(report["ok"])
        self.assertEqual(report["outside_triangles"], [0])
        self.assertEqual(report["degenerate_triangles"], [1])
        self.assertEqual(report["nonfinite_triangles"], [2])

    def test_empty_and_disjoint_atlases(self):
        self.assertFalse(audit_uv_triangles([])["ok"])
        triangles = [((0, 0), (.2, 0), (0, .2)),
                     ((.8, .8), (1, .8), (.8, 1))]
        self.assertTrue(audit_uv_triangles(triangles)["ok"])

    def test_tiny_positive_area_island_does_not_escape_raster_gate(self):
        triangle = ((.98, .02), (.9801, .02), (.98, .0201))
        self.assertTrue(audit_uv_triangles([triangle])["ok"])
        report = audit_uv_texel_coverage([triangle], 128)
        self.assertFalse(report["ok"])
        self.assertEqual(report["unrepresented_triangles"], [0])

    def test_pixel_edges_do_not_count_as_interior_coverage(self):
        # A thin triangle can have positive area yet contain no pixel centre.
        triangle = ((0, .001), (1, .001), (1, .002))
        self.assertFalse(audit_uv_texel_coverage([triangle], 128)["ok"])
        whole = [((0, 0), (1, 0), (0, 1)), ((0, 1), (1, 1), (1, 0))]
        self.assertTrue(audit_uv_texel_coverage(whole, 128)["ok"])
        self.assertTrue(audit_uv_texel_coverage([tuple(reversed(t)) for t in whole], 128)["ok"])

    def test_higher_resolution_can_resolve_a_small_island(self):
        triangle = ((.1, .1), (.104, .1), (.1, .104))
        self.assertFalse(audit_uv_texel_coverage([triangle], 128)["ok"])
        self.assertTrue(audit_uv_texel_coverage([triangle], 1024)["ok"])


if __name__ == "__main__":
    unittest.main()
