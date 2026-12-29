#!/usr/bin/env python3
"""leaps.py YOUR_A_BA_CUSTOM.mdl NWN-UNDERWATER.hak OUT: joins our leaps to an a_ba_custom.mdl of your own.
Every player body finds its animations along a chain of models, and a_ba_custom is the place in it left free for the community. Yours
stays as it is, but leads on to our uw_leaps, and uw_leaps leads on to whatever yours led to. Both are written to OUT: put them into a
hak that stands above ours and above the one your a_ba_custom came from. Text or compiled models, no other tool than Python needed
(and nwn_erf, to read the hak; a uw_leaps.mdl does as well)."""
import os, re, subprocess, sys, tempfile
NAME = 'uw_leaps'

def leads_to(b, new=None):
    """The model b goes on to, and b going on to another instead."""
    if b[:4] == b'\0\0\0\0':  # compiled: 64 characters at a fixed place
        old = b[180:244].split(b'\0')[0].decode('latin1')
        return old, b[:180] + new.encode().ljust(64, b'\0') + b[244:] if new else b
    m = re.search(rb'(?im)^([ \t]*setsupermodel[ \t]+\S+[ \t]+)(\S+)', b)
    if not m: sys.exit('error: no setsupermodel line in it')
    return m[2].decode('latin1'), b[:m.start(2)] + new.encode() + b[m.end(2):] if new else b

def main(yours, ours, out):
    yours = open(yours, 'rb').read()
    if ours.lower().endswith('.hak'):
        with tempfile.TemporaryDirectory() as d: subprocess.run(['nwn_erf', '-x', '-f', os.path.abspath(ours)], cwd=d, check=True, stdout=subprocess.DEVNULL); ours = open(f'{d}/{NAME}.mdl', 'rb').read()
    else: ours = open(ours, 'rb').read()
    then, yours = leads_to(yours, NAME)
    if then.lower() == NAME: sys.exit('nothing to do: it leads to uw_leaps already')
    os.makedirs(out, exist_ok=True)
    open(f'{out}/a_ba_custom.mdl', 'wb').write(yours); open(f'{out}/{NAME}.mdl', 'wb').write(leads_to(ours, then)[1])
    print(f'a_ba_custom -> {NAME} -> {then}')
if __name__ == '__main__':
    if len(sys.argv) != 4: sys.exit(__doc__)
    main(*sys.argv[1:])
