# Game Plan: Top-Down Action RPG with Dialog and Vehicle Travel (Godot 4.6)

*Working title: **Ashway** (a placeholder, change it freely)*

The goal is a fast, stylish top-down action game in the vein of the "pixel-art action
drifter" genre (dash-heavy melee, ranged weapons, moody ruins, light exploration
puzzles), with two additions that set it apart:

1. **Talking to people:** branching conversations, a crew of companions, and choices
   that change the world.
2. **The road between places:** you drive a salvaged land vehicle across an overworld,
   managing fuel and damage, with events and crew chatter along the way.

All names, characters, setting and art direction below are original to this project.

---

## 1. Concept

**Premise.** Old highways still connect the drowned cities of a collapsed world. You
are a courier who inherited a half-dead land-crawler (the **Crawler**) and the debt
that came with it. Each job sends you down the road to a ruined zone where old
machines still guard what's left. The people you pick up along the way ride with you,
and each has their own reasons for being there.

**Design pillars**

| Pillar | What it means in practice |
|---|---|
| **Tight, readable combat** | Instant response, a dash that can be chained, clear enemy tells, hitstop and screen shake on every hit. |
| **People worth talking to** | Short, punchy conversations. Every choice sets a flag the game uses later. The crew react to where you are and what you did. |
| **The journey matters** | Driving is short, eventful and optional once mastered (fast travel). The Crawler is your home base and your progression tree. |

**Core loop**

```
Hub outpost ──► Take a job / talk / upgrade the Crawler
     ▲                          │
     │                          ▼
Deliver, get paid,       Drive the overworld (fuel, road events, crew chatter)
story advances                  │
     ▲                          ▼
     └──── Explore a zone on foot (combat, puzzles, loot, story NPCs)
```

---

## 2. Key technical decision: 3D with an orthographic camera

Given this repo's name, the recommendation is **low-poly 3D rendered at low resolution
through an orthographic camera**, made to look like pixel art, rather than pure 2D.

| | 3D orthographic (recommended) | Pure 2D (TileMapLayer + sprites) |
|---|---|---|
| Vehicle | Rotates smoothly in any direction for free | Needs 8–16 directional sprites per vehicle |
| Characters | 8-direction animation for free from one model | Every animation drawn per direction |
| Lighting | Real lights, shadows, fog, day/night | Faked with shaders and layers |
| Art skill needed | Blender (low-poly) + small textures | Pixel animation (Aseprite) |
| Main risk | Pixel "shimmer" when the camera moves (solvable, see 2.2) | Art volume |

If you'd rather draw everything by hand, the systems in this plan still apply: swap
`CharacterBody3D` → `CharacterBody2D`, `Area3D` → `Area2D`, etc.

### 2.1 Rendering setup

- **Renderer:** Forward+ (needed for the depth/normal post-process outlines). Use
  Compatibility only if you target the web.
- **Low internal resolution:** the 3D world renders into a `642×362` `SubViewport`
  (640×360 plus a 1-pixel margin for the sub-pixel shift), upscaled with nearest
  filtering. The window uses base size `640×360`, stretch mode `canvas_items`, scale mode
  `integer`, and a default size of `1280×720` (2×); fullscreen at 1080p gives 3×. A
  1920×1080 window doesn't fit a 1080p desktop's work area, which drops it to a blurry
  non-integer scale. UI draws at window resolution, so dialog text stays crisp.
- **Camera:** `Camera3D` with `projection = Orthogonal`, fixed rotation (yaw 0°, pitch about
  −50°), so screen axes line up with world X/Z and 8-way movement feels natural.
- **Look:** a toon spatial shader (2–3 light bands), a full-screen outline pass using the
  depth and normal buffers, hard (unfiltered) shadows, nearest-filtered textures, a
  limited palette, colored fog.

### 2.2 Shimmer fix (prototype this first)

Moving an orthographic camera by sub-pixel amounts makes edges crawl. The standard fix:

1. Snap the camera's position to the size of one screen pixel in world units, in
   camera space.
2. Offset the final upscaled image by the leftover sub-pixel amount so scrolling still
   looks smooth.

This is the riskiest visual system, so it is part of Phase 0.

---

## 3. Systems design

### 3.1 Player on foot

- `CharacterBody3D` + a small state machine: `Idle`, `Run`, `Dash`, `Melee`, `Aim/Shoot`,
  `Heal`, `Interact`, `Hurt`, `Dead`.
- **Movement:** acceleration and friction tuned for snappy stops; input is converted from
  screen space to the XZ plane.
- **Dash:** short burst with invulnerability frames; can be chained with good timing
  (upgradable). Input buffering (~100 ms) on dash and attack.
- **Melee:** 3-hit combo in the facing direction, small forward lunge, and each hit
  **recharges ranged ammo**, which rewards staying aggressive.
- **Ranged:** aim with the right stick or the mouse (raycast from the camera to the ground
  plane). Weapons are data resources.
- **Healing:** a limited number of carried med-kits with a short, interruptible use
  animation.
- **Controls:** keyboard + mouse and gamepad from day one.

### 3.2 Combat framework (reusable components)

| Component | Role |
|---|---|
| `HealthComponent` | HP, damage, death signal, i-frames |
| `Hitbox` (`Area3D`) | Deals a `DamageInfo` (amount, knockback, source) |
| `Hurtbox` (`Area3D`) | Receives hits, forwards to Health |
| `HitFeedback` | Hitstop (brief `Engine.time_scale` dip with an unscaled timer), flash, shake, particles, SFX |
| `EnemyBrain` | State machine: `Idle → Notice → Approach → Telegraph → Attack → Recover` |

- Enemies path with `NavigationRegion3D` + `NavigationAgent3D`.
- Every attack has a visible **telegraph** (flash, wind-up pose, ground marker).
- Starting roster: a melee rusher, a ranged turret, a shielded brute, a swarmer,
  and one boss per zone.

### 3.3 Dialog system

**Built in-house** (Phase 3), as a small plain-text format: `.dlg` files with
sections, choices, conditions, `do` effects and `{interpolation}`, run against
`GameState`. Writers get plain text that diffs well in git, with no third-party
add-on to keep in step with Godot updates. The syntax is in
[DIALOGUE.md](DIALOGUE.md). If it ever outgrows this, the **Dialogue Manager** add-on
uses a similar text format, and **Dialogic 2** offers a visual editor.

Features to build on top:

- **Dialog box UI:** portrait, name plate, typewriter text, and a skip/advance button.
  Each character gets **voice blips** (a short pitched sound per letter), which adds
  personality with no voice acting.
- **Choices** with conditions (`if has_item("fuse")`) and effects (`set_flag`,
  `give_item`, `add_affinity("mara", 1)`).
- **Barks:** one-line floating text over NPCs and the crew, for ambient life and combat
  callouts.
- **Road chatter:** crew conversations that play in a small corner panel *while you
  drive*, triggered by distance traveled, location, or story flags. They never pause
  gameplay.
