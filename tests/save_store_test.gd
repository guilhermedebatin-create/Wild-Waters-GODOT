extends SceneTree

const Store := preload("res://scripts/save_store.gd")
const TEST_PATH := "user://wild_waters_save_test.json"

func _initialize() -> void:
	Store.delete_save(TEST_PATH)
	var first := {"version": 2, "fishing": {"coins": 120}, "player": {"x": 3.0, "z": 2.0, "yaw": 1.0}}
	var second := {"version": 2, "fishing": {"coins": 240}, "player": {"x": 5.0, "z": 2.0, "yaw": 1.0}}
	var ok := Store.write_save(TEST_PATH, first)
	ok = ok and int(Store.read_save(TEST_PATH).get("fishing", {}).get("coins", 0)) == 120
	ok = ok and Store.write_save(TEST_PATH, second)
	ok = ok and int(Store.read_save(TEST_PATH).get("fishing", {}).get("coins", 0)) == 240
	var corrupt := FileAccess.open(TEST_PATH, FileAccess.WRITE)
	if corrupt != null:
		corrupt.store_string("invalid json")
		corrupt.close()
	ok = ok and int(Store.read_save(TEST_PATH).get("fishing", {}).get("coins", 0)) == 120
	Store.delete_save(TEST_PATH)
	print("Save store tests: ", "PASS" if ok else "FAIL")
	quit(0 if ok else 1)
