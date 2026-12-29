# The swim bodies and animations

## Where they come from

The swim bodies and the first animations are **Quevy**'s Swimming Pheno
([on the Vault](https://neverwintervault.org/project/nwn1/hakpak/original-hakpak/swimming-pheno)): a phenotype per race and sex, with a
way to tread water and a way to swim. `anim/base` has the animation models from it, `anim/bodies` the bodies.

A phenotype is only a skeleton. Your own armour and head go on it, so every outfit can swim.

## What we changed in Quevy's work

- The large body was phenotype 46. It is 87 now.
- Two bodies had another model's name inside (`pfh87`, `pfa87`).
- The two half-orc men pointed at another body's animations. They have the half-orc man's now.
- One body that belongs to no player race was left out.
- The bones are in the same order as in the game's own bodies, and there is a node for the belt.
- The legs kick, and a swimmer at rest treads water.
- The female human and the male half-orc swam 60 to 70 centimetres too high, with their waist out of the water. They were lowered.

## What we added

131 animations for each body, made by `anim/gen.py`:

- five of our own: `dv_idle` (treading water), `dv_swim` (the breast stroke, at a walk), `dv_dash` (the dolphin kick, at a run), `dv_down` and `dv_up`;
- every fight, parry, spell and gesture of the game, with the arms and the weapon as they are and the hips, legs and cloak afloat;
- falling, lying knocked down and dying, for water: the body goes limp and turns on its back.

The fights and spells are worked out from the game's own animations, which the tool reads from your copy of the game.

## The leaps

`anim/leaps` has the ways into the water, 42 animations of the walking body, all made by us. They have nothing to do with the swim bodies.

| Name | What |
|---|---|
| `leap_swan` | the dive from a run |
| `leap_dive` | the dive from standing |
| `leap_race` | a flat dive from a low bank |
| `leap_ball` | the cannonball |
| `leap_pole` | feet first, stiff |
| `leap_flail` | feet first, arms and legs waving |
| `leap_hop` | a small hop from a low bank |

Each has a second one, `..._lp`, that holds its last pose until the water. Each comes three times: as it is for humans and elves (and half-elves),
with `_O` for half-orcs and `_S` for dwarves, gnomes and halflings. If you make your own, keep the clock: the feet leave the ground 0.35 seconds after
the start (0.6 in `leap_dive`), and the last pose is reached 0.95 seconds after that. The first one holds that pose for two seconds more.

`anim/leaps.py` puts them into one model, `uw_leaps`, on the bones of the game's own animation models. How the game finds it is told in
[install.md](install.md#if-you-have-an-a_ba_custommdl).

## Make them again, or your own

    python3 anim/gen.py out            # all twelve
    python3 anim/gen.py out a_swimf    # one

It needs `NWN_ROOT`, and [cleanmodels](https://github.com/plenarius/cleanmodels) on the PATH to read the game's models. `build.sh`
does this and makes the models binary, which the game loads faster.

The poses are plain numbers in `gen.py`. `dive_set` has the five swimming ones, `fights` the list of the others.
