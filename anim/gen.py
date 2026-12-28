#!/usr/bin/env python3
"""Writes the swim supermodels with the underwater set: gen.py OUTDIR [body ...]   (bodies: a_swimm a_swimf_e ...; default all)
Fights, casting and so on are the land animations with the upper body kept and the hips, legs and cloak afloat; the
dv_ set (idle, swim, down, up, dash) and the falls are posed here. pause1, walk and run stay as they are."""
import sys, os
from mdl import *
BODIES = {'a_swimm': 'a_ba', 'a_swimm_a': 'a_ba', 'a_swimm_e': 'a_ba', 'a_swimm_d': 'a_da', 'a_swimm_g': 'a_da', 'a_swimm_o': 'a_da',
          'a_swimf': 'a_fa', 'a_swimf_a': 'a_fa', 'a_swimf_e': 'a_fa', 'a_swimf_g': 'a_fa', 'a_swimf_d': 'a_dfa', 'a_swimf_o': 'a_dfa'}
# These two bodies swam 0.6 to 0.7 m too high, waist out of the water: how far they come down.
DROP = {'a_swimf': .68, 'a_swimm_o': .60}
FPS = 30
S = lambda p: np.sin(p); C = lambda p: np.cos(p); TAU = 2 * np.pi
UPPER = 'neck_g head_g lbicep_g lforearm_g lforearm lhand_g lhand rbicep_g rforearm_g rhand_g rhand'.split()
CLOAK = [('cm', 0.), ('cl', .5), ('cr', -.5)]
ID = np.array([1., 0, 0, 0])

def pulse(t, at, w): return np.exp(-.5 * ((t - at) / w) ** 2)
def legs(ph, thigh=8, knee=38, swing=22, bend=24, foot=-38, spread=7, amp=1.):
    """Slow treading kick at phase ph (radians): thigh flexion, knee bend and toe point in degrees. Both legs, half a turn apart."""
    r = {}
    for s, p, o in (('l', ph, 1), ('r', ph + np.pi, -1)):
        th = thigh + amp * swing * S(p); kn = knee + amp * bend * C(p - .35); fo = foot + amp * 12 * S(p + .9)
        r[s + 'thigh_g'] = mul(ry(o * (spread + amp * 3 * C(p))), rx(th)); r[s + 'shin_g'] = rx(-np.maximum(kn, 3)); r[s + 'foot_g'] = rx(fo)
        r['_' + s] = th
    return r
def pair(thigh, knee, foot, splay, out=(0, 0), shin=(0, 0)):
    """Both legs from (left, right) curves: thigh flexion, knee bend, toes, spread, knee turned out, shin swung out."""
    r = {}
    for i, (q, o) in enumerate((('l', 1), ('r', -1))):
        r[q + 'thigh_g'] = mul(rz(o * np.asarray(out[i], float)), mul(ry(o * np.asarray(splay[i], float)), rx(thigh[i]))); r[q + 'shin_g'] = mul(ry(o * np.asarray(shin[i], float)), rx(-np.maximum(knee[i], 3)))
        r[q + 'foot_g'] = rx(foot[i]); r['_' + q] = np.asarray(thigh[i], float)
    return r
# The kicks, each by its phase p (the blow lands at p = 0), strength m, time from the blow d (or None) in seconds.
def scissor(p, m, d):
    """One hand: long legs crossing fore and aft from the hip."""
    a, b = S(p), S(p + np.pi)
    return pair([13 + 37 * m * a, 13 + 37 * m * b], [16 + 15 * m * C(p), 16 - 15 * m * C(p)], [-46 + 12 * S(p + .9), -46 - 12 * S(p + .9)], [5, 5]), 0 * p
def frog(p, m, d):
    """Two hands: both knees drawn up and out, then the legs thrown apart and closed as the blow lands."""
    f = np.mod(p / TAU, 1.); w = np.where(f < .72, .5 - .5 * np.cos(np.pi * f / .72), .5 + .5 * np.cos(np.pi * (f - .72) / .28)) * m; kick = np.exp(-.5 * ((f - .88) / .07) ** 2) * m
    return pair([2 + 62 * w] * 2, [10 + 92 * w] * 2, [-50 + 42 * w] * 2, [5 + 20 * w + 22 * kick] * 2, [26 * w] * 2), .05 * m * (.5 - w)
def beater(p, m, d):
    """Two weapons: knees up and apart, the shins circling in turn."""
    q = p + np.pi
    return pair([48 + 9 * m * S(p), 48 + 9 * m * S(q)], [66 + 30 * m * C(p), 66 + 30 * m * C(q)], [-22 + 16 * S(p), -22 + 16 * S(q)], [15, 15], [24, 24], [20 * m * S(p), 20 * m * S(q)]), 0 * p
