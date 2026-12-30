extends SceneTree

const Fishing := preload("res://scripts/fishing_system.gd")
const Motion := preload("res://scripts/fishing_motion.gd")
const Models := preload("res://scripts/fish_models_3d.gd")
const Catalog := preload("res://scripts/filgaia_catalog.gd")
const Toon := preload("res://shaders/wa_toon.gdshader")
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _run() -> void:
	seed(736)
	var f: FishingSystem = Fishing.new()
	root.add_child(f)
	var silence := AudioStreamWAV.new()
	f.setup(Toon, func(_x: float, _z: float, _t: float) -> float: return 0.0,
		func(_x: float, _z: float) -> float: return -5.0, silence, silence, silence, silence)
	for sp in Catalog.get_species():
		var bundle := Models.get_species_bundle(sp)
		var mouth: Vector3 = bundle["mouth"]
		check(mouth.z > 0.1 and absf(mouth.x) < 0.25, "Mouth anchor must be at the nose: %s" % sp["id"])
	var fish: Dictionary = f._fish_agents[0]
	var model := fish["node"] as Node3D
	f._attracted_fish_idx = 0
	f._bobber.visible = true
	f._battle_profile = Motion.fight_profile(fish["species"], "AGGRESSIVE")
	var initial := model.position
	for i in range(30):
		f._move_hooked_fish(fish, 1.0 / 60.0, initial + Vector3(2.0, 0.0, 1.0))
		check(f._bobber_pos.is_equal_approx(model.to_global(fish["mouth"])), "Lure must stay at the moving mouth")
	check(model.position.distance_to(initial) > 0.3, "Hooked fish must move")
	var target := model.to_global(fish["mouth"]) + Vector3(0.8, 0.0, 0.2)
	for i in range(150):
		f._move_hooked_fish(fish, 1.0 / 60.0, target, false)
	check(model.to_global(fish["mouth"]).distance_to(target) < 0.25, "Fish must be able to reach the lure with its mouth")
	f._bobber_pos = model.to_global(fish["mouth"])
	f._cast_start = f._bobber_pos - Vector3(4, 0, 0)
	f._start_battle()
	for i in range(30):
		f.update_system(1.0 / 60.0, float(i) / 60.0, f._cast_start, true, false)
		check(f._bobber_pos.is_equal_approx(model.to_global(fish["mouth"])), "Battle line must remain attached to the mouth")
	var arc := Motion.cast_arc(Vector3.ZERO, Vector3(8, 0, 0), 0.5, 1.0)
	check(arc.y > 1.0 and is_equal_approx(arc.x, 4.0), "Cast must have an elevated arc")
	var offset := Motion.side_offset(Vector3.ZERO, 0.0, 0.20, 8.0, Vector3(0, 0.4, 2), Vector3(0, -0.2, -2), 0.0)
	check(absf(offset) > 0.1, "Camera must move sideways when subjects overlap")
	var aggressive := Motion.fight_profile({}, "AGGRESSIVE")
	var cautious := Motion.fight_profile({}, "CAUTIOUS")
	check(float(aggressive.speed) > float(cautious.speed) and float(cautious.depth) > float(aggressive.depth), "Profiles must differ")
	f._water_fx.update_effects(0.2, true, Vector3.ZERO, Vector3.RIGHT * 2.0, 0.0)
	var wake := false
	for entry in f._water_fx._rings:
		wake = wake or (entry["node"] as MeshInstance3D).visible
	check(wake, "Surface movement must create a wake")
	f._water_fx.update_effects(0.2, true, Vector3(0, -1, 0), Vector3.RIGHT, 0.0)
	check(f._water_fx._bubbles.emitting, "Deep movement must create bubbles")
	f.cancel_fishing()
	f.current_state = FishingSystem.State.CHARGING
	f._aim_valid = true
	f._aim_pos = Vector3(-5, 0, 0)
	f.charge_power = 0.7
	f.handle_action_release(Vector3(0, 1, 0))
	check(f.current_state == FishingSystem.State.CAST_WINDUP, "Cast must start with a windup")
	f.update_system(0.20, 1.0, Vector3(0, 1, 0), true, false)
	check(f.current_state == FishingSystem.State.CAST_FLIGHT, "Windup must release the lure")
	f.update_system(0.10, 1.1, Vector3(0, 1, 0), true, false)
	check(f._bobber_pos.y > 1.0, "Lure must travel above the water during flight")
	f.free()
	if failures == 0:
		print("Fishing emotion tests passed")
	quit(1 if failures else 0)
