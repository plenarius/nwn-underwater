#!/usr/bin/env python3
"""mksea.py OUT: the shoals, the kelp, the sharks' bite, and everything else that stands on the bed, all without a walkmesh: a
placeable's walkmesh blocks a swimmer at every depth. Made from the game's own models (NWN_ROOT) and the borrowed ones in sea/."""
import copy, glob, math, os, random, re, shutil, sys
import numpy as np
here = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, here + '/../tools')
import uwlib
out = sys.argv[1]; os.makedirs(out, exist_ok=True); R = uwlib.Resources(os.environ['NWN_ROOT'], [here + '/wreck', here + '/things'])
def put(name, text): open(f'{out}/{name}', 'w', encoding='latin1').write(text)

def block(t, name):
    m = re.search(r'node \w+ ' + name + r'\s*\n', t); return t[m.start():t.index('endnode', m.start())]
def table(b, key):
    m = re.search(r'(?m)^\s*' + key + r' (\d+)\s*\n', b); rows = b[m.end():].split('\n')[:int(m[1])]
    return [r.split() for r in rows]
def n(x): return f'{x:.4f}'.rstrip('0').rstrip('.') or '0'
def aa(yaw, pitch=0.0):
    """Yaw about Z then pitch about X as axis and angle."""
    a, b = yaw / 2, pitch / 2
    q = (math.cos(a) * math.cos(b), math.cos(a) * math.sin(b), math.sin(a) * math.sin(b), math.sin(a) * math.cos(b))
    s = math.sqrt(max(0, 1 - q[0] ** 2))
    return (0, 0, 1, 0) if s < 1e-5 else (q[1] / s, q[2] / s, q[3] / s, 2 * math.acos(max(-1, min(1, q[0]))))

def fish(src):
    b = block(R.text(src + '.mdl'), 'fish05v')
    V = [[float(c) for c in r] for r in table(b, 'verts')]; T = table(b, 'tverts'); F = [[int(c) for c in r] for r in table(b, 'faces')]
    c = [(min(k) + max(k)) / 2 for k in zip(*V)]
    # The stock fish looks to -Y; everything here swims to +Y.
    V = [[-(v[0] - c[0]), -(v[1] - c[1]), v[2] - c[2]] for v in V]
    return V, T, F

def mesh(name, parent, pos, V, T, F, scale, tex):
    use = sorted({k for f in F for k in f[:3]}); r = {k: i for i, k in enumerate(use)}; ut = sorted({k for f in F for k in f[4:7]}); rt = {k: i for i, k in enumerate(ut)}
    o = [f'node trimesh {name}', f'  parent {parent}', f'  position {" ".join(map(n, pos))}', '  orientation 0 0 0 0', '  render 1', '  shadow 0', f'  bitmap {tex}',
         '  ambient 1 1 1', '  diffuse 1 1 1', '  specular 0.3 0.3 0.3', '  shininess 30', f'  verts {len(use)}']
    o += ['    ' + ' '.join(n(c * scale) for c in V[k]) for k in use] + [f'  tverts {len(ut)}'] + ['    ' + ' '.join(T[k][:2]) + ' 0' for k in ut]
    o += [f'  faces {len(F)}'] + [f'    {r[f[0]]} {r[f[1]]} {r[f[2]]} 1 {rt[f[4]]} {rt[f[5]]} {rt[f[6]]} 1' for f in F] + ['endnode']
    return o

