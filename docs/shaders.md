# The shaders

## What is there

| File | What we did |
|---|---|
| `inc_uw_water` | ours: colour lost with distance, the net of light on the bed, the look from above |
| `inc_uw_screen` | ours: open water, the surface from below, shafts of light, specks, the waterline, water running down the glass |
| `inc_transform`, `inc_fog`, `fst`, `fsparticle`, `fsfbpostpr` | the game's, version 8193.37, with a few lines that call ours |
| `fswater` | the game's, with one line added: without it, scraps of bare ground show in shiny water along the picture's edges |

Outside a diving area they cost one comparison, and the picture is the game's.

## The switch

The scripts turn the water on for each player with `SetShaderUniformVec`, in slot 6:

- x: the height of the surface;
- y: 1 for on;
- z and w: water on the glass after a dive.

If another shader of yours uses slot 6, take another one. Change it in two places: `UW_SLOT` in `shaders/inc_uw_water.shd`, and
`Uw_Slot()` in `scripts/uw_c_config.nss`.

## With other shaders

If a hak of yours has one of the six changed files, the two must be put together by hand. Compare ours with the game's; all we added has `uw` or
`Uw` in it. To get the game's: `nwn_resman_cat --root "$NWN_ROOT" inc_fog.shd`.

## If a player sees everything pink

The menus are right, but the whole world is one flat pink. Then a shader didn't compile, most likely because the player has a
shader pack of their own, in a user patch or in `override`. The game builds each shader from many small files. Those in your hak win
over the player's, but the player's fill in all the others, and ours don't fit just any version of them.

The player has to take the other shader pack out. Don't try to settle it for everyone by putting the rest of the game's own `.shd`
files into your hak: phones need their own versions of those, and with the PC's an iPhone showed its whole interface pink.

## After a game update

1. Get the six files from the new version.
2. Compare them with the 8193.37 ones. If they are the same, you are done.
3. If not, put our lines into the new ones.
4. Put all eight into the `development` folder, start the game and look at the main menu. If a shader is broken, the menu is pink or black, and
   the log in `logs` says `CompileShader` with the line.

## What the game does with water

- The game draws shiny water over all that lies under it, so from above nothing could be seen. Our `inc_transform` moves the
  depth of things under water (not their place on the screen) to just over the surface, and `inc_uw_water` then colours them for the water
  they lie in.
- It can't tell a rock from a piece of the sea bed. It takes everything that is over 9 metres big, or that lies exactly on the
  5 metre grid, for ground, and leaves that to the game. So cut a big wreck into pieces: `chop` in `sea/mksea.py` does it.
- Colours painted on the vertices of a tile do nothing. The demo's shore gets its colours from a texture.
- A mesh whose normals are zero shows black specks. Some of the game's kelp has them; `mksea.py` mends that.
