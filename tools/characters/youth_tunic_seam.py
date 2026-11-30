"""Minimum-change repair of measured tears in the original youth's tunic.

Only existing positive influences on demonstrated lower-tunic seam vertices
may change. Original buffer bytes, geometry, joint assignments, poses and
timing remain intact. New weight accessors belong to the runtime derivative.
"""
from __future__ import annotations

import math
import numpy as np
from scipy.optimize import minimize

from ground_death_clip import Rig
from youth_anatomy import skin_color, texture_colors


TEAR_FACTOR = 7.0
TEAR_SLACK_M = .03
SOLVER_CLEARANCE_M = .001


class _MemoryGlb:
    def __init__(self, target, read_access):
        self.document = target.d
        self._target = target
        self._read = read_access

    def accessor(self, index: int) -> np.ndarray:
        return self._read(self._target.d, self._target.b, index).astype(np.float64)


def _edges(indices: np.ndarray) -> np.ndarray:
    triangles = np.asarray(indices, dtype=np.int64).reshape(-1, 3)
    pairs = triangles[:, [[0, 1], [1, 2], [2, 0]]].reshape(-1, 2)
    pairs = np.unique(np.sort(pairs, axis=1), axis=0)
    return pairs[pairs[:, 0] != pairs[:, 1]]


def _poses(rig: Rig, joints: list, inverse: np.ndarray) -> tuple[np.ndarray, list]:
    matrices = []
    provenance = []
    for animation in rig.glb.document["animations"]:
        name = animation["name"]
        clip = rig.animation(name)
        count = max(2, math.ceil(clip["duration"] * 60))
        times = {clip["duration"] * frame / count for frame in range(count + 1)}
        # Match the existing denser contact audit during the left uppercut.
        if name == "uppercut_left":
            count = max(2, math.ceil(clip["duration"] * 240))
            times.update(clip["duration"] * frame / count for frame in range(count + 1))
        for time in sorted(times):
            world = rig.globals(clip, time)
            matrices.append(np.array([world[node] @ inverse[k] for k, node in enumerate(joints)]))
            provenance.append((name, time))
    return np.array(matrices), provenance


def _skin(vertices: np.ndarray, joints: np.ndarray, weights: np.ndarray,
          transform: np.ndarray) -> np.ndarray:
    points = np.column_stack((vertices, np.ones(len(vertices))))
    return (np.einsum("vkij,vj->vki", transform[joints], points)[..., :3]
            * weights[..., None]).sum(axis=1)


def _scan(vertices: np.ndarray, joints: np.ndarray, weights: np.ndarray,
          edges: np.ndarray, limits: np.ndarray, matrices: np.ndarray) -> dict:
    bad_edges = np.zeros(len(edges), dtype=bool)
    violations = 0
    peak = 0.0
    for transform in matrices:
        posed = _skin(vertices, joints, weights, transform)
        if not np.isfinite(posed).all():
            raise ValueError("Nonfinite original youth deformation")
        excess = np.linalg.norm(posed[edges[:, 0]] - posed[edges[:, 1]], axis=1) - limits
        bad_edges |= excess > 0
        violations += int(np.count_nonzero(excess > 0))
        peak = max(peak, float(excess.max(initial=0.0)))
    return {"bad_edges": bad_edges, "violations": violations, "peak_excess_m": peak}


