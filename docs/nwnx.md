# The NWNX patches

Three small patches for [NWNX:EE](https://github.com/nwnxee/unified), in `nwnx/`. Diving works without them, but not as well.

| Patch | What it does | Without it |
|---|---|---|
| `0001` Events | adds `NWNX_ON_INPUT_DRIVE_BEFORE` and `_AFTER`: the movement keys a player holds (event data `FLAGS`: 1 walk forward, 2 back, 3 run, 4 sidestep left, 8 sidestep right) | keys are guessed from the way you slip sideways. You drift about two metres to the side, and the dive starts late. Nobody can leap from standing at an edge, only from a run |
| `0002` Tweaks | a player who comes near sees a running visual glide where it is now, not from its start | other swimmers and sharks can jump when they come into sight |
| `0003` Tweaks | the camera keeps the height a script gave it when the player's body is sent anew | about one leap in five shows a flash of the lake floor as you hit the water |

The two for Tweaks are on by default. `NWNX_TWEAKS_FIX_VISUAL_TRANSFORM_LERP_PROGRESS=false` and
`NWNX_TWEAKS_KEEP_CAMERA_HEIGHT=false` turn them off.

All three are offered to NWNX itself: [#1954](https://github.com/nwnxee/unified/pull/1954), [#1955](https://github.com/nwnxee/unified/pull/1955) and
[#1956](https://github.com/nwnxee/unified/pull/1956).

## Ready-built

`nwnx-underwater.zip`, on the release page, holds all plugins with the patches in them (build 8193.37, Linux). Use its whole `Binaries` folder.

## Build it yourself

The patches are made for commit `d3dc4ea79e` of the master branch (December 2026, build 8193.37).

    git clone https://github.com/nwnxee/unified.git
    cd unified
    git checkout d3dc4ea79e
    git am /path/to/nwn-underwater/nwnx/*.patch
    docker run --rm -v "$PWD":/nwnx/home ghcr.io/nwnxee/builder:latest \
      bash -c 'cd /nwnx/home && Scripts/buildnwnx.sh -j 8'

The result is in `Binaries`. The second patch changes a file of the API that all plugins share. So **use all of the new `Binaries`, with
`NWNX_Core.so`**: don't mix single plugins with an older build.

Then let your server use them. With the Docker image:

    docker run ... -v /path/to/unified/Binaries:/nwn/nwnx:ro ...

## Plugins

Core, Events, Creature, Damage, Object, Visibility, Player and Tweaks must be on. If you use `NWNX_CORE_SKIP_ALL=1`, name each one with `NWNX_EVENTS_SKIP=n` and so
on. Damage, Object, Visibility and Player are easy to forget: diving stays off without them, and the log says so.

## For the authors of other scripts

The event is useful outside the water too. It fires when the held keys *change*. Skipping it stops the step to the side, and nothing else.

    NWNX_Events_SubscribeEvent("NWNX_ON_INPUT_DRIVE_BEFORE", "my_script");
    ...
    int nKeys = StringToInt(NWNX_Events_GetEventData("FLAGS"));

The patches are under NWNX's own licence, the GPL 3, like the code they change.
