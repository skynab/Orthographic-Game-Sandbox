extends Control
## Esc / Start pauses the game. The left column picks a page; the right panel
## shows it: Status (you and the Crawler), Items, Journal (jobs), Crew, Travel
## (fast travel, from the Crawler: the left column becomes the destinations).
## Then Save, Load (the last save), Title (save and leave) and Quit.

signal title_requested
signal quit_requested
signal options_requested

const PAGES := ["Resume", "Status", "Items", "Journal", "Map", "Crew", "Travel", "Options", "Save", "Load", "Quit to title", "Quit game"]

## Main turns this off on the title screen.
var enabled := true
var _suspended := false
var _resumed_frame := -1

## Fast travel destinations while the left column lists them (else empty).
var _destinations: Array[Dictionary] = []
var _traveling_menu := false

var _menu: MenuList
var _page: Label
var _map: MapView
var _footer: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build()
	visible = false


func is_open() -> bool:
	return visible


func open() -> void:
	visible = true
	get_tree().paused = true
	GameFeel.stop_rumble()
	_footer.text = ""
	_show_pages(0)


func _show_pages(selected: int) -> void:
	_traveling_menu = false
	_destinations.clear()
	_menu.selected = selected
	_menu.set_items(PackedStringArray(PAGES))
	_on_selection_changed(selected)


## The left column becomes the list of places to drive to.
func _show_destinations() -> void:
	_traveling_menu = true
	_destinations = FastTravel.destinations(get_tree())
	var labels := PackedStringArray()
	for destination in _destinations:
		labels.append(String(destination.name))
	labels.append("Back")
	_menu.selected = 0
	_menu.set_items(labels)
	_on_selection_changed(0)


func close() -> void:
	visible = false
	get_tree().paused = false


## Hand input to a screen on top (Options) and back.
func set_active(on: bool) -> void:
	_menu.active = on
	_menu.lock()
	_suspended = not on
	# The Esc that closed Options mustn't also close this menu.
	_resumed_frame = Engine.get_process_frames()


func _process(_delta: float) -> void:
	if _suspended or Engine.get_process_frames() == _resumed_frame:
		return
	# The map key opens straight onto the Map page (and closes it again).
	if Input.is_action_just_pressed("map"):
		if not visible and _can_open():
			open()
			_menu.select(PAGES.find("Map"))
		elif visible and not _traveling_menu and _menu.selected == PAGES.find("Map"):
			close()
		return
	if visible and _traveling_menu and Input.is_action_just_pressed("ui_cancel"):
		_show_pages(PAGES.find("Travel"))
		_menu.lock()
		return
	if Input.is_action_just_pressed("pause") or (visible and Input.is_action_just_pressed("ui_cancel")):
		if visible:
			close()
		elif _can_open():
			open()


func _can_open() -> bool:
	var crawler := get_tree().get_first_node_in_group("crawler") as Crawler
	var hauled := crawler != null and crawler.is_hauled  # mid-river: no saving inside the bank walls
	return enabled and SceneLoader.current_level != null and not SceneLoader.is_traveling and not hauled


func _on_chosen(index: int) -> void:
	if _traveling_menu:
		if index >= _destinations.size():
			_show_pages(PAGES.find("Travel"))
		elif FastTravel.go(_destinations[index]):
			close()
		else:
			_footer.text = "Not enough fuel to get there."
		return
	match PAGES[index]:
		"Resume":
			close()
		"Travel":
			var reason := FastTravel.blocked_reason(get_tree())
			if reason.is_empty():
				_show_destinations()
			else:
				_footer.text = reason
		"Options":
			options_requested.emit()
		"Save":
			_footer.text = "Saved to slot %d." % (SaveManager.current_slot + 1) if SaveManager.save_game() == OK else "Couldn't save."
		"Load":
			if SaveManager.has_save():
				close()
				SaveManager.load_game()
			else:
				_footer.text = "No saved game yet."
		"Quit to title":
			close()
			title_requested.emit()
		"Quit game":
			quit_requested.emit()


