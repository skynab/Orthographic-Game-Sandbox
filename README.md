# Orthographic-Game-Sandbox
Just a toy repository for noodling with a game.

Working title **Ashway**: a top-down action RPG with dialog and vehicle travel, built
in Godot 4.6. The full plan is in [docs/GAME_PLAN.md](docs/GAME_PLAN.md).

## Running it

Open `project.godot` in Godot 4.6 (Forward+ renderer) and press **F5**. On the
title screen, pick **New game** (or **Continue** once there's a save).

The HUD always shows your current job's next step, and control hints appear the
first time you need them.

1. **The outpost.** You start in the **Marrow Gate outpost**. The Depot radios in,
   and your Crawler is parked on the road beyond a locked gate. Talk to Tobin the
   trader (at his stall) and Ilse the warden (by the gate); how you handle them
   decides how it opens.
   - **Tobin** sells med-kits and a spare gun cell.
   - **Juno**, at the pump house, refuels, repairs and upgrades the Crawler for
     scrap, and once the gate is open she'll join your crew.
   - **Wen**, at the radio booth, hands out the Depot's jobs.
2. **Job one: The North Road.** Drive out and deliver the Depot's package to
   **Rust Pit** (three waves of scrappers). Come back any time to fight the pit
   again; every clear after the first pays a small purse of scrap.
3. **Job two: Pressure Drop.** Pick up a medical crate from Wen and take it to the
   **Pump Station** in the north-west.
   - Fight through the yard and the pump hall.
   - Route the pipes in the valve room to restore pressure.
   - Beat the **Sump Engine** in the sump.
   - Find who's waiting in the control room.
4. **Job three: The Last Crate.** Wen has one last job: a sealed Depot crate for the
   **Spillway**, the old dam in the south-east that waters the pump towns.
   - Fight through the yard, and read the shipping board in the gatehouse if you
     want to know what you're carrying.
   - Meet the Depot's agent on the dam. Hand over the crate, or don't.
   - The game has **three endings**. Which one you get depends on that choice and
     on how much your crew trust you. The epilogue that follows reflects what you
     did along the way.
   - Afterwards the game saves at Marrow Gate, so **Continue** lets you keep
     driving and finish side jobs.
5. **The crew.** Whenever you're out on foot, your crew stand beside the parked
   Crawler. Talk to them there: how you treat them changes how they feel about you
   (the pause menu's Crew page shows it), and two of them have side jobs.
   - **Juno: The Tern.** Ask about her mum's crawler. It went down on the salt
     flats east of Rust Pit, behind a nest of scrap rats. Bring back its fuel
     governor and the Crawler burns 20% less fuel from then on.
   - **Sable: Rook's Toll.** Ask why she left the scrappers. Her old boss Rook runs
     a toll gate at the Cut, and every ambush on the road is his. Pay him (Sable
     won't like it), fight him and his crew, or, if Sable trusts you enough, let her
     talk him down. Fight or talk, the ambushes stop.
   - **Tobin: Fresh Tracks.** Once the gate's open, ask Tobin why he looks worried.
     Wreckers robbed his supply cart on the main road east of the junction. Look at
     the cart, then follow the Wreckers' pale tyre tracks across the grass (at
     night they show up in the headlights). Where they fork, keep to the deeper,
     wider set; the lighter one is a decoy that ends at an empty buggy with a
     little scrap. The camp isn't on the map until you drive up on it. Beat
     Kettle's crew there, take back Tobin's crates (he pays 50 scrap, or 75 if
     you push your luck), and take their spotlight: a roof lamp that lights the
     ground well past the headlights.
6. **Juno's garage.** Ask Juno at Marrow Gate to upgrade the Crawler and her
   garage screen opens: fifteen upgrades in six branches (Drive, Hull, Fuel,
   Workshop, Arms, Rig), up to three tiers each.
   - Each tier needs the one above it.
   - **Paint jobs:** the garage's Paint page (Tab or Back/View switches pages, or
     ask Juno to paint the Crawler) has seven schemes, with a side view of the
     Crawler in each. A first coat costs 15 to 30 scrap; going back to one you've
     had is free. Two are rewards: the Tern's teal and cream with a tern on the cab
     (free, after Juno's job) and Wrecker rust (after Tobin's). The tread marks
     stay red whatever the paint.
   - The top Drive, Hull and Workshop upgrades also need a salvage part. There's a
     crate of salvage at the Old Test Track, one at the Pump Station and one at the
     Tern.
   - The field kit needs Juno in your crew.
   - Among the upgrades: an overdrive, a ram plow that makes ramming ambushes free,
     a reserve fuel can, storm filters and a scrap magnet.
   - **The roof gun** (Arms) turns an ambush into a road chase if you like:
     raider buggies come up behind and try to ram you while you drive and shoot.
     Wreck them all for their stash, or outrun them. With Sable aboard, her perch
     lets her pick them off too.
   - **The winch** (the garage's Rig column) hauls the Crawler across the
     Dustway's river at two cable crossings, north and south, where there's no
     bridge: big shortcuts to the far bank. Not with raiders chasing you.
   - **Night camps.** After dark, stop anywhere and press E to make camp. Your crew
     gather round a fire (two of them will talk to each other, too), and each has
     three fireside stories they don't tell by day, one a night, with choices that change how they feel about you (and a
     few the epilogue remembers). Sleep on the bedroll to wake at dawn on the
     next day at full health; with Juno aboard she patches a quarter of the hull
     overnight. Then you drive on from where you stopped.
   - **Day and night.** The clock moves as you drive (an hour per 450 m, about
     eight minutes of driving a day; fast travel takes its time too). Dusk turns
     the road warm, then blue and dark; the Crawler's headlights come on, stops
     light their lamps, and ambushes come more often. Hubs and zones keep their
     daytime light. The HUD shows the day and time.
   - **Freight.** The boards at Marrow Gate, Lowmarket and Kiln post paid deliveries to
     stops you've already been to. The deck holds two crates. Stop at a crate's
     stop to deliver it; pay goes by distance, and runs across the causeway pay
     most. Fragile goods pay more, but every crash or ram knocks a fifth off
     their price, down to 40%. Cargo shows on the HUD, the Status page and the
     map, and the stops it's bound for are marked in orange.
7. **The Drowned Reach.** At the Dustway's east edge, past the salt flats, a
   causeway crosses into a second region: a half-drowned city.
   - The shallows are slow and drink fuel, so keep to the causeway roads.
   - **Lowmarket**, a market on stilts, has Nell the harbourmaster, and Otto, who
     sells fuel, repairs and med-kits off a floating barge.
   - Nell's job, **The Drowned Light:** Wreckers hold the lighthouse island. Turn
     both tide valves to open the lighthouse, then light the lamp. Her charts make
     the shallows far cheaper to cross.
   - Her second job, **The Dredger:** the Wreckers' dredger is tearing out the old
     city's foundations. Fight through their yard up the north causeway, and stop
     the **Dredger** in the dock basin. It's a boss with three phases:
     - a claw sweep across a marked red wedge (get behind it, or dash through)
     - mud barrages
     - a slam when you're close
     - charges that stun it if it hits a wall
     - packs of scrap rats

     Beating it ends the ambushes in the Reach.
8. **The Ashway** (in progress). Once Rook's toll is settled (paid, talked down
   or beaten), a stop opens between the Cut's cliffs: the old highway north into
   hills that burned long ago, up to the Depot's Upper Works. It's green
   regrowth now, with grey ash fields that are slow, drink fuel and hold deep
   tracks. The highway switchbacks up between rocky ridges (scree gaps make rough
   short cuts), past Depot pylons, a fire lookout, Kiln's brick chimneys in the
   west and the dry aqueduct, to the dam at the top.
   - **Kiln**, the hill town at the end of the branch road west, is built of
     brick and kilns round a well that's been dry for three summers. **Tamsin**
     runs it and knows where the water goes: down the highway in the Depot's
     armoured tanker. **Bram** sells fuel, welding and med-kits. Ask Tamsin for
     work and she'll point you to **Orrin**, a Depot engineer hiding in the end
     kiln. Kiln has a freight board, and the other boards send freight there
     once you've been.
   - **Depot checkpoints** stand where ambushes would on the Ashway's road: a
     striped barrier, a guard hut and two guards in Depot grey. Pay the 20-scrap
     toll, let Sable bluff you through (if she trusts you), ram it with the plow,
     or turn back. Drive through it down and it snaps: that costs hull without
     the plow, and a Depot patrol comes after you.
   - **At night, Depot searchlights** on masts beside the highway sweep the
     road. Get caught in the light and a patrol of grey buggies gives chase;
     outrun them, or shoot them with the roof gun.
   - The Works and its jobs come next (see
     [docs/REGION_ASHWAY.md](docs/REGION_ASHWAY.md)).
