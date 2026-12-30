# nwn-underwater

[![A dive and a cannonball from a cliff, and a swim under water](docs/leap.webp)](https://plenarius.github.io/nwn-underwater/#leap)

*Click for the film with sound, or watch [the longer one, by day and by night](https://plenarius.github.io/nwn-underwater/#showcase).
They were filmed on Layonara, a persistent world. The village, the lake and the swimsuits are Layonara's and not in the download.*

Swimming and diving for Neverwinter Nights: Enhanced Edition.

Walk into the sea and you swim. Hold Q to go down and E to come up (the game's keys for a step to the side, if you have
changed yours); hold W as well to go at a slope. Walk and it is a breast stroke, run and it is a dolphin kick. Under water there is a
lit sea bed, shafts of light, kelp that bends out of your way, shoals that scatter, and sharks that circle, bite and can be
fought at any depth. Seen from the shore, what lies under the water shows through it.

[![A dive to the wreck, and a fight with a great white](docs/dive.webp)](https://plenarius.github.io/nwn-underwater/#dive)

*The wreck and the great white in the demo that comes with it. Click for the film with sound.*

From a height you leap in. Run off a cliff, a quay or a rock with deep water below it, and you dive. Two glowing feet show
where, and a ring on the water shows where you come down. A cannonball is there too, and two ways to jump feet first.

Players need no changed client, only the hak. The server needs [NWNX:EE](https://github.com/nwnxee/unified).

## Try it (five minutes)

You need the game and a server with NWNX:EE. Get `nwn-underwater.zip` from the release and unpack it.

1. Copy `hak/*.hak` to the `hak` folder and `modules/underwater-demo.mod` to the `modules` folder, on the server and on your
   own machine (the folder is `Documents/Neverwinter Nights`, on Linux `~/.local/share/Neverwinter Nights`).
2. Start the server with the module `underwater-demo` and these NWNX plugins on: Core, Events, Creature, Damage, Object,
   Visibility, Player, Tweaks. With
   the usual Docker image that is:

       docker run --rm -p 5121:5121/udp -v /path/to/home:/nwn/home \
         -e NWN_MODULE=underwater-demo -e NWNX_CORE_SKIP_ALL=1 -e NWNX_CORE_SKIP=n -e NWNX_EVENTS_SKIP=n \
         -e NWNX_CREATURE_SKIP=n -e NWNX_DAMAGE_SKIP=n -e NWNX_OBJECT_SKIP=n -e NWNX_VISIBILITY_SKIP=n -e NWNX_PLAYER_SKIP=n \
         -e NWNX_TWEAKS_SKIP=n nwnxee/unified

   The server's log says `nwn-underwater: ready`.
3. Join with any character (it gets a few levels), and walk north into the water. For a leap, run up one of the
   two tongues of rock and off its end. The high one is to the right, the low one to the left. Say `ball`, `pole`, `flail` or `dive`
   to choose how you leap.

It works with NWNX as it is. It works *well* with our three small patches to it: see [docs/nwnx.md](docs/nwnx.md). Without them
the server can only guess from the way you move which key you hold: you drift to the side, dives start late, and only a running start makes a leap.

## Put it in your module

- [Install it](docs/install.md): two haks' worth of files and one line of script.
- [Make your own diving area](docs/make-your-own-area.md): a tool that lays a swim floor under water you already have.

## How it is made

- [How it works](docs/how-it-works.md)
- [The NWNX patches](docs/nwnx.md)
- [The swim bodies and animations](docs/animations.md)
- [The shaders](docs/shaders.md)

To build the hak, the demo and the zip from source, see the top of [build.sh](build.sh).

## What it does not do

- There is no breath to hold: nobody drowns. The scripts know how deep each player is, so it is easy to add
  (`Uw_F(oPlayer, "d")`, metres, 0 at the surface and less below).
- Only players dive. Companions, summoned creatures and DMs stay as the game has them.
- To the rules everyone stands on one floor. Blows are stopped when two are too far apart in depth, and so are bites; spells
  with an area are not, and reach every depth.
- An area has one water level.
- A placeable with a walkmesh of its own stops a swimmer at every depth. Ours have none.
- In the water the camera stops at nothing. Close to a wreck, a rock or a steep bank it can end up inside.
- In a leap the player stands on the edge for the rules until the splash.
- A cloak is off while its owner swims, and from just before a leap. It is back on the shore.
- Seen from above, a very big single piece of a model (over 9 metres) is only a dark shape in the water.
- The shaders are changed copies of those of game version 8193.37. After a game update they may need to be done again.
- A player with a shader pack of their own (a user patch, or files in `override`) may see the whole world pink. See
  [If a player sees everything pink](docs/shaders.md#if-a-player-sees-everything-pink).
- Played only with the Linux desktop client, on an NVIDIA card. On a Mac with weak Intel graphics the picture was checked
  and is right, at 26 to 35 frames a second in 1920x1080. Windows, phones and tablets were not tried.

## Credits and licence

The swimming animations began as **Quevy**'s Swimming Pheno, and the wreck is **Brother Roth**'s. The great
white and the tiger shark are **PLUSH HYENA of DOOM**'s, the clam is **Vaéi**'s. Everyone is in
[CREDITS.md](CREDITS.md), with the terms of each part. Our own code is under the [MIT licence](LICENSE). **The sounds are not**: they are
licensed recordings that may go along with this project, but may not be sold or passed on as sounds by themselves.