def pedal(p, m, d):
    """Bare hands: high knees in turn, like a boxer's skip."""
    q = p + np.pi
    return pair([30 + 38 * m * S(p), 30 + 38 * m * S(q)], [58 + 34 * m * S(p - .9), 58 + 34 * m * S(q - .9)], [-34 + 14 * S(p), -34 + 14 * S(q)], [7, 7]), 0 * p
def push(p, m, d):
    """Behind a thrust and with a pole: one knee forward, one leg trailing; drawn up before the blow and driven straight out behind it."""
    c = 0 * p if d is None else pulse(d, -.3, .13); e = 0 * p if d is None else np.where(d < .06, pulse(d, .06, .09), pulse(d, .06, .24)); k = 1 - e; w = S(p) * m
    return pair([(36 + 7 * w + 26 * c) * k - 24 * e, (-14 - 7 * w + 58 * c) * k - 12 * e], [(62 + 9 * w + 26 * c) * k + 6 * e, (34 - 10 * w + 52 * c) * k + 8 * e], [-34 - 26 * e + 6 * w, -46 - 14 * e - 6 * w], [7, 6 + 6 * c]), -.03 * c + .03 * e
def hang(p, m, d):
    """Casting: legs long and nearly together, trailing in a slow wave."""
    w, v = S(p) * m, S(p - .9) * m
    return pair([3 + 10 * w, 9 + 6 * w], [20 + 12 * v, 30 + 13 * v], [-54 + 9 * S(p - 1.6), -56 + 9 * S(p - 1.9)], [2.5, 2.5]), .02 * w
def tuck(p, m, d):
    """Dodging: knees snatched up to the chest, then let go."""
    e = pulse(p / TAU, 0, .17) if d is None else pulse(d, 0, .17)
    return pair([10 + 14 * S(p) * (1 - e) + 66 * e, 10 - 14 * S(p) * (1 - e) + 54 * e], [36 + 14 * C(p) * (1 - e) + 62 * e, 36 - 14 * C(p) * (1 - e) + 70 * e], [-40 + 18 * e] * 2, [6 + 6 * e] * 2), .03 * e
KICK = {'1h': scissor, '2h': frog, 'pl': push, '2w': beater, 'nw': pedal}
PERIOD = {scissor: 1.5, frog: 1.5, push: 3., beater: 1., pedal: 1., hang: 3., tuck: 1.}

def cloth(P, ph, lift=14, wave=9, skirt=.6):
    """Cloak and skirt bones: they hang behind, lifted and waving, and the skirt follows the thighs."""
    n = len(ph); P['cloak_g'] = np.tile(ID, (n, 1))
    for c, o in CLOAK:
        for i in range(1, 5): P[f'{c}{i}_g'] = mul(rx(-(lift if i == 1 else lift * .25) - wave * (.5 + .22 * i) * S(ph - .8 * i + o)), rz(3 * S(ph * 1 - i + o)))
    for x in ('cl1_fg', 'cr1_fg', 'cloak_shl', 'cloak_shr'): P[x] = np.tile(ID, (n, 1))
    a, b = P.pop('_l'), P.pop('_r'); P['tf1_g'] = rx(np.maximum(a, b) * skirt); P['tf2_g'] = rx(6 * S(ph - .6)); P['tf3_g01'] = rx(8 * S(ph - 1.4))
    P['fb1_g01'] = rx(np.minimum(a, b) * skirt - 6); P['fb2_g01'] = rx(-5 + 6 * S(ph - .8)); P['fb4_g01'] = rx(-5 + 8 * S(ph - 1.6))

def yaw_tilt(q):
    y = norm(q * np.array([1, 0, 0, 1.])); return y, mul(inv(y), q)

