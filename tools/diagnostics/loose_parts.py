"""Which parts of the bike touch, and which groups touch nothing that leads to the frame.
   python loose_parts.py parts.txt [part name filter for a list of its neighbours]"""
import sys, collections
import numpy as np
from scipy.spatial import cKDTree
STEP, TOUCH = 0.02, 0.025  # 2 mm between sample points; closer than 2.5 mm counts as touching

def sample(tri):
    out = [tri.reshape(-1, 3)]
    a, b, c = tri[:, 0], tri[:, 1], tri[:, 2]
    n = np.ceil(np.maximum.reduce([np.linalg.norm(b - a, axis=1), np.linalg.norm(c - a, axis=1), np.linalg.norm(c - b, axis=1)]) / STEP).astype(int)
    n = np.clip(n, 1, 150)
    for k in np.unique(n):
        if k < 2: continue
        i, j = np.meshgrid(np.arange(k + 1), np.arange(k + 1)); keep = i + j <= k
        u, v = i[keep] / k, j[keep] / k; m = n == k
        out.append((a[m][:, None] + (b - a)[m][:, None] * u[None, :, None] + (c - a)[m][:, None] * v[None, :, None]).reshape(-1, 3))
    return np.unique(np.round(np.concatenate(out) / 0.01), axis=0) * 0.01

names, pts = [], []
for line in open(sys.argv[1], encoding='utf-8'):
    name, data = line.rstrip('\n').split('|', 1)
    if data:
        names.append(name); pts.append(sample(np.array([p.split(',') for p in data.split(';')], float).reshape(-1, 3, 3)))
trees = [cKDTree(p) for p in pts]
lo = np.array([p.min(0) for p in pts]); hi = np.array([p.max(0) for p in pts])
near = collections.defaultdict(dict)
for i in range(len(names)):
    for j in np.nonzero(np.all((lo <= hi[i] + TOUCH) & (hi >= lo[i] - TOUCH), axis=1))[0]:
        if j <= i: continue
        p, t = (pts[i], trees[j]) if len(pts[i]) < len(pts[j]) else (pts[j], trees[i])
        d = t.query(p, distance_upper_bound=TOUCH)[0].min()
        if np.isfinite(d): near[i][j] = near[j][i] = d
if len(sys.argv) > 2:
    for i, n in enumerate(names):
        if sys.argv[2] in n: print(n, '->', ', '.join(names[j].split('/', 1)[-1] for j in near[i]) or 'NOTHING')
    sys.exit()
seen, groups = set(), []
for i in range(len(names)):
    if i in seen: continue
    stack, group = [i], []
    seen.add(i)
    while stack:
        k = stack.pop(); group.append(k)
        for j in near[k]:
            if j not in seen: seen.add(j); stack.append(j)
    groups.append(group)
groups.sort(key=len, reverse=True)
print(len(names), 'parts,', len(groups), 'groups; largest', len(groups[0]))
for g in groups[1:]: print(len(g), [names[k] for k in g[:8]])