- **Crew affinity:** a hidden per-companion relationship value that unlocks personal
  side quests and changes endings.
- **Character data:** `CharacterData` resource (name, portrait set, blip pitch, color).

### 3.4 Vehicle travel

**Structure:** the overworld is a **separate scene** at "map scale" (a miniature world
with landmark models), not a seamless continuation of the on-foot zones. That avoids
world streaming and lets each mode be tuned on its own.

**Driving model:** an arcade controller on `CharacterBody3D` (or a `RigidBody3D` with
raycast "wheels" if you want bounce). `VehicleBody3D` tends to feel too much like a
simulation from a top-down view.

- Steering rate scales with speed. Lateral grip is reduced on the handbrake for a drift.
- Terrain types: **road** (fast), **sand** (slow, burns fuel), **rubble** (damages hull),
  **water** (impassable until an upgrade).
- Resources: **fuel** (range limit), **hull** (repairs cost scrap), **cargo** slots (jobs).
- **Points of interest** are trigger areas. Drive in and the "Stop here?" prompt loads
  the zone scene with you standing next to the parked Crawler.
- **Road events**, triggered by `Area3D`s or random rolls per distance:
  - Ambush: get out and fight in a small arena, or floor it and take hull damage.
  - Hitchhiker or stranded trader: a dialog scene, possibly a new crew member.
  - Wreck: scavenge scrap or fuel.
  - Storm: visibility drops and fuel drains faster.
- **Upgrades** (the main progression track): engine (speed), tank (range), tires
  (terrain), plating (hull), cargo racks, headlights (night driving), winch (shortcuts).
  A mounted turret for vehicle combat was a **stretch goal**; it's in, as the roof
  gun and road chases (see the status list).
- **Fast travel** between discovered outposts, so driving never becomes a chore.

### 3.5 World and game state

Autoload singletons:

| Autoload | Responsibility |
|---|---|
| `EventBus` | Global signals (`player_died`, `dialog_started`, `flag_changed`, …) |
| `GameState` | Flags, inventory, money/scrap, crew roster + affinity, Crawler stats, quest stages |
| `SceneLoader` | Async scene loads (`ResourceLoader.load_threaded_request`), fade transitions, spawn-point IDs |
| `SaveManager` | Serializes `GameState` to JSON in `user://saves/` (safer than loading `.tres` save files) |
| `AudioManager` | Music crossfades, SFX pools, voice blips |

Quests are simple stage machines (`not_started → active(stage n) → done/failed`) driven
by flags. That is enough for a courier-job structure.

---

## 4. Project layout

```
res://
├── addons/                    # dialogue_manager, etc.
├── assets/
│   ├── models/                # .glb from Blender
│   ├── textures/  palettes/
│   ├── audio/ (music, sfx, blips)
│   └── fonts/
├── data/                      # .tres resources + dialogue scripts
│   ├── weapons/  enemies/  items/  vehicle_parts/  characters/
│   └── dialogue/              # *.dialogue files
├── scenes/
│   ├── player/  enemies/  vehicle/  npcs/
│   ├── ui/                    # HUD, dialog box, menus, map
│   └── world/
│       ├── overworld/
│       ├── hubs/
│       └── zones/
├── scripts/
│   ├── autoload/
│   ├── components/            # Health, Hitbox, Hurtbox, StateMachine...
│   └── resources/             # WeaponData, EnemyData, CharacterData class scripts
└── shaders/                   # toon, outline, palette, pixel-snap
```

Repo hygiene: a Godot `.gitignore` (`.godot/`, `/android/`), and Git LFS for large binaries
(`.blend`, `.wav`, `.png`) once assets grow.

**Input map:** `move_*`, `aim_*`, `dash`, `attack`, `shoot`, `heal`, `interact`,
`advance_dialog`, `pause`, `map`, plus driving actions `accelerate`, `brake`, `steer_*`,
`handbrake`, `exit_vehicle`.

---

## 5. Milestones

Each phase ends with something playable. Don't move on until the "done when" is true.

### Phase 0: Foundation ✅
*Done. Measured over 120 frames of walking: with pixel snap on, an average of 2 of
216,000 pixels changed shape between frames (single pixels on shadow edges), against
about 500 with snap off. Not done yet: colored fog and palette quantization.*

- Create the Godot 4.6 project, folder layout, `.gitignore`, input map, autoload stubs.
- Low-res render pipeline, orthographic camera, **pixel-snap shimmer fix**, toon and
  outline shaders on a greybox test room.
- **Done when:** a capsule walks around a lit, outlined greybox room and the camera follows
  with no visible shimmer.

### Phase 1: Movement feel (built, needs a play-test)
*Built and checked with a scripted test (31 checks: run and stop times, dash
length/duration/i-frames, chain timing, early-press penalty, cooldown buffer, aim
state, mouse and gamepad aiming, camera lead). Whether it **feels** good still needs a
human with a keyboard and a gamepad; all tuning values are `@export`s on the Player
and its Dash/Aim state nodes.*

Starting values: run 6.5 m/s (top speed in 0.1 s, stop in 0.08 s); dash 20 m/s for
0.15 s (3 m), chain up to 3 with a window of the last 0.06 s of a dash plus 0.08 s
after it, 0.3 s cooldown, 0.1 s input buffer; aiming moves at 45% speed and leads
the camera 3 m.

- Player state machine, run, dash (chaining, i-frames), input buffer, camera smoothing
  and look-ahead, gamepad + mouse aim.
- **Done when:** moving and dashing around an obstacle course feels good on both input types.

### Phase 2: Combat core (built, needs a play-test)
*Built and checked with a scripted test (39 checks: melee damage, ammo refill,
hitstop, stagger, 3-hit combo, firing and dry fire, both enemies' telegraph timing
and hits, dashing through a lunge, healing, pathing around cover, death and restart,
all three waves, restart after clearing). Runs at a steady 60 fps on an Intel HD 630.
Whether the fight is **fun to replay** needs a human.*

What's in: melee combo (1/1/2 damage, the last hit knocks back hard), hold-to-aim /
release-to-fire gun (2 damage, 4 shots, each melee hit refills half a shot), 3
med-kits (+3 HP, one back per cleared wave), 5 HP with 0.8 s mercy frames.
**Rusher** (4 HP): 0.5 s glowing wind-up with a red strip showing the lunge, then an
unstoppable 3.5 m lunge and a 0.7 s opening. **Gunner** (3 HP): keeps its distance,
0.7 s wind-up with a sight line, one slow dodgeable shot. Waves: 3 Rushers;
2 + 2 Gunners; 4 + 3.

Notes:
- Navigation runs with async iterations off (`navigation/world/*_use_async_iterations`);
  with them on, Godot 4.6 never applied the baked navmesh under `--fixed-fps`, which
  scripted tests rely on. Fine for levels this size.