class Body:
    def __init__(s, name):
        s.name, s.src = name, BODIES[name]; s.m = Model(name); g = s.m.geo; s.base = model(s.src)
        s.order = list(g); s.parents = {n: g[n]['parent'] for n in g}; s.parents[name] = None; s.types = {n: 'dummy' for n in g}; s.extra = []
        for n, d in s.base.geo.items():
            p = d['parent']
            if n not in g and p and p in s.parents and p != s.base.name: s.order.append(n); s.parents[n] = p; s.extra.append((n, p, d))
        p = s.m.anims['pause1'].nodes['rootdummy']['pos']; s.x, s.y, s.z = p[0][1:]; s.z -= DROP.get(name, 0); s.out = []; s.made = []
        # Parents come before children in the file.
        kids = {}; [kids.setdefault(s.parents[n], []).append(n) for n in s.order]; o = []
        def walk(n): o.append(n); [walk(c) for c in kids.get(n, [])]
        walk(name); s.order = o
        s.scale = {'a_swimm_a': .65, 'a_swimm_d': .66, 'a_swimm_e': .895, 'a_swimm_g': .62, 'a_swimf_a': .64, 'a_swimf_d': .65, 'a_swimf_e': .894, 'a_swimf_g': .64}.get(name, 1.)
    def add(s, name, length, trans, events, t, pos, P):
        tr = {n: (t, None, q if len(q) == len(t) else np.repeat(q, len(t), 0)) for n, q in P.items() if n in s.parents}
        q = tr['rootdummy'][2]; tr['rootdummy'] = (t, pos, q); s.out.append((s.name, name, length, trans, events, s.order, s.parents, tr, s.types)); s.made.append(name)

    def afloat(s, name, lean=16, torso=6, low=1.0, period=1.35, loop=None, keep=.45, thrust=0., legsrc=0., length=None, arms=0., drag=True, amp=1., hit=None, as_=None, kick=None, recoil=0.):
        """The land animation `name` with floating hips and legs. lean: body tilt forward; torso: how much of it the chest takes;
        thrust: metres of lunge at the hit; legsrc: ('l' or 'r', how much of that land leg stays): the leg that kicks a foe, the
        other tucked; recoil: degrees the body tips back from such a kick; kick: the legs' style; arms: sculling of the free left arm."""
        a = lookup(s.src, name)
        if not a: return
        rest = s.base.geo; L0 = a.length
        if loop is None: loop = L0 > .1 and name.endswith(('readyr', 'readyl', 'lp', 'pause1', 'pause2', 'rdy')) or name.startswith(('pause', 'tlk', 'listen', 'cwalk', 'cturn', 'kneel', 'meditate')) and name != 'pauseturn'
        reps = max(1, round((length or L0) / L0)) if loop else 1; L = L0 * reps
        n = max(4, round(L * FPS)); t = np.linspace(0, L, n + 1); ts = np.where(t >= L, L0 if L0 else 0, np.mod(t, L0)) if loop and reps > 1 else t.copy()
        h = next((e[0] for e in a.events if e[1] == 'hit'), hit)
        if drag and h and not loop:  # water: slow to start, dragging out after the hit; the hit keeps its time
            ts = np.where(t < h, h * (t / h) ** 1.15, h + (L - h) * (1 - np.clip(1 - (t - h) / (L - h), 0, 1) ** 1.25))
        g = lambda nd, w: sample(a, nd, w, ts, ID if w == 'ori' else rest['rootdummy']['pos'][0, 1:])
        R, T, B = g('rootdummy', 'ori'), g('torso_g', 'ori'), g('pelvis_g', 'ori'); p = g('rootdummy', 'pos')
        sig = (1.4 if drag else .8)
        if kick: period = PERIOD[kick]
        k = max(1, round(L / period)); ph = TAU * k * t / L; am = amp * min(1, L / k / .9); slow = TAU * max(1, round(L / 4)) * t / L
        W = smooth(mul(R, T), sig, loop); y, tl = yaw_tilt(smooth(R, sig * 1.5, loop)); H = 0 if not h else pulse(t, h, .14)
        back = pulse(t, h or 0, .22) if recoil else 0.
        root = mul(mul(y, rx(-lean - 6 * H * (thrust > 0) + recoil * back)), mul(slerp(np.tile(ID, (n+1, 1)), tl, .35), ry(2.5 * S(slow) * am)))
        chest = mul(rx(-torso - 7 * H * (thrust > 0)), W) if torso else W
        # The forward tilt is along the body's own heading, not the map's.
        chest = mul(mul(mul(y, rx(-torso - 7 * H * (thrust > 0) + .75 * recoil * back)), inv(y)), W)
        P = {'rootdummy': root, 'torso_g': mul(inv(root), chest)}
        P['pelvis_g'] = mul(slerp(np.tile(ID, (n+1, 1)), smooth(B, sig, loop), .5), ry(2 * S(ph)))
        for u in UPPER: P[u] = smooth(g(u, 'ori'), sig * .7, loop)
        dz = 0.
        if kick: # one stroke lands with the blow; strokes in a blow are full ones however short it is
            lg, dz = kick(ph - (TAU * k * h / L if h else 0), amp if h else min(1, L / k / .9), t - h if h else None)
        else: lg = legs(ph, amp=am * (1 + .35 * np.max(H) if h else am))
        if legsrc:
            q, w = legsrc; w = w(t); o = 'r' if q == 'l' else 'l'; Pn = mul(root, P['pelvis_g'])
            # The other leg is tucked under the body: hanging down it would read as standing on it.
            tr = pair([4 + 62 * w] * 2, [40 + 84 * w] * 2, [-50, -50], [8 + 10 * w] * 2, [14 * w] * 2); lg.update({x: v for x, v in tr.items() if x.lstrip('_')[0] == o})
            tq = mul(inv(Pn), mul(mul(R, g('pelvis_g', 'ori')), g(q + 'thigh_g', 'ori'))); lg[q + 'thigh_g'] = slerp(lg[q + 'thigh_g'], tq, w)
            for b in ('shin_g', 'foot_g'): lg[q + b] = slerp(lg[q + b], g(q + b, 'ori'), w)
        P.update(lg); cloth(P, ph)
        if arms:
            for u, q in zip(('lbicep_g', 'lforearm_g'), s.scull('l', slow * max(1, round(L)))): P[u] = slerp(P[u], q, arms)
        d = np.stack([s.x + keep * (p[:, 0] - p[0, 0]) + .012 * S(slow), s.y + (keep + .3) * (p[:, 1] - p[0, 1]) + thrust * H,
                      s.z + .04 + .5 * np.minimum(p[:, 2] - p[0, 2], .05) + .018 * S(ph * 1.0 + 1) - .018 * np.sin(1) + dz], 1)
        d = smooth(d, sig, loop); d[:, 0] -= 0
        ev = [e for e in a.events if e[1] != 'snd_footstep' and e[1] != 'snd_hitground']
        s.add(as_ or name, round(L, 5), max(a.trans, .25), ev, t, d, P)

    @staticmethod
    def arm(side, up, fore, twist=0, wrist=0):
        """Shoulder and elbow rotations that point the upper arm along `up` and the forearm along `fore` (chest space: x out to
        the arm's own side, y forward, z to the head), the elbow bending the way elbows do."""
        o = -1. if side == 'l' else 1.; m = np.array([o, 1, 1.]); u, f = [np.atleast_2d(np.asarray(v, float)) * m for v in (up, fore)]
        u, f = np.broadcast_arrays(u, f); u = u / np.linalg.norm(u, axis=1, keepdims=True); f = f / np.linalg.norm(f, axis=1, keepdims=True)
        h = np.cross(u, f); l = np.linalg.norm(h, axis=1, keepdims=True); hint = np.cross(u, np.array([0, .8, .6])); hint /= np.maximum(np.linalg.norm(hint, axis=1, keepdims=True), 1e-6)
        w = np.clip(l / .25, 0, 1); h = h / np.maximum(l, 1e-6) * w + hint * (1 - w); h -= u * (h * u).sum(1, keepdims=True); h /= np.linalg.norm(h, axis=1, keepdims=True)
        M = np.stack([h, np.cross(-u, h), -u], -1)  # columns: where x, y, z go
        q = matq(M); b = np.degrees(np.arccos(np.clip((u * f).sum(1), -1, 1)))
        return q, rx(b), mul(rz(o * np.asarray(twist, float)), rx(wrist))
    def scull(s, side, ph, wide=1.):
        """Arm out to the side, hand sweeping to and fro just under the surface."""
        a = 16 * S(ph); f = np.radians(38 + 24 * S(ph - .5)); n = len(ph)
        up = np.stack([np.full(n, .62 * wide), .32 + .12 * S(ph), np.full(n, -.72)], 1); fo = np.stack([np.cos(f), np.sin(f), -.12 + .14 * S(2 * ph)], 1)
        return s.arm(side, up, fo)[:2]
    def posed(s, name, L, trans, root, pos, torso, neck, head, larm, rarm, lg, cl, ev=(), blade=0):
        # blade: how far a held weapon is laid along the arm in the grip, the hand itself unmoved.
        n = max(4, round(L * FPS)); t = np.linspace(0, L, len(root)); P = {'rootdummy': root, 'torso_g': torso, 'neck_g': neck, 'head_g': head}
        for q, a in (('l', larm), ('r', rarm)):
            P[q + 'bicep_g'], P[q + 'forearm_g'], P[q + 'hand_g'] = a; P[q + 'hand'] = rx(-blade)
        P['lforearm'] = ID[None]; P['pelvis_g'] = lg.pop('pelvis_g', ID[None]); P.update(lg); cloth(P, *cl)
        s.add(name, L, trans, list(ev), t, np.stack([np.broadcast_to(np.asarray(c, float), t.shape) for c in pos], 1), P)