9. **On the road.**
   - **Fuel and hull:** watch both. Sand drinks fuel, and rubble and rocks dent the
     hull. You can see the hull on the Crawler itself: under three quarters it's
     scuffed and dented, under half the bumper hangs crooked, a panel flaps, loose
     bits rattle and the engine smokes, and under a quarter there are holes, a
     cracked windscreen, dark smoke, a coughing engine and a flickering headlight
     (and the radio tells you to get it seen to). Crashes throw sparks by then.
   - **Tread marks:** the Dustway's open ground is grassland, and the Crawler's back
     wheels leave two red tracks behind it wherever it drives (not through water).
     They fade out after about half a minute. Raider buggies leave pale ones.
     The ground shapes them: roads only show skids and hard braking, sand takes
     wide, soft ruts that blow over quickly, rubble leaves broken tracks, and the
     Reach's mud holds deep ones twice as long. A dust storm wears them all away.
   - **Road events:** things happen every few hundred metres: a hitchhiker, ambushes
     (ram through, or get out and fight), a stranded trader, and dust storms.
   - **The wreck:** a wrecked green truck by the road is worth stopping for.
   - **Getting out:** drive up slowly to a stop and press E.
   - **Fast travel:** from the Crawler, open the pause menu and pick **Travel** to
     drive straight to any stop you've visited on this map. It costs the fuel the
     drive would, and nothing happens on the way.
   - **Old Test Track:** still there if you want the movement course.