- The arena bakes its navmesh at load from CSG collision faces. Hand-built zones
  should bake in the editor instead.

- Health/Hitbox/Hurtbox components, melee combo, ranged weapon + ammo recharge,
  med-kits, hit feedback (hitstop, shake, flash), death/respawn.
- Two enemy types with telegraphs; NavMesh pathing.
- **Done when:** a 3-wave arena fight is fun to replay.

### Phase 3: Dialog (built, needs a play-test)
*Built and checked with a scripted test (44 checks): the parser's error reporting;
the runner's branches, hidden choices, jumps, effects and interpolation; and a full
play-through of the outpost with real key presses and mouse clicks. The play-through
covered the radio call, barks, the interaction prompt, the dialog box, typewriter and
skip, voice blips, keyboard and mouse choices, no re-trigger on the closing press,
both ways through the gate (bribe or promise; threatening Ilse closes off the bribe),
the gate sinking, walking out to the road, persistence on return, and save/load.*

What's in:
- **Dialogue system:** a plain-text `.dlg` format ([DIALOGUE.md](DIALOGUE.md)) and a
  `Dialogue` autoload for modal conversations (the player is held in a `Talk` state)
  and ambient ones (corner panel, nothing pauses: ready for road chatter).
- **Characters:** `CharacterData` resources with placeholder portraits drawn from
  their colours, and per-character voice-blip pitch.
- **Barks and prompts:** floating barks and the "[E] Talk" prompt.
- **GameState:** now also tracks scrap, items and affinity.
- **The outpost hub (start level):** Tobin the trader, Ilse the gate warden, Juno
  (barks only), and Marrow Gate. The road north leads to the arena.

Notes:
- Quitting while a voice blip is still sounding (and any headless run after one has
  played) prints "ObjectDB instances leaked" at exit. The audio server releases a
  sound on its next mix pass, which never comes during shutdown. It's harmless.
- Exports need `*.dlg` in the non-resource export filter.

- Custom dialog box (portrait, typewriter, blips, choices); `GameState` flags wired
  into conditions and mutations; barks.
- **Done when:** one NPC has a branching conversation whose choice changes something
  visible in the room (a door opens, a price changes).

### Phase 4: Vehicle and overworld (built, needs a play-test)
*Built and checked with a scripted test (46 checks):*
- **Handling:** top speed and braking on the road, steering, handbrake slides, slow
  and thirsty sand, hull damage on rubble and from ramming rocks, the river blocking,
  the bridge crossing, and limping on an empty tank.
- **Radio:** the low-fuel warning and one-time road chatter.
- **The wreck event:** both visits, including the Marten path.
- **Travel:** stopping at all three stops with fade transitions and arrival points,
  getting back into the parked Crawler in each zone, and returning to the right exit.
- **Content and saves:** Juno's refuel, telling Ilse about the note, and saving fuel
  and hull.

The overworld runs at a steady 60 fps.

What's in:
- **The Crawler:** arcade handling (see `scripts/vehicle/crawler.gd`), with terrain
  zones for road, dirt (shown as grass), sand and rubble.
- **Fuel and hull** are kept in `GameState`. At zero the Crawler limps at 3 m/s, so
  you can't get stuck. Juno refuels and patches it for free for now (costs come with
  Phase 5).
- **A map-scale overworld** (the camera zooms out to 12 px/m) with a river, a
  bridge, sand flats, rubble fields and rocks. It has three stops: **Marrow Gate**
  (the outpost), **Rust Pit** (the arena) and the **Old Test Track** (the movement
  course).
- **Travel:** `SceneLoader.travel()` fades out and in and places you at a
  `SpawnPoint`. The Crawler sits parked in each zone ("[E] Drive"); in the outpost
  it waits on the road beyond the gate, so Ilse's gate now gates the journey.
- **HUD:** fuel and hull gauges, speed and ground type, and stop labels with
  edge-of-screen pointers and distances.
- **Road chatter:** the Depot radios in when you leave Marrow Gate, near Rust Pit,
  and on low fuel.
- **Road event:** Marten's wrecked truck. Siphon fuel or strip it for scrap, and if
  you promised Ilse, find his note. Showing it to her pays off.

- Arcade driving controller, terrain types, fuel and hull, overworld greybox with 3
  points of interest, `SceneLoader` transitions between overworld and zones (park, get
  out, get back in).
- Road chatter panel; one scripted road event.
- **Done when:** you can drive from a hub to a zone, get out, explore, and drive back.

### Phase 5: State and saving (built, needs a play-test)
*Built and checked with a scripted test (40 checks):*
- **Menus:** the title screen (New game / Continue), the pause menu pages (Status,
  Items, Journal) and pausing really freezing the game.
- **Quests:** started and advanced through conversations.
- **Juno:** upgrade prices, buying, not being able to afford one, the effects (+30
  fuel capacity, 23.8 m/s top speed) and her joining the crew.
- **Carried state:** health and med-kits carried between levels, Juno's roadside
  repair, and crew chatter.
- **Saving:** autosave on arrival; save, quit to title and Continue, which restored
  the Crawler's exact position and heading and an identical GameState; and Load
  from the pause menu.
- **The delivery:** clearing Rust Pit completes the job, takes the package, pays 60
  scrap and triggers the Depot's radio call.
- **The rest:** death restarting at full health, and closing the window writing a
  save.

What's in:
- **Data as resources** (`data/items`, `data/quests`, `data/vehicle_parts`), loaded
  by the `Database` autoload.
- **GameState** now also holds quests (stage per quest), the crew, Crawler upgrades
  (their bonuses change max fuel, max hull, top speed and off-road handling), the
  player's health, ammo and med-kits, and play time. Changes worth noticing appear
  as HUD toasts.
- **Juno charges for fuel** (1 scrap per 10) **and repairs** (1 per 7 hull), with
  one free fill-up if you're broke. She sells four upgrades and joins the crew once
  the gate is open; with her aboard, the hull is patched up to 60% whenever you stop.
- **Jobs:** "The North Road" (main) and "Ilse's Brother". Rust Pit pays 60 scrap for
  the delivery.
- **Saving** (`SaveManager`): JSON in `user://saves/slot_0.json` with the whole
  GameState plus the level and the player's or Crawler's exact position and
  facing. Transient things (enemies, a wave in progress) start over. It autosaves on
  every arrival and when the window closes.
- **Title screen** (Continue / New game / Quit) and **pause menu** (Esc / Start):
  Status, Items, Journal, Crew, Save, Load, Quit to title, Quit game.

- Inventory, scrap/money, quest stages, crew roster and affinity, Crawler upgrades,
  JSON save/load, pause menu.
- **Done when:** quitting and reloading mid-journey restores everything exactly.

### Phase 6: Vertical slice (built; the real test is yours)
*Built in four commits and checked with scripted play-throughs:*
- **Pump Station test (37 checks):** placed enemies, pickups, the puzzle, all three
  boss phases, the delivery, a death restart and the reunion.