def matq(M):
    m = M; w = np.sqrt(np.maximum(0, 1 + m[:, 0, 0] + m[:, 1, 1] + m[:, 2, 2])) / 2; x = np.sqrt(np.maximum(0, 1 + m[:, 0, 0] - m[:, 1, 1] - m[:, 2, 2])) / 2
    y = np.sqrt(np.maximum(0, 1 - m[:, 0, 0] + m[:, 1, 1] - m[:, 2, 2])) / 2; z = np.sqrt(np.maximum(0, 1 - m[:, 0, 0] - m[:, 1, 1] + m[:, 2, 2])) / 2
    q = np.stack([w, x, y, z], 1); k = q.argmax(1); r = np.zeros_like(q); g = lambda a, b: m[:, a, b]
    c = [np.stack([4*w*w, g(2,1)-g(1,2), g(0,2)-g(2,0), g(1,0)-g(0,1)], 1), np.stack([g(2,1)-g(1,2), 4*x*x, g(0,1)+g(1,0), g(0,2)+g(2,0)], 1),
         np.stack([g(0,2)-g(2,0), g(0,1)+g(1,0), 4*y*y, g(1,2)+g(2,1)], 1), np.stack([g(1,0)-g(0,1), g(0,2)+g(2,0), g(1,2)+g(2,1), 4*z*z], 1)]
    for i in range(4): r[k == i] = c[i][k == i]
    r = norm(r)
    for i in range(1, len(r)):
        if (r[i] * r[i-1]).sum() < 0: r[i] *= -1
    return r
