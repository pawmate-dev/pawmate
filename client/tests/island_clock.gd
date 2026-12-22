## Check that the debug clock retains elapsed seconds and moves the actual tide.
extends SceneTree
const Daylight = preload("res://world/daylight.gd")
const Ocean = preload("res://world/water.gd")


func _initialize():
	var offset := Daylight.offset_for({"hour": 23, "minute": 59, "second": 59}, 0)
	assert(offset == -86399)
	assert(Daylight.offset_for({}, -1) == 0)
	var sea := Ocean.new()
	sea.refresh(Ocean.EPOCH)
	var high := sea.position.y
	sea.refresh(Ocean.EPOCH + 21600)
	assert(high - sea.position.y > .46)
	sea.free()
	quit()
