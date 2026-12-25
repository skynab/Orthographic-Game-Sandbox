# Plan: a third region, the Ashway

*Status: a proposal for review. Nothing here is built yet. Decisions that are
yours to make are marked **Decide**, with a recommendation.*

## The pitch

North of the Cut, the old highway climbs out of the Dustway into hills that
burned a generation ago. People still call the road **the Ashway**. At the top
of it sits the **Upper Works**, the Depot's reservoir: the water that runs down
to the Spillway, and the reason the Depot owns everyone downstream.

The game has talked about the Depot since the first radio call, but you've never
seen where it lives. This region is that payoff: the courier finally drives up
the road the water comes down. It also puts the game's working title in the
world.

**The story in one paragraph.** The hill towns along the Ashway are as dry as
the pump towns, with the reservoir right above them. The Depot hauls the water
past them in an armoured convoy, **the Tanker**, to sell further south. Orrin, a
Depot engineer who knows the Works' valves, wants out. Kiln, the biggest hill
town, asks you to get him to the Works. Opening the old aqueduct to the hill
towns brings the Depot down on you, and the Tanker comes up the highway to take
the water back. You stop it on the road with the roof gun.

**Decide: the concept.** I recommend the Ashway. The alternatives I considered:
- **The Glass Flats** (beyond the salt flats): a fused-sand desert. It looks
  striking, but it has no story hook.
- **The Depot's own city:** the strongest payoff, but it's a city, so it needs
  far more art and people than a region of hills and road.

## How it fits the game

- **Where it opens:** a new stop at the Dustway's north edge, past the Cut: "The
  Ashway Pass". It works like the Causeway into the Reach, a stop that switches
  maps.
- **When it opens.** **Decide.** I recommend: once Rook's toll is settled (paid,
  talked down or beaten). His gate guards the pass, so Sable's side job becomes
  the key to the third region, and it opens before or after the ending.
  - The other choice is after the ending only. That's simpler, but most players
    would never see it.
- **Story timing:** the region's own story (Kiln's water) works before or after
  the Spillway. Only a few lines change:
  - Dispatch's radio calls, and whether Vell is still the Depot's voice.
  - How desperate the Depot is (the Tanker is its last big asset after the
    "towns" and "free road" endings).
  - Extra epilogue cards.
  - The main story's choice at the Spillway doesn't change.
- **Size:** about the Reach's size. One overworld map, one hub, two zones, and a
  boss fought on the road.

## The map

A new overworld scene (`scenes/world/overworld/ashway.tscn`), about 300 × 200 m
like the Reach.

- **The highway** switchbacks up from the pass to the Works at the far end.
  Short cuts across the slopes save time but cost fuel and hull.
- **The ground. Decide.** I recommend green regrowth over the old burn as the
  base ground, with **ash fields** as patches. That keeps your "the ground is
  green when you drive" look, and red tracks show up hard on grey ash.
  - The other choice is grey ash everywhere, which is moodier, but the red tracks
    would be the only colour.
- **A new ground type, ash:** slow and thirsty like sand, kicks up grey dust,
  and holds deep tracks for a long time (`tracks: width 1.4, life 2.5`).
  Rubble-like scree on the steep slopes.
- **Landmarks:**
  - A burnt forest of dead trees.
  - The dry stone aqueduct that once carried water to the hill towns. You open
    it in the job, and it runs on the map after.
  - Depot pylons along the road.
  - A fire lookout tower.
- **Stops:**
  - Kiln (the hub).
  - The Upper Works (zone one).
  - The Burnt Mill (zone two, a side job).
  - The Ashway Pass (back to the Dustway).
  - One freight stop for the boards.
- **Everything the other maps have:** day and night, fast travel, night camps,
  road chatter, the map page, and freight runs to Kiln from the other boards
  (long runs pay well).

**On the road:**
- **A new road event, the Depot checkpoint,** in place of Wrecker ambushes. A
  barrier and two guards on the highway. Choose one:
  - Pay the toll.
  - Bluff, which works if Sable is aboard and trusts you.
  - Ram it, with the plow upgrade.
  - Turn back and take the slopes.
- **Night:** patrols with searchlights sweep the highway. Driving through a beam
  starts a short road chase.

## Kiln, the hub

A hill town built into old brick kilns, with chimneys for houses. Three new
characters (portraits are painted in code like the rest of the cast):

| Who | Role |
|---|---|
| **Tamsin** | Runs Kiln. Gives the main job. Blunt, tired, funny. |
| **Bram** | Fuel, repairs and a small shop. Fits a gun for the boss fight if you never bought the roof gun. |
| **Orrin** | The Depot engineer hiding in a kiln. Knows the Works. Can join the crew (see below). |

The hub also has a freight board, the parked Crawler, and the crew's usual spot.

## The jobs

**Main: "The Upper Works"** (from Tamsin):
1. Find Orrin, who's hiding in Kiln and won't talk until you prove you aren't
   Depot. That takes a short conversation with a choice.