def track(ph, keys):
    """Smooth closed path through keys [(phase 0..1, x, y, z)], periodic cubic."""
    k = np.array(keys, float); T, V = k[:, 0], k[:, 1:]; n = len(T); u = np.mod(ph / TAU, 1.); T2 = np.concatenate([T[-2:] - 1, T, T[:3] + 1]); V2 = np.concatenate([V[-2:], V, V[:3]])
    M = np.gradient(V2, T2, axis=0); j = np.clip(np.searchsorted(T2, u, 'right') - 1, 0, len(T2) - 2); h = (T2[j+1] - T2[j])[:, None]; f = ((u - T2[j])[:, None]) / h
    return (2*f**3-3*f**2+1)*V2[j] + (f**3-2*f**2+f)*h*M[j] + (-2*f**3+3*f**2)*V2[j+1] + (f**3-f**2)*h*M[j+1]
def flutter(ph, amp=1., thigh=3, knee=15):
    """Prone kick from the hip: thighs +-amp, knee soft on the way down, toes pointed."""
    r = {}
    for q, p, o in (('l', ph, 1), ('r', ph + np.pi, -1)):
        th = thigh + 17 * amp * S(p); r[q + 'thigh_g'] = mul(ry(o * 3), rx(th)); r[q + 'shin_g'] = rx(-np.maximum(knee + 17 * amp * S(p - 1.25), 2)); r[q + 'foot_g'] = rx(-58 + 14 * amp * S(p - 2.1)); r['_' + q] = th
    return r

