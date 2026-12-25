# Writing dialogue

Conversations live in plain-text `.dlg` files under `data/dialogue/`. One file can
hold many conversations; each starts at a `~ section`. An NPC names the file and
the section it starts from (`dialogue_file`, `start_title` on the `Npc` node).

To edit `.dlg` files inside Godot, add `dlg` to **Editor Settings → Docks →
FileSystem → TextFile Extensions**. Any text editor works too.

## Example

```
~ ilse
if has_flag("gate_open")
	Ilse: Gate's open. Go on, before I change my mind.
	=> END
Ilse: Marrow Gate's shut. No pass, no passage.
- Twenty scrap says it opens. [if scrap >= 20]
	do take_scrap(20)
	Ilse: ...Fine.
	=> open_gate
- What's past the gate?
	Ilse: Road, dust, and things that bite.
	=> ilse
- Never mind.

~ open_gate
do set_flag("gate_open")
Ilse: Stand back. It sticks.
```

## Syntax

| Write | Meaning |
|---|---|
| `~ name` | Starts a section. Not indented. |
| `Speaker: text` | A line. `Speaker` is a character id (one word, any case): `Ilse` uses `data/characters/ilse.tres` for the name, colours, portrait and voice. |
| `text` | A line with no speaker (narration). |
| `- choice text` | A choice. Consecutive `-` lines at the same indent form one menu. The lines indented under a choice run when it's picked, then the conversation carries on after the menu. |
| `if cond` / `elif cond` / `else` | Run the indented lines under the first true branch. |
| `... [if cond]` | At the end of a line or choice: only show it when `cond` is true. A menu whose choices are all hidden is skipped. |
| `do expression` | Run something, e.g. `do set_flag("met_ilse")`. |
| `=> name` | Jump to another section (it doesn't come back). `=> END` ends the conversation. |
| `=> crew.dlg:juno` | Jump to a section in another file (relative to this file's folder, or a full `res://` path). `--self-check` reports jumps that go nowhere. |
| `{expression}` | Inside text: replaced with its value, e.g. `You have {scrap} scrap.` |
| `# comment` | A whole-line comment. |

Indent with tabs (or 4 spaces). Reaching the end of a section ends the conversation.

## What conditions and `do` can use

Expressions are Godot expressions (`and`, `or`, `not`, `==`, `>=`, ...).

| Name | |
|---|---|
| `scrap` | How much scrap the player has. |
| `has_flag("x")` / `flag("x")` | Is flag `x` set (true / non-zero)? / its value. |
| `set_flag("x")`, `set_flag("x", 3)`, `clear_flag("x")` | Set or clear story flags. |
| `has_item("valve")`, `has_item("valve", 3)`, `item_count("valve")` | Inventory checks. |
| `give_item("valve", 2)`, `take_item("valve")` | Change the inventory. |
| `give_scrap(25)`, `take_scrap(20)` | Change scrap. |
| `affinity("ilse")`, `add_affinity("ilse", 2)` | How a character feels about the player. |
| `fuel_percent()`, `hull_percent()` | The Crawler's gauges, 0-100. |
| `give_fuel(30)`, `refuel()`, `repair()` | Add fuel, fill the tank, patch the hull to full (free). |
| `refuel_cost()`, `repair_cost()`, `pay_for_refuel()`, `pay_for_repair()` | Juno's prices; the `pay_for_` versions return false if you can't afford it. |
| `upgrade_level("tank")`, `upgrade_cost("tank")`, `upgrade_maxed("tank")`, `upgrade_label("tank")`, `buy_upgrade("tank")` | Crawler upgrades (ids from `data/vehicle_parts`). `buy_upgrade` returns false if it's maxed, locked or unaffordable. |
| `open_garage("juno_menu")`, `open_garage("juno_menu", "paint")` | Open Juno's garage screen once the conversation closes, on its Upgrades page (or its Paint page). When it's closed, the conversation starts again at the given section (same file), if one is given. |
| `start_quest("marten")`, `set_quest_stage("marten", 1)`, `complete_quest("marten")`, `quest_stage("marten")` | Jobs (ids from `data/quests`). The stage is -1 if not started. |
| `in_crew("juno")`, `recruit("juno")` | The crew. |
| `end_game("towns")` | End the story with an ending from `GameState.ENDINGS` (`depot`, `towns`, `free_road`). The epilogue plays once the conversation closes. |
| `camp_nights()`, `story_ready("juno")`, `tell_story("juno")`, `sleep_until_dawn()` | Night camps (`camp.dlg`): nights you've made camp; whether someone still has tonight's fireside story to tell, and marking it told; sleep once the conversation closes. |
| `grant_perk("governor")`, `has_perk("governor")` | Lasting rewards from side jobs (listed in `GameState.PERKS`; the pause menu's Crew page shows them). |

Everything is stored in the `GameState` autoload and saved with the game. To add
more functions, add methods to `scripts/dialogue/dialogue_context.gd`.

Functions with side effects can be conditions: `if buy_upgrade("tank")` buys it and
takes the branch only if that worked.

## Epilogues

The epilogue for an ending is the section `epilogue_<ending>` in
`data/dialogue/final.dlg`. Each line becomes one card, so `[if cond]` lines make
cards that depend on what the player did. Choices aren't used there.

## Crew at the Crawler

When you're out on foot, the crew stand beside the parked Crawler (`CrewCamp`).
Talking to one starts the section named after their id in
`data/dialogue/crew.dlg`. Someone who already has their own NPC in the level
(Juno at her pump in Marrow Gate) stays there instead.

## Crew chatter

Sections named `crew_<character id>_<n>` in `data/dialogue/road.dlg` play in order,
once each, as ambient lines every couple of hundred metres of driving while that
character is in the crew.

## Ambient conversations

`Dialogue.play_ambient(file, section)` plays a section in the corner panel. Each line
stays up for its reading time. Nothing pauses, and any menu takes its first available
choice. It's used for the Depot's radio call now, and will be for crew chatter on the
road.

## Errors

Mistakes such as bad indentation, a stray `else`, or `=>` to a section that doesn't
exist are reported in Godot's output with the file and line number when the file
first loads. A condition that fails to run counts as false and logs an error.

## Exporting

`.dlg` files aren't Godot resources. When setting up export presets, add `*.dlg` to
**Resources → Filters to export non-resource files**.
