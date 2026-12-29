#!/usr/bin/env python3
"""leaps.py OUT: writes uw_leaps.mdl, the leaps into the water (anim/leaps/*.mdl) on a bare skeleton. It stands in the game's own
chain of animation models: every player body looks in a_ba_custom, that one leads here (tools/leaps.py), and here it goes on as before."""
import glob, os, re, sys
here = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, here + '/../tools')
import uwlib
NAME, NEXT = 'uw_leaps', 'a_ba_casts'
# The game binds animations by the numbers of the bones, so they are the next model's bones, all of them and in its order.
t = re.split(r'(?im)^\s*newanim', uwlib.Resources(os.environ['NWN_ROOT']).text(NEXT + '.mdl'))[0]; L = [f'newmodel {NAME}', f'setsupermodel {NAME} {NEXT}', 'classification CHARACTER', 'setanimationscale 1', f'beginmodelgeom {NAME}']
for b in re.split(r'(?im)^\s*node\s+', t)[1:]:
    get = lambda k: next((l.split()[1:] for l in b.split('\n') if l.split()[:1] and l.split()[0].lower() == k), None); name = b.split()[1]
    if get('parent')[0].lower() == 'null': L += [f'node dummy {NAME}', '  parent NULL', 'endnode']; continue
    L += [f'node dummy {name}', '  parent ' + (NAME if get('parent')[0].lower() == NEXT else get('parent')[0])] + [f'  {k} ' + ' '.join(get(k)) for k in ('position', 'orientation') if get(k)] + ['endnode']
L.append(f'endmodelgeom {NAME}')
for f in sorted(glob.glob(here + '/leaps/*.mdl')): L.append(open(f).read().strip('\n'))
open(sys.argv[1] + f'/{NAME}.mdl', 'w').write('\n'.join(L + [f'donemodel {NAME}', '']))