- **Full-slice test (30 checks):** from the title screen through both jobs, every
  road event, both recruits, the shop, and Continue. No engine or script errors.
- **Frame rate:** the overworld, the Pump Station and the outpost all hold 60 fps
  on an Intel HD 630.

The "done when" needs a person who's never seen it.

What's in, by the plan's list:
- **Hub, 4–5 NPCs, shop, garage:**
  - Marrow Gate has Tobin (now with a shop: med-kits and a spare gun cell), Ilse,
    Juno (the garage: refuel, repair, four upgrades), Wen (the Depot's radio
    operator, who hands out jobs) and, later, Marten.
  - Lamps, props and a radio booth.
- **2 random road events and a hitchhiker:**
  - `RoadEvents` fires something every few hundred metres of driving: an ambush (ram
    through, or get out and fight in a small ambush zone and return to the same
    spot), Hollis the stranded trader, or a dust storm (fog, heavier fuel use).
  - Sable the hitchhiker comes first and joins the crew. With her aboard, ramming an
    ambush costs nothing.
- **A zone with exploration, a puzzle and a boss:** the Pump Station.
  - Five areas (yard, pump hall, valve room, sump, control room), with placed
    enemies that wait idle and five pickups.
  - A 3×3 pipe puzzle: route water around a cracked junction to restore pressure.
  - **The Sump Engine** boss: slam, spray, summoned hounds (phase 2), wall-stunning
    charges (phase 3), a health bar, and the arena sealing behind you.
  - Realistically it's 5–8 minutes, not 15. More rooms and side areas would stretch
    it.
- **A full courier job with 3 crew road conversations:**
  - Two jobs, start to payout: *The North Road* (deliver to Rust Pit, 60 scrap) and
    *Pressure Drop* (Wen → Pump Station → Marten, 80 scrap).
  - Marten rides home for a reunion with Ilse.
  - Crew chatter: Juno 3, Sable 3, Marten 2.
- **First-pass art, music, full SFX:** all generated in code, with no asset files.
  - Low-poly characters with walk, attack and aim animation; NPCs styled per
    character; the Rusher as a scrap hound; the boss machine; props; a ground
    detail texture; lamp light pools.
  - Five chiptune music tracks (hub, road, combat, station, boss), rendered on a
    background thread and cached.
  - About 28 sound effects, plus the Crawler's engine hum.
- **Onboarding:**
  - The HUD shows the current job's next step.
  - One-time control hints (move, fight, heal, drive, stopping, pause) use keyboard
    or gamepad wording.

Known gaps:
- **Content:** the zone is shorter than planned. Road-event characters existed only
  in dialogue, and portraits were placeholders. Both were fixed in Phase 7.
- **Audio:** the music was simple 8-bar loops, with no positional sound. Both
  were fixed in Phase 7.
- **A boss death that didn't reproduce:** in one recorded run the boss died with no
  logged cause. It never happened again, and the full-slice test checks for it.

- 1 hub outpost (4–5 NPCs, shop, Crawler garage).
- 1 overworld region (2 random road events, 1 hitchhiker who joins the crew).
- 1 zone: ~15 minutes of exploration, a puzzle, a boss.
- 1 full courier job from start to payout, with 3 crew road conversations.
- First-pass art in the final style, music for each mode, full SFX.
- **Done when:** someone who's never seen it plays 30 minutes start to finish without you
  explaining anything, and wants to keep going.

### Phase 7: Production (in progress; the story can now be finished)
*Done so far, each checked with a scripted test:*
- **Settings and accessibility** (24 checks):
  - Master, music and effects volume (separate audio buses), screen shake
    (off/low/full), hitstop on/off, reduced flashing, text speed (slow, normal, fast,
    instant), fullscreen.
  - Rebinding for 14 actions, one keyboard/mouse and one gamepad binding each.
  - Everything is saved to `user://settings.cfg`. The Options menu opens from the
    title screen and the pause menu.
  - Prompts and hints name your actual bindings.
- **Export builds:**
  - `export_presets.cfg` has Windows and Linux x86_64 (the Steam Deck target)
    presets, with the PCK embedded and `.dlg` files included.
  - `--self-check` loads every data file, dialogue and level and exits 0 or 1;
    `--new-game` skips the title screen.
  - The exported Windows build passes the self-check and plays. The Linux build
    exports, but hasn't been run on a Deck.
- **Enemy variety** (16 checks):
  - **The Brute:** shielded front arc, turns slowly, combo finishers break its
    guard, a telegraphed hammer smash, then a guard-down recovery.
  - **Swarmers:** packs of four fast one-hit scrap rats.
  - Both are worked into Rust Pit, ambushes and the Pump Station.

- **Crew side jobs** (30 checks):
  - The crew stand beside the parked Crawler in every zone (not in fights), with
    their own conversations in `crew.dlg`. Choices there move their affinity.
  - **Juno, The Tern:** a new salt-flats zone with her mum's wrecked crawler and a
    scrap-rat nest. Her mum's fuel governor is the perk: 20% less fuel burned.
  - **Sable, Rook's Toll:** a new canyon zone, the Cut, with Rook's toll gate and a
    loitering crew. You can pay (Sable -2), fight Rook (a shielded boss) and his
    crew, or, at affinity 3, let Sable talk him down for 60 scrap. Fighting or
    talking clears the road of ambushes for good.
  - New stops appear on the map once a job tells you where to go. The journal marks
    side jobs, and the Crew page lists perks.
  - Dialogue can jump between files (`=> crew.dlg:juno`). The self-check now also
    compiles every script and resolves those jumps.

- **Job three and the endings** (30 checks):
  - **The Last Crate:** a sealed Depot crate for the Spillway, a new dam zone in the
    south-east with its own road. The crate holds a charge that would shut the dam
    and leave the pump towns buying water. Vell, the voice of Dispatch, waits on the
    dam.
  - **The three endings:**
    - **The Depot's Courier:** deliver the crate. Your debt is paid and Sable leaves.
    - **Water for the Towns:** refuse, beat the Depot's guards, and drop the charge.
    - **The Free Road:** the same, but Juno trusts you (affinity 3+) and welds the
      gates open.
  - **Choices carry into the finale:** talking Rook down brings his crew to help
    (smaller guard waves). Juno's side job is the easiest way to earn her trust.
  - **The epilogue:** cards built from flags (Marten, the Tern, Rook, Sable, Hollis)
    and the ending's name. Afterwards the game saves at Marrow Gate for free play,
    and the title screen shows the ending reached.

- **The Crawler upgrade tree** (31 checks):
  - 12 upgrades in four branches of three tiers. Higher tiers need the earlier ones.
    The top tiers need salvage parts from three zones, and the field kit needs Juno.
  - New effects:
    - acceleration
    - free ambush rams and half crash damage
    - less terrain wear
    - lower fuel burn
    - a reserve fuel can
    - a higher field-repair cap
    - storm filters
    - a scrap bonus
  - Juno's garage screen shows the tree, with costs, locks and what each upgrade
    still needs, and works with keyboard, gamepad or mouse.

