# Ideas (undecided, for the owner to review)

## Crosshair / aim aids
Current state: a `Reticle` TextureRect exists in `World.tscn` under `UI/CanvasLayer/GameplayUI`, with `visible = false`. Aiming relies on player skill on purpose.

Options if an aid is wanted later:
1. **Reticle only when the draw is complete.** Show it once `draw_time` has passed after pressing Aim, hide it on release or after a shot. Acts as feedback, not as a help to aim.
2. **Reticle as an unlockable skill.** Add it to the skill tree (the tree already exists). Players who want the aid pay a skill point.
3. **Keep it off.** No change, aiming stays pure skill.

## Draw strength (from the skill tree)
`draw_time` (in `Player.gd`) is a fixed 1.07 s, the length of the Aim animation. A partial draw could give a slower arrow (`arrow_speed`), which would fit the planned Draw Strength skill.