def dive_set(b):
    x, y, z = b.x, b.y, b.z; N = lambda L: np.linspace(0, 1, round(L * FPS) + 1)
    # Upright, treading: slow kick, hands sculling, the body bobbing and turning a little.
    L = 4.; u = N(L); a = TAU * u; k = 3 * a; arms = 2 * a
    sc = [b.scull(q, arms + o, 1.05) for q, o in (('l', 0), ('r', .35))]
    b.posed('dv_idle', L, .6, mul(rx(-9 + 2 * S(a)), ry(2.5 * S(a + .6))), (x + .015 * S(a), y, z + .03 + .03 * S(2 * a - .8)), mul(rx(2 + 2.5 * S(2 * a)), rz(4 * S(a))), rx(2 - 2 * S(2 * a)), mul(rx(5), rz(-5 * S(a))),
            (*sc[0], mul(rz(40), rx(8 * S(arms - .8)))), (*sc[1], mul(rz(-40), rx(8 * S(arms - .5)))), legs(k, thigh=16, knee=44, swing=20, bend=26), (a, 12, 9), blade=25)
    # Level breast stroke over a steady kick. Arms: stretched ahead, sweep out and back, hands in under the chest, reach.
    UP = [(0, .16, .16, .97), (.18, .2, .14, .96), (.36, .74, .22, .62), (.52, .86, .3, .08), (.64, .62, .42, -.4), (.76, .36, .62, .02), (.88, .2, .4, .8)]
    FO = [(0, -.04, .06, .99), (.18, .1, .1, .98), (.36, .62, .5, .6), (.52, .3, .92, .1), (.64, -.3, .82, .42), (.76, -.22, .4, .88), (.88, -.1, .14, .98)]
    L = 2.6; u = N(L); a = TAU * u; pull = pulse(np.mod(u + .5, 1), 1., .12) + pulse(np.mod(u + .5, 1), 0., .12)
    ar = {q: b.arm(q, track(a, UP), track(a, FO), 30, 6 * S(a)) for q in 'lr'}
    b.posed('dv_swim', L, .45, mul(rx(-84 + 5 * S(a - 2.4)), ry(0 * a)), (x, y + .05 * S(a - 2.6), z + .1 + .025 * S(a - 2.)), rx(3 + 6 * S(a - 2.4)), rx(14 + 5 * S(a - 2.4)), rx(26 + 7 * S(a - 2.4)), ar['l'], ar['r'],
            {**flutter(3 * a, .8), 'pelvis_g': rx(-3 - 3 * S(a - 2.4))}, (2 * a, 6, 7, .4), blade=58)
    # Head first: one arm ahead, the weapon arm along the side, long strong kicks and a slow roll with them.
    L = 1.8; u = N(L); a = TAU * u; k = 2 * a
    b.posed('dv_down', L, .45, mul(rx(-90 + 2 * S(k)), rz(0 * a)), (x, y + .02 * S(k), z + .1), mul(rx(2 - 3 * S(k)), rz(9 * S(a))), rx(8), mul(rx(12), rz(-8 * S(a))),
            b.arm('l', np.stack([.1 + .03 * S(a), .2 + .04 * S(k), .97 + 0 * a], 1), np.stack([-.1 + 0 * a, .1 + .05 * S(k - .5), .99 + 0 * a], 1), 30, 0),
            b.arm('r', np.stack([.3 + .04 * S(a), .02 + .05 * S(k), -.95 + 0 * a], 1), np.stack([.02 + 0 * a, .22 + .05 * S(k - .6), -.97 + 0 * a], 1), 0, 0),
            {**flutter(k, 1.35, knee=20), 'pelvis_g': mul(rx(-2 + 3 * S(k)), rz(-7 * S(a)))}, (k, 4, 8, .4), blade=62)
    # Up: both arms sweep from overhead out and down to the thighs, then slip back up past the chest.
    UP = [(0, .2, .12, .97), (.16, .7, .1, .7), (.34, .97, .1, -.05), (.5, .5, .06, -.86), (.62, .34, .1, -.93), (.76, .42, .56, -.7), (.88, .3, .72, .5)]
    FO = [(0, .02, .08, .99), (.16, .7, .3, .65), (.34, .82, .45, -.3), (.5, .1, .28, -.95), (.62, .0, .2, -.98), (.76, -.42, .55, .72), (.88, -.12, .3, .95)]
    L = 2.2; u = N(L); a = TAU * u; k = 3 * a
    ar = {q: b.arm(q, track(a, UP), track(a, FO), 20, 5 * S(a)) for q in 'lr'}
    b.posed('dv_up', L, .45, rx(-88 + 4 * S(a - 1.6)), (x, y + .06 * S(a - 2.2), z + .1), rx(3 + 5 * S(a - 1.6)), rx(10), rx(20 + 5 * S(a - 1.6)), ar['l'], ar['r'], {**flutter(k, 1.15), 'pelvis_g': rx(-2 - 2 * S(a - 1.6))}, (k, 4, 8, .4), blade=50)
    # Dash: arms locked ahead, the whole body a wave from the chest to the feet, legs together.
    L = .9; u = N(L); a = TAU * u; lg = {}; w = lambda d, p: d * S(a - p)
    for q, o in (('l', 1), ('r', -1)):
        lg[q + 'thigh_g'] = mul(ry(-o * 2), rx(6 + w(17, 1.9))); lg[q + 'shin_g'] = rx(-np.maximum(20 + w(20, 3.0), 2)); lg[q + 'foot_g'] = rx(-60 + w(16, 3.9)); lg['_' + q] = 6 + w(17, 1.9)
    ar = {q: b.arm(q, np.stack([-.02 + 0 * a, .1 + w(.1, -.4), .99 + 0 * a], 1), np.stack([-.2 + 0 * a, .02 + w(.08, 0), .98 + 0 * a], 1), 35, 0) for q in 'lr'}
    b.posed('dv_dash', L, .3, rx(-90 + w(9, .9)), (x, y, z + .1 + w(.045, 1.2)), rx(w(11, 0)), rx(4 - w(5, .2)), rx(4 - w(6, .2)), ar['l'], ar['r'], {**lg, 'pelvis_g': rx(w(12, 1.7))}, (a, 2, 9, .5), blade=65)

