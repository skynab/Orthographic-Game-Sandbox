# Orthographic-Game-Sandbox
Just a toy repository for noodling with a game.

Working title **Ashway**: a top-down action RPG with dialog and vehicle travel, built
in Godot 4.6. The full plan is in [docs/GAME_PLAN.md](docs/GAME_PLAN.md).

## Running it

Open `project.godot` in Godot 4.6 (Forward+ renderer) and press **F5**. It starts in a
greybox test room.

| Action | Keyboard | Gamepad |
|---|---|---|
| Move | WASD / arrow keys | Left stick / D-pad |
| Toggle pixel snap (debug) | F1 | |

The other actions (dash, attack, shoot, interact, driving…) are already in the input
map but won't do anything until later phases.

## How the rendering works

- `scenes/main.tscn` holds a `PixelView` (a `SubViewportContainer`) that renders the 3D
  world at 640×360 and upscales it with nearest filtering. Levels are loaded into its
  `World` node by the `SceneLoader` autoload.
- `scripts/camera/pixel_camera.gd` moves the orthographic camera in whole-pixel steps
  so edges don't crawl. `pixel_view.gd` shifts the upscaled image by the leftover
  fraction so scrolling stays smooth. Press F1 in-game to compare with snapping off.
- `shaders/toon.gdshader` handles banded lighting. `shaders/outline.gdshader` is a
  full-screen pass on a quad under the camera that draws silhouette outlines and
  crease highlights from the depth and normal buffers.
