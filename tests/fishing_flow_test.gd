extends SceneTree

const Fishing := preload("res://scripts/fishing_system.gd")
const Toon := preload("res://shaders/wa_toon.gdshader")
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func make_system() -> FishingSystem:
	var f: FishingSystem = Fishing.new()
	root.add_child(f)
	var silence := AudioStreamWAV.new()
	f.setup(Toon, func(_x: float, _z: float, _t: float) -> float: return 0.0,
		func(_x: float, _z: float) -> float: return -5.0,
		silence, silence, silence, silence)
	return f

func agent(sp: Dictionary, p: Vector3) -> Dictionary:
	return {"species": sp, "pos": p, "flee_timer": 0.0}

func _run() -> void:
	seed(1937)
	var f := make_system()
	var sp := {"id": "test", "name": "Teste", "type": "COMUM", "tier": "EASY",
		"y": -0.3, "speed": 1.0, "power": 1.0, "min_cm": 20, "max_cm": 40,
		"min_kg": 0.5, "max_kg": 2.0, "val": 50, "tech_order": ["TWITCHING"]}
	f._fish_agents = [agent(sp, Vector3(20, -0.3, 0))]
	check(f._find_best_fish_for_cast(Vector3.ZERO) == -1, "Distant fish must not bite")
	var deep: Dictionary = sp.duplicate()
	deep["y"] = -3.0
	f._fish_agents = [agent(deep, Vector3(1, -3, 0))]
	check(f._find_best_fish_for_cast(Vector3.ZERO) == -1, "Surface lure must reject deep fish")
	f._fish_agents = [agent(sp, Vector3(1, -0.3, 0))]
	check(f._find_best_fish_for_cast(Vector3.ZERO) == 0, "Nearby compatible fish should be selected")
	f._fish_agents[0]["flee_timer"] = 2.0
	check(f._find_best_fish_for_cast(Vector3.ZERO) == -1, "Fleeing fish must be excluded")
	f._fish_agents[0]["flee_timer"] = 0.0
	f._attracted_fish_idx = 0
	f._bobber_pos = Vector3(-5, 0, 0)
	f._cast_start = Vector3.ZERO
	f.current_state = FishingSystem.State.WAITING
	f._begin_effective_attack()
	f._wait_last_input_time = -1.0
	f.send_wait_technique("A")
	f._wait_last_input_time = -1.0
	f.send_wait_technique("D")
	check(f.current_state == FishingSystem.State.BATTLE, "Completed technique must hook automatically")
	check(f._hook_quality > 0.9, "Perfect technique should receive high hook quality")
	f._fish_agents.clear()
	f.battle_hook_slow_timer = 0.0
	f.battle_grace_timer = 0.0
	f.battle_dir_timer = 100.0
	f.battle_fish_dir = 1
	f.battle_tension = 45.0
	f._step_battle(0.1, 0.0, Vector3.ZERO, false, 1.0)
	check(f.battle_tension < 45.0, "Correct tilt with released reel should reduce tension")
	var relieved := f.battle_tension
	f._step_battle(0.1, 0.1, Vector3.ZERO, true, -1.0)
	check(f.battle_tension > relieved, "Wrong tilt while reeling should increase tension")
	f.battle_dist = 0.3
	f._update_battle_progress()
	check(f.current_state == FishingSystem.State.LANDING, "Catch must start with a landing animation")
	f._step_landing(0.7, Vector3.ZERO)
	check(f.current_state == FishingSystem.State.IDLE and f.caught_bag.size() == 1, "Catch should be stored exactly once")
	check(int(f.last_catch_info.get("score", -1)) >= 0 and int(f.last_catch_info.get("score", 1001)) <= 1000, "Score must be bounded")
	f._finish_catch()
	check(f.caught_bag.size() == 1, "Finishing twice must not duplicate a catch")
	var coins_before := f.coins
	var sale := f.sell_all_bag()
	check(f.coins == coins_before + int(sale["total"]) and f.caught_bag.is_empty(), "Sale must credit the bag value once")
	check(int(f.sell_all_bag()["total"]) == 0, "Repeated sale must be empty")
	var high := f._calculate_catch_score(1.0, true, 0, 1.0, 1.0)
	var low := f._calculate_catch_score(0.0, false, 2, 0.0, 0.0)
	check(int(high["total"]) == 1000 and int(low["total"]) < 300, "Score components must respect bounds")
	f._fish_agents = [agent(sp, Vector3(-5, -0.3, 0))]
	f._attracted_fish_idx = 0
	f.strike_target_species = sp
	f.current_state = FishingSystem.State.WAITING
	f._begin_effective_attack()
	f.tech_perfect_seq = false
	f.tech_mistakes = 1
	f.tech_step_buf.clear()
	f._wait_last_input_time = -1.0
	f.send_wait_technique("A")
	f._wait_last_input_time = -1.0
	f.send_wait_technique("D")
	check(f.current_state == FishingSystem.State.BATTLE and is_equal_approx(f._hook_quality, 0.8), "A permitted mistake must lower hook quality without requiring another input")
	f.cancel_fishing()
	# A calm fish should be reelable at different frame rates without skipped rounds.
	for fps in [30, 120]:
		f._fish_agents = [agent(sp, Vector3(-5, -0.3, 0))]
		f._attracted_fish_idx = 0
		f._bobber_pos = Vector3(-5, 0, 0)
		f._cast_start = Vector3.ZERO
		f._start_battle()
		f._fish_agents.clear()
		f.battle_hook_slow_timer = 0.0
		var steps := 0
		while f.current_state == FishingSystem.State.BATTLE and steps < fps * 15:
			f.battle_fish_dir = 0
			f.battle_dir_timer = 1000.0
			f._step_battle(1.0 / fps, float(steps) / fps, Vector3.ZERO, true, 0.0)
			steps += 1
		if f.current_state == FishingSystem.State.LANDING:
			f._step_landing(0.7, Vector3.ZERO)
		check(f.current_state == FishingSystem.State.IDLE, "Calm fish must be catchable at %d FPS" % fps)
		check(f.caught_bag.size() == (1 if fps == 30 else 2), "Each battle must produce one catch")
	f.current_state = FishingSystem.State.CAST_FLIGHT
	f._cast_t = 0.99
	f._cast_target = Vector3(10, 0, 0)
	f.update_system(0.1, 0.0, Vector3.ZERO, true, false)
	check(f.current_state == FishingSystem.State.IDLE, "A cast landing on land must be cancelled")
	f.free()
	if failures == 0:
		print("Fishing flow tests passed")
	quit(1 if failures else 0)
