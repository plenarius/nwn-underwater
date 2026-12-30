# How it works

## One floor, drawn at many depths

The game gives each creature a place on a walkmesh, and one place has one height. So depth is not a place here. All swimmers
stand on one smooth floor deep under the water, and are drawn higher with a visual transform (`TRANSLATE_Z`). The script knows each
one's depth: 0 at the surface, -3.0 three metres down.

The floor is under everything that is drawn, so nothing is between a click and the creature you click on. At the shore it comes up in
a ramp and meets the beach. That is why you can walk in.

Under the walkmesh's floor there is a second floor, the drawn bed. The area keeps its height for each square metre in local variables
(`uw_bed_0` and on). The script uses it to stop you at the bottom, and to keep the sharks out of the rocks.

At the area's edge both floors are taken to go on as they were. `GetGroundHeight` answers with a height of its own past the edge (-6.00
in our areas), and the script looks a little ahead of a swimmer: without that, everybody at the edge is thrown up.

## The waterline

At the surface the feet are drawn 0.9 m under it, and 0.12 m deeper for everyone but dwarves. The swim animations hold the neck at about
the same height for every race and both sexes, so a swimmer's size does not count (`appearance.2da`'s `WALKDIST` misled us there). If you
use other swim animations, measure their neck and change `UW_NECK` or that number in `Uw_Tick`.

## The dead

A dead diver sinks to the bed and lies along its slope. Three things made them float:

- the dead pose takes 12 seconds to settle, so it is played three times as fast until the body lies;
- the settled pose holds the back 0.15 m over the feet's place (`UW_LAID`);
- a level body on a sloping bed has its head over the drop.

`GetIsDead` is true for the dying too, and somebody can log in dead or dying. The script lays them on the bed at once. That a
character who left while dying goes on dying is up to your own login script: `NWNX_Object_SetCurrentHitPoints` with a number below
zero does not start it, and leaves them on their feet. Damage does.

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

The stroke follows the gait: the swim body's walk is the breast stroke and its run the dolphin kick (`uw_i_pose`). So the client changes from one
to the other by itself, the moment the player does.

The client smooths a visual transform by itself when it is told to glide. Each frame sends a new glide, from where the body is now.
One bug in the game shows here: somebody who comes into sight during a glide sees it from the start. Our Tweaks patch
mends that.

The client draws a swimmer where they were a moment ago: a third of a second after a click, hardly at all with the keys. Over the
ramp that matters, for the floor is higher or lower there. `Uw_Lead` looks up where the swimmer was. If yours ride high going out and
low coming in, change `UW_LAG_CLICK`.

The camera's own collision is off in the water. The client looks for walls from the feet, which are under the drawn bed, so it would
pull the camera in and let it go again all the time.

The one thing the camera must not do is to go into a cliff: from inside a rock nothing is drawn. So four times a second the script looks how
much room there is behind the swimmer (`Uw_RoomAt`). Where there is little, the camera comes nearer and looks down from higher up. In open
water it is left to the player.

Which way the camera looks is always the player's, except in a leap. `SetCameraFacing(-1.0, ...)` with a transition type should keep the
direction, but the client then takes its own angle, in degrees, for radians and turns to anywhere. Without a transition it does keep it.
So the script makes the move itself, in small steps (`Uw_Pan`).

## Leaps

On land the script looks ten times a second for an edge ahead with deep water below (`uw_i_high`). A leap then goes like this:

1. The body stays on the edge. It is drawn on its way out and down, with one glide for the spring and one for the fall. The animation is of the
   player's own body, and stays in place itself.
2. The camera can't follow a body that is only drawn elsewhere. So invisible objects are laid out along the way, and the camera goes from
   one to the next. The client needs about half a second to hear of them, so they are laid when an edge comes near, not at the leap.
   A client is told of some 20 new objects a second, the nearest first, and a camera sent to one it has not heard of loses its way. So one
   every 24 cm is laid first, and one more between each two only when those have arrived. After a very short run-up there is no time for that, and
   the camera goes in the longer steps. Its height is sent 160 times a second: at 40 every third picture stood still, and the fall jittered.
3. A moment after the splash the player is put into the water, out of sight, and the swim body goes on there. Then the dive goes on as any other, with some
   of the fall's speed.

A runner still holds the key at the edge, and a client whose player runs drops any animation it is told to play. So the player's feet are held first,
and the leap begins when the server hears of no more steps, 0.3 to 0.6 seconds later. They are not turned either, for the same reason: a glide to the
side brings them to the ring.

The feet at the edge and the ring on the water are placeables that only that player is shown (`uw_i_mark`).

The splash is heard from an invisible object where the player comes down, made at the start of the leap and gone after 12 seconds. The player's own
place is still up on the edge then, and a client plays no sound of an object it has only just been told of. All sounds go out through
`NWNX_Player_PlaySound`, to everyone within 40 metres: the game's own `PlaySound` is an action, and waits until a swimmer stops.

The cloak is taken off for a swim or a leap, because the bones of a cloak know none of these animations, and a client that changes the body
under a cloak loses it from sight. Ashore it is shown, and once more after 1.5 seconds, for a client that missed it. A runner's goes a little
before the edge: a change of clothes sets the camera back to its usual height, and in the air that would be a jerk.

Without our Events patch the server doesn't know that W is held. Then whoever runs at the edge without having clicked is taken to hold it, and a leap from
standing is not possible.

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
| `uw_i_high` | leaps from a height |
| `uw_i_mark` | the feet at the edge and the ring on the water |
| `uw_i_pose` | which animation is played when |
| `uw_i_fx` | splashes, bubbles, sounds, blood, the wet glass |
| `uw_i_sea` | sharks, shoals and kelp |

## What it costs

Nothing when nobody is in a diving area, but a look at the player list once a second. In one, each player costs a small script 40 times a
second (80 over the ramp and in a dive, 160 in a leap) and each shark one 4 times a second.
