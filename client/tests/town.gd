## Plan-level regression tests run without a renderer or a network session.
extends SceneTree
const Plan = preload("res://world/plan.gd")
const Town = preload("res://world/town.gd")


func _initialize():
	var before := Plan.initial()
	assert(Town.lots(before) == Town.START)
	# The front door at z = 0 reaches the road and the street runs in front
	# of the aligned house instead of breaking across the old footprint.
	assert(before["0,0,h"] == "door")
	assert(before["0,0,f"] == "road" and before["0,1,f"] == "road")
	for z in range(0, 7):
		assert(before.get("0,%d,f" % z) == "road")
	var columns := Town.walkway(before, Town.lots(before))
	assert(columns.size() == 80)
	for x in range(-41, 41):
		assert(columns.has(x) == (x not in [0, 1]))
	var moved := Town.move(before, 0, Vector2i(-20, -3))
	assert(moved.town == "-20,-3;3,-3;-10,-3;7,-3" and not before.has("town"))
	moved["groceries"] = "011100"
	assert(Plan.valid(moved))
	assert(Town.move(moved, 0, Vector2i(4, -5)) == moved)
	moved["town:0:3"] = "pot2"
	assert(Town.shell(moved, 0, Vector2i(-20, -3))["-20,-2,f"] == "pot2")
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
	before["-6,-2,f"] = "floor"
	assert(Vector2i(-6, -3) not in Town.lots(before))
	assert(Town.lots({"town": "4123"})[0] == Vector2i(-20, -3))
	for value in ["-6,-3;4,-9;-10,-3;7,-3", "1123", "-6,-3;1,0;7,-3", "6123"]:
		assert(not Town.valid({"town": value}))
	quit()