def _constrain(vertices: np.ndarray, joints: np.ndarray, weights: np.ndarray,
               edges: np.ndarray, limits: np.ndarray, matrices: np.ndarray,
               selected: np.ndarray) -> tuple[np.ndarray, dict]:
    # UV duplicates with identical original skin data share one variable.
    # No mesh welding or vertex/index rewriting is performed.
    groups = {}
    mapping = np.full(len(vertices), -1, dtype=np.int64)
    representatives = []
    for index in np.flatnonzero(selected):
        signature = (tuple(vertices[index]), tuple(joints[index]), tuple(weights[index]))
        if signature not in groups:
            groups[signature] = len(groups)
            representatives.append(index)
        mapping[index] = groups[signature]
    touching = selected[edges[:, 0]] | selected[edges[:, 1]]
    affected_edges = edges[touching]
    affected_limits = limits[touching]
    members = np.unique(affected_edges)
    lookup = np.full(len(vertices), -1, dtype=np.int64)
    lookup[members] = np.arange(len(members))
    local_edges = lookup[affected_edges]
    points = np.column_stack((vertices[members], np.ones(len(members))))
    contributions = np.einsum("fvkij,vj->fvki", matrices[:, joints[members]], points)[..., :3]
    original_posed = np.einsum("fvki,vk->fvi", contributions, weights[members])
    initial = weights[representatives].reshape(-1)
    variable_count = len(initial)
    sums = np.zeros((len(representatives), variable_count))
    for group in range(len(representatives)):
        sums[group, group * 4:group * 4 + 4] = 1.0
    bounds = [(min(float(value), 1e-7), 1.0) if value > 0 else (0.0, 0.0)
              for value in initial]

    def posed(candidate: np.ndarray) -> np.ndarray:
        current = weights[members].copy()
        for local, index in enumerate(members):
            group = mapping[index]
            if group >= 0:
                current[local] = candidate[group * 4:group * 4 + 4]
        return np.einsum("fvki,vk->fvi", contributions, current)

    def excess(candidate: np.ndarray) -> np.ndarray:
        current = posed(candidate)
        return (np.linalg.norm(current[:, local_edges[:, 0]] - current[:, local_edges[:, 1]], axis=2)
                - affected_limits[None, :])

    active = set()
    candidate = initial.copy()
    steps = []
    for iteration in range(8):
        residual = excess(candidate)
        near = np.argwhere(residual > -SOLVER_CLEARANCE_M * .5)
        if not len(near):
            break
        active.update((int(frame), int(edge)) for frame, edge in near)
        which = np.array(sorted(active), dtype=np.int64)
        coefficients = np.zeros((len(which), 3, variable_count))
        constant = np.zeros((len(which), 3))
        for row, (frame, edge) in enumerate(which):
            for sign, endpoint in ((1, 0), (-1, 1)):
                index = affected_edges[edge, endpoint]
                local = lookup[index]
                group = mapping[index]
                if group >= 0:
                    coefficients[row, :, group * 4:group * 4 + 4] += sign * contributions[frame, local].T
                else:
                    constant[row] += sign * original_posed[frame, local]
        allowed = affected_limits[which[:, 1]] - SOLVER_CLEARANCE_M

        def constraint(value: np.ndarray) -> np.ndarray:
            delta = np.einsum("kin,n->ki", coefficients, value) + constant
            return allowed - np.linalg.norm(delta, axis=1)

        def jacobian(value: np.ndarray) -> np.ndarray:
            delta = np.einsum("kin,n->ki", coefficients, value) + constant
            delta /= np.maximum(np.linalg.norm(delta, axis=1)[:, None], 1e-12)
            return -np.einsum("ki,kin->kn", delta, coefficients)

        result = minimize(lambda value: .5 * float(np.sum((value - initial) ** 2)), candidate,
                          jac=lambda value: value - initial, bounds=bounds, method="SLSQP",
                          constraints=[{"type": "eq", "fun": lambda value: sums @ value - 1.0,
                                        "jac": lambda value: sums},
                                       {"type": "ineq", "fun": constraint, "jac": jacobian}],
                          options={"maxiter": 100, "ftol": 1e-10})
        if not result.success:
            raise ValueError("Lower-tunic constraint solve failed: " + str(result.message))
        candidate = result.x
        residual = excess(candidate)
        steps.append({"iteration": iteration, "constraints": len(which),
                      "maximum_excess_m": float(residual.max()),
                      "remaining_sample_violations": int(np.count_nonzero(residual > 0))})
    # Validate the actual float32 accessor values, not only the solver doubles.
    candidate = candidate.astype(np.float32).astype(np.float64)
    residual = excess(candidate)
    if not np.isfinite(candidate).all() or float(residual.max()) > 0:
        raise ValueError("Lower-tunic correction leaves a sampled skin tear")
    corrected = weights.copy()
    for index in np.flatnonzero(selected):
        group = mapping[index]
        corrected[index] = candidate[group * 4:group * 4 + 4]
    if (np.any((weights > 0) & (corrected <= 0))
            or np.any((weights == 0) & (corrected != 0))
            or not np.allclose(corrected.sum(axis=1), 1.0, atol=1e-6)):
        raise ValueError("Tunic repair lost an existing influence or invalidated normalisation")
    return corrected, {"steps": steps, "variables": variable_count,
                       "affected_edges": int(touching.sum()),
                       "changed_vertices": int(np.count_nonzero(np.any(corrected != weights, axis=1))),
                       "maximum_weight_change": float(np.abs(corrected - weights).max()),
                       "positive_influences_lost": 0,
                       "maximum_corrected_edge_excess_m": float(residual.max())}


