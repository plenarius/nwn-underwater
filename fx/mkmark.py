#!/usr/bin/env python3
"""mkmark.py OUT: the marks of an edge to dive from: textures, models, materials and shaders (feet at the edge, ring on the water)."""
import os, subprocess, sys, tempfile
import numpy as np
from PIL import Image
OUT = sys.argv[1]; TMP = tempfile.mkdtemp()
N = 1024
c = (np.arange(N) + .5) / N * 2 - 1
X, Y = np.meshgrid(c, -c)  # toes up
def ell(x, y, a, b, deg=0):
    t = np.radians(deg); u = (X - x) * np.cos(t) + (Y - y) * np.sin(t); v = -(X - x) * np.sin(t) + (Y - y) * np.cos(t)
    q = np.hypot(u / a, v / b); return (q - 1) * min(a, b) * np.clip(q, .6, 1) ** 0
def smin(a, b, k):
    h = np.clip(.5 + .5 * (b - a) / k, 0, 1); return b * (1 - h) + a * h - k * h * (1 - h)
def foot():
    """The right foot, its big toe towards the middle."""
    x0 = .40
    d = ell(x0 + .01, -.62, .135, .19)                       # heel
    d = smin(d, ell(x0 + .075, -.22, .085, .34, -3), .12)     # the outer edge of the arch
    d = smin(d, ell(x0 + .005, .20, .205, .18, -14), .12)     # ball
    for x, y, a, b, g in ((-.135, .53, .083, .115, 4), (.015, .575, .052, .075, -4), (.115, .53, .047, .066, -10), (.195, .46, .043, .058, -16), (.262, .375, .040, .050, -24)):
        d = np.minimum(d, ell(x0 + x, y, a, b, g))
    return d
d = foot(); d = np.minimum(d, d[:, ::-1])
sole = np.clip(.5 - d / .02, 0, 1)
glow = np.exp(-np.clip(d, 0, None) / .055) * np.clip((1 - np.maximum(abs(X), abs(Y))) / .12, 0, 1)
rim = np.exp(-(d / .022) ** 2)
img = np.dstack([sole, glow, rim, np.ones_like(d)])
Image.fromarray((np.clip(img, 0, 1) * 255 + .5).astype('uint8'), 'RGBA').resize((512, 512), Image.LANCZOS).save(OUT + '/uwm_feet_t.tga')
open(OUT + '/uwm_feet_t.txi', 'w').write('clamp 3\n')
# The ring is added to the water: blended, it would keep the water behind it from being drawn.
Image.new('RGBA', (8, 8), (255, 255, 255, 255)).save(OUT + '/uwm_ring_t.tga'); open(OUT + '/uwm_ring_t.txi', 'w').write('blending additive\n')

def quad(name, half, mat, z=0.0, tex='uwm_feet_t'):
    v = '\n'.join(f'    {x * half:g} {y * half:g} {z:g}' for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1)))
    open(f'{TMP}/{name}.mdl', 'w').write(f'''#MAXMODEL ASCII
newmodel {name}
setsupermodel {name} NULL
classification CHARACTER
setanimationscale 1
beginmodelgeom {name}
node dummy {name}
  parent NULL
endnode
node trimesh {name}_q
  parent {name}
  position 0 0 0
  orientation 0 0 0 0
  ambient 1 1 1
  diffuse 1 1 1
  specular 0 0 0
  shininess 1
  shadow 0
  beaming 0
  render 1
  bitmap {tex}
  materialname {mat}
  transparencyhint 1
  verts 4
{v}
  tverts 4
    0 0 0
    1 0 0
    1 1 0
    0 1 0
  faces 2
    0 1 2 1 0 1 2 0
    2 3 0 1 2 3 0 0
endnode
endmodelgeom {name}
donemodel {name}
''')
    subprocess.run(['cleanmodels', 'compile', '--quiet', '--overwrite', f'{TMP}/{name}.mdl', f'{OUT}/{name}.mdl'], check=True)
