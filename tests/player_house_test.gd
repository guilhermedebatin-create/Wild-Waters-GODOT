extends SceneTree

var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func _run() -> void:
	var house = preload("res://scenes/props/PlayerHouse.tscn").instantiate()
	root.add_child(house)
	await process_frame
	var cabin := house.get_node("CabanaNivel1") as Node3D
	_check(cabin != null and cabin.visible, "Level 1 cabin must be visible")
	_check(house.get_node_or_null("HouseVisuals") == null, "Old cabin must be absent at level 1")
	_check(house.get_node_or_null("HouseCollisions/CabinShape") != null, "Cabin collision must remain")
	_check(house.get_node_or_null("DoorAnchor") != null, "Door interaction must remain")
	for level in [2, 3]:
		house.set_house_level(level)
		_check(not cabin.visible, "Level 1 cabin must be hidden after upgrading")
		_check(house.get_node_or_null("HouseVisuals") != null, "Upgrade visuals must exist")
	house.set_house_level(1)
	_check(cabin.visible, "Reset must restore the level 1 cabin")
	house.queue_free()
	await process_frame
	print("Player house tests: ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)
