"""Exact, dependency-free UV triangle checks for unique [0,1] bake atlases.

Metric/repeating UVs intentionally do not satisfy this contract. Shared borders
are legal; only intersections with positive area are reported as overlaps.
"""
from __future__ import annotations

import math
from typing import Iterable, Sequence

Point = tuple[float, float]
Triangle = tuple[Point, Point, Point]
EPSILON = 1e-12


def _cross(a: Point, b: Point, c: Point) -> float:
    return (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])


def _area(points: Sequence[Point]) -> float:
    if len(points) < 3:
        return 0.0
    return abs(sum(points[i][0] * points[(i + 1) % len(points)][1]
                   - points[(i + 1) % len(points)][0] * points[i][1]
                   for i in range(len(points)))) * .5


def intersection_area(a: Triangle, b: Triangle) -> float:
    """Clip one convex triangle against the other, independent of winding."""
    polygon: list[Point] = list(a)
    orientation = 1.0 if _cross(*b) >= 0 else -1.0
    for edge in range(3):
        if not polygon:
            return 0.0
        p, q = b[edge], b[(edge + 1) % 3]
        clipped: list[Point] = []
        previous = polygon[-1]
        previous_distance = orientation * _cross(p, q, previous)
        for current in polygon:
            distance = orientation * _cross(p, q, current)
            inside, previous_inside = distance >= 0.0, previous_distance >= 0.0
            if inside != previous_inside:
                denominator = previous_distance - distance
                if abs(denominator) > EPSILON:
                    factor = previous_distance / denominator
                    clipped.append((previous[0] + factor * (current[0] - previous[0]),
                                    previous[1] + factor * (current[1] - previous[1])))
            if inside:
                clipped.append(current)
            previous, previous_distance = current, distance
        polygon = clipped
    return _area(polygon)


def audit_uv_triangles(triangles: Iterable[Sequence[Sequence[float]]], *,
                       max_pairs: int = 64) -> dict:
    """Check all triangles; bound stored diagnostics, never the rejection count."""
    if max_pairs < 1:
        raise ValueError("max_pairs must be positive")
    parsed: list[Triangle] = []
    invalid: list[int] = []
    outside: list[int] = []
    degenerate: list[int] = []
    total_area = 0.0
    for index, raw in enumerate(triangles):
        if len(raw) != 3 or any(len(point) != 2 for point in raw):
            raise ValueError(f"UV triangle {index} must contain three 2D points")
        tri = tuple((float(point[0]), float(point[1])) for point in raw)
        parsed.append(tri)
        if any(not math.isfinite(value) for point in tri for value in point):
            invalid.append(index)
            continue
        if any(value < -1e-7 or value > 1.0 + 1e-7 for point in tri for value in point):
            outside.append(index)
        area = _area(tri)
        total_area += area
        if area <= EPSILON:
            degenerate.append(index)
    excluded = set(invalid) | set(degenerate)
    # A UV-space spatial grid avoids comparing every pair in ordinary atlases.
    grid_size = min(64, max(1, int(math.sqrt(max(1, len(parsed))))))
    cells: dict[tuple[int, int], list[int]] = {}
    pairs: list[dict] = []
    pair_count = 0
    for index, tri in enumerate(parsed):
        if index in excluded:
            continue
        lo_x, hi_x = min(p[0] for p in tri), max(p[0] for p in tri)
        lo_y, hi_y = min(p[1] for p in tri), max(p[1] for p in tri)
        x0 = max(0, min(grid_size - 1, math.floor(lo_x * grid_size)))
        x1 = max(0, min(grid_size - 1, math.floor(hi_x * grid_size)))
        y0 = max(0, min(grid_size - 1, math.floor(lo_y * grid_size)))
        y1 = max(0, min(grid_size - 1, math.floor(hi_y * grid_size)))
        occupied = [(x, y) for x in range(x0, x1 + 1) for y in range(y0, y1 + 1)]
        candidates: set[int] = set()
        for key in occupied:
            candidates.update(cells.get(key, ()))
        for other_index in sorted(candidates):
            other = parsed[other_index]
            if (max(p[0] for p in other) <= lo_x or min(p[0] for p in other) >= hi_x
                    or max(p[1] for p in other) <= lo_y or min(p[1] for p in other) >= hi_y):
                continue
            overlap = intersection_area(tri, other)
            if overlap > EPSILON:
                pair_count += 1
                if len(pairs) < max_pairs:
                    pairs.append({"a": other_index, "b": index, "area": overlap})
        for key in occupied:
            cells.setdefault(key, []).append(index)
    return {"contract": "unique_uv_atlas_0_1", "triangles": len(parsed),
            "total_area": total_area if not invalid else None,
            "nonfinite_triangles": invalid, "outside_triangles": outside,
            "degenerate_triangles": degenerate, "overlap_pair_count": pair_count,
            "overlap_pairs": pairs, "overlap_diagnostics_truncated": pair_count > len(pairs),
            "ok": bool(parsed) and not (invalid or outside or degenerate or pair_count)}


def audit_uv_texel_coverage(triangles: Iterable[Sequence[Sequence[float]]],
                            resolution: int) -> dict:
    """Require an interior pixel centre for every low triangle at bake size.

    A positive UV area alone does not mean that Cycles rasterizes that face.
    Check scanline intersections, excluding shared edges, without allocating a
    resolution-squared mask for every triangle. This is a coverage safeguard,
    not an assertion that the asset has an adequate artistic texel density.
    The caller must first satisfy audit_uv_triangles().
    """
    if resolution < 1:
        raise ValueError("resolution must be positive")
    unrepresented: list[int] = []
    count = 0
    for index, raw in enumerate(triangles):
        count += 1
        tri = [(float(p[0]) * resolution, float(p[1]) * resolution) for p in raw]
        if len(tri) != 3 or any(not math.isfinite(v) for p in tri for v in p):
            raise ValueError("Coverage requires finite UV triangles")
        lower = max(0, math.floor(min(p[1] for p in tri) - .5) + 1)
        upper = min(resolution - 1, math.ceil(max(p[1] for p in tri) - .5) - 1)
        represented = False
        for row in range(lower, upper + 1):
            y = row + .5
            intersections = []
            for a, b in zip(tri, tri[1:] + tri[:1]):
                if a[1] != b[1] and min(a[1], b[1]) <= y <= max(a[1], b[1]):
                    intersections.append(a[0] + (y - a[1]) * (b[0] - a[0]) / (b[1] - a[1]))
            if len(intersections) < 2:
                continue
            left, right = min(intersections), max(intersections)
            column = max(0, math.floor(left - .5 + 1e-9) + 1)
            if column < resolution and column + .5 < right - 1e-9:
                represented = True
                break
        if not represented:
            unrepresented.append(index)
    return {"resolution": resolution, "triangles": count,
            "minimum_interior_texel_centres_per_triangle": 1,
            "unrepresented_triangles": unrepresented,
            "ok": count > 0 and not unrepresented}