def limp(b, name, L, trans, frm, to, ev=(), seconds=None, sway=1., fall=0., spin=0., ease=1., flat=0.):
    """The body going from one looseness (0 fighting, 1 limp on its back) to another; fall: metres it sinks on the way; flat: degrees further back it ends, to lie on the ground."""
    n = max(5, round(L * FPS / (1 if L < 6 else 6)) + 1); u = np.linspace(0, 1, n); t = u * L; e = 1 - (1 - np.clip(t / (seconds or L), 0, 1)) ** (1 + ease); k = frm + (to - frm) * e
    cyc = max(1, round(L / 4.)); a = TAU * cyc * u if L >= .9 else 0 * u; w = sway * (S(a)) * (k if L > 1.01 else (.5 if frm == to else 0))
    lie = lambda up, dn: up + (dn - up) * k
    g = np.array; mix = lambda p, q: g(p, float)[None] * (1 - k[:, None]) + g(q, float)[None] * k[:, None]
    b.posed(name, L, trans, mul(rx(lie(-14, 62) + flat * e + 4 * w * (1 - .8 * e * (flat > 0))), mul(ry(lie(0, 9) + 4 * w), rz(spin * k))), (b.x, b.y - .22 * k, b.z + .04 + .05 * w * (1 - .9 * e * (flat > 0)) - fall * e), mul(rx(lie(-4, 10) + 2 * w), rz(5 * w)), rx(lie(4, 12)), mul(rx(lie(4, 20) + 4 * w), rz(lie(0, 14) + 5 * w)),
        b.arm('l', mix((.35, .5, -.8), (.88, .3, .38)) + g([0, .1, .1]) * w[:, None], mix((-.1, .95, .2), (.6, .55, .58)) + g([0, .12, .1]) * w[:, None], 0, lie(0, -28)),
        b.arm('r', mix((.35, .4, -.85), (.9, .22, -.34)) + g([0, -.1, .1]) * w[:, None], mix((-.1, .95, .1), (.5, .85, -.05)) + g([0, -.1, .1]) * w[:, None], 0, lie(0, -28)),
        {'lthigh_g': mul(ry(lie(7, 13)), rx(lie(8, 34) + 5 * w)), 'rthigh_g': mul(ry(lie(-7, -10)), rx(lie(20, 20) - 5 * w)), 'lshin_g': rx(-lie(38, 46) + 5 * w), 'rshin_g': rx(-lie(38, 30) - 5 * w),
         'lfoot_g': rx(-40), 'rfoot_g': rx(-44), '_l': lie(8, 34), '_r': lie(20, 20)}, (a, 10 - (12 * e if flat else 0), 8 * (1 - (.85 * e if flat else 0)), .7), ev, blade=lie(10, 50))

READY = '1h 2h pl 2w nw'.split()
def step(b, name, tilt, thigh, knee, side=0., scull=.6, foot=-55):
    """A combat step as one short glide: the ready guard above, the body tipped the way it goes, the legs trailing, a hand sculling."""
    a = lookup(b.src, name)
    if not a: return
    n = 30; t = np.linspace(0, 1., n + 1); p = TAU * t; one = np.ones(n + 1); W = mul(sample(a, 'rootdummy', 'ori', one * 0, ID), sample(a, 'torso_g', 'ori', one * 0, ID)); y, _ = yaw_tilt(W)
    root = mul(y, mul(ry(side), rx(-tilt + 3 * S(p)))); P = {'rootdummy': root, 'torso_g': mul(inv(root), mul(mul(mul(y, mul(ry(side * .35), rx(-6 - tilt * .3))), inv(y)), W)), 'pelvis_g': np.tile(ID, (n + 1, 1))}
    for u in UPPER: P[u] = sample(a, u, 'ori', one * 0, ID)
    for u, q in zip(('lbicep_g', 'lforearm_g'), b.scull('l', p)): P[u] = slerp(P[u], q, scull)
    P.update(pair([thigh[0] + 9 * S(p), thigh[1] - 9 * S(p)], [knee[0] + 12 * C(p), knee[1] - 12 * C(p)], [foot + 9 * S(p - 1), foot - 9 * S(p - 1)], [6, 6])); cloth(P, p, 18)
    b.add(name, 1., .25, [], t, np.stack([b.x + 0 * t, b.y + .025 * S(p), b.z + .05 + .015 * S(p + 1)], 1), P)

