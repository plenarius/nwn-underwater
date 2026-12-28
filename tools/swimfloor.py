#!/usr/bin/env python3
"""swimfloor.py: makes an area of yours one to dive in.

It takes the area's own tiles, lays a swim floor under their water, and writes a copy of the tileset with those tiles, the area
that uses it, and the shape of the drawn sea bed as local variables on the area. Nothing of yours is changed: it all goes to --out.

  swimfloor.py AREA --surface Z [--module FOLDER] [--hak FILE_OR_FOLDER ...] --out FOLDER

AREA is the area's resref, FOLDER the unpacked module (nwn_erf -x). The game's folder is read from NWN_ROOT or --game."""
import argparse, math, os, re, shutil, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import uwlib
from uwlib import Mdl, Tileset, num
SWIM, NECK = 24, 0.9                       # scripts/uw_c_config.nss has the same two

def args():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument('area'); p.add_argument('--surface', type=float, required=True, metavar='Z', help="the height of the water's surface in the area, in metres")
    p.add_argument('--out', required=True, help='where the new files go'); p.add_argument('--module', default='.', help='folder of the unpacked module')
    p.add_argument('--hak', action='append', default=[], help='a hak, or a folder of loose files, with the tileset and the placeables; the first named wins')
    p.add_argument('--game', default=os.environ.get('NWN_ROOT', ''), help="the game's folder"); p.add_argument('--name', help='the new tileset, at most 11 letters (default: uw_ and the area)')
    p.add_argument('--water', default='17,24', help='the walkmesh materials to turn into swim water (17 deep water; add 6 for shallow water)')
    p.add_argument('--depth', type=float, default=0, help='how deep the floor lies under the surface (default: as deep as the drawn bed)')
    p.add_argument('--deepen', type=float, default=0, help='push the drawn bed down by so many metres, for tiles with shallow water')
    p.add_argument('--ramp', type=float, default=24, help='metres from the shore to the full depth'); p.add_argument('--grid', type=float, default=1, help='size of a cell of the bed grid'); p.add_argument('--edge', type=float, default=2.5, help='longest side of a triangle of the swim floor')
    a = p.parse_args(); a.name = (a.name or 'uw_' + a.area)[:11].lower(); return a

def turned(P, o):
    """Points turned by a tile's orientation, quarter turns."""
    c, s = ((1, 0), (0, 1), (-1, 0), (0, -1))[o % 4]; return np.stack([P[..., 0]*c - P[..., 1]*s, P[..., 0]*s + P[..., 1]*c, P[..., 2]], -1)

class Tile:
    def __init__(s, R, model, at, o, h):
        s.model, s.o, s.c = model, o, np.array([at[0] * 10 + 5, at[1] * 10 + 5, h]); s.wok = R.text(model + '.wok'); s.mdl = R.text(model + '.mdl')
        if not s.wok or not s.mdl: uwlib.die(f'no {model}.{"mdl" if s.wok else "wok"} in the haks you named or in the game')
        w = Mdl(s.wok, 'beginwalkmeshgeom', 'endwalkmeshgeom'); n = next(n for n in w.nodes if n.type == 'aabb'); Rm, T = w.matrix(n) if n.get('parent', [''])[0].lower() in w.by else own(n)
        V = n.verts() @ Rm.T + T; F = n.faces(); s.V, s.F, s.mat = s.world(V), F[:, :3], F[:, 7].copy()
    def world(s, P): return turned(P, s.o) + s.c
    def local(s, P): return turned(np.asarray(P) - s.c, -s.o)
def own(n):
    p = np.array([float(c) for c in (n.get('position') or [0, 0, 0])[:3]]); q = [float(c) for c in (n.get('orientation') or [0]*4)[:4]]; return uwlib.quat_matrix(*q), p

