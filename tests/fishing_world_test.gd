extends SceneTree

const Fishing := preload("res://scripts/fishing_system.gd")
const Ecology := preload("res://scripts/fishing_ecology.gd")
const Rod := preload("res://scenes/rods/vara_artesanal.tscn")
const Toon := preload("res://shaders/wa_toon.gdshader")
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _run() -> void:
	var rod = Rod.instantiate()
	root.add_child(rod)
	var rest: Vector3 = rod.tip.position
	rod.set_fishing_state(Vector3(0,-3,-2), 0.9)
	for i in range(120):
		rod.update_rod(1.0 / 60.0)
	check(rod.tip.position.y < rest.y - 0.4, "Loaded rod bends")
	rod.set_fishing_state(Vector3.ZERO, 0.0, false, false)
	for i in range(240):
		rod.update_rod(1.0 / 60.0)
	check(rod.tip.position.distance_to(rest) < 0.01, "Rod returns to rest")
	rod.free()

	var night_fish := {"time": "NIGHT", "type": "LENDÁRIO", "hab": "ABYSS"}
	check(Ecology.activity(night_fish, 3, 2) > Ecology.activity(night_fish, 1, 0), "Night and ether affect activity")
	var home := Vector3(-8, -1, 3)
	var route: Vector3 = Ecology.migration(home, 50.0, 1, 1, 0.5)
	check(route.distance_to(home) < 2.5 and is_equal_approx(route.y, home.y), "Migration remains bounded")
	var schools := Ecology.new()
	root.add_child(schools)
	schools.setup(func(_x: float, _z: float) -> float: return -5.0)
	schools.update_schools(0.1, 1.0, 3, 1)
	check(schools._bodies.multimesh.instance_count == 48, "Ambient school instances")
	schools.free()

	var f: FishingSystem = Fishing.new()
	root.add_child(f)
	var silence := AudioStreamWAV.new()
	f.setup(Toon, func(_x: float, _z: float, _t: float) -> float: return 0.0,
		func(_x: float, _z: float) -> float: return -5.0, silence, silence, silence, silence)
	f.coins = 2000
	check(bool(f.buy_or_equip_reel("drag")["ok"]), "Reel purchase")
	var drag := f.get_tension_mult()
	check(drag < 1.0 and f.equipped_reel_id == "drag", "Drag reel changes tension")
	var saved := f.export_state()
	f.reset_state()
	f.restore_state(saved)
	check(f.equipped_reel_id == "drag" and "drag" in f.owned_reels, "Reel save round trip")
	f.hooked_species = {"type": "LENDÁRIO", "behavior": "APEX"}
	f._battle_profile = {"tempo": 1.0}
	f.battle_fish_dir = 0
	f._plan_fish_turn()
	check(f._fight_cue_left > 0.0 and absi(f._planned_fish_dir) == 1, "Fight announces a turn")
	f.battle_round_idx = 3
	f.battle_total_rounds = 3
	check(f.get_fight_phase() == "Fuga final", "Legendary final phase")
	f.free()
	if failures == 0:
		print("Fishing world tests passed")
	quit(1 if failures else 0)