READY = '1h 2h pl 2w nw'.split()
def fights(b):
    for w in READY:
        for r in 'rl': b.afloat(f'{w}ready{r}', length=3, arms=.35 if w == '1h' else 0, kick=KICK[w])
        for m in ('slashl', 'slashr', 'slasho', 'closel', 'closeh', 'stab', 'reach'):
            b.afloat(w + m, thrust={'stab': .2, 'reach': .26, 'closeh': .1, 'closel': .1}.get(m, .07), arms=.15 if w == '1h' else 0, kick=push if m in ('stab', 'reach') else KICK[w])
        for r in 'lr': b.afloat(f'{w}parry{r}', kick=KICK[w], amp=.7)
    for k, q in (('nwkickl', 'r'), ('nwkickr', 'l'), ('nwkicks', 'l')): b.afloat(k, thrust=.1, legsrc=(q, lambda t: np.clip(1.25 * np.exp(-.5 * ((t - .5) / .2) ** 4), 0, 1)), lean=10, recoil=34)
    for n in ('dodges', 'dodgelr'): b.afloat(n, keep=.8, kick=tuck, hit=.45)
    for n in ('shieldl', 'damages', 'damagel', 'damager', 'damageb', 'taunt', 'throwr'): b.afloat(n, keep=.8)
    for n in ('bowrdy', 'xbowrdy', 'bowshot', 'xbowshot'): b.afloat(n, keep=.8, kick=hang)
    step(b, 'cwalkf', 34, (-12, -12), (22, 22)); step(b, 'cwalkb', -20, (50, 38), (30, 48), foot=-48)
    step(b, 'cwalkl', 14, (0, 0), (30, 30), side=-24); step(b, 'cwalkr', 14, (0, 0), (30, 30), side=24); step(b, 'cturnr', 12, (22, 22), (60, 60), scull=1.)
    b.afloat('whirlwind', keep=.3, period=1.)
    for n in ('conjure1', 'conjure2', 'castoutlp', 'castselflp', 'castuplp', 'castarealp', 'castpointlp'): b.afloat(n, length=3, loop=True, drag=False, lean=10, torso=2, kick=hang)
    for n in ('castout', 'castself', 'castup', 'castarea', 'castpoint'): b.afloat(n, lean=10, torso=2, drag=False, kick=hang)
    b.afloat('spasm', keep=.6, loop=True, length=2)
    for n in 'pause2 pausesh pausebrd pausetrd pausepsn listen salute bow drink read tlknorm tlkplead tlkforce tlklaugh greeting victorymg victoryth victoryfr lookfar steal getlow getmid getlowlp getmidlp'.split():
        b.afloat(n, lean=8, torso=1, drag=False)
def falls(b):
    # The long sink is the code's; this only lays the body flat where its feet were, hips 0.3 m up whatever its size.
    # Knocked down and dead look the same from in front and behind: the water turns everyone on their back.
    for d in ('bck', 'fnt'):
        limp(b, f'kd{d}', 1., .2, 0, .8, fall=.1); limp(b, f'kd{d}ps', 4., .5, .8, .8, fall=0)
        limp(b, f'kd{d}dmg', 1 / 3, .15, .7, .8); limp(b, f'kd{d}die', 1., .25, .8, 1.); limp(b, f'gutokd{d[0]}', 1., .25, .8, 0.); limp(b, f'gustand{d[0]}', 1., .25, .5, 0.)
        limp(b, f'dead{d}', 180., .8, 1., 1., seconds=12., fall=b.z + .04 - (.3 if b.scale > .8 else .25) / b.scale, ease=.6, flat=20)

def lower(text, by):
    """An old animation's lines with the hips `by` metres lower."""
    if not by: return text
    r, node, inpos = [], '', False
    for l in text:
        t = l.split(); k = t[0].lower() if t else ''
        if k == 'node': node = t[2].lower()
        if inpos and k != 'endlist' and node == 'rootdummy': l = f'{t[0]} {t[1]} {t[2]} {float(t[3]) - by:.6g}'
        if k == 'positionkey': inpos = True
        if k in ('endlist', 'orientationkey'): inpos = False
        r.append(l)
    return r

def build(name, out):
    b = Body(name); dive_set(b); fights(b); falls(b)
    L = [f'# {name}: the swim body, with its fights, casting, falls and dv_ set made by anim/gen.py from Quevy swim animations', f'newmodel {name}', f'setsupermodel {name} NULL', 'classification Character', 'setanimationscale 1.0', f'beginmodelgeom {name}'] + b.m.geotext
    for n, p, d in b.extra:
        L += [f'node dummy {n}', f'  parent {p}'] + ([ '  position %g %g %g' % tuple(d['pos'][0, 1:])] if d['pos'] is not None else []) + ['endnode']
    L.append(f'endmodelgeom {name}')
    for a in ('pause1', 'walk', 'run'): L += lower(b.m.anims[a].text, DROP.get(name, 0))
    open(f'{out}/{name}.mdl', 'w', newline='\n').write('\n'.join(L + [l for j in b.out for l in write_anim(*j)] + [f'donemodel {name}', '']))
    return name, len(b.made), b.made
if __name__ == '__main__':
    out = sys.argv[1]; os.makedirs(out, exist_ok=True); todo = sys.argv[2:] or list(BODIES)
    from concurrent.futures import ProcessPoolExecutor
    with ProcessPoolExecutor(min(12, len(todo))) as ex:
        for n, c, m in ex.map(build, todo, [out] * len(todo)): print(n, c, 'animations')