def shoal(name, src, count, spread, size, seed):
    G = random.Random(seed); V, T, F = fish(src); hinge = -0.045
    tail = [f for f in F if sum(V[k][1] for k in f[:3]) / 3 < hinge]; body = [f for f in F if f not in tail]
    VT = [[v[0], v[1] - hinge, v[2]] for v in V]; g = []; fishes = []
    while len(fishes) < count:
        p = [G.uniform(-1, 1) for _ in range(3)]
        if sum(c * c for c in p) > 1: continue
        p = [p[0] * spread[0], p[1] * spread[1], p[2] * spread[2]]
        if any(math.dist(p, q['p']) < size * 0.23 for q in fishes): continue
        l = math.dist(p, (0, 0, 0)) or 1; a = G.uniform(0, 6.283); far = G.uniform(1.3, 2.6)
        d = [p[0] / l + 0.5 * math.cos(a), p[1] / l + 0.5 * math.sin(a), 0.55 * p[2] / l + G.uniform(-.25, .25)]
        fishes.append(dict(p=p, q=[p[k] + d[k] * far for k in range(3)], s=size * G.uniform(.75, 1.25), a=G.uniform(0, 6.283), f=G.choice([8, 9, 10, 11]), late=G.uniform(0, .18), home=G.uniform(0, .5)))
    for i, f in enumerate(fishes):
        g += [f'node dummy f{i}', f'  parent {name}', f'  position {" ".join(map(n, f["p"]))}', '  orientation 0 0 0 0', 'endnode']
        g += mesh(f'b{i}', f'f{i}', (0, 0, 0), V, T, body, f['s'], 'plc_fish') + mesh(f't{i}', f'f{i}', (0, hinge * f['s'], 0), VT, T, tail, f['s'], 'plc_fish')

    def drift(f, t):
        """Its place in the loose order, wandering a little; whole waves in six seconds, so the loop closes."""
        w = 6.28318 * t / 6; return (0.10 * math.sin(w + f['a']), 0.16 * math.sin(2 * w + 2 * f['a']), 0.06 * math.sin(w + 3 * f['a']))
    def anim(nm, length, place, beat, step=0.1):
        o = [f'newanim {nm} {name}', f'  length {n(length)}', '  transtime 0.15', f'  animroot {name}', f'  node dummy {name}', '    parent NULL', '  endnode']
        N = round(length / step); ts = [length * k / N for k in range(N + 1)]
        for i, f in enumerate(fishes):
            o += [f'  node dummy f{i}', f'    parent {name}', f'    positionkey {len(ts[::3]) + (ts[-1] not in ts[::3])}']
            o += [f'      {n(t)} ' + ' '.join(map(n, place(f, t)[0])) for t in sorted({*ts[::3], ts[-1]})] + [f'    orientationkey {len(ts)}']
            for t in ts:
                y, p = place(f, t)[1]; k = beat(f, t); w = math.sin(6.28318 * t * f['f'] / 6 + f['a']) * k
                o.append(f'      {n(t)} ' + ' '.join(map(n, aa(y + 0.10 * w, p))))
            o += ['  endnode', f'  node trimesh t{i}', f'    parent f{i}', f'    orientationkey {len(ts)}']
            o += [f'      {n(t)} 0 0 1 {n(0.55 * beat(f, t) * math.sin(6.28318 * t * f["f"] / 6 + f["a"] - 1.4))}' for t in ts] + ['  endnode']
        return o + [f'doneanim {nm} {name}']
    def add(a, b): return [x + y for x, y in zip(a, b)]
    def mix(a, b, k): return [x + (y - x) * k for x, y in zip(a, b)]
    def head(a, b): d = [y - x for x, y in zip(a, b)]; return math.atan2(-d[0], d[1]), max(-.7, min(.7, math.atan2(d[2], math.hypot(d[0], d[1]))))
    def close(y): return (y + math.pi) % (2 * math.pi) - math.pi
    def school(f, t): return add(f['p'], drift(f, t)), (0.12 * math.sin(6.28318 * t / 6 + f['a']), 0)
    def loose(f, t): return add(f['q'], [2 * c for c in drift(f, t)]), (0.5 * math.sin(6.28318 * t / 6 + f['a']), 0)
    def burst(f, t):
        a, b = school(f, 0), loose(f, 0); u = max(0, min(1, (t - f['late']) / 1.1)); k = 1 - (1 - u) ** 3; y, p = head(a[0], b[0])
        turn = min(1, u * 7) * (1 - max(0, (u - .7) / .3) ** 2 * 1.0)
        return mix(a[0], b[0], k), (a[1][0] * (1 - turn) + close(y) * turn + b[1][0] * max(0, (u - .7) / .3) ** 2, p * turn)
    def gather(f, t):
        a, b = loose(f, 0), school(f, 0); u = max(0, min(1, (t - f['home']) / 3.4)); k = u * u * (3 - 2 * u); y, p = head(a[0], b[0]); turn = math.sin(math.pi * u) ** .5 if 0 < u < 1 else 0
        return mix(a[0], b[0], k), ((a[1][0] * (1 - u) + b[1][0] * u) * (1 - turn) + close(y) * turn * .8, p * turn)
    slow = lambda f, t: 0.75; quick = lambda f, t: 1.5 if t < 1 else 1.0
    head_ = [f'newmodel {name}', f'setsupermodel {name} NULL', 'classification Character', 'setanimationscale 1', f'beginmodelgeom {name}', f'node dummy {name}', '  parent NULL', 'endnode']
    a = anim('default', 6, school, slow) + anim('off', 6, school, slow) + anim('off2on', 1.4, burst, quick, 0.07) + anim('on', 6, loose, slow) + anim('on2off', 4, gather, slow)
    put(name + '.mdl', '\n'.join(head_ + g + [f'endmodelgeom {name}'] + a + [f'donemodel {name}', '']))


