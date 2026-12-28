#!/usr/bin/env python3
"""mkfx.py OUT: the diving effects' textures and models. All of it is computed here. Their rows: 2da/visualeffects.txt."""
import os, sys
import numpy as np
from PIL import Image
OUT = sys.argv[1] + '/'
rng = np.random.default_rng(7)

def noise(n, cells, seed):
    r = np.random.default_rng(seed); g = r.random((cells, cells))
    x = np.arange(n) * cells / n; i = x.astype(int); f = x - i; f = f * f * (3 - 2 * f); j = (i + 1) % cells
    a = g[np.ix_(i, i)] * (1 - f)[None, :] + g[np.ix_(i, j)] * f[None, :]
    b = g[np.ix_(j, i)] * (1 - f)[None, :] + g[np.ix_(j, j)] * f[None, :]
    return a * (1 - f)[:, None] + b * f[:, None]
def fbm(n, cells, seed, k=5):
    v = np.zeros((n, n)); a = .5; s = 0
    for o in range(k): v += a * noise(n, cells * 2 ** o, seed + o); s += a; a *= .55
    return v / s
def grid(n):
    c = (np.arange(n) + .5) / n * 2 - 1
    return np.meshgrid(c, c)
def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def save(name, frames, rgb=None):
    """2 x 2 frames of alpha (and grey) into one TGA."""
    n = frames[0].shape[0]; A = np.zeros((2 * n, 2 * n)); G = np.ones((2 * n, 2 * n))
    for k, f in enumerate(frames): A[(k // 2) * n:(k // 2 + 1) * n, (k % 2) * n:(k % 2 + 1) * n] = f
    if rgb is not None:
        for k, f in enumerate(rgb): G[(k // 2) * n:(k // 2 + 1) * n, (k % 2) * n:(k % 2 + 1) * n] = f
    c = np.dstack([G, G, G, np.clip(A, 0, 1)])
    Image.fromarray((np.clip(c, 0, 1) * 255 + .5).astype('uint8'), 'RGBA').save(OUT + name + '.tga')

def drops(n, count, seed, lean=0.0):
    """Drops thrown up: many small, few large, drawn out along their way."""
    X, Y = grid(n); a = np.zeros((n, n)); r = np.random.default_rng(seed)
    for _ in range(count):
        d = r.random() ** .7 * .8; t = r.random() * 6.283; x, y = d * np.cos(t), d * np.sin(t)
        s = .014 + .05 * r.random() ** 4; q = 1 + 1.6 * r.random()
        w = np.arctan2(y - .9, x) if lean else r.random() * 6.283
        u = (X - x) * np.cos(w) + (Y - y) * np.sin(w); v = -(X - x) * np.sin(w) + (Y - y) * np.cos(w)
        a = np.maximum(a, step(1.25, .55, np.hypot(u / q, v) / s) * (.55 + .45 * r.random()))
    return a
def sheet(n, seed):
    """A torn sheet of water: thick at its foot, threads and holes higher up."""
    X, Y = grid(n); f = fbm(n, 5, seed); g = fbm(n, 9, seed + 40)
    up = (1 - Y) / 2; wide = .30 + .45 * up
    body = step(1, .45, np.abs(X + .25 * (f - .5)) / wide) * step(1.0, .55, up) * step(0, .12, up)
    return np.maximum(body * step(.30 + .34 * up, .62 + .3 * up, g + .12), .8 * drops(n, 46, seed) * step(1, .6, np.hypot(X, Y)))
def foam(n, seed, ring):
    X, Y = grid(n); r = np.hypot(X, Y) + .22 * (fbm(n, 4, seed) - .5)
    lace = 1 - np.abs(fbm(n, 9, seed + 3, 4) * 2 - 1) * 5.0; fine = 1 - np.abs(fbm(n, 18, seed + 9, 3) * 2 - 1) * 5.0
    m = np.clip(np.maximum(lace, .75 * fine), 0, 1) ** 1.2
    band = step(.95, .62, r) * (step(ring - .2, ring + .12, r) if ring > 0 else 1)
    return band * (.16 * fbm(n, 6, seed + 20) + .95 * m)
def cloud(n, seed):
    X, Y = grid(n); wx = fbm(n, 3, seed + 60) - .5; wy = fbm(n, 3, seed + 70) - .5
    r = np.hypot(X + 1.1 * wx, Y + 1.1 * wy); f = fbm(n, 4, seed)
    return step(.92, .05, r) * step(.95, .8, np.hypot(X, Y)) * (.35 + .9 * step(.30, .72, f)) * .9
def bubble(n, k, seed):
    """k = one bubble, or a few close together: a clear middle, a bright rim, a glint."""
    X, Y = grid(n); a = np.zeros((n, n)); g = np.ones((n, n)); r = np.random.default_rng(seed)
    for i in range(k):
        s = .78 if k == 1 else .18 + .22 * r.random(); x, y = (0, 0) if k == 1 else r.uniform(-.55, .55, 2)
        d = np.hypot((X - x), (Y - y) * 1.12) / s
        rim = step(.55, .93, d) * step(1.04, .95, d); glint = step(.34, .1, np.hypot(X - x + .34 * s, Y - y + .36 * s) / s) + .5 * step(.3, .1, np.hypot(X - x - .3 * s, Y - y - .4 * s) / s)
        lit = .60 + .4 * step(.5, -.8, (Y - y) / s)
        a = np.maximum(a, np.clip(rim * .85 * lit + .10 * (d < 1) + glint, 0, 1))
    return a

os.makedirs(OUT, exist_ok=True)
save('uwf_drop', [drops(128, 60, 1), drops(128, 40, 2), drops(128, 26, 3), drops(128, 80, 4)])
save('uwf_sheet', [sheet(128, 11), sheet(128, 12), sheet(128, 13), sheet(128, 14)])
save('uwf_foam', [foam(128, 21, .0), foam(128, 22, .35), foam(128, 23, .45), foam(128, 24, .0)])
save('uwf_cloud', [cloud(128, 31), cloud(128, 32), cloud(128, 33), cloud(128, 34)])
save('uwf_bub', [bubble(64, 1, 1), bubble(64, 1, 2), bubble(64, 6, 3), bubble(64, 9, 4)])

# --- models ---
WATER = (.86, .94, .96); BUB = (.70, .82, .86); BLOOD = (.60, .07, .06); SILT = (.50, .46, .34)
DEF = dict(deadspace=0, blastRadius=0, blastLength=0, xgrid=2, ygrid=2, spawntype=0, update='Explosion', render='Normal', blend='Normal', texture='uwf_drop',
  twosidedtex=1, loop=0, renderorder=0, p2p=0, p2p_sel=1, affectedByWind=0, m_isTinted=0, bounce=0, random=1, inherit=0, inheritvel=0, inherit_local=0,
  splat=0, inherit_part=0, alphaStart=1, alphaMid=1, alphaEnd=0, colorStart=WATER, colorMid=WATER, colorEnd=WATER, sizeStart=.1, sizeMid=.1, sizeEnd=.1,
  sizeStart_y=0, sizeMid_y=0, sizeEnd_y=0, birthrate=10, lifeExp=1, mass=0, spread=1, particleRot=0, velocity=1, randvel=0, bounce_co=0, blurlength=10, fps=0,
  frameStart=0, frameEnd=3, grav=0, drag=0, threshold=0, combinetime=0, percentStart=0, percentMid=.4, percentEnd=1, lightningDelay=0, lightningRadius=0,
  lightningScale=0, p2p_bezier2=0, p2p_bezier3=0, xsize=0, ysize=0)
def col(c): return dict(colorStart=c, colorMid=c, colorEnd=c)
def val(v): return ' '.join('%g' % x for x in v) if isinstance(v, tuple) else v if isinstance(v, str) else '%g' % v
def model(name, length, *em):
    """em: (position, stop, settings): a Fountain gives birthrate until stop seconds."""
    t = f'#MAXMODEL ASCII\nnewmodel {name}\nsetsupermodel {name} NULL\nclassification EFFECT\nsetanimationscale 1\n#MAXGEOM ASCII\nbeginmodelgeom {name}\nnode dummy {name}\n  parent NULL\nendnode\n'
    for k, (pos, stop, s) in enumerate(em):
        d = dict(DEF, **s)
        t += f'node emitter {name}{k}\n  parent {name}\n  position {val(pos)}\n  orientation 0 0 0 0\n' + ''.join(f'  {a} {val(v)}\n' for a, v in d.items()) + 'endnode\n'
    t += f'endmodelgeom {name}\nnewanim impact {name}\n  length {length}\n  transtime 0\n  animroot {name}\n' + ('  event 0 detonate\n' if any(s.get('update', 'Explosion') != 'Fountain' for _, _, s in em) else '')
    t += f'node dummy {name}\n  parent NULL\nendnode\n'
    for k, (pos, stop, s) in enumerate(em):
        t += f'node emitter {name}{k}\n  parent {name}\n'
        if s.get('update') == 'Fountain': t += f'  birthratekey 3\n    0 {val(s["birthrate"])}\n    {stop} {val(s["birthrate"])}\n    {stop + .01:g} 0\n'
        t += 'endnode\n'
    t += f'doneanim impact {name}\ndonemodel {name}\n'
    open(OUT + name + '.mdl', 'w').write(t)
# Nothing starts at alpha 0: the engine seems to take a start and an end only, and lose the middle.
def E(pos=(0, 0, 0), stop=0, **s): return pos, stop, s
F = 'Fountain'; FLAT = 'Billboard_to_World_Z'

def ripple(radius, length): return E((0, 0, 0), texture='uwf_drop', birthrate=1, lifeExp=.05, velocity=0, alphaStart=0, alphaMid=0, sizeStart=.01, sizeMid=.01, sizeEnd=.01, blastRadius=radius, blastLength=length)
def splash(k, n):
    """Going in, k its size: a torn crown, drops that fall back, foam that spreads and dies, rings in the water itself."""
    return [ripple(6 * k, 2.6),
      E((0, 0, .02), texture='uwf_sheet', birthrate=int(7 * n), lifeExp=.66 * k ** .5, velocity=2.0 * k ** .6, randvel=1.0 * k ** .6, mass=.85, spread=.75, xsize=45 * k, ysize=45 * k,
        sizeStart=.16 * k, sizeMid=.42 * k, sizeEnd=.60 * k, alphaStart=.55, alphaMid=.42, alphaEnd=0, percentMid=.35),
      E((0, 0, .05), birthrate=int(12 * n), lifeExp=.85 * k ** .5, velocity=2.7 * k ** .6, randvel=1.7 * k ** .6, mass=1.0, spread=.95, xsize=40 * k, ysize=40 * k,
        sizeStart=.12 * k, sizeMid=.26 * k, sizeEnd=.40 * k, alphaStart=.8, alphaMid=.65, alphaEnd=0, percentMid=.5),
      E((0, 0, .035), texture='uwf_foam', render=FLAT, birthrate=2, lifeExp=2.6, velocity=0, spread=0, particleRot=0, sizeStart=.35 * k, sizeMid=1.15 * k, sizeEnd=1.75 * k,
        alphaStart=.60, alphaMid=.30, alphaEnd=0, percentMid=.22)]
def bubbles(n, life, rise, spread, size, box, vel, rnd, stop=0, rate=0, alpha=.75):
    s = dict(texture='uwf_bub', lifeExp=life, mass=-rise, spread=spread, velocity=vel, randvel=rnd, xsize=box, ysize=box, sizeStart=size * .7, sizeMid=size, sizeEnd=size * 1.35,
             alphaStart=alpha, alphaMid=alpha * .9, alphaEnd=0, percentMid=.7, **col(BUB))
    return E((0, 0, 0), stop, update=F, birthrate=rate, **s) if rate else E((0, 0, 0), birthrate=n, **s)

# Round a swimmer at the surface, again and again: rings, and a little foam left behind.
model('uwf_wake', 2.0, ripple(3, 1.8), E((0, 0, .03), texture='uwf_foam', render=FLAT, birthrate=1, lifeExp=1.5, velocity=0, spread=0, particleRot=0, sizeStart=.45, sizeMid=.8, sizeEnd=1.2,
  alphaStart=.5, alphaMid=.25, alphaEnd=0, percentMid=.3))
model('uwf_in_s', 3.0, *splash(.8, 1))
model('uwf_in_l', 3.4, *splash(1.45, 1.7))
model('uwf_up', 3.4, ripple(5, 2.4),
  E((0, 0, .05), texture='uwf_sheet', birthrate=6, lifeExp=.5, velocity=1.4, randvel=.8, mass=.85, spread=.9, xsize=50, ysize=50, sizeStart=.2, sizeMid=.42, sizeEnd=.5, alphaStart=.5, alphaMid=.35, alphaEnd=0),
  E((0, 0, .1), birthrate=16, lifeExp=.7, velocity=2.1, randvel=1.4, mass=1.0, spread=1.2, xsize=40, ysize=40, sizeStart=.10, sizeMid=.2, sizeEnd=.3, alphaStart=.8, alphaMid=.65, alphaEnd=0, percentMid=.5),
  E((0, 0, .035), texture='uwf_foam', render=FLAT, birthrate=3, lifeExp=3.0, velocity=.05, spread=1.57, xsize=60, ysize=60, sizeStart=.5, sizeMid=1.0, sizeEnd=1.4, alphaStart=.65, alphaMid=.33, alphaEnd=0, percentMid=.2))
# Breath: a few at a time, wobbling up. The particle shader ends them at the surface.
model('uwf_breath', 9.0, bubbles(0, 7.0, .022, .30, .085, 6, .50, .16, stop=.9, rate=13, alpha=.95), bubbles(0, 7.0, .014, .45, .045, 9, .40, .12, stop=1.3, rate=20, alpha=.9))
model('uwf_trail', 5.0, bubbles(0, 3.6, .012, 1.2, .042, 55, .12, .12, stop=.5, rate=44, alpha=.85), bubbles(0, 3.6, .02, 1.0, .08, 40, .15, .12, stop=.5, rate=10, alpha=.9))
model('uwf_burst', 6.5, bubbles(30, 4.5, .03, 1.9, .09, 35, .40, .45, alpha=.9), bubbles(56, 4.0, .02, 2.4, .045, 45, .32, .40, alpha=.85),
  E((0, 0, 0), texture='uwf_cloud', birthrate=5, lifeExp=1.1, velocity=.3, randvel=.2, mass=-.03, spread=2.4, xsize=35, ysize=35, sizeStart=.25, sizeMid=.55, sizeEnd=.8, alphaStart=.28, alphaMid=.14, alphaEnd=0, percentMid=.25, particleRot=.03, **col(BUB)))
model('uwf_blood', 7.0, E(texture='uwf_cloud', birthrate=12, lifeExp=5.5, velocity=.20, randvel=.18, mass=-.0015, spread=3.0, xsize=80, ysize=80, sizeStart=.30, sizeMid=.9, sizeEnd=1.7, alphaStart=1, alphaMid=.6, alphaEnd=0, particleRot=.015, **col(BLOOD)),
  E(texture='uwf_cloud', birthrate=10, lifeExp=2.8, velocity=.5, randvel=.3, mass=0, spread=3.0, xsize=30, ysize=30, sizeStart=.10, sizeMid=.3, sizeEnd=.6, alphaStart=.9, alphaMid=.6, alphaEnd=0, percentMid=.3, particleRot=.03, **col(BLOOD)))
model('uwf_silt', 5.5, E((0, 0, .1), texture='uwf_cloud', birthrate=10, lifeExp=4.2, velocity=.26, randvel=.2, mass=-.002, spread=1.35, xsize=70, ysize=70, sizeStart=.25, sizeMid=.8, sizeEnd=1.4, alphaStart=.6, alphaMid=.3, alphaEnd=0, particleRot=.012, **col(SILT)))
model('uwf_drip', 2.6, E((0, 0, .1), 1.6, update=F, birthrate=16, lifeExp=.45, velocity=.15, randvel=.15, mass=.9, spread=3, xsize=35, ysize=45, sizeStart=.03, sizeMid=.05, sizeEnd=.06, alphaStart=.7, alphaMid=.6, alphaEnd=0))
