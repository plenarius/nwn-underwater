# Install

## What you need

- A server with NWNX:EE, and these plugins on: Core, Events, Creature, Damage, Tweaks. The usual setting is
  `NWNX_<PLUGIN>_SKIP=n`.
- Better: NWNX with our two patches. See [nwnx.md](nwnx.md).
- Python 3 with numpy, if you have 2DA files of your own or want your own diving area (you will). The tools read the game's own
  files, so set `NWN_ROOT` to the game's folder, the one with `data` in it.
- [neverwinter.nim](https://github.com/niv/neverwinter.nim) on your PATH, 2.3.1 or later, for the same.
- [cleanmodels](https://github.com/plenarius/cleanmodels) on your PATH, to make a diving area: it reads the game's own tiles.

## 1. The hak

Add `nwn-underwater` to your module's haks (Edit, Module Properties, Custom Content). `underwater-demo.hak` is only for the demo.

The hak has five 2DA files in it: `appearance`, `phenotype`, `placeables`, `surfacemat`, `visualeffects`. They are the game's own with our rows
added. **If your haks have any of the five, yours and ours must be put together**, or one hides the other:

    export NWN_ROOT=/path/to/the/game
    python3 tools/rows.py merged /path/to/your/2da

`merged` then has all five with your rows and ours. Put them into your top hak. The tool stops when one of our rows is taken by
something of yours. Our rows are:

| 2DA | Rows | What |
|---|---|---|
| phenotype | 45, 87 | the swim body, and the one for large characters |
| surfacemat | 24 | water to swim in |
| visualeffects | 9960 to 9969 | splashes, bubbles, blood, silt |
| placeables | 16500 to 16520 | fish, kelp, rocks, a clam, the wreck |
| appearance | 16500, 16501 | the great white and the tiger shark. If you use neither, leave our `appearance.2da` out |

To move the effects or the placeables: change the numbers in `2da/*.txt` and in `scripts/uw_c_config.nss`, compile the scripts
again and run `rows.py` again. The phenotypes cannot be moved easily: the number is in the names of 24 models.

The hak also has six shaders of the game's in it, changed. If one of your haks has any of `fsfbpostpr`, `fsparticle`, `fst`,
`fswater`, `inc_fog` or `inc_transform`, see [shaders.md](shaders.md).

## 2. The script

In your module's OnModuleLoad script, add one line:

    ExecuteScript("uw_load", GetModule());

The compiled scripts are in the hak. You only need the sources to change something: put `scripts/*.nss` and NWNX's own
`.nss` files into one folder `nss`, and compile the three that run:

    mkdir out; nwn_script_comp --root "$NWN_ROOT" --dirs nss -d out -c nss/uw_load.nss nss/uw_event.nss nss/uw_hit.nss

A hak's scripts win over the module's. So put the three `.ncs` files from `out` into a hak of yours that stands above ours.
Everything you may want to change is in `uw_c_config.nss`.

## 3. Look at the log

When the server has loaded the module, its log has one of these lines:

- `nwn-underwater: ready`: all is well.
- `nwn-underwater: diving is off, this server has not got ...`: it names what is missing. The rest of your module runs as before.

A server without our Events patch says so once, when the first player swims.

## 4. An area

Nothing changes in your areas until one of them is a diving area: [make-your-own-area.md](make-your-own-area.md).

## Living with other scripts

- A swimmer has phenotype 45 or 87, and gets the old one back on the shore, on leaving the area and on logging out. If your
  module changes phenotypes too (riding, for one), don't do it to somebody with the local int `uw_in`.
- Swimmers' heights, pitch and roll are visual transforms on the creature. Something else that sets those will fight with this.
- In a diving area each player has `uw_hit` as their attack script of NWNX_Damage.
- Shader slot 6 of the player is used, and audio stream 8. Both can be changed in `uw_c_config.nss`.
- All local variables begin with `uw_`, `uws_` or `uwf_`.
