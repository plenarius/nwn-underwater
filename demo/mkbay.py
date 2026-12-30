#!/usr/bin/env python3
"""mkbay.py OUT: the demo's bay as an ordinary area, before anyone can dive in it: a small tileset (one tile a place), the area with
its garden, and the module's own files. tools/swimfloor.py then does to it what it does to your areas. The textures are the game's."""
import math, os, random, sys
import numpy as np
here = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, here + '/../tools')
import uwlib
from uwlib import num, noise
OUT = sys.argv[1]; os.makedirs(OUT, exist_ok=True); R = uwlib.Resources(os.environ['NWN_ROOT'])
W, H, SET, AREA, WADE = 8, 10, 'uw_beach', 'uw_bay', -0.9      # tiles; the water's surface is at 0; deeper than WADE is deep water

# --- the ground: one function of the place ---------------------------------------------------------------------------
def ease(x, a, b): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def shore(x): return 24 + 2.5 * np.sin(x / 11) + 1.5 * np.sin(x / 5 + 1)
MOUNDS = [(20, 60, 3.6, 4.0), (61, 74, 4.8, 5.5), (64, 48, 2.6, 3.4), (28, 84, 3.8, 4.5), (13, 73, 3.0, 3.2)]           # x, y, height, radius
def rock(x, y):
    """How much a place is rock, 0 to 1: the two headlands and the mounds on the bed."""
    e = noise(x, y, 6, 3) * 7 + noise(x, y, 2.4, 4) * 2; k = np.maximum(ease(9 + e - x, 0, 6), ease(x - 71 + e, 0, 6)) * (1 - ease(y + e, 44, 58))
    for a, b, h, r in MOUNDS: k = np.maximum(k, ease(r * 1.25 + e * .25 - np.hypot(x - a, y - b), 0, r * .7))
    return k
# Two tongues of rock to leap from, reached from the beach: x of the middle, height of the top. Half the width, and where they end.
# The ends lie on lines that the drawn ground and the walkmesh share, or feet would be off the ground there.
LEDGES, WIDE, END = [(52.5, 5.0), (30.0, 1.3)], 2.5, 40.0
def ledges(x, y, h):
    """The tongues over the ground's height h: the height with them, whether a place is their top, and whether it is their rock.
    They reach the ground two metres out: a foot on the lines of the drawn ground is straight, any other a saw's edge."""
    z, top, stone = h, np.zeros(x.shape, bool), np.zeros(x.shape, bool)
    for a, t in LEDGES:
        crest = 1 + (t - 1) * np.clip((y - 10) / 22, 0, 1); side = np.maximum(np.abs(x - a) - WIDE, 0); on = (side < .01) & (y > 9.9) & (y < END + .01)
        out = np.maximum(side / 2, y - END); slope = h + (crest - h) * np.clip(1 - out, 0, 1) + noise(x, y, 2.2, 9) * .5 * (out < .9)
        up = np.where(on, crest, np.where((y > 9.9) & (out < .99), slope, -99)); z = np.maximum(z, up); top |= on; stone |= up > h + .05
    return z, top, stone
def land(x, y):
    x, y = np.asarray(x, float), np.asarray(y, float); d = y - shore(x)
    h = np.where(d < 0, 2.2 * (1 - np.exp(d * .055)) + noise(x, y, 9, 1) * .5 * ease(-d, 1, 8),
                 -.085 * d - 3.9 * ease(d, 6, 24) - 2.6 * ease(d, 24, 46) + .055 * np.minimum(d, 40) * (d > 0) - .03 * np.maximum(d - 40, 0) * (d < 90))
    h += (noise(x, y, 8, 2) * .9 + noise(x, y, 3, 5) * .22) * ease(d, 6, 20)
    e = noise(x, y, 6, 3) * 7 + noise(x, y, 2.4, 4) * 2; k = np.maximum(ease(9 + e - x, 0, 6), ease(x - 71 + e, 0, 6)) * (1 - ease(y + e, 44, 58))
    rough = noise(x, y, 4, 7) * 1.8 + noise(x, y, 1.7, 8) * .8; h = h * (1 - k) + (3.4 + rough * 1.3) * k + np.minimum(h, 0) * k * .35
    for a, b, t, r in MOUNDS: h += t * ease(r * 1.25 + e * .25 - np.hypot(x - a, y - b), 0, r) * (1 + rough * .18)
    return h
