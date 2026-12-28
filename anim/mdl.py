"""Small ASCII MDL reader/writer for supermodels, and quaternion helpers (arrays of [w,x,y,z])."""
import os, re, subprocess, functools
for _v in ('OMP_NUM_THREADS', 'OPENBLAS_NUM_THREADS'): os.environ.setdefault(_v, '1')
import numpy as np
BASE = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'base')
GAME = os.environ.get('NWN_ROOT', '')
CACHE = os.environ.get('UW_CACHE', '/tmp/uw-stock-models')

def norm(q): return q / np.linalg.norm(q, axis=-1, keepdims=True)
def mul(a, b):
    a, b = np.broadcast_arrays(a, b); w, x, y, z = np.moveaxis(a, -1, 0); W, X, Y, Z = np.moveaxis(b, -1, 0)
    return np.stack([w*W-x*X-y*Y-z*Z, w*X+x*W+y*Z-z*Y, w*Y-x*Z+y*W+z*X, w*Z+x*Y-y*X+z*W], -1)
def inv(q): return q * np.array([1., -1, -1, -1])
def rot(q, v):
    v = np.broadcast_to(v, q.shape[:-1] + (3,)); return mul(mul(q, np.concatenate([np.zeros(v.shape[:-1] + (1,)), v], -1)), inv(q))[..., 1:]
def ax(axis, deg):
    """Rotation about axis by deg (scalar or array) degrees."""
    a = np.radians(np.atleast_1d(np.asarray(deg, float))) / 2; v = np.asarray(axis, float); v = v / np.linalg.norm(v)
    return np.concatenate([np.cos(a)[:, None], np.sin(a)[:, None] * v], -1)
X, Y, Z = (1, 0, 0), (0, 1, 0), (0, 0, 1)
def rx(d): return ax(X, d)
def ry(d): return ax(Y, d)
def rz(d): return ax(Z, d)
def slerp(a, b, k):
    a, b = np.broadcast_arrays(a, b); sh = np.broadcast_shapes(np.shape(k), a.shape[:-1]); a, b = np.broadcast_to(a, sh + (4,)), np.broadcast_to(b, sh + (4,)); k = np.broadcast_to(np.asarray(k, float), sh)[..., None]
    d = (a * b).sum(-1, keepdims=True); b = np.where(d < 0, -b, b); d = np.clip(np.abs(d), 0, 1)
    o = np.arccos(d); s = np.sin(o); lin = s < 1e-5; s = np.where(lin, 1, s)
    return norm(np.where(lin, a + k * (b - a), (np.sin((1 - k) * o) * a + np.sin(k * o) * b) / s))
def smooth(q, sig, loop=False):
    """Gaussian low pass over the first axis, sig in samples; the ends stay put unless the clip loops."""
    if sig <= 0 or len(q) < 4: return q
    r = int(3 * sig) + 1; w = np.exp(-.5 * (np.arange(-r, r + 1) / sig) ** 2); n = len(q); q = q.copy()
    if q.shape[-1] == 4:
        for i in range(1, n):
            if (q[i] * q[i-1]).sum() < 0: q[i] *= -1
    i = np.arange(n)[:, None] + np.arange(-r, r + 1)[None]
    if loop:
        p = q[i % (n - 1)]
        if q.shape[-1] == 4: p = np.where((p * q[:, None]).sum(-1, keepdims=True) < 0, -p, p)
    else:
        lo, hi = i < 0, i > n - 1; j = np.clip(np.where(lo, -i, np.where(hi, 2*(n-1) - i, i)), 0, n - 1); p = q[j]
        end = np.where(lo[..., None], q[0], q[-1])
        if q.shape[-1] == 3: p = np.where((lo | hi)[..., None], 2 * end - p, p)
        else: p = np.where((lo | hi)[..., None], norm(2 * (p * end).sum(-1, keepdims=True) * end - p), p)
    o = (p * w[None, :, None]).sum(1) / w.sum()
    return norm(o) if q.shape[-1] == 4 else o

class Anim:
    def __init__(s, name): s.name, s.length, s.trans, s.events, s.nodes, s.text = name, 1., .25, [], {}, []
def find(name):
    """A model's text: ours from base/, else the game's own, decompiled once (cleanmodels) into a cache."""
    p = f'{BASE}/{name}.mdl'
    if not os.path.exists(p):
        os.makedirs(CACHE, exist_ok=True); p = f'{CACHE}/{name}.mdl'
        if not os.path.exists(p):
            b = subprocess.run(['nwn_resman_cat', '--root', GAME, name + '.mdl'], capture_output=True, check=True).stdout; q = f'{p}.{os.getpid()}.mdl'
            open(q, 'wb').write(b)
            if b[:4] == b'\0\0\0\0': subprocess.run(['cleanmodels', 'decompile', '--quiet', '--overwrite', q, q], check=True)
            os.replace(q, p)
    return open(p, errors='replace').read()