- **Turret and mortar enemies** (19 checks):
  - **The turret** is fixed. It traverses slowly, and its burst sweeps after you
    slowly.
  - **The mortar** fires indirectly. Ground rings mark where shells land, and the
    blasts also hit enemies.
  - Both appear in Rust Pit, ambushes, the Pump Station, Rook's Cut and the
    Spillway.
  - Two fixes came with this work. An enemy placed with a rotation now faces that
    way; before, the Pump Station brute and the Sump Engine boss had their models
    and telegraphs turned wrong. And an enemy's facing now follows its model, so slow
    turners (the brute's shield) can really be flanked.

- **A second region, the Drowned Reach** (25 checks):
  - A new overworld map past a causeway at the Dustway's east edge: shallows
    terrain, drowned towers, causeway roads, and its own music, radio and crew
    chatter.
  - **Lowmarket**, a second hub with a fuel barge.
  - **The Drowned Light**, a lighthouse zone with a valve-and-door puzzle and a
    lamp that lights on the map too, plus Nell's job and a perk for the shallows.
  - Ambushes return you to whichever map you left.
  - A renderer hitch is fixed: the first transparent thing on screen after none
    cost about 20 ms.

- **The Dredger, a second boss** (20 checks):
  - Nell's second job leads to the Dredge Yard, a Wrecker camp and a drained dock
    basin that locks for the fight.
  - **The Dredger** is a tracked salvage machine with three phases. It has two new
    attacks, a claw sweep across a telegraphed wedge and a mud barrage, and borrows
    the Sump Engine's slam, charge (wall stun) and summon.
  - Bosses now share a BossModel base.
  - Beating it ends ambushes in the Reach.
  - A fix came with it: ground telegraphs sat under thicker floor decals and were
    hidden on the Spillway's crest and in the basin.

- **A full playthrough test** (`tests/playthrough.tscn`, 29 checks): new game to
  an ending through the game's own conversations, stops, puzzle and fights. It
  ends with `PLAYTHROUGH OK` or a failure count, and is the check to run after
  any change.
- **Fast travel** (16 checks): Pause > Travel from the Crawler.
  - It goes to any stop you've visited on the current map.
  - It costs the drive's fuel, so upgrades help, and skips road events.

- **Polish** (12 checks):
  - A Map page in the pause menu. It shows the current region with roads, terrain,
    obstacles and stops, and where you are, driving or on foot.
  - The HUD and other overlays hide under paused screens.
  - Prompts name your actual bindings.
  - The economy now has a repeatable source of scrap, the Rust Pit purse:

| Scrap | Amount |
|---|---|
| One-off rewards before the ending (jobs, side jobs, caches, the wreck) | about 690 |
| Ambush stashes (until Rook and the Wreckers are dealt with) | 25 each |
| Rust Pit rematches | 20 each (25 with the scrap magnet) |
| The Depot's ending | 300 |
| Road chases (roof gun; until ambushes end) | 25 stash + 5 a raider, so 40 each |
| The whole upgrade tree | 1,195 |
| Freight (repeatable, two crates at a time) | 11 to 32 a crate by distance; fragile ×1.6 |
| Running costs | a full tank is 10, a full repair 15, a med-kit 15 |

- **Assist options:** extra health, and slower wind-ups across every enemy and
  boss.
- **A second playthrough test** (`tests/side_playthrough.tscn`, 22 checks) for the
  side content and the Free Road ending.

- **Edge-case and performance tests:**
  - `tests/edge_cases.tscn` (14 checks): death restarts in every fight zone, boss
    and guard fights resetting, and the Depot ending.
  - `tests/perf.tscn`: every level at a 60 fps average on the dev machine, worst
    frame 43.

- **Three save slots**, and a gamepad-only test (`tests/gamepad.tscn`, 25 checks).
  It found that B couldn't back out of any menu, and that B in the garage fitted
  upgrades instead of leaving. Both are fixed, which matters for the Deck. The map
  key (M, Tab, or Back/View on a gamepad) opens the Map page.

- **High-contrast warnings**, and fewer leaks at exit.
  - A throwaway node per mortar shell is fixed.
  - Audio still playing at quit is now stopped first (`AudioManager.quit_quietly`).
  - An intermittent "ObjectDB instances leaked at exit" warning can still show at
    the end of some test runs. When it has been caught, it's sound streams still
    held by the audio thread. It's harmless.

- **A game-feel pass:**
  - hit sparks and shield clank sparks
  - scrap debris on deaths and boss death throes
  - footsteps
  - regional ambient beds (wind in the Dustway, water in the Reach), synthesized
    like everything else

- **Vehicle combat: the roof gun and road chases** (30 checks, `tests/road_chase.tscn`):
  - A fifth garage branch, **Arms**: the roof gun (two levels, 60 and 90 scrap,
    the second fires faster) and Sable's perch (50, needs Sable aboard).
  - With the gun fitted, an ambush offers a third choice, "Man the roof gun".
    Three Wrecker raider buggies come up from behind, run alongside, flash a lamp
    and swerve in to ram (6 hull, less with the plow).
  - Aim with the mouse or right stick (a gamepad with the stick at rest picks the
    nearest raider) and hold left mouse, F or RB to fire. Bolts stop at rocks.
  - Ramming a raider nose-first at speed hurts it, and the plow wrecks it outright.
    Sable's perch has her shoot one every few seconds. Juno can't patch the hull
    mid-chase.
  - It ends four ways: wreck them all (their stash, 25, plus 5 each), outrun them
    (5 each, no stash), get stripped when the hull gives out (they take 15), or the
    rest break off after 90 seconds. No other road event rolls during a chase.
  - Fixes that came with it: the Options pages ran off the bottom of the screen
    (rows are tighter, and the list scrolls with the selection), and toasts now
    sit on a dark plate so they read over the stop markers at the screen edge.

- **Courier freight** (28 checks, `tests/freight.tscn`), the "cargo slots for
  jobs" from the vehicle plan:
  - Freight boards at Marrow Gate and Lowmarket each post three contracts, only
    to stops you've been to (never the board's own hub). Take one through the
    board's conversation; the deck holds two crates, and you can hand one back.
  - Stopping at a crate's stop delivers it. Pay is 5 + 0.06 per metre (straight
    line, through the causeway across maps); fragile goods pay 1.6×, but each
    crash, ram or raider hit takes 20% off, down to 40%.
  - The crates sit on the Crawler's deck (orange, banded red if fragile), driven
    or parked. The HUD lists them under the objective, the stops they're bound
    for are orange with a crate mark, the map marks them, and the Status page
    lists them. Cargo and offers are saved.
  - Freight is a steady, small income that doesn't run out when ambushes end.
    Fuel for a run costs a few scrap, so short runs barely pay; long ones do.