def repair_tunic_seams(target, read_access) -> dict:
    """Append only a measured, minimum-change lower-tunic derivative repair."""
    document = target.d
    body = next(node for node in target.nodes if node.get("name") == "MeshyYouthBody")
    skin = document["skins"][body["skin"]]
    if len(skin["joints"]) != 35:
        raise ValueError("Lower-tunic repair requires the original 35-joint youth")
    rig = Rig(_MemoryGlb(target, read_access))
    inverse = read_access(document, target.b, skin["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1)
    matrices, provenance = _poses(rig, skin["joints"], inverse)
    rest_world = rig.globals({"tracks": {}}, 0.0)
    rest_matrices = np.array([rest_world[node] @ inverse[k] for k, node in enumerate(skin["joints"])])
    names = [target.nodes[index]["name"] for index in skin["joints"]]
    allowed = [names.index(name) for name in ("Pelvis", "Thigh_L", "Thigh_R", "Shin_L", "Shin_R")]
    hip = target.pos("Pelvis")
    knee = min(target.pos("Shin_L")[1], target.pos("Shin_R")[1])
    half_width = abs(target.pos("Thigh_L")[0] - target.pos("Thigh_R")[0]) * .5
    groups = {}
    for primitive in document["meshes"][body["mesh"]]["primitives"]:
        attributes = primitive["attributes"]
        if not {"POSITION", "JOINTS_0", "WEIGHTS_0"}.issubset(attributes) or "indices" not in primitive:
            raise ValueError("Unexpected original youth body primitive")
        if primitive.get("mode", 4) != 4:
            raise ValueError("Unexpected nontriangle youth body")
        key = tuple(attributes[name] for name in ("POSITION", "JOINTS_0", "WEIGHTS_0"))
        groups.setdefault(key, []).append(primitive)
    report = {"sample_hz": 60, "additional_sample_hz": {"uppercut_left": 240},
              "pose_samples": len(provenance), "skin_edge_violations_before": 0,
              "skin_edge_violations_after": 0, "changed_vertices": 0,
              "active_derivative_weights_changed": False, "original_binary_prefix_preserved": True,
              "geometry_joint_assignments_and_animations_preserved": True, "surfaces": []}
    for key, primitives in groups.items():
        vertices = read_access(document, target.b, key[0]).astype(np.float64)
        joints = read_access(document, target.b, key[1]).astype(np.int64)
        weights = read_access(document, target.b, key[2]).astype(np.float64)
        edges = _edges(np.concatenate([read_access(document, target.b, p["indices"]).reshape(-1)
                                      for p in primitives]))
        rest = _skin(vertices, joints, weights, rest_matrices)
        limits = np.linalg.norm(rest[edges[:, 0]] - rest[edges[:, 1]], axis=1) * TEAR_FACTOR + TEAR_SLACK_M
        before = _scan(vertices, joints, weights, edges, limits, matrices)
        report["skin_edge_violations_before"] += before["violations"]
        entry = {"vertices": len(vertices), "edges": len(edges),
                 "violations_before": before["violations"], "maximum_excess_before_m": before["peak_excess_m"],
                 "changed_vertices": 0, "violations_after": 0}
        if before["violations"]:
            colors = texture_colors(document, target.b, primitives[0], read_access)
            cloth = (colors.mean(axis=1) > .31) & ((colors.max(axis=1) - colors.min(axis=1)) < .28)
            eligible = ((vertices[:, 1] > knee + .025) & (vertices[:, 1] < hip[1] - .1)
                        & (np.abs(vertices[:, 0] - hip[0]) < half_width + .13)
                        & (np.abs(vertices[:, 2] - hip[2]) < .25)
                        & ~skin_color(colors) & cloth
                        & np.all(np.isin(joints, allowed) | (weights == 0), axis=1))
            seeds = np.unique(edges[before["bad_edges"]])
            if not eligible[seeds].all():
                raise ValueError("Unresolved youth tear outside the evidenced lower-tunic repair scope")
            seed_positions = {tuple(vertices[index]) for index in seeds}
            selected = eligible & np.array([tuple(vertex) in seed_positions for vertex in vertices])
            corrected, correction = _constrain(vertices, joints, weights, edges, limits, matrices, selected)
            # Every previously bad edge is incident to a selected vertex. The
            # solver checks every incident edge in every sampled pose; all
            # other edges retain their exact original positions and weights.
            accessor = target.append(corrected, "VEC4")
            for primitive in primitives:
                primitive["attributes"]["WEIGHTS_0"] = accessor
            entry.update(correction)
            report["changed_vertices"] += correction["changed_vertices"]
            report["active_derivative_weights_changed"] = True
        report["surfaces"].append(entry)
    return report
