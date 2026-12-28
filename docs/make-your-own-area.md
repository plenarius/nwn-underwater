# Make your own diving area

You need an area with water in it, from any tileset. A tool, `tools/swimfloor.py`, does the hard part: it lays a floor to swim on
under the water, and measures the bed.

It changes nothing of yours. It writes a new tileset with copies of your water tiles, and new copies of the area's `.are` and
`.git`.

## Why a floor is needed

The game can't have two people at different heights in one place. So everyone who swims stands on a smooth floor deep under the
water, and is only *drawn* higher up. Your tiles have their walkmesh at the surface, or none at all. The tool makes one that is
right.

## Before you begin

1. Build your area in the toolset as you like, and save. A sea or lake that is at least 4 metres deep is best. If yours is
   shallow, as in most of the game's own tilesets, the tool can push the bed down.
2. Unpack the module into a folder:

       mkdir mymodule; cd mymodule; nwn_erf -x -f ../mymodule.mod; cd ..

3. Say where the game is: `export NWN_ROOT=/path/to/the/game`
4. Find the height of the water. Put a placeable in the toolset so that it just touches the surface, and read its Z. In most
   of the game's outdoor tilesets the water is 1 metre under the lowest ground, so it is at -1.

## Run it

For a lake in the game's own rural tileset:

    python3 tools/swimfloor.py myarea --surface -1 --module mymodule --hak hak/nwn-underwater.hak \
      --deepen 5 --bed trs02_sand01 --bank 1.5 --out new

- `myarea` is the area's resref.
- `--surface` is the height of the water.
- `--hak` comes once for each hak, or folder of loose files, that the tileset is in, the most important first. `nwn-underwater.hak`
  is one of them, for its placeables. The game's own tilesets need none.
- `--deepen`, `--bed` and `--bank` are for tiles that were never meant to be dived in, such as the game's own: the water is only two
  metres deep, the bed is black, and the bank is closed. A tileset with a deep, drawn sea bed and a beach needs none of the three.

It says what it did:

    water: 4082 m2; the bed is 0.5 to 7.9 m under the surface; the floor goes to 7.6 m
    58 new tiles in tileset uw_myarea, myarea.are and .git: in new

If it stops, it says why. The two common reasons:

- **It names the walkmesh materials the area has, and none is water.** Some tilesets use other materials. Name yours, for example
  `--water 6,17`. The numbers are rows of `surfacemat.2da`: 6 is shallow water, 17 is deep water.
- **It can't find a tileset or a model.** Name its hak.

And what you may want to change:

| Option | What it does |
|---|---|
| `--deepen 5` | pushes the drawn bed down by 5 metres, more the further it is from the shore. For shallow water |
| `--bed trs02_sand01` | draws the bed with this texture and gives it low hills. Any ground texture will do; this one is the game's sand |
| `--bank 1.5` | lets people walk over banks up to 1.5 metres above the water. Without it many lakes can only be entered where there is a beach |
| `--ramp 24` | metres from the shore to the full depth. Shorter is steeper |
| `--depth 8` | the depth of the floor, if you don't want the bed's own |
| `--name uw_lake` | the name of the new tileset, at most 11 letters |

## Put the result in

1. Everything in `new` but `myarea.are` and `myarea.git` goes into a hak:

       mkdir -p tiles; cp new/uw_myarea* tiles/; nwn_erf -c -e HAK -f myarea_dive.hak tiles/*

2. The two area files go back into the module:

       cp new/myarea.are new/myarea.git mymodule/; nwn_erf -c -e MOD -f mymodule.mod mymodule/*

3. Add the hak `myarea_dive` to the module's haks.

Start the server and walk in.

You can go on editing the area in the toolset: move things, add things. It opens with the new tileset. But when you change *tiles*, or
move something people should not swim through, run the tool again on your **old** area with the old tileset, and copy your changes over. So
do the tiles first and the decoration last, and keep the old copy.

## Fish and sharks

They come from waypoints. The height of the waypoint does not matter.

| Waypoint's tag | What comes | Local variables |
|---|---|---|
| `uw_shark` | a shark that hunts | string `uw_resref`: its blueprint: `nw_sharkmako`, `nw_sharkhammer`, `nw_sharkgoblin` (the game's), `uw_sharkwhite`, `uw_sharktiger`; float `uw_depth`: about how deep, less than 0 |
| `uw_fish1` | a shoal of small fish | float `uw_depth` |
| `uw_fish2` | a bigger shoal of tiny fish | float `uw_depth` |
| `uw_fish3` | a few big fish | float `uw_depth` |

A dead shark is replaced after 45 seconds. How strong they are is in `uw_c_config.nss`.

Give a shark some 15 metres of open water. It will not swim into the bed or the shore.

A shark of another model works if it swims level when it stands still, like the game's, and has animations named `uwbite` and
`uwflinch`. `sea/shark_anims.txt` shows ours; every model whose supermodel is `c_sharkmk` has them already. Two local variables on
its blueprint fit it to the script: float `uw_scale`, its size, and string `uw_manner`, nine numbers for how it swims (see
`UwSea_Manner` in `uw_i_sea.nss`; the last one, from its middle to its nose, matters most, or it bites from inside the diver).

## Plants, rocks and wrecks

Placeables 16503 to 16520 are ours: "Underwater, kelp 1" and so on. Any other placeable will do if it has no walkmesh.

- **Kelp that bends.** Give it the tag `uw_weed` and a local float `uw_tall`, its height in metres (3.5 for kelp 1 and 2, 2.5 for
  kelp 3, times its size).
- **Another size.** A local float `uw_scale` on any placeable in a diving area: 1.5 is half as big again.
- **Things nobody swims through.** Give them a tag that begins with `uw_solid` *before* you run the tool. It puts their shape into the bed, and
  divers go over them.
- Leave "static" off for things under water, or they can't be resized.

## Several diving areas

Run the tool once for each, with another `--name`. All the tiles can go into one hak.

## What the tool can't do

- One area has one water level. Water that lies higher (a pond on a hill) is left alone.
- Water with high cliffs all round has no way in on foot. Then people need a door or a script, and the tool tells you.
- With `--bank`, people step down through the edge of the grass. The bank is not drawn anew.
- Under a bridge or a pier that belongs to the tile, the walkmesh has only one level: the bridge's. There is no water to swim in there.
