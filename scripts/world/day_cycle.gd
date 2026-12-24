class_name DayCycle
extends Node
## Day and night on the road maps. The clock (GameState.clock_hours / day)
## moves only as the Crawler drives: METRES_PER_HOUR of road is an hour, so a
## whole day is about eight minutes behind the wheel. Fast travel moves it on
## by the distance too. Zones and hubs keep their own (daytime) lighting.
##
## Added by the overworld script. It takes the map's own daytime look (the Sun
## and WorldEnvironment as built) and blends it toward a warm dusk and a blue
## night by darkness_at() / warmth_at(). The Crawler's headlights, the lamps
## at stops and the raiders' lamps read darkness_at() too. Dispatch calls dusk
## once an evening.

const METRES_PER_HOUR := 450.0
const NEW_GAME_HOURS := 8.0
const MOON := Color(0.55, 0.64, 0.98)
const SUNSET := Color(1.0, 0.62, 0.38)
const NIGHT_AMBIENT := Color(0.27, 0.31, 0.52)
const NIGHT_SKY := Color(0.07, 0.08, 0.15)
const DUSK_SKY := Color(0.78, 0.5, 0.42)
const NIGHT_FOG := Color(0.16, 0.17, 0.26)
## How much of the sun is left at night (moonlight).
const NIGHT_SUN := 0.3
const DUSK_HOUR := 19.0

var sun: DirectionalLight3D
var environment: Environment

var _day_sun_color := Color.WHITE
var _day_sun_energy := 1.0
var _day_ambient := Color.WHITE
var _day_ambient_energy := 0.6
var _day_sky := Color.GRAY
var _applied := -1.0


func _ready() -> void:
	name = "DayCycle"
	add_to_group("day_cycle")
	var level := get_parent()
	sun = level.get_node_or_null("Sun") as DirectionalLight3D
	var world := level.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if world:
		environment = world.environment
	if sun:
		_day_sun_color = sun.light_color
		_day_sun_energy = sun.light_energy
	if environment:
		_day_ambient = environment.ambient_light_color
		_day_ambient_energy = environment.ambient_light_energy
		_day_sky = environment.background_color
	apply()


## 0 in daylight, 1 at night, easing through dusk (18:30 to 20:30) and dawn
## (04:30 to 06:30).
static func darkness_at(hours: float) -> float:
	var h := fposmod(hours, 24.0)
	if h >= 18.5 and h < 20.5:
		return smoothstep(18.5, 20.5, h)
	if h >= 20.5 or h < 4.5:
		return 1.0
	if h < 6.5:
		return 1.0 - smoothstep(4.5, 6.5, h)
	return 0.0


## The sunset / sunrise glow: peaks at 19:15 and 05:30.
static func warmth_at(hours: float) -> float:
	var h := fposmod(hours, 24.0)
	return maxf(maxf(1.0 - absf(h - 19.25) / 1.25, 1.0 - absf(h - 5.5) / 1.25), 0.0)


static func darkness() -> float:
	return darkness_at(GameState.clock_hours)


static func is_night() -> bool:
	return darkness() > 0.5


## Move the clock on by `metres` of driving; past midnight is a new day.
static func advance(metres: float) -> void:
	GameState.clock_hours += metres / METRES_PER_HOUR
	while GameState.clock_hours >= 24.0:
		GameState.clock_hours -= 24.0
		GameState.day += 1


static func clock_text(hours: float = -1.0) -> String:
	var h := GameState.clock_hours if hours < 0.0 else hours
	var minutes := int(floorf(fposmod(h, 24.0) * 60.0))
	return "%02d:%02d" % [floori(minutes / 60.0), minutes % 60]


static func phase_name(hours: float = -1.0) -> String:
	var h := fposmod(GameState.clock_hours if hours < 0.0 else hours, 24.0)
	if h >= 18.5 and h < 20.5:
		return "Dusk"
	if h >= 4.5 and h < 6.5:
		return "Dawn"
	return "Night" if darkness_at(h) > 0.5 else "Day"


func _physics_process(delta: float) -> void:
	var crawler := get_tree().get_first_node_in_group("crawler") as Crawler
	if crawler and not Dialogue.is_active and not SceneLoader.is_traveling:
		var before := GameState.clock_hours
		advance(crawler.speed() * delta)
		if before < DUSK_HOUR and GameState.clock_hours >= DUSK_HOUR:
			_call_dusk()
	if absf(GameState.clock_hours - _applied) > 0.002:
		apply()


## Light the map for the current hour.
func apply() -> void:
	_applied = GameState.clock_hours
	var dark := darkness_at(_applied)
	var warm := warmth_at(_applied)
	if sun:
		sun.light_color = _day_sun_color.lerp(SUNSET, warm * 0.55).lerp(MOON, dark)
		sun.light_energy = lerpf(_day_sun_energy, _day_sun_energy * NIGHT_SUN, dark)
	if environment:
		environment.ambient_light_color = _day_ambient.lerp(SUNSET, warm * 0.25).lerp(NIGHT_AMBIENT, dark)
		environment.ambient_light_energy = lerpf(_day_ambient_energy, _day_ambient_energy * 0.8, dark)
		environment.background_color = _day_sky.lerp(DUSK_SKY, warm * 0.5).lerp(NIGHT_SKY, dark)
		environment.fog_light_color = RoadEvents.STORM_FOG.lerp(NIGHT_FOG, dark)


func _call_dusk() -> void:
	if int(GameState.get_flag(&"dusk_called", 0)) == GameState.day or Dialogue.is_ambient_playing():
		return
	GameState.set_flag(&"dusk_called", GameState.day)
	Dialogue.play_ambient("res://data/dialogue/road.dlg", "dusk")