shoal('uw_shoal1', 'plc_fish01', 26, (0.9, 1.5, 0.55), 1.5, 1)
shoal('uw_shoal2', 'plc_fish02', 34, (1.0, 1.8, 0.7), 1.1, 2)
shoal('uw_shoal3', 'plc_fish03', 14, (1.1, 1.5, 0.6), 2.4, 3)

def chop(n, size=4.0):
    """A big mesh as several small ones. From above, the shaders show small things under water clearly and leave big ones to the game,
    which takes them for ground: a hull would be a shadow with bright ribs in it."""
    V, F = n.verts(), n.faces()
    if np.linalg.norm(np.ptp(V, axis=0)) < 8.5: return [n]
    cell = np.floor(V[F[:, :3]].mean(1) / size).astype(int); out = []
    for i, c in enumerate(np.unique(cell, axis=0)):
        G = F[(cell == c).all(1)]; use, g = np.unique(G[:, :3], return_inverse=True); g = g.reshape(-1, 3); m = copy.deepcopy(n); m.name = f'{n.name}_{i}'; m.lines[0] = f'node {n.type} {m.name}'
        for k in ('verts', 'normals', 'colors', 'tangents'):
            if k in n.tab: m.tab[k] = [n.tab[k][u] for u in use]
        m.tab['faces'] = [[*a, b[3], *b[4:]] for a, b in zip(g.tolist(), G.tolist())]; out.append(m)
    return out

# Copies under a new name, so that no walkmesh is found for them.
COPY = dict(uw_kelp1='plc_kelp11', uw_kelp2='plc_kelp21', uw_kelp3='plc_kelp31', uw_rock1='plc_rock01', uw_rock2='plc_rock02', uw_rock3='plc_rock03',
            uw_rock4='plc_rock04', uw_rock5='plc_rock05', uw_star='plc_strfsh1', uw_chest='plc_chests', uw_anchor='ptm_anchor01', uw_wreck='wcogwreck1w', uw_hull='wdhull1w',
            uw_rib='wdrib1w', uw_plank='wdplank1w', uw_mast='wdmmast2w', uw_rudder='wdrudderw', uw_clam='clam_001')
