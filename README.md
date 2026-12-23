# Orthographic-Game-Sandbox
Just a toy repository for noodling with a game.

Working title **Ashway**: a top-down action RPG with dialog and vehicle travel, built
in Godot 4.6. The full plan is in [docs/GAME_PLAN.md](docs/GAME_PLAN.md).

## Running it

Open `project.godot` in Godot 4.6 (Forward+ renderer) and press **F5**. It starts in a
greybox movement course: a slalom, a chicane, a field of pillars and crates, a ramp,
and a ruler with a stripe every metre (the yellow ones are 3 m apart, one dash).

| Action | Keyboard + mouse | Gamepad |
|---|---|---|
| Move | WASD / arrow keys | Left stick / D-pad |
| Dash | Space | A |
| Aim (hold) | Right mouse button, aim with the mouse | RT or RB, aim with the right stick |
| Toggle pixel snap (debug) | F1 | |

**Chaining dashes:** press dash again just as a dash is ending (up to 3 in a row).
Pressing too early breaks the chain, so mashing doesn't work.

The other actions (attack, shoot, interact, driving…) are already in the input map
but won't do anything until later phases.

## Tuning movement

Select the `Player` scene's nodes in the editor and adjust their exported values:
`Player` (run speed, acceleration, camera lead), `StateMachine/Dash` (speed,
duration, chain window, cooldown, ghost trail) and `StateMachine/Aim` (move speed
while aiming). The camera's follow and lead speeds are on `PixelCamera` in
`scenes/main.tscn`.

## How it's put together

- `scenes/main.tscn` holds a `PixelView` (a `SubViewportContainer`) that renders the 3D
  world at 640×360 and upscales it with nearest filtering. Levels are loaded into its
  `World` node by the `SceneLoader` autoload.
- `scripts/camera/pixel_camera.gd` moves the orthographic camera in whole-pixel steps
  so edges don't crawl. `pixel_view.gd` shifts the upscaled image by the leftover
  fraction so scrolling stays smooth. Press F1 in-game to compare with snapping off.
- `shaders/toon.gdshader` handles banded lighting. `shaders/outline.gdshader` is a
  full-screen pass on a quad under the camera that draws silhouette outlines and
  crease highlights from the depth and normal buffers.
- The player (`scripts/player/`) is a `CharacterBody3D` driven by a reusable
  `StateMachine` (`scripts/components/`) with `Move`, `Dash` and `Aim` states, plus an
  `InputBuffer` so presses made slightly early still count. The `InputMode` autoload
  tracks whether you're on mouse + keyboard or a gamepad.