2. Drive Orrin to the Works. He rides along and talks on the way.
3. **The Upper Works zone**, on foot:
   - Depot guards in the yard.
   - A pressure-valve puzzle in the valve hall. This builds on the Pump
     Station's pipe puzzle: valves set the pressure, and too much bursts a pipe
     and floods a room.
   - At the end, open the aqueduct gate.
4. **The Tanker:** on the way back, the Depot's armoured convoy comes up the
   highway. This is the region's boss, fought from the Crawler (see below).
5. Back at Kiln: water in the aqueduct, a reward, and the epilogue remembers it.

**Side: "The Burnt Mill"** (from Bram): his family's old mill in the burnt
forest, now a nest of scrap rats. A short fight, a salvage part, and a perk:
- **The Ashway perk. Decide.** I recommend that ash fields cost no more fuel
  than grass, like Nell's charts in the Reach.

**Crew: "Orrin's Pass"** (only if Orrin joins): he can wave you through Depot
checkpoints, using his old pass as a perk. Sable has opinions about that.

## The boss: the Tanker

A fight on the road, not on foot. It's the first boss fought from the Crawler,
and it uses the roof gun and road-chase code that's already there.

- **The convoy:** an armoured tanker truck flanked by two gun cars. The gun cars
  are like the raider buggies, but they shoot as well as ram.
- **The Tanker:**
  - **Weak points:** fuel drums on its flanks to shoot out, which open its
    armour.
  - **Its gun:** a rear turret that telegraphs its shots the way on-foot enemies
    do.
  - **Phases:** it drops caltrops in phase two, and in phase three it tries to
    ram you off the road at the switchbacks.
- **Winning:** stop it on the highway, and it stays there as a wreck on the map.
- **No roof gun?** Bram fits a temporary one, so the fight never blocks anyone.
- **New tech this needs:** a vehicle with several weak points and a boss health
  bar, which the roof gun and `RoadChase` don't do yet. This is the riskiest
  part of the plan, so it gets its own milestone and a prototype first.

## A new crew member: Orrin

**Decide: include him.** I recommend yes, if this region is worth the writing.
Recruiting him is optional. What he'd need:
- About 6 lines of road chatter in each region.
- Three campfire stories: why he worked for the Depot, the day he saw what the
  seal charge was for, and what he'll do now.
- A crew bark set and a perk.
- Banter at camp with Juno and with Sable.
- Two epilogue cards.

The crew camp, campfire stories and banter systems all exist, so he's mostly
writing.

## What gets built, in order

Each milestone is one commit to `dev` with its own test scene, like the features
built so far.

| # | Milestone | Size | Test |
|---|---|---|---|
| 1 | The map: the pass from the Dustway, the highway, ash terrain, landmarks, stops, music (a road track and a hub track), region radio, day and night, fast travel, night camps | L | `tests/ashway.tscn`: driving, terrain, stops, map page |
| 2 | Kiln: the hub, Tamsin, Bram, Orrin, a shop, the freight board | M | Talking, shop, freight to Kiln |
| 3 | The checkpoint road event and the night searchlight patrols | M | Each checkpoint choice, a patrol chase |
| 4 | The Upper Works zone: guards, the pressure-valve puzzle, the aqueduct gate (and water on the map after) | L | Puzzle wiring, zone clears, aqueduct flag |
| 5 | The Tanker: prototype first, then the convoy, weak points, phases, the boss bar, the wreck | L | Phases, weak points, win and lose, Bram's gun |
| 6 | The Burnt Mill side job and its perk | S | Job and perk |
| 7 | Orrin as crew: chatter, campfire stories, banter, perk, epilogue | M | Recruit, stories, perk |
| 8 | Endings and polish: the radio and epilogue lines per ending, a region playthrough test, a frame-rate sweep with the new levels | M | Full region playthrough |

I'd build milestones 1 and 2 first and stop there for you to drive it. The look
and feel of the map decides a lot of what comes after.

## Risks

- **The vehicle boss is new tech.** If the prototype doesn't feel good, the
  fallback is an on-foot boss at the Works: the Tanker parked and turned into a
  fortress.
- **Writing volume:** three new characters (four with Orrin) and lines that vary
  by ending. Keep conversations short, as the rest of the game does.
- **One more map to keep working:** the existing tests need new levels added to
  the frame-rate sweep and the self-check. Every milestone runs the full suite.
- **Story consistency:** the region mustn't decide the Depot's fate before the
  Spillway does. Kiln's water is the hill towns' problem, not the main story's.

## Decisions for you

1. The concept: the Ashway (recommended), the Glass Flats, or the Depot's city.
2. When it opens: once Rook's toll is settled (recommended), or after the
   ending only.
3. The ground: green regrowth with ash patches (recommended), or grey ash.
4. Orrin as a new crew member: yes (recommended), or no.
5. The boss: the Tanker on the road (recommended, with an on-foot fallback), or
   an on-foot boss from the start.
