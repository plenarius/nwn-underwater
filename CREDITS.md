# Credits

## Quevy

**The swimming animations and the swim bodies began as Quevy's Swimming Pheno.** Without that work this would not have been begun.
<https://neverwintervault.org/project/nwn1/hakpak/original-hakpak/swimming-pheno>
Terms on the Vault: "Open - Free & open only if project also open". What we changed: [docs/animations.md](docs/animations.md).

## All parts

| Part | Files | Author | Terms |
|---|---|---|---|
| Swim bodies and their first animations | `anim/base`, `anim/bodies` | Quevy, changed by us | "Open - Free & open only if project also open" |
| The wreck and its pieces | `sea/wreck` | Brother Roth, [Weathered Shipwreck Placeables](https://neverwintervault.org/project/nwn1/hakpak/original-hakpak/4-weathered-shipwreck-placeables-shipwreck-debris); `sea/mksea.py` cuts them up and takes their walkmeshes away | "Open - Free & open only if project also open" |
| Animations of fights, spells and gestures | made by `anim/gen.py` | BioWare / Beamdog, worked over by us | for use with the game only |
| Sharks, single fish, kelp, rocks, starfish, chest, anchor | made by `sea/mksea.py` | BioWare / Beamdog, worked over by us | for use with the game only |
| `inc_transform`, `inc_fog`, `fst`, `fsparticle`, `fsfbpostpr` | `shaders/` | Beamdog, with lines added by us | for use with the game only |
| The four 2DA files in the hak | made by `tools/rows.py` | BioWare / Beamdog, with our rows | for use with the game only |
| `inc_uw_water`, `inc_uw_screen` | `shaders/` | plenarius | MIT |
| Scripts | `scripts/`, `demo/*.nss` | plenarius | MIT |
| Effects and sounds | made by `fx/` (all computed; no recordings, no pictures) | plenarius | MIT |
| Tools, demo area | `tools/`, `demo/`, `build.sh` | plenarius | MIT |
| NWNX patches | `nwnx/` | plenarius | GPL 3, as [NWNX:EE](https://github.com/nwnxee/unified) |

Made with [neverwinter.nim](https://github.com/niv/neverwinter.nim) by niv, NWNX:EE by its many authors, and cleanmodels.

Neverwinter Nights is a game by BioWare; the Enhanced Edition is by Beamdog. This is not made or backed by either.
