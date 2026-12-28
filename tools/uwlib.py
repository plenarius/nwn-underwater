"""What the tools share: the game's text formats (models, walkmeshes, tilesets, GFF through nwn_gff) and a little geometry.
Needs neverwinter.nim's tools (nwn_gff, nwn_erf, nwn_resman_extract), cleanmodels for the game's compiled models, and numpy."""
import atexit, json, math, os, re, shutil, subprocess, sys, tempfile
import numpy as np

# The tools below want a user folder. An empty one, so that nothing of your own override gets into the result.
TEMP = tempfile.mkdtemp(prefix='uw-'); atexit.register(shutil.rmtree, TEMP, ignore_errors=True); os.environ['NWN_HOME'] = os.path.join(TEMP, 'home'); os.mkdir(os.environ['NWN_HOME'])

def die(s): sys.exit('error: ' + s)
def run(*a, **k):
    r = subprocess.run(a, capture_output=True, **k)
    if r.returncode: die(' '.join(map(str, a)) + '\n' + (r.stderr + r.stdout).decode(errors='replace')[-800:])
    return r

# --- resources -----------------------------------------------------------------------------------------------------
class Resources:
    """Files by name: loose folders first, then haks (the first named wins), then the game."""
    def __init__(s, game, dirs=(), haks=()):
        s.game, s.dirs, s.haks, s.tmp = game, list(dirs), list(haks), tempfile.mkdtemp(dir=TEMP); s.where = {}
        for d in s.dirs:
            for f in os.listdir(d): s.where.setdefault(f.lower(), os.path.join(d, f))
        for i, h in enumerate(s.haks):
            d = f'{s.tmp}/h{i}'; os.makedirs(d); run('nwn_erf', '-x', '-f', os.path.abspath(h), cwd=d)
            for f in os.listdir(d): s.where.setdefault(f.lower(), os.path.join(d, f))
    def path(s, name):
        name = name.lower()
        if name not in s.where:
            r = subprocess.run(['nwn_resman_cat', '--root', s.game, name], capture_output=True)
            s.where[name] = None
            if r.returncode == 0 and r.stdout:
                p = f'{s.tmp}/{name}'; open(p, 'wb').write(r.stdout); s.where[name] = p
        return s.where[name]
    def text(s, name):
        p = s.path(name)
        if not p: return None
        b = open(p, 'rb').read()
        if name.lower().endswith('.mdl') and b[:4] == b'\0\0\0\0':
            q = f'{s.tmp}/ascii-{name.lower()}'
            if not os.path.exists(q): run('cleanmodels', 'decompile', '--quiet', p, q)
            b = open(q, 'rb').read()
        return b.decode('latin1').replace('\r', '')

def gff(p): return json.loads(run('nwn_gff', '-i', p, '-k', 'json').stdout)
def put_gff(d, p):
    with tempfile.NamedTemporaryFile('w', suffix='.json') as f:
        json.dump(d, f); f.flush(); run('nwn_gff', '-i', f.name, '-l', 'json', '-o', p, '-k', 'gff')
def set_var(d, name, v):
    """A local variable in a GFF's VarTable."""
    t = d.setdefault('VarTable', {'type': 'list', 'value': []})['value']
    t[:] = [x for x in t if x['Name']['value'] != name]
    k, ty = (1, 'int') if isinstance(v, int) else (2, 'float') if isinstance(v, float) else (3, 'cexostring')
    t.append({'__struct_id': 0, 'Name': {'type': 'cexostring', 'value': name}, 'Type': {'type': 'dword', 'value': k}, 'Value': {'type': ty, 'value': v}})