func _on_selection_changed(index: int) -> void:
	_map.visible = not _traveling_menu and PAGES[index] == "Map"
	if _map.visible:
		_page.text = ""
		_map.show_level(SceneLoader.current_level)
		return
	if _traveling_menu:
		if index >= _destinations.size():
			_page.text = "Back to the menu."
			return
		var destination := _destinations[index]
		var enough := GameState.crawler_fuel >= float(destination.fuel)
		_page.text = "%s\n\n%d m away. The drive takes %d fuel; you have %d.%s" % [
			destination.name, roundi(destination.distance), ceili(float(destination.fuel)), floori(GameState.crawler_fuel),
			"" if enough else "\n\nNot enough fuel to get there."]
		return
	match PAGES[index]:
		"Travel":
			var reason := FastTravel.blocked_reason(get_tree())
			_page.text = "Drive straight to a stop you've visited on this map. It costs the fuel the drive would, and nothing happens on the way." if reason.is_empty() else reason
		"Status":
			_page.text = _status_page()
		"Items":
			_page.text = _items_page()
		"Journal":
			_page.text = _journal_page()
		"Crew":
			_page.text = _crew_page()
		"Options":
			_page.text = "Volume, screen shake, hitstop, flashing, text speed, fullscreen and controls."
		"Save":
			_page.text = "Save your game to slot %d. It also saves on its own whenever you arrive somewhere, and when you quit. Pick a slot when you start a new game on the title screen." % (SaveManager.current_slot + 1)
		"Load":
			var data := SaveManager.read_save()
			_page.text = "Go back to your last save (%s)." % data.get("saved_at", "?") if not data.is_empty() else "No saved game yet."
		"Quit to title":
			_page.text = "Save and go back to the title screen."
		"Quit game":
			_page.text = "Save and quit."
		_:
			_page.text = "Back to the road."


func _status_page() -> String:
	var lines := PackedStringArray()
	var health := GameState.player_health
	lines.append("COURIER")
	lines.append("  Health %s   Med-kits %s   Ammo %s" % [
		"full" if health < 0 else str(health),
		"full" if GameState.player_medkits < 0 else str(GameState.player_medkits),
		"full" if GameState.player_ammo < 0.0 else "%.1f" % GameState.player_ammo])
	lines.append("  Scrap %d" % GameState.scrap)
	lines.append("")
	lines.append("CRAWLER")
	lines.append("  Fuel %d / %d   Hull %d / %d (%s)" % [roundi(GameState.crawler_fuel), roundi(GameState.crawler_max_fuel),
			roundi(GameState.crawler_hull), roundi(GameState.crawler_max_hull), CrawlerDamage.STAGE_NAMES[CrawlerDamage.current_stage()]])
	var fitted := PackedStringArray()
	for upgrade in Database.upgrade_list():
		var level := GameState.upgrade_level(upgrade.id)
		if level > 0:
			fitted.append("%s %d/%d" % [upgrade.display_name, level, upgrade.max_level()] if upgrade.max_level() > 1 else upgrade.display_name)
	lines.append("  " + (", ".join(fitted) if not fitted.is_empty() else "No upgrades yet: see Juno at Marrow Gate"))
	lines.append("  Paint: " + CrawlerPaint.scheme(CrawlerPaint.current()).name)
	lines.append("")
	var delivered := int(GameState.get_flag(&"freight_delivered", 0))
	lines.append("FREIGHT  %d / %d on the deck, %d delivered" % [GameState.cargo.size(), Freight.CAPACITY, delivered])
	for crate in GameState.cargo:
		var line := "  %s to %s: %d scrap" % [crate.goods, Freight.stop_name(crate.to), Freight.pay_now(crate)]
		if crate.get("fragile", false):
			line += " (fragile, %d%%)" % roundi(float(crate.condition) * 100.0)
		lines.append(line)
	lines.append("")
	lines.append("Day %d, %s (%s)    Played %d min" % [GameState.day, DayCycle.clock_text(), DayCycle.phase_name().to_lower(), roundi(GameState.play_time / 60.0)])
	return "\n".join(lines)