class Model:
    def __init__(s, name):
        s.name = name.lower(); L = [l.strip() for l in find(name).splitlines()]; s.super = None; s.geo = {}; s.anims = {}; s.geotext = []
        a = n = None; i = 0; ingeo = False
        while i < len(L):
            t = L[i].split(); k = t[0].lower() if t else ''; i += 1
            if ingeo: s.geotext.append(L[i-1])
            if k == 'setsupermodel': s.super = None if t[2].lower() == 'null' else t[2]
            elif k == 'beginmodelgeom': ingeo = True
            elif k == 'endmodelgeom': ingeo = False; s.geotext.pop()
            elif k == 'newanim': a = Anim(t[1].lower()); s.anims.setdefault(a.name, a); a0 = i - 1
            elif k == 'doneanim': a.text = L[a0:i]; a = None
            elif k == 'node': n = t[2].lower(); d = {'type': t[1], 'pos': None, 'ori': None, 'parent': None}; (a.nodes if a else s.geo)[n] = d
            elif k == 'endnode': n = None
            elif n and k == 'parent': d['parent'] = t[1].lower()
            elif n and k in ('position', 'orientation') and len(t) > 3: d[k[:3]] = np.array([[0.] + [float(x) for x in t[1:]]])
            elif n and k in ('positionkey', 'orientationkey'):
                m = int(t[1]) if len(t) > 1 else 10**9; r = []
                while m > 0 and L[i].lower() != 'endlist': r.append([float(x) for x in L[i].split()]); i += 1; m -= 1
                if r: d[k[:3]] = np.array(r)
            elif a and not n and k == 'length': a.length = float(t[1])
            elif a and not n and k == 'transtime': a.trans = float(t[1])
            elif a and not n and k == 'event': a.events.append((float(t[1]), t[2]))
@functools.lru_cache(None)
def model(name): return Model(name)
def lookup(name, anim):
    """The animation as the game finds it: down the supermodel chain."""
    while name:
        m = model(name)
        if anim in m.anims: return m.anims[anim]
        name = m.super
def aa(k):
    v = k[:, 1:4]; l = np.linalg.norm(v, axis=1, keepdims=True); v = np.where(l < 1e-6, [0, 0, 1.], v / np.where(l < 1e-6, 1, l))
    h = np.where(l[:, 0] < 1e-6, 0, k[:, 4]) / 2; return np.concatenate([np.cos(h)[:, None], np.sin(h)[:, None] * v], 1)
def sample(a, node, what, t, rest):
    d = a.nodes.get(node); k = d and d[what]
    if k is None: return np.broadcast_to(rest, (len(t), len(rest))).astype(float).copy()
    j = np.clip(np.searchsorted(k[:, 0], t, 'right') - 1, 0, len(k) - 1); e = np.minimum(j + 1, len(k) - 1); dt = k[e, 0] - k[j, 0]
    f = np.clip(np.where(dt > 0, (t - k[j, 0]) / np.where(dt > 0, dt, 1), 0), 0, 1)
    if what == 'pos': return k[j, 1:] + f[:, None] * (k[e, 1:] - k[j, 1:])
    q = aa(k); return slerp(q[j], q[e], f)

def thin(t, v, tol):
    """Few keys that keep v within tol (degrees for rotations, metres for places) when read back between them."""
    n = len(t)
    if np.abs(v - v[0]).max() < 1e-6: return [0]
    if v.shape[1] == 4:
        v = v.copy(); sg = np.cumprod(np.concatenate([[1.], np.where((v[1:] * v[:-1]).sum(1) < 0, -1., 1.)])); v *= sg[:, None]; tol = np.cos(np.radians(tol) / 2)
    keep = {0, n - 1}; todo = [(0, n - 1)]
    while todo:
        i, j = todo.pop()
        if j - i < 2: continue
        f = ((t[i+1:j] - t[i]) / (t[j] - t[i]))[:, None]; w = v[i+1:j]
        if v.shape[1] == 4:
            d = float(v[i] @ v[j]); o = np.arccos(min(abs(d), 1.)); e = v[j] if d >= 0 else -v[j]
            p = (np.sin((1 - f) * o) * v[i] + np.sin(f * o) * e) / np.sin(o) if o > 1e-4 else v[i] + f * (e - v[i])
            r = np.abs((p * w).sum(1)); k = int(r.argmin()); bad = r[k] < tol
        else: r = np.abs(v[i] + f * (v[j] - v[i]) - w).max(1); k = int(r.argmax()); bad = r[k] > tol
        if bad: k += i + 1; keep.add(k); todo += [(i, k), (k, j)]
    return sorted(keep)
def write_anim(mdl, name, length, trans, events, order, parents, tracks, types):
    out = [f'newanim {name} {mdl}', f'  length {length:g}', f'  transtime {trans:g}', '  animroot rootdummy'] + [f'  event {t:g} {e}' for t, e in events]
    for n in order:
        p = parents[n]; out += [f'  node {types.get(n, "dummy")} {n}', f'    parent {p or "NULL"}']; T = tracks.get(n)
        if T:
            t, pos, q = T
            if pos is not None:
                out.append('    positionkey'); out += ['      %g %.5g %.5g %.5g' % (t[i], *pos[i]) for i in thin(t, pos, .002)]; out.append('    endlist')
            if q is not None:
                out.append('    orientationkey')
                for i in thin(t, q, .35):
                    w = q[i] if q[i][0] >= 0 else -q[i]; s = np.linalg.norm(w[1:]); an = 2 * np.arctan2(s, w[0]); v = w[1:] / s if s > 1e-7 else (0, 0, 1)
                    out.append('      %g %.6f %.6f %.6f %.6f' % (round(t[i], 5), *v, an))
                out.append('    endlist')
        out.append('  endnode')
    out.append(f'doneanim {name} {mdl}'); return out
