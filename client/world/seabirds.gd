## Two local gulls share a flight path above the southern inlet. The model
## has articulated wing roots, and neither bird participates in physics.
extends Node3D

const Paint = preload("res://world/sculpt.gd")
const FEATHER = Color("#fff9e8")
const TIP = Color("#39515d")
var flight := 0.
var birds: Array[Node3D] = []


## Build separate flight surfaces so the tips can lift during a glide.
func _ready():
	for index in 2:
		var bird := Node3D.new()
		var paint := Paint.new()
		paint.oval(Vector3.ZERO, Vector3(.092, .085, .246), FEATHER)
		paint.oval(Vector3(0, .056, .167), Vector3(.078, .079, .091), FEATHER)
		paint.oval(Vector3(0, .047, .259), Vector3(.027, .021, .083), Color("#f2aa4d"), 6)
		paint.box(Vector3(0, .033, -.23), Vector3(.163, .021, .184), FEATHER)
		for side in [-1, 1]:
			paint.oval(Vector3(.067 * side, .083, .193), Vector3.ONE * .013, TIP, 5)
			var quills := Paint.new()
			var a := Vector3(.04 * side, 0, .13)
			var b := Vector3(.38 * side, .087, .16)
			var c := Vector3(.67 * side, .02, -.115)
			var d := Vector3(.35 * side, .054, -.044)
			var e := Vector3(.04 * side, 0, -.10)
			var joint := b.lerp(c, .58)
			for face in [[a, b, d], [a, d, e], [b, joint, d], [joint, c, d]]:
				var tint := TIP if face[1] == c else FEATHER
				quills.tri(face[0], face[1], face[2], tint)
				quills.tri(face[2], face[1], face[0], tint)
			quills.bake(bird)
		paint.bake(bird)
		add_child(bird)
		birds.append(bird)


## Bank toward the centre of the arc and roost after sunset.
## Reduced motion freezes a gliding pose instead of looping wing beats.
func _process(delta):
	var room = get_parent().get_parent()
	if not room or not room.player:
		return
	visible = (
		room.zoom > .16
		and not room.editing
		and room.daylight.brightness > .48
		and room.focus.distance_to(Vector3(0, 0, 23)) < 48.
	)
	if not visible:
		return
	if not room.reduced_motion:
		flight += delta
	for i in birds.size():
		var bird := birds[i]
		var t := flight * .33 + .85 + i * .47
		var radius := 8.2 + i * 1.9
		bird.position = Vector3(
			radius * cos(t), 4.9 + i * .43 + .37 * sin(2 * t), 24. + radius * sin(t)
		)
		bird.rotation = Vector3(-.08 * cos(2 * t), -t, -.14)
		var flap := (
			0.
			if room.reduced_motion
			else .41 * sin(flight * 9. + i) * smoothstep(.45, .9, sin(3 * t))
		)
		for j in 2:
			bird.get_child(j).rotation.z = (2 * j - 1) * (.074 + flap)