def drawn(m, water_z, tile):
    """What a tile shows, as (node, world triangles), without its water."""
    for n in m.nodes:
        if n.type not in ('trimesh', 'danglymesh') or (n.get('render') or ['1'])[0] == '0' or 'faces' not in n.tab: continue
        Rm, T = m.matrix(n); V = tile.world(n.verts() @ Rm.T + T); P = V[n.faces()[:, :3]]
        # Water: a level sheet at the surface. A model has ripples in it, hence the hand's breadth.
        if len(P) and np.abs(P[..., 2] - water_z).max() < .35: continue
        yield n, V, P

def main():
    a = args(); os.makedirs(a.out, exist_ok=True); dirs = [a.module] + [h for h in a.hak if os.path.isdir(h)]; R = uwlib.Resources(a.game, dirs, [h for h in a.hak if os.path.isfile(h)])
    for e in ('.are', '.git'):
        if not R.path(a.area + e): uwlib.die(f'no {a.area}{e} in {a.module}')
    are, git = uwlib.gff(R.path(a.area + '.are')), uwlib.gff(R.path(a.area + '.git')); old = are['Tileset']['value'].lower(); text = R.text(old + '.set')
    if not text: uwlib.die(f'no tileset {old}.set: name its hak with --hak')
    S = Tileset(text); W, H = are['Width']['value'], are['Height']['value']; L = are['Tile_List']['value']; water = {int(x) for x in a.water.split(',')}; Z = a.surface
    mats = [l.split() for l in R.text('surfacemat.2da').split('\n')[2:] if l.strip()]; k = [c.lower() for c in mats[0]].index('walk') + 1; walks = {int(r[0]) for r in mats[1:] if r[k] == '1'} | {SWIM}
    tiles = [Tile(R, S.model(t['Tile_ID']['value']), (i % W, i // W), t['Tile_Orientation']['value'], t['Tile_Height']['value'] * S.height) for i, t in enumerate(L)]
    # Water that lies higher than this surface (a pond on a hill) is left alone.
    for t in tiles: t.swim = np.isin(t.mat, list(water)) & (t.V[t.F][..., 2].min(1) < Z + .3)
    if not any(t.swim.any() for t in tiles):
        seen = sorted({int(m) for t in tiles for m in t.mat}); uwlib.die(f'no walkmesh of materials {a.water} below {Z}. This area has {seen}: name its water with --water')

    # The shore: where swim water meets ground one can walk on. There the floor keeps its height, so that one walks in and out.
    def edges(t, faces):
        P = t.V[t.F[faces]]; return np.concatenate([np.stack([P[:, k], P[:, (k+1) % 3]], 1) for k in range(3)]) if len(P) else np.zeros((0, 2, 3))
    q = np.linspace(0, 1, 41)[:, None, None]; dots = lambda E: (E[None, :, 0] * (1-q) + E[None, :, 1] * q).reshape(-1, 3); key = lambda P: np.round(P[:, :2] / .2).astype(int)
    land = {tuple(k) for t in tiles for k in key(dots(edges(t, ~t.swim & np.isin(t.mat, list(walks - water)))))}; land |= {(x+i, y+j) for x, y in land for i in (-1, 0, 1) for j in (-1, 0, 1)}
    P = np.concatenate([dots(edges(t, t.swim)) for t in tiles]); on = np.array([tuple(k) in land for k in key(P)]); P = P[on]; shore = P[np.unique(np.round(P[:, :2] / .5).astype(int), axis=0, return_index=True)[1]] if len(P) else P
    if not len(shore): print('note: this water has no shore one can walk in from. People need another way into it, such as a door or a jump by script.')
    cells = np.zeros((0, 2)) if not len(shore) else shore[:, :2]
    def far(xy):
        """Metres to the shore."""
        o = np.full(len(xy), 1e9)
        for i in range(0, len(cells), 400): o = np.minimum(o, np.sqrt(((xy[:, None] - cells[None, i:i+400]) ** 2).sum(2)).min(1))
        return o
    def ease(d): k = np.clip(d / a.ramp, 0, 1); return k * k * (3 - 2*k)

    # The drawn bed, over the water only: the highest thing under the surface.
    models = {}
    for t in tiles: models.setdefault(t.model, Mdl(t.mdl))
    g = a.grid; cols, rows = round(W * 10 / g), round(H * 10 / g); wet = np.full((rows, cols), -np.inf); bed = np.full((rows, cols), -np.inf); high = np.full((rows, cols), -np.inf); down = {}
    for n, t in enumerate(tiles):
        if not t.swim.any(): continue
        uwlib.raster(t.V[t.F[t.swim]] * [1, 1, 0], g, wet.shape, wet)
        for node, V, P in drawn(models[t.model], Z, t):
            if a.deepen:
                under = V[:, 2] < Z - .3; D = np.where(under, a.deepen * ease(far(V[:, :2])), 0); down[n, node.name] = D; V = V - np.stack([0*D, 0*D, D], 1); P = V[node.faces()[:, :3]]
            uwlib.raster(P[P[..., 2].max(1) < Z + .05], g, bed.shape, bed); uwlib.raster(P[P[..., 2].max(1) >= Z + .05], g, high.shape, high)
    # A rock that comes out of the water is a wall there; leaves and beams high over it are not.
    bed = np.where((high > Z - .5) & (high < Z + 1.5), high, np.maximum(bed, np.where(high < Z, high, -np.inf))); sea = np.isfinite(wet); lost = sea & ~np.isfinite(bed)
    if lost.any(): print(f'note: {lost.sum()} of {sea.sum()} cells of water show no bed under them; they get the depth of the others'); bed[lost] = np.median(bed[sea & ~lost]) if (sea & ~lost).any() else Z - 3
    solid = solids(R, git, bed.shape, g)
    bed = np.where(sea, np.maximum(bed, solid), 99.0); deep = max(a.depth, Z - np.percentile(bed[sea], 5)) if not a.depth else a.depth
    full = Z - NECK - max(deep - NECK, .5); print(f'water: {sea.sum() * g * g:.0f} m2; the bed is {Z - bed[sea].max():.1f} to {Z - bed[sea].min():.1f} m under the surface; the floor goes to {Z - full:.1f} m')
    if deep < 3: print('note: that is shallow for diving. --deepen 5 pushes the drawn bed down by five metres.')

    # New tiles: one for every place with swim water, since the ramp is different in each.
    models_out = []; count = 0
    for n, t in enumerate(tiles):
        if not t.swim.any(): continue
        F = [(tuple(int(c) for c in f), (bool(w), int(m))) for f, w, m in zip(t.F, t.swim, t.mat)]; V, F, _ = uwlib.refine(t.V, F, a.edge, pick=lambda g: g[0]); V = np.array(V); wetv = sorted({k for f, g in F if g[0] for k in f}); d = far(V[wetv][:, :2]); keep = np.array([tuple(k) in land for k in key(V[wetv])])
        z = V[wetv][:, 2]; top = np.minimum(z, Z - NECK); V[wetv, 2] = np.where(keep & (d < .3), z, np.minimum(top, (Z - NECK) + (full - Z + NECK) * ease(d)))
        M = [SWIM if g[0] else g[1] for _, g in F]; F = [f for f, _ in F]; name = f'{a.name}_{n:03d}' if n < 1000 else f'{a.name}_{n:04d}'; m = Mdl(t.mdl); V = t.local(V); i = next(i for i, x in enumerate(m.nodes) if x.type == 'aabb')
        for x in m.nodes:
            D = down.get((n, x.name))
            if D is not None and np.any(D):
                Rm, _ = m.matrix(x); v = x.verts() - np.stack([0*D, 0*D, D], 1) @ Rm; x.tab['verts'] = [list(map(float, r)) for r in v]; x.tab.pop('normals', None); x.tab.pop('tangents', None)
        node = uwlib.walk_node(m.nodes[i].name, t.model, V, F, M); mod = Mdl('\n'.join(['beginmodelgeom x', *node, 'endmodelgeom x'])); mod.nodes[0].text = lambda node=node: node; m.nodes[i] = mod.nodes[0]
        put = lambda e, s: open(f'{a.out}/{name}{e}', 'w', encoding='latin1').write(s); put('.mdl', m.text(t.model, name)); put('.wok', Mdlwok(node, t.model, name)); count += 1
        L[n]['Tile_ID']['value'] = S.copy(L[n]['Tile_ID']['value'], name)
    S.put('GENERAL', 'Name', a.name.upper()); open(f'{a.out}/{a.name}.set', 'w', encoding='latin1', newline='').write(S.text())
    if R.path(old + '_edge.2da'): shutil.copy(R.path(old + '_edge.2da'), f'{a.out}/{a.name}_edge.2da')
    are['Tileset']['value'] = a.name
    # The toolset keeps an area's variables in its .git.
    for k, v in dict(uw_area=1, uw_surface=float(Z), uw_cols=cols, uw_rows=rows, uw_cell=float(g)).items(): uwlib.set_var(git, k, v)
    git['VarTable']['value'] = [v for v in git['VarTable']['value'] if not v['Name']['value'].startswith('uw_bed_')]
    for j in range(rows): uwlib.set_var(git, f'uw_bed_{j}', ''.join(f'{max(-999, min(999, round(z * 10))):4d}' for z in bed[j]))
    uwlib.put_gff(are, f'{a.out}/{a.area}.are'); uwlib.put_gff(git, f'{a.out}/{a.area}.git'); print(f'{count} new tiles in tileset {a.name}, {a.area}.are and .git: in {a.out}')

def Mdlwok(node, old, name):
    t = '\n'.join(['#MAXWALKMESH ASCII', f'beginwalkmeshgeom {old}', *node, f'endwalkmeshgeom {old}', '']); return re.sub(r'(?mi)^(\s*(?:beginwalkmeshgeom|endwalkmeshgeom|node|parent)\b.*)$', lambda m: re.sub(re.escape(old), name, m[1], flags=re.I), t)

def solids(R, git, shape, g):
    """The tops of placeables whose tag begins with uw_solid: a diver goes over them, not through."""
    out = np.full(shape, -np.inf); names = None
    for p in git.get('Placeable List', {'value': []})['value']:
        if not p['Tag']['value'].lower().startswith('uw_solid'): continue
        if names is None:
            import shlex
            r = [l for l in R.text('placeables.2da').split('\n')[2:] if l.strip()]; k = [c.lower() for c in r[0].split()].index('modelname'); names = {i: shlex.split(l.replace("'", ' '))[k + 1].lower() for i, l in enumerate(r[1:]) if len(l.split()) > k}
        model = names.get(p['Appearance']['value'], ''); t = R.text(model + '.mdl')
        if not t: print(f'note: no model {model} for {p["Tag"]["value"]}: people will swim through it'); continue
        m = Mdl(t); b = p['Bearing']['value']; c, s = math.cos(b), math.sin(b); size = next((v['Value']['value'] for v in p.get('VarTable', {'value': []})['value'] if v['Name']['value'] == 'uw_scale'), 1.0); at = np.array([p[k]['value'] for k in 'XYZ'])
        for n in m.nodes:
            if n.type != 'trimesh' or (n.get('render') or ['1'])[0] == '0' or 'faces' not in n.tab: continue
            Rm, T = m.matrix(n); V = (n.verts() @ Rm.T + T) * size; V = np.stack([V[:, 0]*c - V[:, 1]*s, V[:, 0]*s + V[:, 1]*c, V[:, 2]], 1) + at; fine = np.full((shape[0] * 4, shape[1] * 4), -np.inf)
            uwlib.raster(V[n.faces()[:, :3]], g / 4, fine.shape, fine); out = np.maximum(out, fine.reshape(shape[0], 4, shape[1], 4).max((1, 3)))
    return out
if __name__ == '__main__': main()