- **Gamepad rumble** (8 more checks in `tests/gamepad.tscn`):
  - Every screen shake also rumbles the pad, scaled by the shake, so hits taken
    and landed, crashes, slams, rams and raider wrecks are all felt. Roof-gun
    shots tick, and rubble buzzes under the wheels.
  - Options > Rumble: Off / Low / Full, separate from screen shake. It only runs
    while you're playing on a gamepad, and stops when you pause or quit.

- **Day and night on the road** (24 checks, `tests/day_night.tscn`), the
  "headlights (night driving)" from the vehicle plan, built in rather than an
  upgrade:
  - A road clock (day and hour, saved) that moves only as you drive: 450 m an
    hour, so a day is about eight minutes at the wheel. Fast travel moves it on
    by the distance.
  - Each road map's own lighting blends to a warm dusk (18:30 to 20:30), a blue
    moonlit night, and back through dawn (04:30 to 06:30). Hubs and zones keep
    their daytime light, so fights stay readable.
  - The Crawler has two headlights, stops light lamps, and raiders' lamps glow.
    The toon shader only bands light that hits square and strong enough, so the
    lights have no 1/d falloff and the headlights point steeply down.
  - At night the ambush odds go up (raiders like the dark). Dispatch (or the
    crew) calls dusk once an evening. The HUD and Status page show the time.

- **The winch and river crossings** (18 checks, `tests/winch.tscn`), the last
  upgrade from the vehicle plan:
  - A sixth garage branch, Rig, with the winch (70 scrap). Six columns fit after
    "Overdrive gearbox" became "Overdrive".
  - Two cable crossings over the Dustway's river, north and south of its one
    bridge. Stop at a landing and the Crawler hauls itself across (no driving,
    collisions or pausing mid-river). The Test Track to the Spillway is about
    150 m that way, against 280 m by the bridge.
  - Without the winch the post says what it's for. No winching mid-chase. The
    map draws the crossings, solid orange once you have a winch.

- **Painted portraits** (21 checks, `tests/portraits.tscn`), replacing the
  placeholder faces:
  - `PortraitPainter` paints each character as 37×37 pixel art from their data:
    the hat their model wears (brim, cap, hood, goggles, headset, beanie), a scarf
    and backpack straps, plus new Portrait fields for hair style and colour, beard,
    brows (level, stern, raised), age lines, a scar and an earring. The background
    is their accent colour with a pool of light, and the figure is outlined and
    rim-lit.
  - Four frames each: the mouth moves while a line types out, and faces blink
    every few seconds. Dispatch is a radio set whose grille and lamp light up.
  - The dialog box shows them at exactly 2× and the corner panel at 1× (it grew
    from 34 to 37 pixels), so the pixels stay square. Each takes about 2 ms to
    paint, and the cast is painted while the title screen is up, so the first
    conversation doesn't hitch. A texture in `portrait` still overrides.

- **People by the road** (20 checks, `tests/roadside.tscn`): road events used to
  be text only. Now `Roadside` stages the scene beside where the Crawler will coast
  to a stop (predicted to within a few centimetres), on clear ground in sight of
  it:
  - **Sable** stands thumb out. Take her on and she walks over and climbs aboard;
    turn her down and she stays by the road.
  - **Hollis** sits on a crate by his cart, a wheel off its broken axle. Help him
    and the wheel goes back on and the cart stands level.
  - **An ambush** strings two chains across the road ahead between posts, with
    car doors on the shoulders and three hooded scrappers behind them. Floor it
    and they dive clear; the chains snap and the posts fall as you drive through.
  - Nothing in a scene collides, so it never blocks the road. Only one is up at a
    time, and each fades once you're 45 m away. Storms bring nobody, and the
    Reach uses the same scenes.

- **Positional sound** (11 checks, `tests/audio.tscn`):
  - `AudioManager.play_sfx_at(id, position)` pans a sound toward the side of the
    screen it happens on (up to 70% over) and quietens it toward the edge (3 dB)
    and beyond it (9 dB more per screen-width off). Sounds too far off to hear
    aren't played, which keeps the 12-voice pool free.
  - Each pooled player has its own bus with a panner, sending to SFX, so the
    effects volume still applies.
  - Enemies, bosses, raiders, shots, mortar shells, doors, the valve puzzle, the
    winch and the roadside chains use it. The courier's and the Crawler's own
    sounds (always mid-screen), the UI, and story beats such as Marrow Gate opening
    stay centred.

- **Music in song form** (8 more checks in `tests/audio.tscn`): every track was
  one 8-bar loop (13 to 27 seconds). Now each is a 32-bar song, 51 seconds (the
  boss) to 107 (the ending), before it loops:
  - **A:** the progression, with a melodic phrase and its answer.
  - **A2:** the phrase again with a new answer, and the arpeggio runs downward.
  - **B:** a bridge up a fourth, with drums a step thinner, held bass and a slow
    countermelody. It ends on the progression's last two bars to lead home.
  - **A3:** the melody an octave up in a thinner voice.
  - A drum fill (a snare roll, or toms in the quiet tracks) closes each section.
  - Tracks are brought down to peak at 0.95 instead of clipping. Rendering takes
    about 8 seconds on the background thread, the track a level is waiting for
    first, and caches from older versions are deleted.

