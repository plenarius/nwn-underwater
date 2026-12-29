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
| Great white shark, tiger shark | `sea/sharks` | PLUSH HYENA of DOOM, [Custom Content Challenge August 2015](https://neverwintervault.org/project/nwn1/hakpak/original-hakpak/custom-content-challenge-august-2015-open-seas-rivers), on the game's mako; `sea/mksea.py` makes their blueprints from the game's | "Open - Free & open only if project also open" |
| Clam | `sea/things` | Vaéi, [Beachlife: Deepmist Clam](https://neverwintervault.org/project/nwn1/hakpak/original-hakpak/beachlife-deepmist-clam) (ERF by Alosynth), without its walkmesh | "Open - Free & open only if project also open" |
| Animations of fights, spells and gestures | made by `anim/gen.py` | BioWare / Beamdog, worked over by us | for use with the game only |
| The other sharks, single fish, kelp, rocks, starfish, chest, anchor | made by `sea/mksea.py` | BioWare / Beamdog, worked over by us | for use with the game only |
| `inc_transform`, `inc_fog`, `fst`, `fsparticle`, `fswater`, `fsfbpostpr` | `shaders/` | Beamdog, with lines added by us | for use with the game only |
| The five 2DA files in the hak | made by `tools/rows.py` | BioWare / Beamdog, with our rows | for use with the game only |
| `inc_uw_water`, `inc_uw_screen` | `shaders/` | plenarius | MIT |
| Scripts | `scripts/`, `demo/*.nss` | plenarius | MIT |
| **Sounds** | `fx/sounds` (recordings) | from a licensed sound library, mixed by plenarius | **not MIT**, see [below](#the-sounds) |
| Animations of the leaps | `anim/leaps` | plenarius | MIT |
| The animation model `a_ba_custom` | made by `tools/leaps.py`: the game's own with one line changed | BioWare / Beamdog | for use with the game only |
| Effects, and the marks of an edge to dive from | made by `fx/` (all computed; no pictures) | plenarius | MIT |
| Tools, demo area | `tools/`, `demo/`, `build.sh` | plenarius | MIT |
| NWNX patches | `nwnx/` | plenarius | GPL 3, as [NWNX:EE](https://github.com/nwnxee/unified) |

## The sounds

These files are recordings from a sound library that plenarius has a licence for:

`uwf_ball.wav`, `uwf_bub1.wav`, `uwf_bub2.wav`, `uwf_bub3.wav`, `uwf_dive.wav`, `uwf_duck.wav`, `uwf_feet.wav`, `uwf_leap.wav`,
`uwf_plunge.wav`, `uwf_rise.wav`, `uwf_stroke.wav`, `uwf_top.wav`, `uwf_under.bmu`

They are in `fx/sounds` and in the hak. They are **not** under the MIT licence.

- You may pass them on as a part of this project, and play them in your module with it.
- You may **not** sell them.
- You may **not** pass them on as sounds by themselves, or in a collection of sounds.

If that does not suit you, put other files with the same names in their place. Nothing else depends on them.

Made with [neverwinter.nim](https://github.com/niv/neverwinter.nim) by niv, NWNX:EE by its many authors, and cleanmodels.

Neverwinter Nights is a game by BioWare; the Enhanced Edition is by Beamdog. This is not made or backed by either.
