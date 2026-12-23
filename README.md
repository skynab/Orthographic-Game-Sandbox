# Orthographic-Game-Sandbox
Just a toy repository for noodling with a game.

Working title **Ashway**: a top-down action RPG with dialog and vehicle travel, built
in Godot 4.6. The full plan is in [docs/GAME_PLAN.md](docs/GAME_PLAN.md).

## Running it

Open `project.godot` in Godot 4.6 (Forward+ renderer) and press **F5**. It starts in
the **Marrow Gate outpost**. The Depot radios in, and you need to get through the
gate. Talk to Tobin the trader (at his stall) and Ilse the warden (by the gate); how
you handle them decides how it opens. The road beyond leads to the **combat arena**:
three waves of enemies. Clear them and press E / B to go again; die and the arena
restarts.

**F2** cycles test levels: the outpost, the arena, the movement course (slalom,
chicane, weave field, a ruler with a stripe every metre), and the original render
test room.

| Action | Keyboard + mouse | Gamepad |
|---|---|---|
| Move | WASD / arrow keys | Left stick / D-pad |
| Dash | Space | A |
| Melee (tap for a 3-hit combo) | Left mouse button (swings toward the cursor) | X |
| Aim, then release to fire | Hold right mouse button, aim with the mouse | Hold RT or RB, aim with the right stick |
| Use a med-kit | Q | Y |
| Talk / interact | E | B |
| Next line / pick a choice | E, Space, Enter or click; W/S or arrows to choose | A or B; stick or D-pad to choose |
| Restart a cleared arena | E | B |
| Next test level (debug) | F2 | |
| Toggle pixel snap (debug) | F1 | |

**How the fight works:**
- **Dash:** you can't be hurt mid-dash and you pass through enemies. Press dash again
  just as a dash ends to chain up to 3.
- **Ammo:** the gun has 4 shots (the yellow bar). Each melee hit refills half a shot.
- **Med-kits:** you carry 3 (the green crosses) and get one back per cleared wave.
- **Rusher** (purple): glows orange and draws a red strip on the floor, then lunges
  along it. Dash through it or step aside, then hit it while it recovers.
- **Gunner** (yellow): keeps its distance, glows pink and draws a sight line, then
  fires one slow shot.

## Writing dialogue

Conversations are plain-text `.dlg` files in `data/dialogue/`. Characters (name,
colours, portrait, voice pitch) are `.tres` files in `data/characters/`. The syntax is
in [docs/DIALOGUE.md](docs/DIALOGUE.md).

## Tuning

Everything is an exported value in the inspector:
- **Player** (`scenes/player/player.tscn`): the root node (run speed, ammo,
  med-kits, camera lead) and the states under `StateMachine` (`Dash`, `Aim`, `Melee`,
  `Heal`, `Hurt`).
- **Enemies** (`scenes/enemies/rusher.tscn`, `gunner.tscn`): the root (speed, attack
  and retreat range), `HealthComponent`, and the states (`Telegraph` wind-up length,
  `Attack`, `Recover` window).
- **Waves:** `WaveDirector` in `scenes/world/combat_arena.tscn`.
- **Camera:** follow, lead and shake on `PixelCamera` in `scenes/main.tscn`.

## How it's put together

- **Rendering:** `scenes/main.tscn` holds a `PixelView` (a `SubViewportContainer`)
  that renders the 3D world at 640×360 and upscales it with nearest filtering. Levels
  are loaded into its `World` node by the `SceneLoader` autoload. The HUD draws on top
  at window resolution.
- **Camera:** `scripts/camera/pixel_camera.gd` moves the orthographic camera in
  whole-pixel steps so edges don't crawl, and `pixel_view.gd` shifts the upscaled
  image by the leftover fraction so scrolling stays smooth.
- **Shaders:** `shaders/toon.gdshader` does banded lighting plus a per-mesh `tint`
  for hit flashes and telegraphs. `shaders/outline.gdshader` is a full-screen pass
  that draws outlines from the depth and normal buffers.
- **Characters:** the player and enemies are `CharacterBody3D`s driven by a reusable
  `StateMachine` (`scripts/components/`).
- **Combat** (`scripts/combat/`):
  - `HealthComponent`, `Hurtbox` and `Hitbox`: hitboxes use shape queries on the
    exact ticks an attack is live.
  - `Projectile`: ray-casts along its path each tick.
  - `DamageInfo`: carries the damage and knockback of one hit.
  - Hitstop and screen shake live in the `GameFeel` autoload.
- **Enemies** (`scripts/enemies/`): `Spawn → Chase → Telegraph → Attack → Recover`,
  with `Stagger` and `Dead`. Each enemy type only supplies its own `Attack` state.
- **Waves:** `WaveDirector` (`scripts/world/`) spawns waves at the spawn points
  farthest from the player.
- **Dialogue** (`scripts/dialogue/`):
  - `DialogueScript` parses a `.dlg` file and `DialogueRunner` steps through it.
  - `DialogueContext` is what conditions and `do` lines can call.
  - The `Dialogue` autoload runs modal and ambient conversations, and the UI listens
    to it (`DialogBox`, `AmbientPanel`, `BarkLayer`).
  - NPCs (`scripts/world/npc.gd`) start conversations through an `Interactable`.
