import sys, numpy as np
sys.path.insert(0, "/home/user/Imperathen-wt/tools/characters")
from rebuild_youth_civil_arms import *
def comps(n, edges):
    parent = np.arange(n)
    def find(x):
        while parent[x] != x:
            parent[x] = parent[parent[x]]; x = parent[x]
        return x
    for a, b in edges:
        ra, rb = find(a), find(b)
        if ra != rb: parent[ra] = rb
    return np.array([find(i) for i in range(n)])
g = Glb(open(sys.argv[1], "rb").read())
joint, names = rest_joints(g.d)
for primitive in body(g)["primitives"]:
    name = material_name(g, primitive)
    if name not in SKIN_MATERIALS: continue
    v, share = skin_arrays(g, primitive, names)
    faces = raw(g, primitive["indices"]).reshape(-1, 3).astype(np.int64)
    welded, _ = weld(v)
    wf = welded[faces]
    label = comps(int(welded.max()) + 1, np.concatenate([wf[:, [0, 1]], wf[:, [1, 2]]]))
    face_label = label[wf[:, 0]]
    area = 0.5 * np.linalg.norm(np.cross(v[faces][:, 1] - v[faces][:, 0], v[faces][:, 2] - v[faces][:, 0]), axis=1)
    for side in "LR":
        hand = share["hand" + side][faces].mean(1) > 0.5
        ids, counts = np.unique(face_label[hand], return_counts=True)
        rows = sorted(((int(c), float(area[hand & (face_label == i)].sum() * 1e4), int((face_label == i).sum())) for i, c in zip(ids, counts)), reverse=True)
        print(name, side, "hand faces", int(hand.sum()), "components", len(rows), "| (hand faces, cm2, faces of whole component):", [(a, round(b, 2), c) for a, b, c in rows[:14]])