10. **Saving.** There are three save slots: pick one when you start a new game,
   or load one from the title. The game saves on its own whenever you arrive somewhere and when you
   close the window, and you can save from the pause menu. Continue puts you back
   exactly where you were.

**F2** cycles levels: the outpost, the overworld, the Pump Station, the arena, the
movement course, the original render test room, the Tern, the Cut, the Spillway, the
Reach, Lowmarket, the Drowned Light, the Dredge Yard, the Wrecker Camp, a night
camp, the Ashway and Kiln. **F3** shows a debug readout.

Everything you see and hear is generated in code: low-poly models built at
runtime, and chiptune music, sound effects and ambient beds (wind, water)
synthesized at startup. There are no
art or audio files. The music is rendered once on a background thread and cached
in `user://audio_cache` (about 8 seconds for all nine tracks, the one a level is
waiting for first). Each track is a 32-bar song, about one to two minutes,
before it loops.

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
| Drive: throttle / brake and reverse | W / S (or arrows) | RT / LT |
| Steer | A / D (or arrows) | Left stick |
| Handbrake (slide) | Space | A |
| Roof gun, in a road chase (hold to fire) | Left mouse button or F, aim with the mouse | RB, aim with the right stick (at rest it picks the nearest raider) |
| Get out at a stop / investigate | E (when slow) | B |
| Next level (debug) | F2 | |
| Debug readout | F3 | |
| Pause menu (status, items, journal, map, crew, fast travel, options, save/load) | Esc | Start |
| Map (straight to the pause menu's Map page) | M or Tab | Back / View |
| Toggle pixel snap (debug) | F1 | |

On foot, the courier leaves boot prints (left, right, pointing the way you walked)
and a dash leaves a scuff along the ground. Enemies leave prints too (scrap rats
little paw prints, brutes big ones), so you can read where a fight went. They
fade after a few seconds, like the Crawler's tracks. Options > Tracks, prints
turns them all off (except the Wrecker trail in Tobin's job, which you need).

**How the fight works:**
- **Dash:** you can't be hurt mid-dash and you pass through enemies. Press dash again
  just as a dash ends to chain up to 3.
- **Ammo:** the gun has 4 shots (the yellow bar). Each melee hit refills half a shot.
- **Med-kits:** you carry 3 (the green crosses) and get one back per cleared wave.
- **Rusher** (purple): glows orange and draws a red strip on the floor, then lunges
  along it. Dash through it or step aside, then hit it while it recovers.
- **Gunner** (yellow): keeps its distance, glows pink and draws a sight line, then
  fires one slow shot.
- **Brute** (big, grey, shield and hammer): blocks everything from the front,
  bullets included, and turns slowly. Get behind it, or break its guard with the
  third hit of a combo. After its hammer smash it's open while it recovers.
- **Swarmers** (small, orange): packs of four. Fast, but one hit each.
- **Turret** (a gun on a sandbag ring): it can't move and turns slowly. It draws a
  sight line, then fires a five-shot burst that follows you, but not fast enough to
  keep up with a dash or a sideways run. Get close and circle it.
- **Mortar** (olive coat, a tube on his back): he hangs back and fires over walls.
  Red circles show where his three shells will land, about a second later. Step
  out, or dash through the blast. The shells hurt his own side too.

## Options and accessibility

Options are on the title screen and in the pause menu:
- volume (master, music and effects)
- screen shake (off / low / full), gamepad rumble (off / low / full), hitstop
  on/off, and reduced flashing
- text speed (up to instant) and fullscreen
- tracks and prints on the ground, on or off
- **Assist:** three extra health pips, and/or slower enemy wind-ups (every
  telegraph, boss wind-up and mortar warning lasts half as long again)
- **Warnings: high contrast:** every attack warning in one bright yellow instead
  of reds, oranges and pinks
- **Controls**, to rebind every action for keyboard/mouse and gamepad

Settings are saved to `user://settings.cfg`. Prompts and hints always show your
current bindings.

## Builds

```powershell
& "path\to\Godot_v4.6.2-stable_win64_console.exe" --headless --path . --export-release "Windows Desktop" build/windows/Ashway.exe
```

Presets: **Windows Desktop** (`build/windows/Ashway.exe`) and **Linux (Steam Deck)**
(`build/linux/Ashway.x86_64`). `build/` is ignored by git. To smoke-test a build,
run it with `--headless -- --self-check`. It loads every data file, dialogue and level,
prints a report, and exits 0 if everything is fine. Run it with `-- --new-game` to
skip the title screen.

## Tests

`tests/playthrough.tscn` plays the main story from a new game to an ending, through
the game's own conversations, stops, puzzle and fights (the courier can't be hurt,
and fights are won by force). It checks the story's wiring at each step:

```powershell
& "path\to\Godot_v4.6.2-stable_win64_console.exe" --headless --audio-driver Dummy --path . --fixed-fps 60 res://tests/playthrough.tscn
```

It prints a line per check and ends with `PLAYTHROUGH OK` (exit code 0), or
`PLAYTHROUGH FAILED: n`.

`tests/side_playthrough.tscn` runs the same way and covers the side content:
- the bribe through the gate, the hitchhiker and an ambush
- both crew side jobs, the garage and fast travel
- the Drowned Reach and the assists
- the Free Road ending

`tests/edge_cases.tscn` covers dying in every fight zone (and mid-boss), and the
Depot's ending. `tests/road_chase.tscn` covers the roof gun and road chases, and
`tests/freight.tscn` the freight boards and deliveries, `tests/day_night.tscn`
the road clock, lighting and headlights, `tests/winch.tscn` the winch
crossings, `tests/portraits.tscn` the painted portraits, `tests/roadside.tscn`
the people road events put by the road, `tests/audio.tscn` positional sound
and the music's song form, `tests/tread_marks.tscn` the green ground and the
Crawler's tread marks, `tests/fresh_tracks.tscn` Tobin's job: the Wreckers'
trail, their camp and the spotlight, `tests/paint.tscn` the paint jobs, and
`tests/damage.tscn` the hull's damage on the Crawler, `tests/camp.tscn` night
camps, `tests/footprints.tscn` the courier's footprints, `tests/ashway.tscn` the
Ashway map, `tests/kiln.tscn` Kiln, and `tests/checkpoint.tscn` the Ashway's
checkpoints and searchlights. `tests/gamepad.tscn` drives every menu with gamepad buttons only,
as on a Steam Deck. `tests/perf.tscn` is a frame-rate sweep of every level. It needs a
window, so leave out `--headless`:

```powershell
& "path\to\Godot_v4.6.2-stable_win64_console.exe" --path . res://tests/perf.tscn
```

The tests keep their saves in `user://test_saves` and their settings in
`user://test_settings.cfg`, so running them never touches your own save slots or
options. Exported builds leave `tests/` out.

## Adding content

- **Items:** `data/items/*.tres` (`ItemData`).
- **Jobs:** `data/quests/*.tres` (`QuestData`: a title and one line per stage).
- **Crawler upgrades:** `data/vehicle_parts/*.tres` (`UpgradeData`).
  - Each upgrade has its costs per level, the stats it raises (the stat list is in
    `scripts/resources/upgrade_data.gd`) and a line Juno says once it's fitted.
  - Its place in the tree: a branch (`drive`, `hull`, `fuel` or `workshop`) and a
    tier (0 to 2).
  - What it needs first: earlier upgrades (`requires`), a salvage item used up when
    it's fitted (`part`), or a crew member aboard (`crew`).
  - Salvage crates are `scenes/props/salvage_crate.tscn` with an `id` and an `item`.

The `Database` autoload picks new files up automatically. Conversations start,
advance and finish jobs with `do start_quest("id")`, `do set_quest_stage("id", 1)` and
`do complete_quest("id")`.

## Writing dialogue

Conversations are plain-text `.dlg` files in `data/dialogue/`. Characters (name,
colours, portrait, voice pitch) are `.tres` files in `data/characters/`. The syntax is
in [docs/DIALOGUE.md](docs/DIALOGUE.md).

Portraits are painted in code by `PortraitPainter` from each character's file: the
hat their model wears, plus the Portrait group (hair style and colour, beard, brows,
age lines, a scar, an earring). They're 37×37 pixels, shown at 2× in the dialog box
and 1× in the corner panel, and they talk and blink. Set `portrait` to a texture to
use drawn art instead.

## Tuning

Everything is an exported value in the inspector:
- **Player** (`scenes/player/player.tscn`): the root node (run speed, ammo,
  med-kits, camera lead) and the states under `StateMachine` (`Dash`, `Aim`, `Melee`,
  `Heal`, `Hurt`).
- **Enemies** (`scenes/enemies/rusher.tscn`, `gunner.tscn`): the root (speed, attack
  and retreat range), `HealthComponent`, and the states (`Telegraph` wind-up length,
  `Attack`, `Recover` window).
- **Waves:** `WaveDirector` in `scenes/world/combat_arena.tscn`.
- **Crawler** (`scenes/vehicle/crawler.tscn`): speed, acceleration, steering, grip,
  handbrake, fuel use and impact damage. Ground types are in
  `scripts/vehicle/terrain.gd`.
- **Camera:** follow, lead and shake on `PixelCamera` in `scenes/main.tscn`. A level
  can override the scale and follow speed with `camera_pixels_per_unit` /
  `camera_follow_speed` on its root (the overworld does).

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
  - Hitstop, screen shake and rumble live in the `GameFeel` autoload. Every
    shake also rumbles the pad, so new hits get rumble for free.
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
- **Art** (`scripts/art/`): `Humanoid` (people, with hats, scarf, backpack and rifle
  options, and procedural animation), `ScrapHound`, `SumpEngine`, and
  `ToonMaterials` (shared materials and box/cylinder helpers). Props are small
  scenes in `scenes/props/`.
- **Audio** (`scripts/audio/`): `ChipSynth` renders tones; `SfxBank` (effect
  recipes) and `MusicComposer` (chord progressions and styles) build on it. Levels
  pick music with a `music_track` property on their root. Sounds that happen
  somewhere in the world go through `AudioManager.play_sfx_at(id, position)`, which
  pans them toward their side of the screen and quietens them off-screen; the
  player's and the Crawler's own sounds, the UI and story beats stay centred
  (`play_sfx`).
- **The Pump Station** (`scenes/world/zones/`, `scripts/world/`, `scripts/enemies/boss/`):
  - `PipePuzzle` is the valve puzzle.
  - `FlagDoor` is a door driven by story flags.
  - `Pickup` is a searchable stash.
  - The boss's states live in `scripts/enemies/boss/`.
- **Road events:** `RoadEvents` on the overworld, with the conversations in
  `data/dialogue/road.dlg`.
- **State and saving:**
  - `GameState` holds everything that persists.
  - `SaveManager` writes it, plus where you are, to JSON, and autosaves on
    `EventBus.arrived`.
  - `Database` holds the data resources.
  - `scripts/ui/` has the title screen, pause menu and HUD toasts (`EventBus.toast`).
- **Travel** (`scripts/world/`, `scripts/vehicle/`):
  - `SceneLoader.travel(path, spawn_id)` fades out, swaps the level, and places the
    player or Crawler at the `SpawnPoint` with that id.
  - Overworld stops are `PointOfInterest` nodes. `ChatterTrigger` areas play radio
    chatter once, and a `TalkSpot` is a conversation attached to a thing (the wreck).
  - The `Crawler` drives on `TerrainZone` areas, and a `ParkedCrawler` in each zone
    takes you back to the overworld.