func _items_page() -> String:
	if GameState.items.is_empty():
		return "You're carrying nothing worth mentioning."
	var lines := PackedStringArray()
	for id in GameState.items:
		var data := Database.item(id)
		var count := GameState.item_count(id)
		var item_name := data.display_name if data else String(id)
		lines.append(item_name + (" x%d" % count if count > 1 else ""))
		if data and not data.description.is_empty():
			lines.append("  " + data.description)
		lines.append("")
	return "\n".join(lines)


func _journal_page() -> String:
	var active := PackedStringArray()
	var done := PackedStringArray()
	var ids: Array = GameState.quests.keys()
	ids.sort_custom(func(a: StringName, b: StringName) -> bool:
		var qa := Database.quest(a)
		var qb := Database.quest(b)
		return (qa != null and qa.main) and not (qb != null and qb.main))
	for id in ids:
		var data := Database.quest(id)
		var title := data.title if data else String(id)
		if GameState.is_quest_done(id):
			done.append("%s: %s" % [title, data.done_text if data else "done"])
		else:
			var stage := GameState.quest_stage(id)
			var step := data.stages[stage] if data and stage < data.stages.size() else ""
			var side := "" if data and data.main else "  (side job)"
			active.append("%s%s\n  %s" % [title.to_upper(), side, step])
	var text := "\n\n".join(active) if not active.is_empty() else "No open jobs."
	if not done.is_empty():
		text += "\n\nDONE\n  " + "\n  ".join(done)
	return text


func _crew_page() -> String:
	var lines := PackedStringArray()
	if GameState.crew.is_empty():
		lines.append("Just you and the Crawler.")
	for member in GameState.crew:
		var data := Dialogue.character(String(member))
		lines.append("%s" % (data.display_name if data else String(member).capitalize()))
		match member:
			&"juno":
				lines.append("  Patches the hull whenever you stop (up to %d%%)." % roundi(minf(0.6 + GameState.upgrade_bonus(&"field_repair"), 1.0) * 100.0))
			&"sable":
				lines.append("  Shoots out ambush chains, so ramming costs no hull.")
	if not GameState.crew.is_empty():
		lines.append("")
		lines.append("Talk to the crew beside the parked Crawler.")
	var perks := PackedStringArray()
	for perk: StringName in GameState.PERKS:
		if GameState.has_perk(perk):
			perks.append("  " + String(GameState.PERKS[perk]))
	if not perks.is_empty():
		lines.append("")
		lines.append("PERKS")
		lines.append_array(perks)
	if not GameState.affinity.is_empty():
		lines.append("")
		lines.append("PEOPLE")
		for id in GameState.affinity:
			var data := Dialogue.character(String(id))
			var feeling := GameState.get_affinity(id)
			var word := "warm" if feeling >= 3 else ("friendly" if feeling > 0 else ("wary" if feeling < 0 else "neutral"))
			lines.append("  %s: %s (%+d)" % [data.display_name if data else String(id), word, feeling])
	return "\n".join(lines)


func _build() -> void:
	var shade := ColorRect.new()
	shade.color = Color(0.03, 0.02, 0.05, 0.72)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var heading := DialogStyle.label(16, DialogStyle.HIGHLIGHT)
	heading.text = "PAUSED"
	heading.position = Vector2(40, 34)
	add_child(heading)
	_menu = MenuList.new()
	_menu.position = Vector2(36, 66)
	_menu.custom_minimum_size = Vector2(150, 0)
	_menu.chosen.connect(_on_chosen)
	_menu.selection_changed.connect(_on_selection_changed)
	add_child(_menu)
	var panel := Panel.new()
	panel.position = Vector2(200, 60)
	panel.size = Vector2(404, 260)
	panel.add_theme_stylebox_override(&"panel", DialogStyle.panel())
	add_child(panel)
	_page = DialogStyle.label(10)
	_page.position = Vector2(12, 10)
	_page.size = Vector2(380, 240)
	_page.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(_page)
	_map = MapView.new()
	_map.position = Vector2(10, 10)
	_map.size = Vector2(384, 240)
	_map.visible = false
	panel.add_child(_map)
	_footer = DialogStyle.label(10, DialogStyle.HIGHLIGHT)
	_footer.position = Vector2(40, 330)
	add_child(_footer)
