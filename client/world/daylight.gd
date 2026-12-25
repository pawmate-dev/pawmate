## Real local civil time drives a fictional island with a twelve-hour day.
## Resampling the OS clock avoids drift and handles sleep and timezone changes.
extends Node

signal minute_changed(text: String)
## One short-range warm fill follows the south entry, including edits.
var lantern := OmniLight3D.new()
var sun := DirectionalLight3D.new()
var sky := WorldEnvironment.new()
var display := ""
## Local to this room. A negative hour follows the device again.
var offset_seconds := 0
var preview_hour := -1:
	set(value):
		preview_hour = value
		var local := Time.get_time_dict_from_system()
		offset_seconds = offset_for(local, value) if OS.is_debug_build() else 0
## Unattenuated samples let overcast weather lift without compounding.
var brightness := 1.
var direct := .24
var skylight := Color.WHITE
var timer := Timer.new()


func _ready():
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 128
	add_child(sun)
	lantern.light_color = Color("#ffcf87")
	lantern.omni_range = 5.2
	lantern.shadow_enabled = false
	lantern.visible = false
	add_child(lantern)
	sky.environment = Environment.new()
	sky.environment.background_mode = Environment.BG_COLOR
	sky.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	add_child(sky)
	timer.wait_time = 1.
	timer.timeout.connect(sync)
	add_child(timer)
	timer.start()
	sync()


func _notification(what):
	if what == NOTIFICATION_APPLICATION_RESUMED and is_node_ready():
		sync()


## Select a time today once, then keep advancing at one second per second.
## The signed offset also applies to the astronomical UTC tide calculation.
static func offset_for(local: Dictionary, hour: int) -> int:
	if hour < 0:
		return 0
	return (hour - int(local.hour)) * 3600 - int(local.minute) * 60 - int(local.second)


func game_unix() -> float:
	return Time.get_unix_time_from_system() + offset_seconds


## Advance civil date across midnight without changing the device clock.
func civil() -> Dictionary:
	var now := Time.get_datetime_dict_from_system()
	return Time.get_datetime_dict_from_unix_time(
		Time.get_unix_time_from_datetime_dict(now) + offset_seconds
	)


func sync():
	var local := civil()
	set_time(local.hour, local.minute, local.second)
	var layout = get_parent().get("layout")
	if is_instance_valid(layout) and layout.has_node("Ocean"):
		layout.get_node("Ocean").refresh(game_unix())


## Warm low sunlight blends into cool moonlight, with a minimum elevation
## to avoid long flickering shadows on an orthographic phone camera.
func set_time(hour: int, minute: int, second: int = 0):
	var text := "%02d:%02d" % [hour, minute]
	if text != display:
		display = text
		minute_changed.emit(display)
	var phase := TAU * ((hour + minute / 60. + second / 3600.) / 24. - .25)
	var altitude := sin(phase)
	var day := smoothstep(-.24, .18, altitude)
	brightness = day
	lantern.light_energy = .72 * (1. - day)
	var high := smoothstep(.01, .58, altitude)
	var warmth := Color("#ffad79").lerp(Color("#fff1d8"), high)
	sun.rotation_degrees = Vector3(-16 - 46 * absf(altitude), -32 + 78 * cos(phase), 0)
	sun.light_color = Color("#adc7ff").lerp(warmth, day)
	sun.light_energy = lerpf(.105, .22 + .025 * high, day)
	direct = sun.light_energy
	var ambient := Color("#e9c0b6").lerp(Color("#c2e2f3"), high)
	sky.environment.ambient_light_color = Color("#799bd5").lerp(ambient, day)
	skylight = sky.environment.ambient_light_color
	sky.environment.ambient_light_energy = lerpf(.225, .44, day)
	sky.environment.background_color = Color("#192d59").lerp(Color("#e8f4f3"), day)