- **Tread marks** (36 checks, `tests/tread_marks.tscn`): the Dustway's open
  ground is green grassland now (its "dirt" terrain shows as Grass on the HUD,
  and kicks up green-brown dust), and the Crawler leaves red tracks on it:
  - Each back wheel lays a strip every half metre it rolls, joined end to end,
    so the two tracks follow turns and handbrake slides. Each segment has a solid
    stripe and a fainter one, for a tread pattern.
  - `TreadMarks` is one MultiMesh in the level (4096 strips in a ring buffer), so
    a long drive overwrites the oldest marks instead of adding nodes. Its shader
    bands the light like the toon shader, so the tracks dim at dusk and show in
    the headlights. They fade out over the last 8 of their 30 seconds.
  - Water (the Reach's shallows, `"marks": false` in `Terrain`) takes no marks,
    and a jump (arriving, the winch) starts the tracks afresh instead of drawing a
    strip across it.
  - Colour, width and spacing are exports on the Crawler (`tread_color`,
    `tread_width`, `tread_spacing`).
  - **The ground shapes them** (a `tracks` entry per ground in `Terrain`): each
    mark carries its own lifetime and strength. Roads take only skids (sliding
    sideways, the handbrake at speed, braking hard): thin, faint and short-lived.
    Sand takes ruts half as wide again that last half as long. Rubble leaves
    broken tracks (40% of strips left out). Mud holds wider tracks twice as long.
    The tracks stay red everywhere.
  - **Dust storms** age every mark four times as fast while they blow.
  - Raider buggies mark roads only when they swerve in to ram.

- **Fresh Tracks, Tobin's side job** (44 checks, `tests/fresh_tracks.tscn`): a
  job about reading tracks, built on the tread marks.
  - **The ask:** once the gate's open, Tobin says Wreckers robbed his supply cart.
    It lies in the ditch on the main road east of the junction, a stop with no
    zone (`PointOfInterest` can now start a conversation, and `gone_flag` takes
    it off the map once you've looked).
  - **The trail:** `RaiderTrail` lays two pale tracks along a route of points,
    smoothed into curves with a little wander, as a Wrecker buggy's wheels would.
    They don't fade, and they show while the job's under way. At night the
    toon-lit marks show up in the headlights.
  - **The fork:** the loaded buggy's tracks are wider. Where the two buggies
    split, a crew member (or the narrator) points out the deeper set. The lighter
    set is a decoy that ends at an empty buggy with 15 scrap.
  - **The camp:** hidden until you drive up on it. Its scenery (tents, buggy,
    lamp mast) only exists once the job's known: `FlagVisibility` can now switch
    off what's under it, collision and all. Nearing it plays a line and puts the
    Wrecker Camp stop on the map (`ChatterTrigger.require_flag`, and its
    `once_flag` is the stop's `appear_flag`).
  - **The fight** (`scenes/world/zones/wrecker_camp.tscn`): Kettle (a brute, with a
    health bar once he's seen you), two gunners, two rushers and a turret among
    sandbags and tents. Cleared, it stays cleared. Then Tobin's crates and the
    spotlight on the mast can be taken, plus a fuel drum (20 scrap) and a
    first-aid box.
  - **The rewards:** Tobin pays 50 scrap for his stock, or 75 if you push (he likes
    you less). The spotlight perk mounts a lamp on the cab roof that lights a
    cone of ground well past the headlights at night. Tobin gets an epilogue line.
  - **Raiders' own tracks:** buggies in a road chase leave pale tracks
    (`TreadLayer`, shared with the Crawler; marks of one colour share one
    `TreadMarks` per level). None on water.

- **Paint jobs** (30 checks, `tests/paint.tscn`): Juno's garage has a second
  page, Paint (the map button or a click on its tab switches pages, and Juno's
  menu has "Can you paint the Crawler?", which opens straight onto it).
  - Seven schemes (`CrawlerPaint.SCHEMES`), each a hull, cab and trim colour,
    some with a stripe over the cab, along the top and down both flanks: Courier
    Ochre (the old colours), Salt Flat, River Blue, Dusk Orange, Night Run (black
    with a red stripe), the Tern (teal and cream with a tern on the cab roof and
    doors, free once Juno's job is done) and Wrecker Rust (after Tobin's job).
  - A first coat costs 15 to 30 scrap; switching back to one you've had is free.
    The page shows a side view of the Crawler in the scheme in focus.
  - The scheme is the flag `paint` (saved with the game). A `CrawlerPaint` node
    under each Crawler model (on the road and parked in zones) repaints it as
    soon as the flag changes. The Status page names it.
  - The tread marks stay red whatever the paint.

- **Visible damage** (17 checks, `tests/damage.tscn`): the hull shows on the
  Crawler, on the road and parked, so its state reads without the gauge.
  `CrawlerDamage` (a node under each model) goes through stages as the hull
  drops:
  - **Scuffed** (75% and under): dents on the cab roof and hull, a scratch.
  - **Battered** (50% and under): more dents and scratches, the bumper knocked
    crooked, a skirt panel hanging loose, light smoke from the engine. At speed
    the body shivers and loose bits clank, and crashes throw sparks.
  - **Wrecked** (25% and under): holes, soot on the cab roof, a cracked
    windscreen, dark smoke; the engine note wobbles and coughs, and at night the
    left headlight flickers. The radio (or Juno, or Otto in the Reach) says to
    get it seen to, once per drop (section `low_hull`).
  - **Limping** (empty): thick black smoke.
  - Most marks sit on the cab roof and the uncovered hull top, which is what the
    road camera sees. Dents are a darker shade of the paint, so they follow a
    repaint. A repair takes it all away.

- **Night camps** (32 checks, `tests/camp.tscn`): after dark, a stopped Crawler
  with nothing else in reach offers "Make camp for the night" (a hint says so
  the first time). `NightCamp.begin()` takes you to a small clearing
  (`scenes/world/zones/night_camp.tscn`): moonlight, a flickering campfire with
  its own crackling sound bed, the parked Crawler, a bedroll, grass underfoot (mud
  in the Reach).
  - **The crew** stand round the fire and talk from `camp.dlg`. Juno, Sable and
    Marten each have three fireside stories (her mum and the Tern, what comes
    after the debt, naming a star; why Sable really left Rook, the first watch,
    her old name; Marten's month on the north road, Ilse and the gate, the
    truck's brakes), told one a night in order, with choices that move
    affinity. Three of the choices get epilogue lines.
  - **Sleeping** wakes you at 06:30 the next day at full health, and with Juno
    aboard she patches a quarter of the hull overnight. A word in the morning,
    then you're back on the road where you stopped.
  - The way back is kept in a flag too, so a save made at camp drives back to
    the right place.
  - New dialogue helpers: `camp_nights()`, `story_ready()`, `tell_story()`,
    `sleep_until_dawn()`.

- **Footprints** (17 checks, `tests/footprints.tscn`): on foot, the courier
  leaves a boot print every 0.85 m walked, left and right in turn (0.13 m either
  side of the line you walk), each pointing the way you walked over that stride,
  so sliding along a wall doesn't twist them. A dash leaves one scuff along its
  path instead, and a jump (arriving somewhere) lays nothing.
  - Prints reuse `TreadMarks`: the shader got a boot pattern (a sole and a heel)
    beside the tyre tread. They're near-black at 60% so they darken any floor,
    sit 3 cm up, and fade over 15 seconds (scuffs fainter, and sooner).
  - Sizes and spacing are Player exports (`stride`, `print_size`, `print_life`,
    `foot_spacing`).

- **A polish pass** on the new systems:
  - **Tests keep to themselves:** every test that travelled autosaved into the
    player's slot 1, and some deleted it when they finished. Test runs (a scene
    under `res://tests/`) now save under `user://test_saves` and use
    `user://test_settings.cfg`.
  - **No hitch on the first footprint:** the frame-rate sweep caught a 42 ms
    frame the first time the courier left a print (the outpost's worst frame went
    from 56 fps before footprints to 23). Each `TreadMarks` now draws one
    invisible strip from the start, and the courier, the Crawler and raider
    buggies set theirs up as they arrive, behind the fade. The outpost's worst
    frame is back above 40 fps, and every level averages 60.
  - Driving a wrecked Crawler in black smoke at full tilt holds 60 fps (16.7 ms
    average, 20.7 ms worst).

- **More polish:**
  - **Enemies leave prints** into the level's shared prints (`FootprintTrail`, now
    shared with the courier): boots for raiders, bigger ones for brutes, little
    paw prints for scrap rats, none for the Dredger and the Sump Engine
    (`leaves_prints`, `print_size`, `print_stride`, `print_spacing` on Enemy).
  - **Options > Tracks, prints** turns every tread mark, print and scuff off
    (`Settings.ground_marks`). The Wrecker trail stays (`TreadMarks.always_shown`),
    since Tobin's job needs it.
  - **The Status page names the hull's condition**: Hull 30 / 100 (battered).
  - **Crew banter at camp:** two crew at the fire talk to each other, once per
    pair and one pair a night (Juno and Sable on the fire's size, Juno and
    Marten on the brakes, Sable and Marten on a green truck she once chased).

Still to do: a check on a real Steam Deck (including how the rumble feels).

- **The Ashway, milestone 1: the map** (42 checks, `tests/ashway.tscn`). The
  third region's overworld (`scenes/world/overworld/ashway.tscn`), with the
  plan's recommended choices:
  - **The pass** between the Cut's cliffs opens once Rook's toll is settled
    (`ashway_open`, set by `overworld.gd` from `rook_paid` or `rook_gone`, so
    older saves catch up), with a radio line as you near it.
  - **The ground:** green regrowth over the old burn, with grey **ash** fields, a
    new terrain (slow, 1.8× fuel, grey dust, tracks 1.4× wide that last 2.5×).
  - **The highway** switchbacks up 11 legs between four solid ridges; scree gaps
    in the ridges make rubble short cuts. A branch road runs west to Kiln.
  - **Landmarks:** the dam and reservoir across the top with the Works' hall and
    tank, Kiln's chimneys and kiln domes, the dry aqueduct from the dam to Kiln,
    32 Depot pylons, the fire lookout, and a burnt forest.
  - Its own music (`ashway`, and `kiln` for the hub), radio and crew chatter
    (`ashway.dlg`; the Depot's channel is static after the towns and free-road
    endings), the map page, night camps, fast travel and day and night.
  - The scene is generated by a script, so the layout is easy to change.
  - Tests now find solids with downward rays: a shape query misses a sphere
    sitting wholly inside a thick ridge, because level geometry is hollow.

- **The Ashway, milestone 2: Kiln** (28 checks, `tests/kiln.tscn`). The hill
  town at the end of the Ashway's branch road (`scenes/world/hubs/kiln.tscn`,
  generated like the map): a brick square round a well with its lid nailed down,
  three big kilns with sooty doorways, houses, Bram's open workshop, a freight
  board, the parked Crawler. Its own tune (`kiln`) and `kiln.dlg`.
  - **Tamsin** runs Kiln: the dry well, where the water goes (the Depot's
    armoured tanker), the old aqueduct, and work, which points you to Orrin.
  - **Bram** sells fuel, welding and med-kits (Juno's prices, like Otto).
  - **Orrin**, a Depot engineer in Depot grey, hides in the end kiln until
    Tamsin mentions him (`orrin_known`). Telling him you're a courier with a
    debt earns his trust (`orrin_trusts`), which sets up the Works job. He hints
    at the Spillway's sluice "fitting" before an ending and names the seal
    charge only after one, so going up early spoils nothing.
  - New characters with painted portraits: Tamsin, Bram, Orrin.
  - **Freight across three maps:** Kiln is a stop, and runs between maps are
    priced by way of the Dustway through each map's gateway (the causeway, the
    pass). The Reach's prices don't change.
  - The Ashway map gets Kiln's stop and six brick houses.

- **The Ashway, milestone 3: checkpoints and searchlights** (25 checks,
  `tests/checkpoint.tscn`).
  - **Depot checkpoints** come up where ambushes would (`RoadEvents.ambush_event`
    is "checkpoint" on the Ashway; the Dustway and the Reach keep their
    ambushes). `Roadside` stages a striped barrier on a pivot, a guard hut with
    a lit window and the Depot's blue sign, and two guards in Depot grey
    (a new `guard` character speaks for them). The choices (`event_checkpoint`):
    pay 20 scrap (the barrier lifts), Sable bluffs you through if her trust is 3
    or more (+1 trust), ram it if the plow is fitted, or turn back (the Crawler
    turns round). Driving through the barrier down snaps it: hull lost unless
    you rammed with the plow, and a Depot patrol gives chase.
  - **Searchlights** (`SearchlightPost`, five beside the highway, opposite the
    pylons): dark by day; at night a beam sweeps ±42° along the road, with a
    faint cone in the air and a pool of light. A Crawler caught in the pool is
    spotted: a patrol gives chase, and the post rests for two minutes.
  - **Depot patrols** are road chases in a new livery (`Raider.LIVERIES`): grey
    buggies with blue pennants, two of them, with their own radio lines
    (`patrol_*`). A chase now only switches the roof gun's reticle on when the
    gun is fitted ("Outrun them" otherwise).
  - A fix: a roadside scene on its way out (replaced by the next event) no
    longer answers the next conversation's end, which had let it take the
    barrier-lift meant for the new checkpoint.

Next: the rest of the Ashway, milestone by milestone, as planned in
[REGION_ASHWAY.md](REGION_ASHWAY.md): the Upper Works.

- More regions and zones, enemy variety, Crawler upgrade tree, crew side quests,
  multiple endings driven by flags and affinity, settings/accessibility (remapping,
  screen shake toggle, text speed), and export builds (Windows first, Steam Deck check).

---

## 6. Risks and how to handle them

| Risk | Mitigation |
|---|---|
| **Scope: three games in one** (action, dialog, driving) | Each mode stays minimal until the vertical slice proves the loop. Vehicle combat came last, as a small add-on (the roof gun) once the rest was done. |
| **Pixel shimmer / 3D-to-pixel look** | Prototype it in Phase 0 before building content on it. |
| **Driving feels like dead time** | Trips under ~2 minutes, frequent events, crew chatter while driving, fast travel. |
| **Writing volume** | Plain-text dialogue files, short scenes, reusable barks. Write the slice's script before building its levels. |
| **Art cost** | Low-poly + limited palette + strong lighting does most of the work. Reuse modular kit pieces. |
| **Combat feel** | Expose all tuning values (`@export`) and tweak in the running game. Get Phase 1–2 right before anything else. |

---

## 7. Tools

- **Engine:** Godot 4.6, GDScript.
- **3D:** Blender → `.glb` export.
- **2D (textures, portraits, UI):** Aseprite or LibreSprite.
- **Audio:** jsfxr/ChipTone for SFX, any DAW for music; Audacity for editing.
- **Optional testing:** GUT or GdUnit4 for unit tests on non-visual logic (dialog
  conditions, save/load round-trips, inventory).

---

## 8. Open questions

1. 3D orthographic (recommended) or hand-drawn 2D?
2. Is vehicle combat (a turret on the Crawler) in scope for v1?
3. Tone: grim and quiet, or warmer with humor in the crew dialog?
4. Target platforms: PC only, or also Steam Deck and console-style controller-first UI?
