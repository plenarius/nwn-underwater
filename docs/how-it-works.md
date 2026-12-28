# How it works

## One floor, drawn at many depths

The game gives each creature a place on a walkmesh, and one place has one height. So depth is not a place here. All swimmers
stand on one smooth floor deep under the water, and are drawn higher with a visual transform (`TRANSLATE_Z`). The script knows each
one's depth: 0 at the surface, -3.0 three metres down.

The floor is under everything that is drawn, so nothing is between a click and the creature you click on. At the shore it comes up in
a ramp and meets the beach. That is why you can walk in.

Under the walkmesh's floor there is a second floor, the drawn bed. The area keeps its height for each square metre in local variables
(`uw_bed_0` and on). The script uses it to stop you at the bottom, and to keep the sharks out of the rocks.

## The keys

The client tells the server which way you move, but not which key you hold. Q and E are steps to the side. NWNX's walk events do not
show them. Our Events patch adds `NWNX_ON_INPUT_DRIVE_BEFORE`, which gives the held keys. In the water the script skips the step
to the side and turns Q into down and E into up. With W held too, you go at 40 degrees.

Without the patch the script sees your motion: if you slip sideways, it takes that for Q or E and puts you back.

A click on the water lands on the floor, far behind the place you meant. The script works out where the click passed your own depth,
and sends you there.

## The motion

`Uw_Tick` runs for each player in a diving area. Ten times a second it decides (`Uw_Think`): which keys, which fight, which pose.
Forty times a second it moves the body and the camera (`Uw_Frame`, which is small),
and eighty times over the ramp and in a dive, where the camera's height changes fast. A key asks for a speed and the body follows with
some weight. The bed and the surface brake it.

The client smooths a visual transform by itself when it is told to glide. Each frame sends a new glide, from where the body is now.
One bug in the game shows here: somebody who comes into sight during a glide sees it from the start. Our Tweaks patch
mends that.

The client draws a swimmer where they were a moment ago: a third of a second after a click, hardly at all with the keys. Over the
ramp that matters, for the floor is higher or lower there. `Uw_Lead` looks up where the swimmer was. If yours ride high going out and
low coming in, change `UW_LAG_CLICK`.

The camera's own collision is off in the water. The client looks for walls from the feet, which are under the drawn bed, so it would
pull the camera in and let it go again all the time.

## Fights

The rules think two fighters stand side by side, whatever their depths. So:

- when you attack something deeper, the script takes you to its depth;
- until you are there, no combat round begins (`NWNX_ON_START_COMBAT_ROUND_BEFORE` is skipped);
- a blow at something that slipped away in depth is a miss (`uw_hit`).

## Sharks

A shark never walks. Four times a second the script works out its place, heading, pitch and speed, and sends them as glides. It
roams, comes near, circles, charges, bites and breaks away. It bites by the script's own roll: a d20, 4 and your level against
your armour class (`uw_c_config.nss`). When you fight back it stays in front of you for two rounds at a time, so you can hit it.

Sharks and fish with no player within 45 metres do nothing.

## The files

| Script | What is in it |
|---|---|
| `uw_c_config` | every number you may want to change |
| `uw_load` | starts it all; finds the players in diving areas |
| `uw_event` | the NWNX events: keys, clicks, combat rounds, leaving |
| `uw_hit` | misses for want of reach |
| `uw_i_main` | the swimmer: depth, keys, motion, camera, the dead |
| `uw_i_pose` | which animation is played when |
| `uw_i_fx` | splashes, bubbles, sounds, blood, the wet glass |
| `uw_i_sea` | sharks, shoals and kelp |

## What it costs

Nothing when nobody is in a diving area, but a look at the player list once a second. In one, each player costs a small script 40 times a
second (80 over the ramp and in a dive) and each shark one 4 times a second.
