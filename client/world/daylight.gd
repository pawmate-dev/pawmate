## Real local civil time drives a fictional island with a twelve-hour day.
## Resampling the OS clock avoids drift and handles sleep and timezone changes.
extends Node

signal minute_changed(text: String)
var sun := DirectionalLight3D.new()
var sky := WorldEnvironment.new()
var display := ""
var timer := Timer.new()


func _ready():
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 128
	add_child(sun)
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


func sync():
	var local := Time.get_time_dict_from_system()
	set_time(local.hour, local.minute, local.second)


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
	var high := smoothstep(.01, .58, altitude)
	var warmth := Color("#ffad79").lerp(Color("#fff9ee"), high)
	sun.rotation_degrees = Vector3(-16 - 46 * absf(altitude), -32 + 78 * cos(phase), 0)
	sun.light_color = Color("#adc7ff").lerp(warmth, day)
	sun.light_energy = lerpf(.105, .22 + .055 * high, day)
	var ambient := Color("#ffd1ae").lerp(Color("#fff4ec"), high)
	sky.environment.ambient_light_color = Color("#849bdc").lerp(ambient, day)
	sky.environment.ambient_light_energy = lerpf(.225, .4, day)
	sky.environment.background_color = Color("#192d59").lerp(Color("#b6e2df"), day)