for new, old in COPY.items():
    t = R.text(old + '.mdl')
    if not t: uwlib.die(f'no model {old}')
    t = re.sub(r'(?mi)^(\s*(?:newmodel|setsupermodel|beginmodelgeom|endmodelgeom|donemodel|node dummy|parent|newanim \S+|doneanim \S+|animroot)\s+)' + old + r'(?!\S)', r'\g<1>' + new, t)
    if 'kelp' in new:
        # Leaves are cut-outs: drawn after the background, or it shows through their edges.
        t = re.sub(r'(?mi)^(\s*bitmap\s+)kelp\s*$', r'\g<1>uw_kelp', t); t = re.sub(r'(?i)(transparencyhint) 0', r'\1 1', t)
    if new == 'uw_chest': t = re.sub(r'(?s)(node trimesh Sand\b.*?render) 1', r'\1 0', t, count=1)    # its own patch of beach
    if 'kelp' in new:
        # Leaves with two sides in one mesh have no normals, and the shaders make black specks of that.
        m = uwlib.Mdl(t)
        for n in m.nodes:
            for k, v in enumerate(n.tab.get('normals', [])):
                if sum(abs(float(c)) for c in v) < .1: x = np.array([*map(float, n.tab['verts'][k][:2]), .15]); n.tab['normals'][k] = list(map(float, x / np.linalg.norm(x)))
        t = m.text()
    if new == 'uw_wreck':
        m = uwlib.Mdl(t); m.nodes = [q for n in m.nodes for q in (chop(n) if n.type == 'trimesh' and 'faces' in n.tab and (n.get('render') or ['1'])[0] != '0' else [n])]; t = m.text()
    if new in ('uw_wreck', 'uw_hull', 'uw_rib', 'uw_plank', 'uw_rudder'):
        # Open shells: the game would draw their shadows as hard-edged blocks on the bed.
        t = re.sub(r'(?mi)^\s*shadow\s.*\n', '', t); t = re.sub(r'(?mi)^(\s*node trimesh .*\n)', r'\g<1>  shadow 0\n', t)
    put(new + '.mdl', t)

# The kelp's texture with its colour spread out under the cut-away parts, which else shine white at the leaves' edges.
im = uwlib.image(R.path('kelp.tga')).astype(float); on = im[..., 3] > 200; c = im[..., :3] * on[..., None]
while not on.all():
    s = np.zeros_like(c); k = np.zeros(on.shape)
    for d in ((0, 1), (0, -1), (1, 0), (-1, 0)): s += np.roll(c * on[..., None], d, (0, 1)); k += np.roll(on, d, (0, 1))
    new = ~on & (k > 0); c[new] = s[new] / k[new][:, None]; on |= new
uwlib.save_tga(np.dstack([c, im[..., 3]]), out + '/uw_kelp_t.tga'); put('uw_kelp.mtr', 'texture0 uw_kelp_t\ntwosided 1\n')
for f in [here + '/wreck/Hullw.dds', *glob.glob(here + '/things/*.dds'), *glob.glob(here + '/sharks/*')]: shutil.copy(f, f'{out}/{os.path.basename(f).lower()}')

# The mako with two more animations; the hammerhead and the goblin shark take theirs from it.
t = R.text('c_sharkmk.mdl').rstrip(); i = t.lower().rindex('donemodel'); put('c_sharkmk.mdl', t[:i] + open(here + '/shark_anims.txt').read())

# Blueprints for the two sharks that are not the game's: its mako with another look, name, strength and manner (uw_i_sea.nss, UwSea_Manner).
# The models are 8.6 metres long, more than a diver could reach over.
for name, look, title, level, scale, manner in (('uw_sharkwhite', 16500, 'Great White Shark', 9, .62, '2.2 6.6 40 2.4 26 8.5 0.9 0.3 2.2 '), ('uw_sharktiger', 16501, 'Tiger Shark', 6, .52, '1.8 5.6 44 2.0 25 7.5 0.8 0.2 1.75 ')):
    d = uwlib.gff(R.path('nw_sharkmako.utc')); d['Appearance_Type']['value'] = look; d['FirstName']['value'] = {'0': title}; d['Description']['value'] = {}
    d['TemplateResRef']['value'] = name; d['Tag']['value'] = name; d['ClassList']['value'][0]['ClassLevel']['value'] = level; uwlib.set_var(d, 'uw_manner', manner); uwlib.set_var(d, 'uw_scale', scale)
    for k in ('HitPoints', 'CurrentHitPoints', 'MaxHitPoints'): d[k]['value'] = level * 7
    uwlib.put_gff(d, f'{out}/{name}.utc')
