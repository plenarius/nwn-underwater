#!/usr/bin/env python3
"""rows.py OUT [YOUR_2DA_FOLDER]: puts the rows in 2da/*.txt into the 2DA files your module uses.
Reads appearance, visualeffects, placeables, phenotype and surfacemat.2da from your folder, or from the game (NWN_ROOT) where you have none,
and writes them to OUT with our rows in place. It stops if one of our rows is taken: then change the number in 2da/ and in
scripts/uw_c_config.nss."""
import glob, os, re, shlex, sys
here = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, here)
import uwlib
def main(out, own=None):
    R = uwlib.Resources(os.environ.get('NWN_ROOT', ''), [own] if own else []); os.makedirs(out, exist_ok=True); taken = []
    for f in sorted(glob.glob(here + '/../2da/*.txt')):
        name = os.path.basename(f)[:-4]; t = R.text(name + '.2da')
        if not t: uwlib.die(f'no {name}.2da: set NWN_ROOT to the game\'s folder')
        L = t.rstrip().split('\n'); h = next(i for i, l in enumerate(L[1:], 1) if l.strip()); cols = L[h].split(); low = [c.lower() for c in cols]; rows = L[h+1:]
        for l in open(f):
            if not l.strip() or l[0] == '#': continue
            w = shlex.split(l); n = int(w[0]); v = ['****'] * len(cols)
            for c in w[1:]:
                k, x = c.split('=', 1); v[low.index(k.lower())] = f'"{x}"' if ' ' in x else x
            while len(rows) <= n: rows.append(f'{len(rows)} ' + ' '.join(['****'] * len(cols)))
            # A row counts as free when it has no label, or only a place-holder's.
            was = shlex.split(rows[n], posix=True)[1:]
            if was and was[0] not in ('****', 'Temp', v[0].strip('"')) and any(x != '****' for x in was[1:]): taken.append(f'{name}.2da row {n} is already "{was[0]}"')
            rows[n] = f'{n} ' + ' '.join(v)
        open(f'{out}/{name}.2da', 'w', encoding='latin1', newline='\r\n').write('\n'.join(['2DA V2.0', '', '  ' + ' '.join(cols)] + rows) + '\n')
    if taken: uwlib.die('\n  '.join(taken))
if __name__ == '__main__':
    if not 2 <= len(sys.argv) <= 3: sys.exit(__doc__)
    main(*sys.argv[1:])
