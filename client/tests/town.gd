## Plan-level regression tests run without a renderer or a network session.
extends SceneTree
const Plan = preload("res://world/plan.gd")
const Town = preload("res://world/town.gd")


func _initialize():
	var before := Plan.initial()
	assert(Town.lots(before) == [0, 1, 2, 3])
	var moved := Town.move(before, 0, 4)
	assert(moved.town == "4123" and not before.has("town"))
	moved["groceries"] = "011100"
	assert(Plan.valid(moved))
	assert(Town.move(moved, 0, 1) == moved)
	moved["town:0:3"] = "pot2"
	assert(Town.shell(moved, 0, 4)["-20,-2,f"] == "pot2")
	for key in ["groceries", "town:0:1", "town:4:0", "town:0:9", "-19,0,f"]:
		var invalid := moved.duplicate()
		invalid[key] = "floor"
		assert(not Plan.valid(invalid))
	assert(Plan.valid(moved))
	var furnished := Plan.edit(moved, Vector3i(-20, 0, -2), Vector3.ZERO, "sofa", 3)
	assert(furnished["town:0:3"] == "sofa3")
	for action in ["erase", "wall", "door", "window", "floor", "pot"]:
		assert(Plan.edit(moved, Vector3i(-19, 0, -1), Vector3.ZERO, action, 0) == moved)
		assert(Plan.edit(moved, Vector3i(-20, 1, -3), Vector3.ZERO, action, 0) == moved)
	assert(
		Plan.edit(furnished, Vector3i(-20, 0, -2), Vector3.ZERO, "erase", 0)["town:0:3"] == "floor"
	)
	before["-9,-2,f"] = "floor"
	assert(Town.lots(before) == [1, 2, 3, 4])
	quit()