def ground(x, y): x, y = np.asarray(x, float), np.asarray(y, float); return ledges(x, y, land(x, y))[0]
def bed(x, y): return float(ground(x, y))

# --- the tiles -------------------------------------------------------------------------------------------------------
SAND, FLOOR, ROCK, SEA, SHORE = 'ttz01_sand01', 'trs02_sand01', 'tts02_rock03', 'ttr01_water01', 'uw_shore'; TOP, BOTTOM = 1.0, -2.8
OUTSIDE = [1, 3, 7, 15, 30, 55]                                # what the edge tiles show beyond the area, metres out
def lines(k, n):
    a = [k * 10 + i for i in range(11)]; return ([-o for o in OUTSIDE[::-1]] if k == 0 else []) + a + ([n * 10 + o for o in OUTSIDE] if k == n - 1 else [])
def mesh(name, model, tex, V, N, T, F, extra=()):
    use, F = np.unique(F, return_inverse=True); F = F.reshape(-1, 3)
    L = [f'node trimesh {name}', f'  parent {model}', '  position 0 0 0', '  orientation 0 0 0 0', '  ambient 1 1 1', '  diffuse 1 1 1', '  specular 0 0 0', '  shininess 1', '  render 1', '  shadow 0', f'  bitmap {tex}', *extra]
    for k, A in (('verts', V), ('normals', N), ('tverts', T)): L += [f'  {k} {len(use)}'] + ['    ' + ' '.join(num(float(c)) for c in r) for r in A[use]]
    return L + [f'  faces {len(F)}'] + [f'    {a} {b} {c} 1 {a} {b} {c} 0' for a, b, c in F] + ['endnode']
def tile(i, j):
    name = f'{SET}_{i}{j}'; X, Y = np.meshgrid(lines(i, W), lines(j, H)); X, Y = X.ravel().astype(float), Y.ravel().astype(float); Z = ground(X, Y); nx = len(lines(i, W)); ny = len(X) // nx
    e = .5; g = np.stack([-(ground(X+e, Y) - ground(X-e, Y)) / (2*e), -(ground(X, Y+e) - ground(X, Y-e)) / (2*e), np.ones(len(X))], 1); N = g / np.linalg.norm(g, axis=1)[:, None]
    c = np.array([i * 10 + 5, j * 10 + 5, 0]); V = np.stack([X, Y, Z], 1) - c
    q = np.arange(len(X)).reshape(ny, nx); a, b, d, f = q[:-1, :-1].ravel(), q[:-1, 1:].ravel(), q[1:, 1:].ravel(), q[1:, :-1].ravel()
    turn = np.abs(Z[a] - Z[d]) > np.abs(Z[b] - Z[f]); F = np.where(np.repeat(turn, 2)[:, None], np.stack([np.stack([a, b, f], 1), np.stack([b, d, f], 1)], 1).reshape(-1, 3), np.stack([np.stack([a, b, d], 1), np.stack([a, d, f], 1)], 1).reshape(-1, 3))
    on = ledges(X, Y, land(X, Y))[2]
    mid = lambda A: A[F].mean(1); k = np.maximum(rock(mid(X), mid(Y)), np.repeat(on[a] | on[b] | on[d] | on[f], 2)); kind = np.where(k > .45, 2, np.where(mid(Z) < BOTTOM + .5, 1, np.where(mid(Z) < TOP - .3, 3, 0)))
    T = np.stack([X / 5, Y / 5, X * 0], 1); TS = np.stack([X / 5, (Z - BOTTOM) / (TOP - BOTTOM), X * 0], 1); TR = np.stack([(X + Z * .6) / 6, (Y + Z) / 6, X * 0], 1)
    L = [f'newmodel {name}', f'setsupermodel {name} NULL', 'classification TILE', 'setanimationscale 1', f'beginmodelgeom {name}', f'node dummy {name}', '  parent NULL', 'endnode']
    for n, (part, tex, t) in enumerate((('sand', SAND, T), ('floor', FLOOR, T), ('rock', ROCK, TR), ('shore', SHORE, TS))):
        if (kind == n).any(): L += mesh(f'{name}_{part}', name, tex, V, N, t, F[kind == n])
    if (Z < 0).any():
        x = sorted({*lines(i, W)[::1]}); X2, Y2 = np.meshgrid([v for v in x if v % 2 == 0 or v < 0 or v > W * 10 or v in (x[0], x[-1])], [v for v in lines(j, H) if v % 2 == 0 or v < 0 or v > H * 10]); n2 = X2.shape
        P = np.stack([X2.ravel(), Y2.ravel(), X2.ravel() * 0.0], 1); q = np.arange(len(P)).reshape(n2); a, b, d, f = q[:-1, :-1].ravel(), q[:-1, 1:].ravel(), q[1:, 1:].ravel(), q[1:, :-1].ravel()
        G = np.stack([np.stack([a, b, d], 1), np.stack([a, d, f], 1)], 1).reshape(-1, 3); wet = (ground(P[:, 0], P[:, 1]) < .5); G = G[wet[G].any(1)]
        L += mesh(f'{name}_water', name, SEA, P - c, P * 0 + [0, 0, 1], P / 3.333, G, ('  transparencyhint 1', '  rotatetexture 1'))
    # The ground to walk on: sand, wet sand, deep water nobody walks in, rock nobody climbs.
    X, Y = np.meshgrid(np.arange(9) * 1.25 + i * 10, np.arange(9) * 1.25 + j * 10); X, Y = X.ravel(), Y.ravel(); Z = ground(X, Y); WV = np.stack([X, Y, Z], 1) - c; WF, M = [], []
    for y in range(8):
        for x in range(8):
            q = y * 9 + x
            for t in ((q, q+1, q+10), (q, q+10, q+9)):
                z, i3 = Z[list(t)], list(t); k = float(rock(X[i3].mean(), Y[i3].mean())); _, top, up = ledges(X[i3], Y[i3], land(X[i3], Y[i3])); WF.append(t)
                side = not top.all() and up.any() and (Y[i3].max() > 22 or np.ptp(z) > .8) # nobody climbs their sides
                M.append(4 if top.all() else 7 if side and z.max() > WADE + .15 else 17 if z.max() < WADE + .15 else 7 if k > .45 else 6 if z.min() < 0 else 20)
    node = uwlib.walk_node(f'{name}_wg', name, WV, WF, M)
    open(f'{OUT}/{name}.mdl', 'w').write('\n'.join(L + node + [f'endmodelgeom {name}', f'donemodel {name}', '']))
    open(f'{OUT}/{name}.wok', 'w').write('\n'.join(['#MAXWALKMESH ASCII', f'beginwalkmeshgeom {name}', *node, f'endwalkmeshgeom {name}', '']))
