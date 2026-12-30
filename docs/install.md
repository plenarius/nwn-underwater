# Install

## What you need

- A server with NWNX:EE, and these plugins on: Core, Events, Creature, Damage, Object, Visibility, Player, Tweaks. The usual setting is
  `NWNX_<PLUGIN>_SKIP=n`.
- Better: NWNX with our three patches. See [nwnx.md](nwnx.md).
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
| placeables | 16500 to 16522 | fish, kelp, rocks, a clam, the wreck, the two marks of an edge to dive from |
| appearance | 16500, 16501 | the great white and the tiger shark. If you use neither, leave our `appearance.2da` out |

To move the effects or the placeables: change the numbers in `2da/*.txt` and in `scripts/uw_c_config.nss`, compile the scripts
again and run `rows.py` again. The phenotypes cannot be moved easily: the number is in the names of 24 models.

The hak also has five shaders of the game's in it, changed. If one of your haks has any of `fsfbpostpr`, `fsparticle`, `fst`,
`fswater` or `inc_fog`, see [shaders.md](shaders.md).

### If you have an `a_ba_custom.mdl`

The leaps are animations of the player's own body. The game looks for those along a chain of models, and `a_ba_custom` is the
link in it that is left free for the community. The hak has one that leads to our model `uw_leaps`, and from there on to where the
game's own led. All the game's animations stay as they were.

Many packs of extra animations have an `a_ba_custom.mdl` too. Only one of them can count. If yours hides ours, a leaping
player stands stiff in the air. If ours hides yours, your animations are gone. So join them:

    python3 tools/leaps.py /path/to/your/a_ba_custom.mdl nwn-underwater.hak joined

It writes two files to `joined`: your own `a_ba_custom.mdl`, changed only to lead on to `uw_leaps`, and a `uw_leaps.mdl` that leads
on to whatever yours led to. Put both into your top hak. It reads text models and compiled ones.

## 2. The script

In your module's OnModuleLoad script, add one line:

    ExecuteScript("uw_load", GetModule());

The compiled scripts are in the hak. You only need the sources to change something: put `scripts/*.nss` and NWNX's own
`.nss` files into one folder `nss`, and compile the four that run:

    mkdir out; nwn_script_comp --root "$NWN_ROOT" --dirs nss -d out -c nss/uw_load.nss nss/uw_event.nss nss/uw_hit.nss nss/uw_next.nss

A hak's scripts win over the module's. So put the four `.ncs` files from `out` into a hak of yours that stands above ours.
Everything you may want to change is in `uw_c_config.nss`.

To try a change on a running server, put the four `.ncs` files into its `development` folder and run this from any script:

    SetLocalInt(GetModule(), "scripts_changed", GetLocalInt(GetModule(), "scripts_changed") + 1);

Within two or three seconds diving goes on with the new scripts, and swimmers stay where they are. A leap ends on the scripts it began with.

## 3. Look at the log

When the server has loaded the module, its log has one of these lines:

- `nwn-underwater: ready`: all is well.
- `nwn-underwater: diving is off, this server has not got ...`: it names what is missing. The rest of your module runs as before.

A server without our Events patch says so once, when the first player swims.

## 4. An area

Nothing changes in your areas until one of them is a diving area: [make-your-own-area.md](make-your-own-area.md).

## 5. Places to leap from

You need not mark them. Any edge in a diving area will do, if

- one can walk to it, and it is at least 0.6 m over the water (from 2 m up it is a real dive, lower down a flat one or a hop);
- the water begins within 7 metres of it, straight ahead;
- the water is at least 2.5 metres deep where the player comes down, which is 1 to 3.4 metres further out.

Players see two glowing feet at the edge when they come near, and a ring on the water. Nobody else sees theirs. Whoever runs up to it
with W held leaps. Whoever stands at it and presses W leaps from standing.

How they leap is the local string `uw_leap`, on the player, or on the module for everyone who has none of their own:

| `uw_leap` | |
|---|---|
| `dive` | head first (as without any) |
| `ball` | a cannonball |
| `pole` | feet first, straight as a post |
| `flail` | feet first, arms and legs waving |
| `none` | no leaps, and no marks |

    SetLocalString(oPlayer, "uw_leap", "ball");

From lower than 2 metres there is no time for these: divers do a flat racing dive from a run, and everybody else a small hop. To let
players choose, call that line from a chat command, an item or a conversation. The demo does it in `demo/demo_chat.nss`. If the
choice is to last, keep it in your own database and set it again when they log in.

## Living with other scripts

- A swimmer has phenotype 45 or 87, and gets the old one back on the shore, on leaving the area and on logging out. If your
  module changes phenotypes too (riding, for one), don't do it to somebody with the local int `uw_in`.
- Swimmers' heights, pitch and roll are visual transforms on the creature. Something else that sets those will fight with this.
- In a diving area each player has `uw_hit` as their attack script of NWNX_Damage.
- Shader slot 6 of the player is used, and audio stream 8. Both can be changed in `uw_c_config.nss`.
- A leap uses the animation names `salute`, `getmid` and `getmidlp` of the player for a few seconds, and gives them back. If your
  module replaces one of the three, set it again afterwards.
- A swimming or leaping player's cloak is hidden with `SetHiddenWhenEquipped`, and shown again on the shore. One that was hidden before is left alone.
- All local variables begin with `uw_`, `uws_` or `uwf_`.
