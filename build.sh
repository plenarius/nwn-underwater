#!/bin/bash
# build.sh: makes build/nwn-underwater.hak, the demo (build/underwater-demo.hak and .mod) and build/nwn-underwater.zip from source.
#
# Needs: NWN_ROOT, the folder of the game (the one with data/ in it); NWNX_NSS, a folder with NWNX's .nss files (NWScript.zip of
# an NWNX release or build, unpacked); on the PATH nwn_script_comp, nwn_erf, nwn_gff, nwn_resman_cat (neverwinter.nim 2.3.1 or
# later), cleanmodels; and python3 with numpy and pillow.
set -euo pipefail; cd "$(dirname "$0")"
: "${NWN_ROOT:?set NWN_ROOT to the folder of the game}" "${NWNX_NSS:?set NWNX_NSS to a folder with the .nss files of NWNX}"; export NWN_ROOT
for t in nwn_script_comp nwn_erf nwn_gff nwn_resman_cat cleanmodels python3; do command -v $t >/dev/null || { echo "missing: $t"; exit 1; }; done
B=$PWD/build; rm -rf "$B"/{hak,mod,nss,ncs,bay,zip}; mkdir -p "$B"/{hak,mod,nss,ncs,bay,zip,cache,anim}; export UW_CACHE=$B/cache NWN_HOME=$B/home; mkdir -p "$NWN_HOME"

echo "scripts"
cp scripts/*.nss demo/*.nss "$B/nss/"; cp "$NWNX_NSS"/nwnx_*.nss "$B/nss/"
compile() { (cd "$B/nss"; nwn_script_comp --root "$NWN_ROOT" --dirs "$B/nss" -d "$1" -c "${@:2}" >"$B/scripts.log" 2>&1) || { cat "$B/scripts.log"; exit 1; }; }
compile "$B/hak" uw_load.nss uw_event.nss uw_hit.nss uw_next.nss; compile "$B/mod" demo_load.nss demo_enter.nss demo_chat.nss

echo "effects, marks, sea, rows"
python3 fx/mkfx.py "$B/hak" & python3 fx/mkmark.py "$B/hak" & python3 sea/mksea.py "$B/hak" & python3 tools/rows.py "$B/hak" ${UW_2DA:+"$UW_2DA"} &
for j in $(jobs -p); do wait "$j"; done
cp shaders/*.shd anim/bodies/*.mdl fx/sounds/* "$B/hak/"

echo "leaps"
mkdir -p "$B/leaps"; python3 anim/leaps.py "$B/leaps"; cleanmodels compile --quiet --overwrite "$B/leaps/uw_leaps.mdl" "$B/leaps/bin.mdl"; mv "$B/leaps/bin.mdl" "$B/leaps/uw_leaps.mdl"
nwn_resman_cat --root "$NWN_ROOT" a_ba_custom.mdl >"$B/leaps/stock.mdl"; python3 tools/leaps.py "$B/leaps/stock.mdl" "$B/leaps/uw_leaps.mdl" "$B/hak"

echo "swim animations"
if [ -n "$(find anim/base anim/*.py -newer "$B/anim/done" -name '*.*' 2>/dev/null || echo new)" ]; then python3 anim/gen.py "$B/anim" >/dev/null; mkdir -p "$B/animc"; cleanmodels compile --quiet --overwrite "$B"/anim/a_swim*.mdl "$B/hak" ; cp "$B"/hak/a_swim*.mdl "$B/animc/"; touch "$B/anim/done"; else cp "$B"/animc/*.mdl "$B/hak/"; fi

echo "demo area"
python3 demo/mkbay.py "$B/bay"; python3 tools/swimfloor.py uw_bay --surface 0 --module "$B/bay" --hak "$B/hak" --out "$B/dive" --name uw_dive
mkdir -p "$B/demo"; rm -f "$B"/demo/*; cp "$B"/bay/uw_shore.tga "$B"/bay/uw_beach_*.{mdl,wok} "$B"/dive/uw_dive* "$B/demo/"; cp "$B"/dive/uw_bay.* "$B"/bay/{module.ifo,repute.fac} "$B/mod/"
for f in "$B"/demo/uw_beach_*.mdl; do n=$(basename "$f" .mdl); grep -qix "model=$n" <(tr -d '\r' <"$B/dive/uw_dive.set") || rm -f "$f" "${f%.mdl}.wok"; done

echo "packing"
nwn_erf -c -e HAK -f "$B/nwn-underwater.hak" "$B"/hak/* >/dev/null; nwn_erf -c -e HAK -f "$B/underwater-demo.hak" "$B"/demo/* >/dev/null; nwn_erf -c -e MOD -f "$B/underwater-demo.mod" "$B"/mod/* >/dev/null
mkdir -p "$B"/zip/{hak,modules}; cp "$B"/*.hak "$B/zip/hak/"; cp "$B"/*.mod "$B/zip/modules/"; cp -r scripts nwnx tools 2da docs README.md CREDITS.md LICENSE "$B/zip/" 2>/dev/null || true
# (the films and their page are on the web)
rm -rf "$B"/zip/tools/__pycache__ "$B"/zip/docs/*.{mp4,html,jpg} "$B/nwn-underwater.zip"; (cd "$B/zip" && python3 -m zipfile -c "$B/nwn-underwater.zip" ./*); ls -la "$B"/*.{hak,mod,zip}