# The shore's texture, its height in the picture the height of the ground: dry sand darkens to wet and then to the sea bed's, without a seam.
def look(t): a = uwlib.image(R.path(t + '.dds') or R.path(t + '.tga'))[..., :3].astype(float); k = max(1, a.shape[0] // 256); return a[::k, ::k]
a, b = (np.tile(look(t), (8, 1, 1))[:2048] for t in (SAND, FLOOR)); z = np.linspace(TOP, BOTTOM, 2048)[:, None, None]; wet = ease(-z, -.25, .5); mix = ease(-z, .4, 2.2)
uwlib.save_tga(np.dstack([a * (1 - .32 * wet) * (1 - mix) + b * mix, np.full((2048, 256), 255)]), f'{OUT}/{SHORE}.tga')
for j in range(H):
    for i in range(W): tile(i, j)
S = ['[GENERAL]', f'Name={SET}', 'Type=SET', 'Version=V1.0', 'Interior=0', 'HasHeightTransition=0', 'EnvMap=ttr01__ref01', 'Transition=5', 'DisplayName=-1', 'UnlocalizedName=Underwater demo beach', 'Border=Sea', 'Default=Sea', 'Floor=Sea', '',
     '[GRASS]', 'Grass=0', '', '[TERRAIN TYPES]', 'Count=1', '', '[TERRAIN0]', 'Name=Sea', 'StrRef=-1', '', '[CROSSER TYPES]', 'Count=0', '', '[PRIMARY RULES]', 'Count=0', '', '[SECONDARY RULES]', 'Count=0', '', '[TILES]', f'Count={W * H}', '']
for j in range(H):
    for i in range(W):
        S += [f'[TILE{j * W + i}]', f'Model={SET}_{i}{j}', 'WalkMesh=msb01', 'TopLeft=Sea', 'TopLeftHeight=0', 'TopRight=Sea', 'TopRightHeight=0', 'BottomLeft=Sea', 'BottomLeftHeight=0', 'BottomRight=Sea', 'BottomRightHeight=0', 'Top=', 'Right=', 'Bottom=', 'Left=',
              'MainLight1=0', 'MainLight2=0', 'SourceLight1=0', 'SourceLight2=0', 'AnimLoop1=0', 'AnimLoop2=0', 'AnimLoop3=0', 'Doors=0', 'Sounds=0', 'PathNode=A', 'Orientation=0', 'ImageMap2D=', '']
S += ['[GROUPS]', 'Count=0', '']; open(f'{OUT}/{SET}.set', 'w', newline='').write('\r\n'.join(S)); open(f'{OUT}/{SET}_edge.2da', 'w').write('2DA V2.0\n\n Corner1 Edge Corner2 Height Model\n')

# --- the area --------------------------------------------------------------------------------------------------------
def f(t, v): return {'type': t, 'value': v}
def text(s): return f('cexolocstring', {'0': s})
def gff(kind, name, d): d['__data_type'] = kind; uwlib.put_gff(d, f'{OUT}/{name}')
tiles = [{'__struct_id': 1, 'Tile_ID': f('int', n), 'Tile_Orientation': f('int', 0), 'Tile_Height': f('int', 0), **{k: f('byte', 0) for k in ('Tile_MainLight1', 'Tile_MainLight2', 'Tile_SrcLight1', 'Tile_SrcLight2', 'Tile_AnimLoop1', 'Tile_AnimLoop2', 'Tile_AnimLoop3')}} for n in range(W * H)]
gff('ARE ', AREA + '.are', {'ID': f('int', -1), 'Creator_ID': f('int', -1), 'Version': f('dword', 1), 'Tag': f('cexostring', AREA), 'Name': text('The Drowned Cog'), 'ResRef': f('resref', AREA), 'Comments': f('cexostring', ''), 'Expansion_List': f('list', []), 'Flags': f('dword', 4),
    **{k: f('int', 0) for k in ('ModSpotCheck', 'ModListenCheck', 'WindPower', 'ChanceRain', 'ChanceSnow', 'ChanceLightning')}, 'MoonAmbientColor': f('dword', 0x504F60), 'MoonDiffuseColor': f('dword', 0xD6D6D6), 'MoonFogAmount': f('byte', 5), 'MoonFogColor': f('dword', 0xC8BEB0), 'MoonShadows': f('byte', 1),
    'SunAmbientColor': f('dword', 0x605850), 'SunDiffuseColor': f('dword', 0xD8E4EC), 'SunFogAmount': f('byte', 5), 'SunFogColor': f('dword', 0xC8BEB0), 'SunShadows': f('byte', 1), 'IsNight': f('byte', 0), 'LightingScheme': f('byte', 0), 'ShadowOpacity': f('byte', 50), 'FogClipDist': f('float', 120.0),
    'SkyBox': f('byte', 1), 'DayNightCycle': f('byte', 0), 'NoRest': f('byte', 0), 'PlayerVsPlayer': f('byte', 3), 'LoadScreenID': f('word', 0), 'OnEnter': f('resref', ''), 'OnExit': f('resref', ''), 'OnHeartbeat': f('resref', ''), 'OnUserDefined': f('resref', ''),
    'Width': f('int', W), 'Height': f('int', H), 'Tileset': f('resref', SET), 'Tile_List': f('list', tiles)})

G = random.Random(11); things = []; base = uwlib.gff(R.path('plc_invisobj.utp')); base.pop('__data_type')
def put(row, x, y, z=None, turn=None, tag='uw_thing', name='', scale=1.0, tall=0.0, **more):
    p = {k: dict(v) if isinstance(v, dict) else v for k, v in base.items()}; p['__struct_id'] = 9; z = bed(x, y) if z is None else z
    p.update(Appearance=f('dword', row), Tag=f('cexostring', tag), LocName=text(name or 'Thing'), X=f('float', x), Y=f('float', y), Z=f('float', z), Bearing=f('float', math.radians(G.randrange(360) if turn is None else turn)), Useable=f('byte', 0), Static=f('byte', 0), Plot=f('byte', 1), HasInventory=f('byte', 0), VarTable=f('list', [])); p.update(more)
    if tall: uwlib.set_var(p, 'uw_tall', tall)
    if scale != 1: uwlib.set_var(p, 'uw_scale', float(scale))    # an area file has no scale the toolset can set: uw_load does it
    things.append(p)
ROW = {l.split('ModelName=')[1].split()[0]: int(l.split()[0]) for l in open(here + '/../2da/placeables.txt') if l[0] != '#'}
if __name__ == '__main__':
    # The wreck lies on its side in the deepest part, with its bones round it.
    WX, WY = 41.0, 62.0
    put(ROW['uw_wreck'], WX, WY, bed(WX, WY) + .7, 65, 'uw_solid', 'Wreck'); put(ROW['uw_hull'], 50.5, 55.5, turn=20, tag='uw_solid', name='Hull')
    for m, x, y, t in (('uw_rib', 33.5, 56, 40), ('uw_rib', 47.5, 69, 130), ('uw_plank', 36.5, 69.5, 75), ('uw_plank', 45, 53.5, 10), ('uw_mast', 31, 64, 110), ('uw_rudder', 51, 62, 60), ('uw_anchor', 34, 74, 200)): put(ROW[m], x, y, bed(x, y) + .05, t, name=m[3:].title())
    put(ROW['uw_chest'], 38.8, 55.5, bed(38.8, 55.5) - .1, 200, name='Sea chest')
    put(ROW['uw_clam'], 33.6, 52.4, bed(33.6, 52.4) - .1, 250, name='Clam')
    # Kelp stands in groves, with open water between.
    for cx, cy, n in ((24, 47, 9), (18, 52, 6), (61, 43, 8), (60, 56, 6), (27, 70, 6), (54, 80, 8), (22, 78, 6), (38, 84, 6), (66, 64, 5), (40, 45, 4)):
        for _ in range(n):
            m, h = G.choice((('uw_kelp1', 3.5), ('uw_kelp2', 3.5), ('uw_kelp3', 2.55))); x, y = cx + G.gauss(0, 1.7), cy + G.gauss(0, 1.7); s = min(G.uniform(.9, 1.6), (-.5 - bed(x, y)) / h)
            if s > .4: put(ROW[m], x, y, bed(x, y) - .1, tag='uw_weed', name='Kelp', scale=round(s, 2), tall=h * s)
    for cx, cy, n in ((22, 58, 4), (58, 72, 5), (62, 50, 3), (30, 82, 4), (15, 71, 3), (36, 50, 3), (50, 74, 4), (45, 88, 3)):
        for _ in range(n): x, y = cx + G.gauss(0, 2.5), cy + G.gauss(0, 2.5); put(ROW[f'uw_rock{G.randint(1, 5)}'], x, y, bed(x, y) - .15, name='Rock', scale=round(G.uniform(.5, 1.3), 2))
    for x, y in ((36, 37), (44, 38), (50, 47), (35, 60), (47, 58), (26, 63)): put(ROW['uw_star'], x, y, bed(x, y) - .02, name='Starfish', scale=.28)
    # On the beach: the game's own.
    for row, x, y in ((362, 14, 9), (363, 25, 6), (362, 58, 7), (363, 66, 10), (362, 47, 4), (364, 33, 17), (402, 38, 21), (403, 43, 20.5), (404, 23, 20), (402, 61, 20)): put(row, x, y, name='Beach', Static=f('byte', 1))
    ways = []
    def way(tag, x, y, depth, name, **v):
        w = {'__struct_id': 5, 'Appearance': f('byte', 1), 'LinkedTo': f('cexostring', ''), 'TemplateResRef': f('resref', 'nw_waypoint001'), 'Tag': f('cexostring', tag), 'LocalizedName': text(name), 'Description': text(''), 'HasMapNote': f('byte', 0), 'MapNote': text(''), 'MapNoteEnabled': f('byte', 0),
             'XPosition': f('float', float(x)), 'YPosition': f('float', float(y)), 'ZPosition': f('float', bed(x, y)), 'XOrientation': f('float', 0.0), 'YOrientation': f('float', 1.0)}
        uwlib.set_var(w, 'uw_depth', float(depth))
        for k, s in v.items(): uwlib.set_var(w, k, s)
        ways.append(w)
    way('uw_shark', 30, 72, -4.5, 'Mako', uw_resref='nw_sharkmako'); way('uw_shark', 56, 64, -5.5, 'Hammerhead', uw_resref='nw_sharkhammer'); way('uw_shark', 40, 86, -6, 'Great white', uw_resref='uw_sharkwhite')
    for k, x, y, d in ((1, 34, 48, -3), (2, 47, 50, -2.2), (3, 44, 66, -3.5), (2, 25, 56, -3.5), (1, 57, 60, -4)): way(f'uw_fish{k}', x, y, d, 'Fish')
    sound = {'__struct_id': 100, 'AmbientSndDay': f('int', 30), 'AmbientSndDayVol': f('int', 60), 'AmbientSndNight': f('int', 30), 'AmbientSndNitVol': f('int', 60), 'EnvAudio': f('int', 0), 'MusicBattle': f('int', 0), 'MusicDay': f('int', 0), 'MusicDelay': f('int', 0), 'MusicNight': f('int', 0)}
    gff('GIT ', AREA + '.git', {'AreaProperties': {'type': 'struct', '__struct_id': 100, 'value': sound}, **{k: f('list', []) for k in ('Creature List', 'Door List', 'Encounter List', 'List', 'SoundList', 'StoreList', 'TriggerList')}, 'Placeable List': f('list', things), 'WaypointList': f('list', ways)})

    # --- the module --------------------------------------------------------------------------------------------------
    names = ('PC', 'Hostile', 'Commoner', 'Merchant', 'Defender'); like = lambda a, b: 100 if a == b else 0 if 1 in (a, b) else 50
    gff('FAC ', 'repute.fac', {'FactionList': f('list', [{'__struct_id': n, 'FactionName': f('cexostring', s), 'FactionGlobal': f('word', int(n > 0)), 'FactionParentID': f('dword', 0xFFFFFFFF)} for n, s in enumerate(names)]),
         'RepList': f('list', [{'__struct_id': k, 'FactionID1': f('dword', a), 'FactionID2': f('dword', b), 'FactionRep': f('dword', like(a, b))} for k, (a, b) in enumerate((a, b) for a in range(5) for b in range(1, 5))])})
    events = {k: '' for k in ('OnAcquirItem', 'OnActvtItem', 'OnClientEntr', 'OnClientLeav', 'OnCutsnAbort', 'OnHeartbeat', 'OnModLoad', 'OnModStart', 'OnPlrChat', 'OnPlrDeath', 'OnPlrDying', 'OnPlrEqItm', 'OnPlrLvlUp', 'OnPlrRest', 'OnPlrUnEqItm', 'OnSpawnBtnDn', 'OnUnAqreItem', 'OnUsrDefined')}
    events.update(OnModLoad='demo_load', OnPlrChat='demo_chat', OnClientEntr='demo_enter', OnPlrDeath='nw_o0_death', OnPlrDying='nw_o0_dying', OnSpawnBtnDn='nw_o0_respawn')
    gff('IFO ', 'module.ifo', {'Mod_MinGameVer': f('cexostring', '1.89'), 'Mod_Creator_ID': f('int', 2), 'Mod_Version': f('dword', 3), 'Expansion_Pack': f('word', 3), 'Mod_Name': text('Underwater demo'), 'Mod_Tag': f('cexostring', 'UW_DEMO'),
         'Mod_Description': text('Walk into the sea, then: Q down, E up, W forwards. Click a shark to fight it. Run off the end of a rock to leap in.'), 'Mod_IsSaveGame': f('byte', 0), 'Mod_CustomTlk': f('cexostring', ''), 'Mod_Entry_Area': f('resref', AREA), 'Mod_Entry_X': f('float', 40.0), 'Mod_Entry_Y': f('float', 15.0), 'Mod_Entry_Z': f('float', bed(40, 15)),
         'Mod_Entry_Dir_X': f('float', 0.0), 'Mod_Entry_Dir_Y': f('float', 1.0), 'Mod_Expan_List': f('list', []), 'Mod_DawnHour': f('byte', 6), 'Mod_DuskHour': f('byte', 18), 'Mod_MinPerHour': f('byte', 60), 'Mod_StartMonth': f('byte', 6), 'Mod_StartDay': f('byte', 1), 'Mod_StartHour': f('byte', 11), 'Mod_StartYear': f('dword', 1372),
         'Mod_XPScale': f('byte', 10), 'Mod_StartMovie': f('resref', ''), 'Mod_CutSceneList': f('list', []), 'Mod_GVar_List': f('list', []), 'Mod_Area_list': f('list', [{'__struct_id': 6, 'Area_Name': f('resref', AREA)}]), 'Mod_HakList': f('list', [{'__struct_id': 8, 'Mod_Hak': f('cexostring', h)} for h in ('underwater-demo', 'nwn-underwater')]),
         'Mod_CacheNSSList': f('list', []), 'VarTable': f('list', []), **{f'Mod_{k}': f('resref', v) for k, v in events.items()}})
    print(f'{len(things)} things, {len(ways)} waypoints, bed from {ground(*np.meshgrid(np.arange(80), np.arange(100))).min():.1f} m')