# --- images ----------------------------------------------------------------------------------------------------------
def image(p):
    """A TGA or a game DDS as an array of RGBA bytes, first row at the top."""
    from PIL import Image
    b = open(p, 'rb').read()
    if p.lower().endswith('.tga') or b[:4] == b'DDS ': return np.array(Image.open(p).convert('RGBA'))
    w, h, c = np.frombuffer(b[:12], '<u4'); n = 8 if c == 3 else 16; B = np.frombuffer(b[20:], np.uint8)[:(w//4)*(h//4)*n].reshape(h//4, w//4, n); C = B[..., n-8:].astype(int)
    f = lambda v: np.stack([(v >> 11) * 255 // 31, ((v >> 5) & 63) * 255 // 63, (v & 31) * 255 // 31], -1)
    p, q = f(C[..., 0] | C[..., 1] << 8), f(C[..., 2] | C[..., 3] << 8); pal = np.stack([p, q, (2*p + q) // 3, (p + 2*q) // 3], 2); o = np.full((h, w, 4), 255, np.uint8)
    for k in range(16):
        o[k//4::4, k%4::4, :3] = np.take_along_axis(pal, ((C[..., 4 + k//4] >> 2*(k%4)) & 3)[..., None, None].repeat(3, 3), 2)[:, :, 0]
        if n == 16: o[k//4::4, k%4::4, 3] = (B[..., k//2] >> 4*(k%2) & 15) * 17
    return o
def save_tga(a, p):
    from PIL import Image
    Image.fromarray(np.clip(np.asarray(a) + .5, 0, 255).astype(np.uint8)).save(p)

# --- tilesets ------------------------------------------------------------------------------------------------------
class Tileset:
    def __init__(s, text):
        s.blocks = [[l for l in b.split('\n')] for b in re.split(r'\n(?=\[)', '\n' + text.replace('\r', '')) if b.strip()]
        s.tiles = {}
        for b in s.blocks:
            m = re.fullmatch(r'\[TILE(\d+)\]', b[0].strip())
            if m: s.tiles[int(m[1])] = b
        s.height = float(s.get('GENERAL', 'Transition', '5') or 5); s.next = max(s.tiles) + 1
    def block(s, name): return next(b for b in s.blocks if b[0].strip().upper() == f'[{name}]')
    def get(s, block, key, default=None):
        return next((l.split('=', 1)[1].strip() for l in s.block(block) if l.lower().startswith(key.lower() + '=')), default)
    def put(s, block, key, v):
        b = s.block(block); i = next(i for i, l in enumerate(b) if l.lower().startswith(key.lower() + '=')); b[i] = f'{key}={v}'
    def model(s, i): return next(l.split('=', 1)[1].strip().lower() for l in s.tiles[i] if l.lower().startswith('model='))
    def copy(s, i, model):
        """A new tile like tile i with another model; its number."""
        n = s.next; s.next += 1; last = max(k for k, b in enumerate(s.blocks) if re.match(r'\[TILE\d+', b[0])); new = []
        for b in s.blocks:
            m = re.fullmatch(rf'\[TILE{i}((?:DOOR\d+)?)\]', b[0].strip())
            if m: new.append([f'[TILE{n}{m[1]}]'] + [f'Model={model}' if l.lower().startswith('model=') and not m[1] else l for l in b[1:]])
        s.blocks[last+1:last+1] = new; s.tiles[n] = new[0]; s.put('TILES', 'Count', len(s.tiles)); return n
    # The game wants CRLF in a .set: with bare line feeds it crashes.
    def text(s): return '\r\n'.join('\r\n'.join(l.rstrip() for l in b) for b in s.blocks).rstrip() + '\r\n'

# --- models --------------------------------------------------------------------------------------------------------
TABLES = ('verts', 'tverts', 'tverts1', 'tverts2', 'tverts3', 'faces', 'normals', 'tangents', 'colors', 'weights', 'texindices1', 'texindices2', 'texindices3')
def num(x): return f'{x:.5f}'.rstrip('0').rstrip('.') or '0' if isinstance(x, float) else str(x)
def quat_matrix(x, y, z, a):
    n = math.sqrt(x*x + y*y + z*z)
    if n < 1e-9: return np.eye(3)
    x, y, z = x/n, y/n, z/n; c, s = math.cos(a), math.sin(a); C = 1 - c
    return np.array([[x*x*C+c, x*y*C-z*s, x*z*C+y*s], [y*x*C+z*s, y*y*C+c, y*z*C-x*s], [z*x*C-y*s, z*y*C+x*s, z*z*C+c]])

class Node:
    """One node of a model's geometry: its lines, and its tables taken out of them."""
    def __init__(s, lines):
        s.type, s.name = lines[0].split()[1].lower(), lines[0].split()[2]; s.lines, s.tab = [lines[0].strip()], {}; i = 1
        while i < len(lines):
            t = lines[i].split(); k = t[0].lower() if t else ''
            if k in TABLES and len(t) == 2:
                n = int(t[1]); s.tab[k] = [r.split() for r in lines[i+1:i+1+n]]; i += n + 1; s.lines.append(('table', k)); continue
            if t: s.lines.append(lines[i].strip())
            i += 1
        s.aabb = None
    def get(s, key, default=None):
        for l in s.lines:
            if isinstance(l, str) and l.split()[0].lower() == key: return l.split()[1:]
        return default
    def verts(s): return np.array([[float(c) for c in r[:3]] for r in s.tab.get('verts', [])]).reshape(-1, 3)
    def faces(s): return np.array([[int(c) for c in (r + ['0'] * 8)[:8]] for r in s.tab.get('faces', [])], int).reshape(-1, 8)
    def text(s):
        o = []
        for l in s.lines:
            if isinstance(l, str): o.append(l if l.split()[0].lower() in ('node', 'endnode') else '  ' + l); continue
            r = s.tab.get(l[1])
            if r is None: continue
            o.append(f'  {l[1]} {len(r)}'); o += ['    ' + ' '.join(num(c) for c in x) for x in r]
        return o

class Mdl:
    """A model as text before, the geometry's nodes, and text after."""
    def __init__(s, text, first='beginmodelgeom', last='endmodelgeom'):
        L = text.split('\n'); low = [l.strip().lower() for l in L]
        a = next(i for i, l in enumerate(low) if l.startswith(first)); b = next(i for i, l in enumerate(low) if l.startswith(last))
        s.before, s.after, s.nodes, i = L[:a+1], L[b:], [], a + 1
        while i < b:
            if low[i].startswith('node '):
                j = next(k for k in range(i, b) if low[k] == 'endnode'); s.nodes.append(Node(L[i:j+1])); i = j + 1
            else: i += 1
        s.by = {n.name.lower(): n for n in s.nodes}
    def matrix(s, n):
        """Node n's place in the tile: rotation and offset."""
        R, T = np.eye(3), np.zeros(3)
        while n is not None:
            p = np.array([float(c) for c in (n.get('position') or [0, 0, 0])[:3]]); q = [float(c) for c in (n.get('orientation') or [0, 0, 0, 0])[:4]]
            M = quat_matrix(*q); R, T = M @ R, M @ T + p
            n = s.by.get((n.get('parent') or ['null'])[0].lower())
        return R, T
    def text(s, old=None, new=None):
        t = '\n'.join(s.before + [l for n in s.nodes for l in n.text()] + s.after)
        if not old: return t
        return re.sub(r'(?mi)^(\s*(?:newmodel|setsupermodel|beginmodelgeom|endmodelgeom|donemodel|node|parent|newanim|doneanim|animroot|beginwalkmeshgeom|endwalkmeshgeom)\b.*)$',
                      lambda m: re.sub(re.escape(old), new, m[1], flags=re.I), t)

# --- geometry ------------------------------------------------------------------------------------------------------
def noise(x, y, cell, seed):
    """Smooth hills of width `cell`, from -.5 to .5, the same for a place whoever asks."""
    x, y = np.asarray(x) / cell + 1000, np.asarray(y) / cell + 1000; i, j = np.floor(x).astype(int), np.floor(y).astype(int); u, v = x - i, y - j; u, v = u*u*(3 - 2*u), v*v*(3 - 2*v)
    h = lambda a, b: np.modf(np.abs(np.sin(a * 127.1 + b * 311.7 + seed * 74.7) * 43758.5453))[0]
    return (h(i, j) * (1-u) + h(i+1, j) * u) * (1-v) + (h(i, j+1) * (1-u) + h(i+1, j+1) * u) * v - .5
def refine(V, F, longest, pick=None, extra=()):
    """Halves every edge longer than `longest` of the faces `pick` chooses, neighbours along with them, so nothing tears.
    V: list of points; F: list of (corner indices, tag); extra: per-corner tables, as [(rows, corner indices per face)]."""
    V = [tuple(v) for v in V]; F = [(tuple(f), g) for f, g in F]; rows = [[tuple(r) for r in t] for t, _ in extra]; ex = [[tuple(c) for c in k] for _, k in extra]
    while True:
        mark = {}
        for f, g in F:
            if pick and not pick(g): continue
            for k in range(3):
                a, b = f[k], f[(k+1) % 3]; e = (min(a, b), max(a, b))
                if e not in mark and math.dist(V[a], V[b]) > longest: mark[e] = None
        if not mark: break
        for a, b in list(mark): mark[(a, b)] = len(V); V.append(tuple((x + y) / 2 for x, y in zip(V[a], V[b])))
        G, H = [], [[] for _ in ex]
        for i, (f, g) in enumerate(F):
            m = [mark.get((min(f[k], f[(k+1) % 3]), max(f[k], f[(k+1) % 3]))) for k in range(3)]; c = [e[i] for e in ex]; mid = []
            for x, r in zip(c, rows):
                q = [None] * 3
                for k in range(3):
                    if m[k] is not None: r.append(tuple((p + w) / 2 for p, w in zip(r[x[k]], r[x[(k+1) % 3]]))); q[k] = len(r) - 1
                mid.append(q)
            n = sum(x is not None for x in m)
            # Corners 0 1 2, edge middles 3 4 5.
            if n == 0: P = [(0, 1, 2)]
            elif n == 3: P = [(0, 3, 5), (3, 1, 4), (5, 4, 2), (3, 4, 5)]
            elif n == 1:
                k = next(k for k in range(3) if m[k] is not None); a, b, d = k, (k+1) % 3, (k+2) % 3; P = [(a, 3+k, d), (3+k, b, d)]
            else:
                k = next(k for k in range(3) if m[k] is None); a, b, d = k, (k+1) % 3, (k+2) % 3; P = [(d, 3+d, 3+b), (a, b, 3+b), (a, 3+b, 3+d)]
            at = list(f) + m
            for p in P:
                G.append((tuple(at[q] for q in p), g))
                for h, x, q in zip(H, c, mid): h.append(tuple((list(x) + q)[w] for w in p))
        F, ex = G, H
    return V, F, list(zip(rows, ex))

def raster(T, grid, shape, out, at=0.5):
    """Raises out[j, i] to the highest of the triangles T (n, 3, 3) over the points ((i + at) * grid, (j + at) * grid)."""
    for a, b, c in T:
        x0, x1 = min(a[0], b[0], c[0]), max(a[0], b[0], c[0]); y0, y1 = min(a[1], b[1], c[1]), max(a[1], b[1], c[1])
        i0, i1 = max(0, math.ceil(x0 / grid - at - 1e-6)), min(shape[1] - 1, math.floor(x1 / grid - at + 1e-6)); j0, j1 = max(0, math.ceil(y0 / grid - at - 1e-6)), min(shape[0] - 1, math.floor(y1 / grid - at + 1e-6))
        d = (b[1]-c[1]) * (a[0]-c[0]) + (c[0]-b[0]) * (a[1]-c[1])
        if i1 < i0 or j1 < j0 or abs(d) < 1e-9: continue
        x = (np.arange(i0, i1 + 1) + at) * grid; y = ((np.arange(j0, j1 + 1) + at) * grid)[:, None]
        u = ((b[1]-c[1]) * (x-c[0]) + (c[0]-b[0]) * (y-c[1])) / d; v = ((c[1]-a[1]) * (x-c[0]) + (a[0]-c[0]) * (y-c[1])) / d; w = 1 - u - v
        z = np.where((u > -1e-4) & (v > -1e-4) & (w > -1e-4), u*a[2] + v*b[2] + w*c[2], -np.inf); s = out[j0:j1+1, i0:i1+1]; np.maximum(s, z, out=s)
    return out

def aabb(V, F):
    """The walkmesh's search tree, as lines: box, face or -1."""
    P = np.array([[V[k] for k in f] for f in F]); lo, hi, cen = P.min(1), P.max(1), P.mean(1); out = []; todo = [np.arange(len(F))]
    while todo:
        i = todo.pop(); a, b = lo[i].min(0), hi[i].max(0); out.append([*map(float, a), *map(float, b), int(i[0]) if len(i) == 1 else -1])
        if len(i) > 1:
            c = cen[i]; o = np.argsort(c[:, int(np.argmax(np.ptp(c[:, :2], axis=0)))], kind='stable'); h = len(i) // 2; todo += [i[o[h:]], i[o[:h]]]
    return out
def mesh_node(name, parent, tex, V, N, T, F, FT):
    """A drawn mesh. FT: the faces' corners in T, which has more rows than V where the texture is laid from two sides."""
    L = [f'node trimesh {name}', f'  parent {parent}', '  position 0 0 0', '  orientation 0 0 0 0', '  ambient 1 1 1', '  diffuse 1 1 1', '  specular 0 0 0', '  shininess 1', '  render 1', '  shadow 0', f'  bitmap {tex}']
    for k, A in (('verts', V), ('normals', N), ('tverts', T)): L += [f'  {k} {len(A)}'] + ['    ' + ' '.join(num(float(c)) for c in r) for r in A]
    return L + [f'  faces {len(F)}'] + [f'    {a} {b} {c} 1 {d} {e} {f} 0' for (a, b, c), (d, e, f) in zip(F, FT)] + ['endnode']
def walk_node(name, parent, V, F, mats):
    L = [f'node aabb {name}', f'  parent {parent}', '  position 0 0 0', '  orientation 0 0 0 0', '  ambient 0 0 0', '  diffuse 1 1 1', '  specular 0 0 0', '  shininess 0', '  render 0', '  shadow 0', '  bitmap NULL', f'  verts {len(V)}']
    L += ['    ' + ' '.join(num(float(c)) for c in v) for v in V] + [f'  faces {len(F)}'] + [f'    {a} {b} {c} 1 0 0 0 {m}' for (a, b, c), m in zip(F, mats)]
    for k, r in enumerate(aabb(V, F)): L.append(('  aabb ' if k == 0 else '    ') + ' '.join(num(c) for c in r))
    return L + ['endnode']
