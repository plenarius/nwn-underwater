# The swim bodies and animations

## Where they come from

The swim bodies and the first animations are **Quevy**'s Swimming Pheno
([on the Vault](https://neverwintervault.org/project/nwn1/hakpak/original-hakpak/swimming-pheno)): a phenotype per race and sex, with a
way to tread water and a way to swim. `anim/base` has the animation models from it, `anim/bodies` the bodies.

A phenotype is only a skeleton. Your own armour, head and cloak go on it, so every outfit can swim.

## What we changed in Quevy's work

- The large body was phenotype 46. It is 87 now.
- Two bodies had another model's name inside (`pfh87`, `pfa87`).
- The large male half-orc and the usual one used the female's animations' place or the wrong one; they use the male's now.
- One body that belongs to no player race was left out.
- The bones are in the same order as in the game's own bodies, and there is a node for the belt.
- The legs kick, and a swimmer at rest treads water.
- The female human and the male half-orc swam 60 to 70 centimetres too high, with their waist out of the water. They were lowered.

## What we added

128 animations for each body, made by `anim/gen.py`:

- five of our own: `dv_idle`, `dv_swim`, `dv_down`, `dv_up`, `dv_dash`;
- every fight, parry, spell and gesture of the game, with the arms and the weapon as they are and the hips, legs and cloak afloat;
- falling, lying knocked down and dying, for water: the body goes limp and turns on its back.

The fights and spells are worked out from the game's own animations, which the tool reads from your copy of the game.

## Make them again, or your own

    python3 anim/gen.py out            # all twelve
    python3 anim/gen.py out a_swimf    # one

It needs `NWN_ROOT`, and [cleanmodels](https://github.com/plenarius/cleanmodels) on the PATH to read the game's models. `build.sh`
does this and makes the models binary, which the game loads faster.

The poses are plain numbers in `gen.py`. `dive_set` has the five swimming ones, `fights` the list of the others.
