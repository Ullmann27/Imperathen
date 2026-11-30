"""Orient generated solids without changing authored open sheets or UV seams.

The Valdora accumulator deliberately gives each face its own vertices. A
geometric adjacency graph uses exactly equal coordinates for analysis only;
render vertices, UV corners and intentionally touching objects are not welded.
Open or non-manifold components retain their explicitly authored winding.
Only an unambiguously closed orientable component has an outside determined
from its signed volume. This module does not infer an outside for open sheets.
"""
from __future__ import annotations

from collections import defaultdict, deque
import math

import bmesh
from mathutils import Vector


def collapse_duplicate_face_corners(bm: bmesh.types.BMesh, *, allow_degenerate_uv_projection: bool = False) -> dict:
    """Collapse exact redundant corners within one isolated source polygon.

    A source primitive may repeat a pole coordinate. This never joins two
    polygons or uses a distance tolerance. Shared render vertices are refused.
    """
    targets = {}
    projections = set()
    uv = bm.loops.layers.uv.active
    for face in bm.faces:
        seen = {}
        for loop in face.loops:
            vertex = loop.vert
            key = tuple(vertex.co)
            if key in seen:
                previous = seen[key]
                target = previous.vert
                if len(vertex.link_faces) != 1 or len(target.link_faces) != 1:
                    raise RuntimeError("Redundant-corner repair may not join shared polygons")
                if uv and tuple(loop[uv].uv) != tuple(previous[uv].uv):
                    coordinates = [corner[uv].uv.copy() for corner in face.loops]
                    a = coordinates[0]
                    collinear = all(abs((p-a).x*(q-a).y-(p-a).y*(q-a).x) < 1e-12
                                    for p in coordinates for q in coordinates)
                    face.normal_update()
                    origin = face.verts[0].co
                    planar = all(abs(face.normal.dot(v.co-origin)) < 1e-7 for v in face.verts)
                    if not allow_degenerate_uv_projection or not collinear or not planar:
                        raise RuntimeError("Coincident corners have meaningful different UVs; refusing collapse")
                    projections.add(face)
                targets[vertex] = target
            else:
                seen[key] = loop
    count = len(targets)
    # Only explicitly authorized planar poles with a zero-area UV map reach
    # here. Valid seam coordinates are refused before any mutation occurs.
    for face in projections:
        axis = max(range(3), key=lambda i: abs(face.normal[i]))
        ij = [i for i in range(3) if i != axis]
        for loop in face.loops:
            loop[uv].uv = (loop.vert.co[ij[0]], loop.vert.co[ij[1]])
    if targets:
        bmesh.ops.weld_verts(bm, targetmap=targets)
    return {"collapsed_corners_within_same_polygon": count,
            "degenerate_planar_pole_uv_faces_reprojected": len(projections)}


def orient_generated_faces(bm: bmesh.types.BMesh) -> dict:
    """Repair closed components in place, preserving topology and corner data."""
    faces = list(bm.faces)
    before_vertices = len(bm.verts)
    before_faces = len(faces)
    bm.normal_update()
    points = [[tuple(loop.vert.co) for loop in face.loops] for face in faces]
    edges = defaultdict(list)
    face_edges = []
    for index, polygon in enumerate(points):
        keys = []
        for a, b in zip(polygon, polygon[1:] + polygon[:1]):
            if a == b:
                raise RuntimeError("Degenerate geometric edge in authored surface")
            key = (a, b) if a < b else (b, a)
            edges[key].append((index, 1 if a < b else -1))
            keys.append(key)
        face_edges.append(keys)
    neighbours = defaultdict(set)
    for references in edges.values():
        indices = [index for index, _ in references]
        for index in indices:
            neighbours[index].update(other for other in indices if other != index)
    remaining = set(range(len(faces)))
    flips = set()
    records = []
    while remaining:
        seed = min(remaining)
        component = set()
        queue = deque([seed])
        while queue:
            index = queue.popleft()
            if index in component:
                continue
            component.add(index)
            queue.extend(sorted(neighbours[index] - component))
        remaining.difference_update(component)
        keys = {key for index in component for key in face_edges[index]}
        boundary = sum(len(edges[key]) == 1 for key in keys)
        ambiguous = sum(len(edges[key]) != 2 for key in keys if len(edges[key]) != 1)
        record = {"faces": len(component), "boundary_edges": boundary,
                  "non_manifold_edges": ambiguous, "flipped_faces": 0}
        if boundary or ambiguous:
            # No production coordinates or connectivity change, including
            # coincident sheets, edge contacts and intended open roof shells.
            record["policy"] = "preserved_authored_open_or_non_manifold"
            records.append(record)
            continue
        parity = {seed: False}
        queue = deque([seed])
        while queue:
            index = queue.popleft()
            for key in face_edges[index]:
                references = edges[key]
                here = next(direction for face, direction in references if face == index)
                other, direction = next(item for item in references if item[0] != index)
                expected = parity[index] ^ (here == direction)
                if other in parity and parity[other] != expected:
                    raise RuntimeError("Closed generated component is not orientable")
                if other not in parity:
                    parity[other] = expected
                    queue.append(other)
        unique = {point for index in component for point in points[index]}
        centre = Vector(tuple(math.fsum(p[axis] for p in unique) / len(unique) for axis in range(3)))
        volume_terms = []
        for index in sorted(component):
            polygon = [Vector(p) - centre for p in points[index]]
            sign = -1.0 if parity[index] else 1.0
            for k in range(1, len(polygon) - 1):
                volume_terms.append(sign * polygon[0].dot(polygon[k].cross(polygon[k + 1])) / 6.0)
        volume = math.fsum(volume_terms)
        if not math.isfinite(volume):
            raise RuntimeError("Non-finite closed-component volume")
        if abs(volume) <= 1e-12:
            record["policy"] = "preserved_zero_volume_no_outside_inferred"
            records.append(record)
            continue
        selected = {index for index in component if parity[index] ^ (volume < 0)}
        flips.update(selected)
        record.update(policy="closed_component_outward_volume", flipped_faces=len(selected),
                      signed_volume_after_m3=abs(volume))
        records.append(record)
    if flips:
        bmesh.ops.reverse_faces(bm, faces=[faces[index] for index in sorted(flips)])
    bm.normal_update()
    if len(bm.verts) != before_vertices or len(bm.faces) != before_faces:
        raise RuntimeError("Orientation must not merge vertices or change face count")
    return {"method": "exact_coordinate_adjacency_analysis_no_welding",
            "production_vertices_merged": 0, "faces_before": before_faces,
            "faces_after": len(bm.faces), "flipped_faces": len(flips),
            "closed_components": sum(row["policy"] == "closed_component_outward_volume" for row in records),
            "preserved_open_or_ambiguous_components": sum(row["policy"] != "closed_component_outward_volume" for row in records),
            "components": records}