quad('uwm_feet', .62, 'uwm_feet')
quad('uwm_ring', 1.6, 'uwm_ring', tex='uwm_ring_t')
for n in ('feet', 'ring'):
    open(f'{OUT}/uwm_{n}.mtr', 'w').write(f'customshadervs uwm_vs\ncustomshaderfs uwm_{n}_fs\ntexture0 uwm_{n}_t\ntransparency 1\n{"sample_framebuffer 1" if n == "ring" else ""}\ntwosided 1\nparameter float uwmShow 1.0\n')
HEAD = '''#define SHADER_TYPE %d
#define LIGHTING 0
#define FOG 1
#define KEYHOLING 0
#define NORMAL_MAP 0
#define ENVIRONMENT_MAP 0
#define POSITION_WORLD 1
#include "inc_uniforms"
#include "inc_standard"
'''
open(OUT + '/uwm_vs.shd', 'w').write('// The jump mark, drawn as if a little nearer than it lies, so that grass, stones and waves do not cut it.\n' + HEAD % 1 + '''
void main ()
{
    ApplyStandardShader();
    // Along the line of sight, and the same few centimetres however far off the eye is: more, and it shows through cliffs.
    float w = gl_Position.w;
    gl_Position.z = w * (m_proj[3][2] / max(w - 0.15, 0.5 * w) - m_proj[2][2]);
}
''')
open(OUT + '/uwm_feet_fs.shd', 'w').write('// Two bare feet at an edge to dive from: light runs from heel to toe, one foot after the other.\n' + HEAD % 2 + '''
uniform float uwmShow;

void main ()
{
    float t = float(worldtimerTimeOfDay) * 0.001;
    vec2 uv = vVertexTexCoords.xy;
    vec4 f = texture2D(texUnit0, uv);
    float side = step(0.5, uv.x) * 0.5;
    float at = fract(t / 1.7 + side) * 1.7 - 0.25;
    float run = exp(-pow((uv.y - at) / 0.13, 2.0));
    float breath = 0.80 + 0.20 * sin(t * 3.7);
    float core = f.r * (0.34 + 0.66 * run) + f.b * (0.55 + 0.45 * run);
    float halo = f.g * (0.32 + 0.45 * run) * breath;
    vec3 c = mix(vec3(0.20, 0.78, 0.92), vec3(0.93, 1.0, 1.0), clamp(core, 0.0, 1.0));
    float a = clamp(core + halo, 0.0, 1.0) * uwmShow;
    if (a < 0.004) discard;
    ApplyFog(c);
    gl_FragColor = vec4(c, a);
}
''')
open(OUT + '/uwm_ring_fs.shd', 'w').write('// Where a diver comes down: a ring on the water, with ripples that run in to its middle.\n' + HEAD % 2 + '''
uniform float uwmShow;

void main ()
{
    float t = float(worldtimerTimeOfDay) * 0.001;
    vec2 p = vVertexTexCoords.xy * 2.0 - 1.0;
    float r = length(p), g = atan(p.y, p.x);
    r += 0.012 * sin(g * 5.0 + t * 1.3) + 0.008 * sin(g * 9.0 - t * 2.1);
    float beat = 0.5 + 0.5 * sin(t * 3.7);
    float ring = exp(-pow((r - 0.80) / 0.035, 2.0));
    float halo = exp(-abs(r - 0.80) / 0.10) * (0.30 + 0.25 * beat);
    float k = fract(r * 2.4 + t * 0.55);
    float ripple = pow(1.0 - abs(k * 2.0 - 1.0), 5.0) * smoothstep(0.80, 0.60, r) * smoothstep(0.03, 0.25, r) * 0.55;
    float mid = exp(-pow(r / 0.07, 2.0)) * (0.5 + 0.5 * beat);
    float core = max(max(ring, ripple), mid);
    vec3 c = mix(vec3(0.20, 0.78, 0.92), vec3(0.93, 1.0, 1.0), clamp(core, 0.0, 1.0));
    float a = clamp(core + halo, 0.0, 1.0) * smoothstep(1.0, 0.92, r) * uwmShow;
    if (a < 0.004) discard;
    ApplyFog(c);
    gl_FragColor = vec4(c, a);
}
''')
