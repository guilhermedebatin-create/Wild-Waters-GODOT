extends Node3D
class_name FishingSystem

signal fish_caught(species_name: String, length_cm: int, coins_earned: int, is_record: bool)
signal state_changed(state_name: String)
signal battle_feedback(message: String)
signal rank_up(new_lv: int, rank_name: String, bonus_coins: int)
signal order_completed(order_title: String, is_story: bool)
signal ether_rain_requested()
signal milestone_unlocked(title: String, coins_reward: int, xp_reward: int)
signal float_text_requested(text: String, world_pos: Vector3, color: Color, is_crit: bool)
signal vignette_flash_requested(color: Color, intensity: float)

const Rod := preload("res://scripts/flexible_rod.gd")
const Catalog := preload("res://scripts/filgaia_catalog.gd")
const FishModels := preload("res://scripts/fish_models_3d.gd")
const FishingMotion := preload("res://scripts/fishing_motion.gd")
const FishingWaterFx := preload("res://scripts/fishing_water_fx.gd")
const FishingEcology := preload("res://scripts/fishing_ecology.gd")
const WorldLayout := preload("res://scripts/world_layout.gd")
const FishingAudio := preload("res://scripts/fishing_audio.gd")
const FishCollision := preload("res://scripts/fish_collision.gd")
const FishSwimFx := preload("res://scripts/fish_swim_fx.gd")
const FightConfig := preload("res://scripts/fishing/fight_settings.gd")
const FishProfile := preload("res://scripts/fishing/fish_fight_profile.gd")
const SwimRun := preload("res://scripts/fishing/fish_run.gd")
const LinePressure := preload("res://scripts/fishing/line_control.gd")
const FISH_SHADER_PATH := "res://shaders/wa_fish.gdshader"
const FISH_ATLAS_PATH := "res://assets/textures/wa_fish_atlas.png"

@export_group("Pesca • ritmo")
@export_range(0.10, 0.35, 0.01) var windup_seconds := 0.22
@export_range(0.5, 1.5, 0.05) var wait_scale := 0.80
@export_range(0.75, 1.5, 0.05) var reaction_scale := 1.0
@export_range(0.05, 0.4, 0.01) var technique_transition := 0.16
@export_group("Pesca • efeitos")
@export_range(0.0, 1.5, 0.05) var splash_strength := 1.0
@export_range(-30.0, 6.0, 1.0) var cue_gain_db := 0.0
signal rod_changed(prefab: PackedScene)
signal line_retrieved(meters: float)
signal rod_impulse(lift: float, side: float)


enum State {
	IDLE,
	CHARGING,
	CAST_FLIGHT,
	WAITING,
	BATTLE,
	CAST_WINDUP,
	LANDING,
}

var current_state: int = State.IDLE
var charge_power: float = 0.0
var _charge_dir: float = 1.0
var perfect_cast: bool = false

var battle_sinc: float = 0.0
var battle_tension: float = 18.0
var battle_prompt: String = "W"
var battle_timer: float = 0.0
var battle_round_idx: int = 1
var battle_total_rounds: int = 1
var battle_round_tech: String = "TWITCHING"
var battle_combo_streak: int = 0
var hooked_species: Dictionary = {}

# A configuração é compartilhada. Cada fisgada recebe sua própria simulação.
@export_group("Pesca • batalha")
@export var combate: FightConfig = preload("res://data/pesca/batalha.tres")
var corrida := SwimRun.new()
var linha := LinePressure.new()
var battle_camera: Camera3D
var _after_camera: Callable
var teclado := true
var _air_start_y := 0.0
var _preparing_final := false

# Sinal lateral para o movimento do corpo, carapaça e modo simplificado.
# A direção completa (em coordenadas de tela) fica em corrida.target.
var battle_dist: float = 8.0
var battle_start_dist: float = 8.0
var battle_start_world_dist: float = 6.0
var battle_round_target_dist: float = 0.4
var battle_fish_dir: int = 0
var battle_dir_timer: float = 1.2
var battle_grace_timer: float = 0.55
var battle_hook_slow_timer: float = 1.15
var battle_calm_bonus: float = 0.0
var battle_is_jumping: bool = false
var battle_air_t: float = 0.0
var battle_air_dur: float = 0.95
var battle_jump_timer: float = 2.4
var battle_jump_crit_used: bool = false
var battle_heavy_dive: bool = false
var battle_dive_timer: float = 0.0
var battle_dive_cd: float = 4.8
var battle_runic_shock: bool = false
var battle_shock_timer: float = 0.0
var battle_shock_clean: bool = true
var battle_armor_brace: bool = false
var battle_brace_timer: float = 0.0
var battle_brace_dir: int = 1
var battle_special_cd: float = 4.0
var battle_is_relieving: bool = false
var battle_wrong_tilt: bool = false
var battle_last_ok_tilt: bool = false
var battle_dive_depth: float = 0.0
var _battle_caster_pos: Vector3 = Vector3.ZERO
var _battle_screen_right := Vector2.RIGHT
var _battle_velocity := Vector3.ZERO
var _battle_turn := 0.0
var _battle_profile: Dictionary = {}
const Pull := preload("res://scripts/fishing_pull.gd")
var pull := Pull.new()
var clear_line: Callable
var _strain_cooldown := 0.
var _planned_fish_dir := 2
var fishing_obstacles: Array = []
var _turn_age := 0.
var _timing_open := false
var _timing_label := ""
var _timing_left := 0.
var _previous_reel := false
var _previous_side := 0
var _fight_cue_left := 0.0
var _fight_cue_duration := 0.0
var _cast_windup := 0.0
var _cast_duration := 0.6
var _lure_sink := 0.0
var _strike_approach_time := 0.0
var _bite_origin := Vector3.ZERO
var _bite_heading := 0.
var _bite_duration := 0.
var _bite_arrived := false
var _line_start := Vector3.ZERO
var _line_end := Vector3.ZERO
var _line_sag := 0.
var _line_initialized := false
var _water_fx: FishingWaterFx
var _surface_y := 0.0
var _last_elapsed := 0.0
var _landing_time := 0.0
var _landing_start := Vector3.ZERO
var _landing_splashed := false

var voltaic_charging: bool = false
var voltaic_charge: float = 0.0
var _voltaic_last_key: String = ""

var coins: int = 120
var xp: int = 0
var rank_lv: int = 1
var story_step: int = 0
var order_id: String = "c1_canal"
var order_prog: int = 0
var order_done: bool = false
var campaign_flags: Dictionary = {
	"c7_riscafio": false,
	"c7_cascudo": false,
	"vesper_met": false,
	"c9_amber": false,
	"golem_awake": false,
}
var materials: Dictionary = {
	"coffee_beans": 0,
	"frontier_herbs": 0,
	"ether_salt": 0,
}
var pantry: Dictionary = {}
var camp_buff: String = ""
var last_catch_info: Dictionary = {}

var caught_bag: Array = [] # Array of {id, name, type, grade, length_cm, weight_kg, value}
var records: Dictionary = {} # species name -> int length_cm
var record_cm: Dictionary = {} # species name -> int length_cm
var trophy_species: Dictionary = {} # species name -> bool
var claimed_milestones: Array[String] = []

# Equipamentos, Melhorias (6), Progressão & Culinária
var rods_catalog: Array[Dictionary] = []
var lures_catalog: Array[Dictionary] = []
var artifacts_catalog: Array[Dictionary] = []
var upgrades_catalog: Array[Dictionary] = []
var ranks_catalog: Array[Dictionary] = []
var story_contracts: Array[Dictionary] = []
var order_pool: Array[Dictionary] = []
var materials_catalog: Array[Dictionary] = []
var recipes_catalog: Array[Dictionary] = []
var milestones_catalog: Array[Dictionary] = []
var _techniques_catalog: Array[Dictionary] = []
var _all_species: Array[Dictionary] = []

var owned_rods: Array[String] = ["bamboo"]
var equipped_rod_id: String = "bamboo":
	set(value):
		if equipped_rod_id == value: return
		equipped_rod_id = value
		if not rods_catalog.is_empty():
			rod_changed.emit(get_equipped_rod().prefab)
var owned_reels: Array[String] = ["classic"]
var equipped_reel_id := "classic"
var reels_catalog: Array[Dictionary] = []
var owned_lures: Array[String] = ["popper", "minnow"]
var equipped_lure_id: String = "popper"
var owned_artifacts: Array[String] = []
var equipped_artifact_id: String = ""
var upgrades: Dictionary = {
	"bucket": 0,
	"reel": 0,
	"line": 0,
	"lure": 0,
	"value": 0,
	"sonar": 0,
}

var voltaic_cooldown: float = 0.0
var voltaic_stun_timer: float = 0.0
var sonar_enabled: bool = true

# Ritmo SINC & Combos pré-fisgada + Menu de Comandos (strike_active)
var wait_tech_level: int = 0
var wait_tech_name: String = ""
var wait_sinc_phase: float = 0.0
var wait_combo_streak: int = 0
var _wait_tech_buf: Array[String] = []
var _wait_tech_timer: float = 0.0

var strike_active: bool = false
var strike_target_species: Dictionary = {}
var target_seq_idx: int = 0
var tech_step_buf: Array[String] = []
var tech_step_timer: float = 0.0
var tech_step_timer_max: float = 3.2
var tech_mistakes: int = 0
var tech_max_mistakes: int = 1
var tech_perfect_seq: bool = true
var sinc_state: String = "idle" # "idle", "active", "done", "warn"
var sinc_state_timer: float = 0.0
var last_done_tech: String = ""
var last_synergy_crit: bool = false

var stalk_stage: String = "NONE" # NONE, APPROACH, OBSERVE, NIBBLE, FAKE_BITE, READY_BITE
var _stalk_timer: float = 0.0
var _stalk_nibbles_left: int = 0
var _stalk_fakes_left: int = 0
var _stalk_behavior: Dictionary = {}
var _stalk_calm_used: bool = false
var _stalk_orbit_angle: float = 0.0

var _phase_idx: int = 0
var _golem_awake: bool = false

var _toon_shader: Shader
var _fish_shader: Shader
var _fish_atlas: Texture2D
var _wave_fn: Callable
var _terrain_fn: Callable

var _fish_agents: Array = []
var _ecology: FishingEcology
var _fishing_audio: FishingAudio
var _swim_fx: FishSwimFx
var _boat_collision_pos := Vector3.ZERO
var _boat_collision_yaw := 0.0
var _boat_collision_enabled := false
var _bobber: Node3D
var _bobber_pos: Vector3 = Vector3.ZERO
var _bobber_mat: ShaderMaterial
var _cast_trail: CPUParticles3D
var stamina := 1.0
var rest_pose := 0.0
var technique: Array = []
var technique_step := 0
var technique_left := 0.0
var _events_left := 0
var _event_delay := 0.0
var _rest_fx := 0.0
var landing_bank := Vector3.ZERO
var landing_grip := Vector3.ZERO
var _landing_duration := .65
var _landing_target := Vector3.ZERO
var _turn_guard := 0.

func is_resting() -> bool:
	return current_state == State.BATTLE and battle_fish_dir == 0 and not (battle_is_jumping or battle_heavy_dive or battle_runic_shock or battle_armor_brace or voltaic_charging) and technique.is_empty()

func _start_sequence() -> void:
	var patterns := [["S","W","W"],["A","D","A"],["W","A","S","D"]]
	technique = patterns[(_events_left + _get_rarity_index(hooked_species)) % 3].duplicate()
	_events_left -= 1
	technique_left = 2.4
	technique_step = 0
	if _sfx_chime_hi:
		_sfx_chime_hi.pitch_scale = .82
		_sfx_chime_hi.play()

func battle_key(key: String) -> void:
	if current_state != State.BATTLE or technique.is_empty(): return
	if technique[technique_step] != key:
		_end_sequence(false)
		return
	technique_step += 1
	if _sfx_chime:
		_sfx_chime.pitch_scale = .95 + .12*technique_step
		_sfx_chime.play()
	if technique_step == technique.size(): _end_sequence(true)

func _end_sequence(success: bool) -> void:
	technique.clear()
	_event_delay = 5.
	_turn_guard = .25
	battle_grace_timer = .42
	if success:
		stamina = 0.
		battle_tension = maxf(0.,battle_tension-14.)
		_rest_fish()
	else:
		battle_tension = minf(99.,battle_tension+8.)
		battle_dist += .65
		rod_impulse.emit(-.18,0.)
		if _sfx_tension_warning: _sfx_tension_warning.play()

func _rest_fish() -> void:
	battle_fish_dir = 0
	_planned_fish_dir = 2
	_fight_cue_left = 0.
	corrida.stop()
	battle_dir_timer = corrida.profile.descanso + minf(.55, battle_calm_bonus)
	_preparing_final = false
	battle_calm_bonus = 0.
	_begin_turn()
	if _sfx_chime_hi:
		_sfx_chime_hi.pitch_scale = 1.36
		_sfx_chime_hi.play()

var _cast_start: Vector3 = Vector3.ZERO
var _cast_target: Vector3 = Vector3.ZERO
var _cast_t: float = 0.0

var _aim_ring: MeshInstance3D
var _aim_mat: StandardMaterial3D
var _aim_pos: Vector3 = Vector3(-4.0, 0.11, 2.0)
var _aim_valid: bool = false
var _aim_depth_m: float = 1.0
var _aim_band := "RED"

var _bite_marker: MeshInstance3D
var _vfx_splash: CPUParticles3D
var _vfx_sparks: CPUParticles3D
var _vfx_ring: MeshInstance3D
var _vfx_ring_mat: StandardMaterial3D
var _vfx_ring_life: float = 0.0
var _spark_pulse_accum: float = 0.0

var _sfx_small_splash: AudioStreamPlayer
var _sfx_big_splash: AudioStreamPlayer
var _sfx_chime: AudioStreamPlayer
var _sfx_chime_hi: AudioStreamPlayer
var _sfx_voltaic: AudioStreamPlayer
var _sfx_bucket: AudioStreamPlayer
var _sfx_bucket_alt: AudioStreamPlayer
var _sfx_reel: AudioStreamPlayer

var _wait_timer: float = 0.0
var _wait_bob_impulse: float = 0.0
var _bob_home: Vector3 = Vector3.ZERO
var _bob_offset: Vector3 = Vector3.ZERO
var _bob_vel: Vector3 = Vector3.ZERO
var _bob_was_air: bool = false
var _wait_last_input_time: float = -1.0
var _ring_strength := 1.0
var _next_expected := ""
var _bite_age := 0.0
var _hook_quality: float = 0.0
var _cast_quality: float = 0.0
var _search_retry: float = 0.0
var _tension_warning_active: bool = false
var _sfx_tension_warning: AudioStreamPlayer
var _sfx_catch: AudioStreamPlayer
var _battle_control_sum: float = 0.0
var _battle_control_time: float = 0.0
var _attracted_fish_idx: int = -1
var _last_wait_tech_key: String = ""

func setup(
	toon_shader: Shader,
	wave_fn: Callable,
	terrain_fn: Callable,
	small_splash: AudioStream,
	big_splash: AudioStream,
	chime: AudioStream,
	bucket: AudioStream,
	chime_2: AudioStream = null,
	chime_3: AudioStream = null,
	bucket_2: AudioStream = null,
	gear_stream: AudioStream = null
) -> void:
	_toon_shader = toon_shader
	_fish_shader = load(FISH_SHADER_PATH) as Shader
	_fish_atlas = load(FISH_ATLAS_PATH) as Texture2D
	_wave_fn = wave_fn
	_terrain_fn = terrain_fn

	rods_catalog = Catalog.get_rods()
	reels_catalog = Catalog.get_reels()
	lures_catalog = Catalog.get_lures()
	artifacts_catalog = Catalog.get_artifacts()
	upgrades_catalog = Catalog.get_upgrades()
	ranks_catalog = Catalog.get_ranks()
	story_contracts = Catalog.get_story_contracts()
	order_pool = Catalog.get_order_pool()
	materials_catalog = Catalog.get_ark_materials()
	recipes_catalog = Catalog.get_campfire_recipes()
	milestones_catalog = Catalog.get_bestiary_milestones()
	_techniques_catalog = Catalog.get_techniques()
	_all_species = Catalog.get_species()

	_sfx_small_splash = _make_sfx(small_splash, -8.0)
	_sfx_big_splash = _make_sfx(big_splash, -5.0)
	_sfx_chime = _make_sfx(chime, -7.0)
	_sfx_chime_hi = _make_sfx(chime_2 if chime_2 != null else chime, -6.5)
	_sfx_voltaic = _make_sfx(chime_3 if chime_3 != null else chime, -3.5)
	_sfx_bucket = _make_sfx(bucket, -7.0)
	_sfx_bucket_alt = _make_sfx(bucket_2 if bucket_2 != null else bucket, -7.0)
	_sfx_reel = _make_sfx(gear_stream, -20.0)
	if gear_stream is AudioStreamOggVorbis:
		var reel_loop := gear_stream.duplicate() as AudioStreamOggVorbis
		reel_loop.loop = true
		_sfx_reel.stream = reel_loop
	# Dedicated players keep warning and catch cues independent of the reel.
	_sfx_tension_warning = _make_sfx(chime_2 if chime_2 != null else chime, -12.0)
	_sfx_catch = _make_sfx(bucket_2 if bucket_2 != null else bucket, -5.0)

	_build_aim_ring()
	_build_bobber()
	_build_vfx_emitters()
	_water_fx = FishingWaterFx.new()
	add_child(_water_fx)
	_spawn_canyon_ecosystem()
	_ecology = FishingEcology.new()
	add_child(_ecology)
	_ecology.setup(_terrain_fn)
	_fishing_audio = FishingAudio.new()
	_fishing_audio.gain_db = cue_gain_db
	add_child(_fishing_audio)
	_swim_fx = FishSwimFx.new()
	add_child(_swim_fx)

var _weather_idx: int = 0

func set_world_conditions(phase_idx: int, golem_awake: bool, weather_idx: int = 0) -> void:
	_phase_idx = phase_idx
	_golem_awake = golem_awake
	_weather_idx = weather_idx

func get_equipped_rod() -> Dictionary:
	return Catalog.find_by_id(rods_catalog, equipped_rod_id)

func get_equipped_lure() -> Dictionary:
	return Catalog.find_by_id(lures_catalog, equipped_lure_id)

func get_equipped_artifact() -> Dictionary:
	if equipped_artifact_id == "" or int(get_equipped_rod().get("artifact_slots", 0)) <= 0:
		return {}
	return Catalog.find_by_id(artifacts_catalog, equipped_artifact_id)

func get_rank_info() -> Dictionary:
	var cur: Dictionary = ranks_catalog[0] if not ranks_catalog.is_empty() else {"lv": 1, "xp": 0, "name": "Aprendiz", "short": "Aprendiz", "coins": 0, "perk": ""}
	var next_rk: Dictionary = {}
	for r in ranks_catalog:
		if xp >= int(r.get("xp", 0)):
			cur = r
		elif next_rk.is_empty():
			next_rk = r
	var prog: float = 1.0
	if not next_rk.is_empty():
		var cur_xp: int = int(cur.get("xp", 0))
		var nxt_xp: int = int(next_rk.get("xp", 1))
		prog = clampf(float(xp - cur_xp) / maxf(1.0, float(nxt_xp - cur_xp)), 0.0, 1.0)
	return {"cur": cur, "next": next_rk, "prog": prog}

func grant_xp(amount: int) -> Dictionary:
	if amount <= 0:
		return {"gained": 0, "leveled_up": false}
	var prev_lv: int = rank_lv
	xp += amount
	var info: Dictionary = get_rank_info()
	var cur: Dictionary = info["cur"]
	var new_lv: int = int(cur.get("lv", 1))
	rank_lv = new_lv
	var bonus_coins: int = 0
	if new_lv > prev_lv:
		for r in ranks_catalog:
			var rlv: int = int(r.get("lv", 1))
			if rlv > prev_lv and rlv <= new_lv:
				bonus_coins += int(r.get("coins", 0))
		if bonus_coins > 0:
			coins += bonus_coins
		if new_lv >= 2:
			sonar_enabled = true
		if _sfx_chime_hi != null:
			_sfx_chime_hi.pitch_scale = 1.25
			_sfx_chime_hi.play()
		emit_signal("rank_up", new_lv, str(cur.get("name", "")), bonus_coins)
	return {"gained": amount, "leveled_up": new_lv > prev_lv, "new_lv": new_lv, "bonus_coins": bonus_coins}

func get_shop_price(base_price: int) -> int:
	var disc: float = 0.85 if rank_lv >= 6 else (0.90 if rank_lv >= 3 else 1.0)
	return maxi(10, roundi(float(base_price) * disc))

func get_bucket_max() -> int:
	var caps: Array[int] = [5, 8, 12, 16, 20]
	var lv: int = clampi(int(upgrades.get("bucket", 0)), 0, 4)
	return caps[lv]

func get_reel_mult() -> float:
	var base: float = float(get_equipped_rod().get("reel_mult", 1.0))
	var rank_b: float = 1.25 if rank_lv >= 6 else (1.15 if rank_lv >= 4 else 1.0)
	return base * (1.0 + float(upgrades.get("reel", 0)) * 0.15) * rank_b * float(get_equipped_reel().get("retrieve", 1.0))

func get_equipped_reel() -> Dictionary:
	return Catalog.find_by_id(reels_catalog, equipped_reel_id)

func buy_or_equip_reel(id: String) -> Dictionary:
	var reel: Dictionary = Catalog.find_by_id(reels_catalog, id)
	if reel.is_empty():
		return {"ok": false, "msg": "Molinete inválido."}
	if id not in owned_reels:
		var price := get_shop_price(int(reel["price"]))
		if coins < price:
			return {"ok": false, "msg": "Gella insuficiente! Precisa de %d Gella." % price}
		coins -= price
		owned_reels.append(id)
	equipped_reel_id = id
	return {"ok": true, "msg": "Equipou: %s" % str(reel["name"])}

func get_tension_mult() -> float:
	var base: float = float(get_equipped_rod().get("tension_mult", 1.0))
	var buff_m: float = 0.80 if camp_buff == "frontier_stew" else 1.0
	return base * pow(0.88, float(upgrades.get("line", 0))) * buff_m * float(get_equipped_reel().get("drag", 1.0))

func get_reaction_bonus() -> float:
	var rank_b: float = 0.08 if rank_lv >= 4 else 0.0
	var camp_b: float = 0.35 if camp_buff == "canyon_roast" else 0.0
	return float(upgrades.get("line", 0)) * 0.15 + rank_b + camp_b

func get_attract_mult() -> float:
	var rank_b: float = 1.10 if rank_lv >= 2 else 1.0
	return (1.0 + float(upgrades.get("lure", 0)) * 0.32) * rank_b

func get_value_mult() -> float:
	var rank_b: float = 0.20 if rank_lv >= 6 else (0.10 if rank_lv >= 3 else 0.0)
	return 1.0 + float(upgrades.get("value", 0)) * 0.20 + rank_b

func get_sonar_range() -> float:
	return 34.0 if int(upgrades.get("sonar", 0)) >= 1 else 22.0

func buy_upgrade(upg_key: String) -> Dictionary:
	var cfg: Dictionary = {}
	for u in upgrades_catalog:
		if str(u.get("key", "")) == upg_key:
			cfg = u
			break
	if cfg.is_empty():
		return {"ok": false, "msg": "Melhoria inválida."}
	var cur_lv: int = int(upgrades.get(upg_key, 0))
	var max_lv: int = int(cfg.get("max", 1))
	if cur_lv >= max_lv:
		return {"ok": false, "msg": "%s já está no nível máximo!" % str(cfg["name"])}
	var prices: Array = cfg.get("prices", [])
	var raw_price: int = int(prices[cur_lv]) if cur_lv < prices.size() else 9999
	var price: int = raw_price if upg_key == "sonar" else get_shop_price(raw_price)
	if coins < price:
		return {"ok": false, "msg": "Gella insuficiente! Precisa de %d Gella." % price}
	coins -= price
	upgrades[upg_key] = cur_lv + 1
	if upg_key == "sonar":
		sonar_enabled = true
	if _sfx_chime_hi != null:
		_sfx_chime_hi.pitch_scale = 1.15
		_sfx_chime_hi.play()
	return {"ok": true, "msg": "%s evoluído para Nv.%d!" % [str(cfg["name"]), cur_lv + 1]}

func buy_or_equip_rod(rod_id: String) -> Dictionary:
	var r: Dictionary = Catalog.find_by_id(rods_catalog, rod_id)
	if r.is_empty():
		return {"ok": false, "msg": "Vara inválida."}
	if rod_id in owned_rods:
		equipped_rod_id = rod_id
		if int(r.get("artifact_slots", 0)) > 0 and "voltaic_coil" in owned_artifacts and equipped_artifact_id == "":
			equipped_artifact_id = "voltaic_coil"
		return {"ok": true, "msg": "Equipou: %s (Alcance %.0fm)" % [str(r["name"]), float(r["max_dist"])]}
	var price: int = get_shop_price(int(r.get("price", 0)))
	if coins < price:
		return {"ok": false, "msg": "Gella insuficiente! Precisa de %d Gella." % price}
	coins -= price
	owned_rods.append(rod_id)
	equipped_rod_id = rod_id
	if int(r.get("artifact_slots", 0)) > 0 and "voltaic_coil" in owned_artifacts and equipped_artifact_id == "":
		equipped_artifact_id = "voltaic_coil"
	return {"ok": true, "msg": "Comprou & equipou: %s!" % str(r["name"])}

func buy_or_equip_lure(lure_id: String) -> Dictionary:
	var l: Dictionary = Catalog.find_by_id(lures_catalog, lure_id)
	if l.is_empty():
		return {"ok": false, "msg": "Isca inválida."}
	if lure_id in owned_lures:
		equipped_lure_id = lure_id
		_refresh_bobber_tint()
		return {"ok": true, "msg": "Isca equipada: %s (%s)" % [str(l["name"]), str(l["zone"])]}
	var price: int = get_shop_price(int(l.get("price", 0)))
	if coins < price:
		return {"ok": false, "msg": "Gella insuficiente! Precisa de %d Gella." % price}
	coins -= price
	owned_lures.append(lure_id)
	equipped_lure_id = lure_id
	_refresh_bobber_tint()
	return {"ok": true, "msg": "Comprou & equipou: %s!" % str(l["name"])}

func cycle_owned_lure() -> Dictionary:
	if owned_lures.is_empty():
		return {"ok": false, "msg": "Nenhuma isca disponível."}
	var idx: int = owned_lures.find(equipped_lure_id)
	var next_idx: int = (idx + 1) % owned_lures.size()
	equipped_lure_id = str(owned_lures[next_idx])
	_refresh_bobber_tint()
	if _sfx_chime != null:
		_sfx_chime.pitch_scale = 1.08
		_sfx_chime.play()
	var l: Dictionary = get_equipped_lure()
	return {"ok": true, "msg": "Isca [R]: %s (%s)" % [str(l.get("name", equipped_lure_id)), str(l.get("zone", ""))]}

func buy_or_toggle_voltaic() -> Dictionary:
	var art: Dictionary = artifacts_catalog[0]
	var price: int = get_shop_price(int(art.get("price", 180)))
	var rod_slots: int = int(get_equipped_rod().get("artifact_slots", 0))
	if not ("voltaic_coil" in owned_artifacts):
		if coins < price:
			return {"ok": false, "msg": "Gella insuficiente p/ Bobina Voltaica (%d Gella)." % price}
		coins -= price
		owned_artifacts.append("voltaic_coil")
		if rod_slots > 0:
			equipped_artifact_id = "voltaic_coil"
			return {"ok": true, "msg": "Bobina Voltaica comprada e equipada! Use [V] na batalha."}
		return {"ok": true, "msg": "Bobina Voltaica comprada! Equipe uma vara com slot (Filgaia+) para ativar."}
	if rod_slots <= 0:
		return {"ok": false, "msg": "Vara Artesanal não possui slots! Equipe Filgaia, Vapor ou Runas."}
	equipped_artifact_id = "" if equipped_artifact_id == "voltaic_coil" else "voltaic_coil"
	return {"ok": true, "msg": ("Bobina Voltaica ATIVA [V]!" if equipped_artifact_id != "" else "Bobina Voltaica desativada.")}

func buy_material(mat_id: String) -> Dictionary:
	var cfg: Dictionary = Catalog.find_by_id(materials_catalog, mat_id)
	if cfg.is_empty():
		return {"ok": false, "msg": "Suprimento inválido."}
	var price: int = get_shop_price(int(cfg.get("price", 60)))
	if coins < price:
		return {"ok": false, "msg": "Gella insuficiente! Precisa de %d Gella." % price}
	coins -= price
	materials[mat_id] = int(materials.get(mat_id, 0)) + 1
	if _sfx_chime != null:
		_sfx_chime.pitch_scale = 1.05
		_sfx_chime.play()
	return {"ok": true, "msg": "Comprou %s (x%d)!" % [str(cfg["name"]), int(materials[mat_id])]}

func get_available_fish_qty(fish_id: String) -> int:
	var qty: int = int(pantry.get(fish_id, 0))
	for item in caught_bag:
		if str((item as Dictionary).get("id", "")) == fish_id:
			qty += 1
	return qty

func clear_camp_buff() -> void:
	camp_buff = ""

func get_camp_buff_name() -> String:
	if camp_buff == "":
		return ""
	var r: Dictionary = Catalog.find_by_id(recipes_catalog, camp_buff)
	return str(r.get("name", "")) if str(r.get("id", "")) == camp_buff else ""

func cook_campfire_recipe(recipe_id: String) -> Dictionary:
	var rec: Dictionary = Catalog.find_by_id(recipes_catalog, recipe_id)
	if rec.is_empty() or str(rec.get("id", "")) != recipe_id:
		return {"ok": false, "msg": "Receita inválida."}
	var fid: String = str(rec["fish_id"])
	var mid: String = str(rec["mat_id"])
	if get_available_fish_qty(fid) <= 0 or int(materials.get(mid, 0)) <= 0:
		return {"ok": false, "msg": "Requer 1x %s e 1x %s!" % [str(rec["fish_name"]), str(rec["mat_name"])]}
	if int(pantry.get(fid, 0)) > 0:
		pantry[fid] = int(pantry[fid]) - 1
	else:
		for i in range(caught_bag.size()):
			if str((caught_bag[i] as Dictionary).get("id", "")) == fid:
				caught_bag.remove_at(i)
				break
	materials[mid] = maxi(0, int(materials.get(mid, 0)) - 1)
	camp_buff = recipe_id
	if _sfx_chime_hi != null:
		_sfx_chime_hi.pitch_scale = 1.18
		_sfx_chime_hi.play()
	if recipe_id == "ether_broth":
		emit_signal("ether_rain_requested")
	return {"ok": true, "msg": "%s preparado! %s" % [str(rec["name"]), str(rec["desc"])]}

func get_current_order_def() -> Dictionary:
	for c in story_contracts:
		if str(c.get("id", "")) == order_id:
			return c
	for o in order_pool:
		if str(o.get("id", "")) == order_id:
			return o
	return story_contracts[0] if not story_contracts.is_empty() else {}

func _sync_special_contract() -> void:
	var def: Dictionary = get_current_order_def()
	if def.is_empty():
		return
	var oid: String = str(def.get("id", ""))
	var was_done: bool = order_done
	if oid == "c5_golem":
		if bool(campaign_flags.get("golem_awake", false)):
			order_prog = 1
			order_done = true
	elif oid == "c7_sonar":
		order_prog = (1 if bool(campaign_flags.get("c7_riscafio", false)) else 0) + (1 if bool(campaign_flags.get("c7_cascudo", false)) else 0)
		order_done = order_prog >= 2
	elif oid == "c9_ambar":
		order_prog = (1 if bool(campaign_flags.get("vesper_met", false)) else 0) + (1 if bool(campaign_flags.get("c9_amber", false)) else 0)
		order_done = order_prog >= 2
	if not was_done and order_done:
		emit_signal("order_completed", str(def.get("title", "")), def.has("cap"))

func notify_golem_awakened() -> void:
	campaign_flags["golem_awake"] = true
	_sync_special_contract()

func notify_vesper_met() -> bool:
	var first: bool = not bool(campaign_flags.get("vesper_met", false))
	campaign_flags["vesper_met"] = true
	if first:
		grant_xp(50)
	_sync_special_contract()
	return first

func _advance_order_on_catch(sid: String, stype: String, grade: String) -> void:
	var def: Dictionary = get_current_order_def()
	if def.is_empty():
		return
	var oid: String = str(def.get("id", ""))
	if oid == "c7_sonar":
		if sid == "riscafio":
			campaign_flags["c7_riscafio"] = true
		elif sid == "cascudo_campanario":
			campaign_flags["c7_cascudo"] = true
		_sync_special_contract()
		return
	if oid == "c9_ambar":
		if sid == "coroa_de_ambar":
			campaign_flags["c9_amber"] = true
		_sync_special_contract()
		return
	if oid == "c5_golem":
		return
	if order_done:
		return

	var hit: bool = false
	var is_night: bool = (_phase_idx == 3)
	var is_big: bool = (grade == "Grande ★" or grade == "Troféu 👑")
	var is_rare_type: bool = (stype == "ÚNICO" or stype == "LENDÁRIO")
	match oid:
		"c1_canal", "any_3":
			hit = true
		"c2_tecnica":
			hit = (sid == "carp" or sid == "catfish")
		"c3_noite", "night_2":
			hit = is_night
		"c4_grande", "grade_big":
			hit = is_big
		"c6_guardiao", "imag_1":
			hit = is_rare_type
		"c8_vidralume":
			hit = (sid == "lucio_vidralume")
		"catfish_1":
			hit = (sid == "catfish")
		"carp_1":
			hit = (sid == "carp")
		"bass_2":
			hit = (sid == "bass" or sid == "dorado")

	if hit:
		var tgt: int = int(def.get("target", 1))
		order_prog = mini(tgt, order_prog + 1)
		if order_prog >= tgt:
			order_done = true
			emit_signal("order_completed", str(def.get("title", "")), def.has("cap"))

func claim_order_reward() -> Dictionary:
	var def: Dictionary = get_current_order_def()
	if def.is_empty() or not order_done:
		return {"ok": false, "msg": "Contrato ainda em andamento."}
	var rew_coins: int = int(def.get("reward", 80))
	var rew_xp: int = int(def.get("xp", 60))
	coins += rew_coins
	var was_story: bool = def.has("cap")
	var title: String = str(def.get("title", ""))

	if was_story and story_step < story_contracts.size():
		story_step = maxi(story_step + 1, int(def.get("cap", story_step + 1)))
		if story_step < story_contracts.size():
			var next_c: Dictionary = story_contracts[story_step]
			order_id = str(next_c["id"])
			order_prog = 0
			order_done = false
			_sync_special_contract()
		else:
			order_id = str(order_pool[0]["id"])
			order_prog = 0
			order_done = false
	else:
		var candidates: Array[Dictionary] = []
		for o in order_pool:
			if str(o.get("id", "")) != order_id:
				candidates.append(o)
		var picked: Dictionary = candidates[randi() % candidates.size()] if not candidates.is_empty() else order_pool[0]
		order_id = str(picked["id"])
		order_prog = 0
		order_done = false

	grant_xp(rew_xp)
	if _sfx_chime_hi != null:
		_sfx_chime_hi.pitch_scale = 1.2
		_sfx_chime_hi.play()
	return {"ok": true, "msg": "Contrato '%s' resgatado! +%d Gella  •  +%d XP" % [title, rew_coins, rew_xp]}

func _refresh_bobber_tint() -> void:
	if _bobber_mat != null:
		var l: Dictionary = get_equipped_lure()
		var tcol: Color = l.get("tint", Color(0.92, 0.24, 0.18))
		_bobber_mat.set_shader_parameter("base_color", tcol)

func _make_sfx(stream: AudioStream, vol: float) -> AudioStreamPlayer:
	var p: AudioStreamPlayer = AudioStreamPlayer.new()
	if stream != null:
		p.stream = stream
	p.volume_db = vol
	add_child(p)
	return p

func _make_mat(col: Color, unshaded_emissive: float = 0.0) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = _toon_shader
	m.set_shader_parameter("base_color", col)
	m.set_shader_parameter("use_texture", false)
	m.set_shader_parameter("use_triplanar", false)
	m.set_shader_parameter("hatch_strength", 0.14)
	m.set_shader_parameter("rim_strength", 0.35)
	if unshaded_emissive > 0.0:
		m.set_shader_parameter("emissive_color", col)
		m.set_shader_parameter("emissive_strength", unshaded_emissive)
	return m

func _build_aim_ring() -> void:
	_aim_ring = MeshInstance3D.new()
	var tmesh: TorusMesh = TorusMesh.new()
	tmesh.inner_radius = 0.42
	tmesh.outer_radius = 0.56
	tmesh.rings = 16
	tmesh.ring_segments = 8
	_aim_ring.mesh = tmesh
	_aim_mat = StandardMaterial3D.new()
	_aim_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_aim_mat.albedo_color = Color(0.98, 0.84, 0.36, 0.88)
	_aim_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_aim_ring.material_override = _aim_mat
	_aim_ring.visible = false
	add_child(_aim_ring)

func _build_bobber() -> void:
	_bobber = Node3D.new()
	_bobber.visible = false
	add_child(_bobber)

	_bobber_mat = _make_mat(Color(1.0, 0.42, 0.35), 0.18)
	var top_m: SphereMesh = SphereMesh.new()
	top_m.radius = 0.065
	top_m.height = 0.13
	var top_mi: MeshInstance3D = MeshInstance3D.new()
	top_mi.mesh = top_m
	top_mi.material_override = _bobber_mat
	top_mi.scale = Vector3(0.85, 0.8, 2.3)
	_bobber.add_child(top_mi)

	var bot_m: SphereMesh = SphereMesh.new()
	bot_m.radius = 0.045
	bot_m.height = 0.09
	var bot_mi: MeshInstance3D = MeshInstance3D.new()
	bot_mi.mesh = bot_m
	bot_mi.material_override = _make_mat(Color(0.96, 0.94, 0.86))
	bot_mi.scale = Vector3(0.9, 0.7, 2.8)
	bot_mi.position.y = -0.035
	_bobber.add_child(bot_mi)
	# Small hook at the rear of the lure, with the origin at the line knot.
	var hook := MeshInstance3D.new()
	var hook_mesh := TorusMesh.new()
	hook_mesh.inner_radius = 0.032
	hook_mesh.outer_radius = 0.044
	hook_mesh.rings = 12
	hook_mesh.ring_segments = 6
	hook.mesh = hook_mesh
	hook.position = Vector3(0.0, -0.055, -0.13)
	hook.rotation.x = PI * 0.5
	hook.material_override = _make_mat(Color(0.95, 0.76, 0.34))
	_bobber.add_child(hook)
	_cast_trail = CPUParticles3D.new()
	_cast_trail.amount = 24
	_cast_trail.lifetime = 0.22
	_cast_trail.local_coords = false
	_cast_trail.emitting = false
	_cast_trail.direction = Vector3.UP
	_cast_trail.spread = 65.0
	_cast_trail.initial_velocity_min = 0.05
	_cast_trail.initial_velocity_max = 0.22
	_cast_trail.gravity = Vector3(0.0, -0.6, 0.0)
	var glint := SphereMesh.new()
	glint.radius = 0.018
	glint.height = 0.036
	glint.radial_segments = 6
	glint.rings = 3
	var glint_mat := StandardMaterial3D.new()
	glint_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glint_mat.albedo_color = Color(0.62, 0.94, 1.0)
	glint.material = glint_mat
	_cast_trail.mesh = glint
	_bobber.add_child(_cast_trail)

	_bite_marker = MeshInstance3D.new()
	var bm_mesh: BoxMesh = BoxMesh.new()
	bm_mesh.size = Vector3(0.14, 0.56, 0.14)
	_bite_marker.mesh = bm_mesh
	_bite_marker.material_override = _make_mat(Color(1.0, 0.86, 0.22), 1.8)
	_bite_marker.position = Vector3(0.0, 0.72, 0.0)
	_bite_marker.visible = false
	_bobber.add_child(_bite_marker)

func _build_vfx_emitters() -> void:

	_vfx_splash = CPUParticles3D.new()
	_vfx_splash.one_shot = true
	_vfx_splash.explosiveness = 0.92
	_vfx_splash.amount = 18
	_vfx_splash.lifetime = 0.58
	_vfx_splash.direction = Vector3(0.0, 1.0, 0.0)
	_vfx_splash.spread = 52.0
	_vfx_splash.initial_velocity_min = 1.6
	_vfx_splash.initial_velocity_max = 3.8
	_vfx_splash.gravity = Vector3(0.0, -9.8, 0.0)
	var sp_m := BoxMesh.new()
	sp_m.size = Vector3(0.075, 0.075, 0.075)
	var sp_mat := StandardMaterial3D.new()
	sp_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sp_mat.albedo_color = Color(0.86, 0.97, 1.0, 0.92)
	sp_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sp_m.material = sp_mat
	_vfx_splash.mesh = sp_m
	_vfx_splash.emitting = false
	add_child(_vfx_splash)

	_vfx_sparks = CPUParticles3D.new()
	_vfx_sparks.one_shot = true
	_vfx_sparks.explosiveness = 0.95
	_vfx_sparks.amount = 24
	_vfx_sparks.lifetime = 0.45
	_vfx_sparks.direction = Vector3(0.0, 0.6, 0.0)
	_vfx_sparks.spread = 160.0
	_vfx_sparks.initial_velocity_min = 2.2
	_vfx_sparks.initial_velocity_max = 5.4
	_vfx_sparks.gravity = Vector3(0.0, -2.5, 0.0)
	var sk_m := BoxMesh.new()
	sk_m.size = Vector3(0.06, 0.16, 0.06)
	var sk_mat := StandardMaterial3D.new()
	sk_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sk_mat.albedo_color = Color(0.45, 0.98, 1.0, 0.96)
	sk_mat.emission_enabled = true
	sk_mat.emission = Color(0.35, 0.96, 1.0)
	sk_mat.emission_energy_multiplier = 2.8
	sk_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sk_m.material = sk_mat
	_vfx_sparks.mesh = sk_m
	_vfx_sparks.emitting = false
	add_child(_vfx_sparks)

	_vfx_ring = MeshInstance3D.new()
	var rm := TorusMesh.new()
	rm.inner_radius = 0.34
	rm.outer_radius = 0.46
	rm.rings = 16
	rm.ring_segments = 8
	_vfx_ring.mesh = rm
	_vfx_ring_mat = StandardMaterial3D.new()
	_vfx_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_vfx_ring_mat.albedo_color = Color(0.40, 0.96, 0.96, 0.85)
	_vfx_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_vfx_ring.material_override = _vfx_ring_mat
	_vfx_ring.visible = false
	add_child(_vfx_ring)

func _trigger_splash_vfx(pos: Vector3, ring_col: Color = Color(0.84, 0.96, 1.0, 0.85), force: float = 1.0) -> void:
	_ring_strength = clampf(force * splash_strength, 0.0, 1.6)
	if _ring_strength <= 0.0:
		return
	var surface_y := float(_wave_fn.call(pos.x, pos.z, _last_elapsed)) if _wave_fn.is_valid() else 0.0
	if _vfx_splash != null:
		_vfx_splash.initial_velocity_min = 1.6 * sqrt(_ring_strength)
		_vfx_splash.initial_velocity_max = 3.8 * sqrt(_ring_strength)
		_vfx_splash.global_position = Vector3(pos.x, surface_y + 0.04, pos.z)
		_vfx_splash.restart()
		_vfx_splash.emitting = true
	if _vfx_ring != null and _vfx_ring_mat != null:
		_vfx_ring.global_position = Vector3(pos.x, surface_y + 0.035, pos.z)
		_vfx_ring.scale = Vector3.ONE * _ring_strength
		_vfx_ring_mat.albedo_color = ring_col
		_vfx_ring.visible = true
		_vfx_ring_life = 0.65

func _trigger_voltaic_vfx(pos: Vector3) -> void:
	if _vfx_sparks != null:
		_vfx_sparks.global_position = Vector3(pos.x, maxf(0.12, pos.y), pos.z)
		_vfx_sparks.restart()
		_vfx_sparks.emitting = true
	_trigger_splash_vfx(pos, Color(0.35, 0.98, 1.0, 0.95))

func _build_fish_visual(sp: Dictionary) -> Dictionary:
	if _fish_shader != null:
		var bundle: Dictionary = FishModels.instantiate_fish_node(sp, _fish_shader, _fish_atlas)
		var f_root: Node3D = bundle["root"] as Node3D
		add_child(f_root)
		return {"node": f_root, "tail": null, "mat": bundle["mat"], "parts": bundle["parts"], "mouth": bundle["mouth"]}

	var sc: float = float(sp.get("scale", 1.0))
	var bshape: String = str(sp.get("body_shape", "sleek"))
	var col: Color = sp.get("tint", Color(0.76, 0.84, 0.90))
	var is_glow: bool = str(sp.get("type", "")) in ["ÚNICO", "LENDÁRIO"]
	var root: Node3D = Node3D.new()
	add_child(root)

	var fish_mat: ShaderMaterial = _make_mat(col, 0.22 if is_glow else 0.0)
	var belly_mat: ShaderMaterial = _make_mat(col.lerp(Color(0.94, 0.90, 0.78), 0.55))

	if bshape == "ray":
		var disc_m: BoxMesh = BoxMesh.new()
		disc_m.size = Vector3(0.96 * sc, 0.14 * sc, 0.88 * sc)
		var disc_mi: MeshInstance3D = MeshInstance3D.new()
		disc_mi.mesh = disc_m
		disc_mi.rotation_degrees.y = 45.0
		disc_mi.material_override = fish_mat
		root.add_child(disc_mi)
		var crest_m: SphereMesh = SphereMesh.new()
		crest_m.radius = 0.18 * sc
		crest_m.height = 0.22 * sc
		var crest_mi: MeshInstance3D = MeshInstance3D.new()
		crest_mi.mesh = crest_m
		crest_mi.position = Vector3(0.0, 0.08 * sc, 0.10 * sc)
		crest_mi.material_override = belly_mat
		root.add_child(crest_mi)
	elif bshape == "eel":
		for seg in range(3):
			var seg_m: CapsuleMesh = CapsuleMesh.new()
			seg_m.radius = (0.14 - float(seg) * 0.025) * sc
			seg_m.height = 0.52 * sc
			var seg_mi: MeshInstance3D = MeshInstance3D.new()
			seg_mi.mesh = seg_m
			seg_mi.rotation.x = PI * 0.5
			seg_mi.position = Vector3(0.0, 0.0, (0.28 - float(seg) * 0.34) * sc)
			seg_mi.material_override = fish_mat if seg != 1 else belly_mat
			root.add_child(seg_mi)
	else:
		var w_scale: float = 0.92 if (bshape == "chunky" or bshape == "catfish") else 0.72
		var len_scale: float = 1.32 if bshape == "legendary" else (1.18 if bshape == "sleek" else 1.04)
		var body_m: SphereMesh = SphereMesh.new()
		body_m.radius = 0.24 * sc
		body_m.height = 0.86 * sc
		var body_mi: MeshInstance3D = MeshInstance3D.new()
		body_mi.mesh = body_m
		body_mi.material_override = fish_mat
		body_mi.rotation.x = PI * 0.5
		body_mi.scale = Vector3(w_scale, len_scale, 1.0)
		root.add_child(body_mi)

		var dorsal_m: PrismMesh = PrismMesh.new()
		dorsal_m.size = Vector3(0.06 * sc, 0.28 * sc, 0.38 * sc)
		var dorsal_mi: MeshInstance3D = MeshInstance3D.new()
		dorsal_mi.mesh = dorsal_m
		dorsal_mi.material_override = belly_mat
		dorsal_mi.position = Vector3(0.0, 0.23 * sc, -0.02 * sc)
		root.add_child(dorsal_mi)

		if bshape == "catfish":
			for side in [-1.0, 1.0]:
				var barb_m: BoxMesh = BoxMesh.new()
				barb_m.size = Vector3(0.24 * sc, 0.03 * sc, 0.03 * sc)
				var barb_mi: MeshInstance3D = MeshInstance3D.new()
				barb_mi.mesh = barb_m
				barb_mi.position = Vector3(side * 0.20 * sc, -0.04 * sc, 0.38 * sc)
				barb_mi.rotation_degrees.y = side * -28.0
				barb_mi.material_override = belly_mat
				root.add_child(barb_mi)
		elif bshape == "legendary":
			var fin_col: ShaderMaterial = _make_mat(Color(1.0, 0.86, 0.34), 0.45)
			for s_i in range(3):
				var sp_m: PrismMesh = PrismMesh.new()
				sp_m.size = Vector3(0.05 * sc, 0.24 * sc, 0.14 * sc)
				var sp_mi: MeshInstance3D = MeshInstance3D.new()
				sp_mi.mesh = sp_m
				sp_mi.position = Vector3(0.0, 0.26 * sc, (0.24 - float(s_i) * 0.24) * sc)
				sp_mi.material_override = fin_col
				root.add_child(sp_mi)

		for side in [-1.0, 1.0]:
			var pec_m: PrismMesh = PrismMesh.new()
			pec_m.size = Vector3(0.04 * sc, 0.16 * sc, 0.22 * sc)
			var pec_mi: MeshInstance3D = MeshInstance3D.new()
			pec_mi.mesh = pec_m
			pec_mi.material_override = belly_mat
			pec_mi.position = Vector3(side * 0.22 * w_scale * sc, -0.05 * sc, 0.10 * sc)
			pec_mi.rotation_degrees = Vector3(12.0, side * -32.0, side * 68.0)
			root.add_child(pec_mi)

	var eye_mat: ShaderMaterial = _make_mat(
		Color(0.98, 0.92, 0.42) if is_glow else Color(0.10, 0.12, 0.16),
		0.45 if is_glow else 0.0
	)
	var eye_z: float = 0.24 * sc if bshape == "ray" else 0.34 * sc
	var eye_x: float = 0.18 * sc if bshape == "ray" else 0.14 * sc
	var eye_y: float = 0.08 * sc if bshape == "ray" else 0.06 * sc
	for side in [-1.0, 1.0]:
		var eye_m: SphereMesh = SphereMesh.new()
		eye_m.radius = 0.045 * sc
		eye_m.height = 0.09 * sc
		var eye_mi: MeshInstance3D = MeshInstance3D.new()
		eye_mi.mesh = eye_m
		eye_mi.material_override = eye_mat
		eye_mi.position = Vector3(side * eye_x, eye_y, eye_z)
		root.add_child(eye_mi)

	var tail_pivot: Node3D = Node3D.new()
	tail_pivot.position = Vector3(0.0, 0.0, -0.44 * sc)
	root.add_child(tail_pivot)
	var tail_m: PrismMesh = PrismMesh.new()
	tail_m.size = Vector3(0.05 * sc, 0.36 * sc, 0.28 * sc)
	var tail_mi: MeshInstance3D = MeshInstance3D.new()
	tail_mi.mesh = tail_m
	tail_mi.material_override = fish_mat
	tail_mi.position = Vector3(0.0, 0.0, -0.14 * sc)
	tail_mi.rotation.x = -PI * 0.5
	tail_pivot.add_child(tail_mi)

	return {"node": root, "tail": tail_pivot, "mouth": Vector3(0.0, -0.03 * sc, 0.44 * sc)}

func _spawn_canyon_ecosystem() -> void:
	# Distribuir todas as 21 espécies pescáveis no Cânion por habitat e profundidade reais
	var hab_coords: Dictionary = {
		"SHALLOWS": [
			Vector2(-4.2, -9.8), Vector2(-6.5, -14.2), Vector2(-10.5, -13.0),
			Vector2(-3.8, -4.5), Vector2(-8.2, -16.2), Vector2(-5.4, -7.2)
		],
		"ROCKY": [
			Vector2(-4.6, 1.5), Vector2(-5.8, 7.2), Vector2(-8.8, 12.0),
			Vector2(-6.8, -2.5), Vector2(-11.4, 9.8), Vector2(-4.0, 14.0)
		],
		"OPEN": [
			Vector2(-12.5, -3.5), Vector2(-15.5, 4.2), Vector2(-19.5, -1.5),
			Vector2(-14.2, 7.5), Vector2(-22.0, 5.2), Vector2(-11.0, 2.0)
		],
		"ABYSS": [
			Vector2(-26.5, -5.5), Vector2(-28.0, 2.5), Vector2(-25.2, 7.2),
			Vector2(-29.5, -1.5), Vector2(-18.5, -14.8), Vector2(-27.2, -10.5)
		],
	}
	var hab_counters: Dictionary = {"SHALLOWS": 0, "ROCKY": 0, "OPEN": 0, "ABYSS": 0}

	for sp in _all_species:
		if str(sp.get("biome_only", "")) != "":
			continue # As 6 espécies da Gruta Celestial constam no Bestiário completo (27) e aparecerão na Área 2.0
		var hab: String = str(sp.get("hab", "OPEN"))
		var pts: Array = hab_coords.get(hab, hab_coords["OPEN"])
		var idx: int = int(hab_counters.get(hab, 0))
		hab_counters[hab] = idx + 1
		var pt2: Vector2 = WorldLayout.lake_to_world(pts[idx % pts.size()])
		var spawn_y: float = maxf(float(sp.get("y", -0.8)), float(_terrain_fn.call(pt2.x, pt2.y)) + 0.35)
		spawn_y = minf(spawn_y, -0.18)
		var spawn_p: Vector3 = Vector3(pt2.x, spawn_y, pt2.y)

		_spawn_fish(sp, spawn_p)

func _spawn_fish(sp: Dictionary, spawn_p: Vector3) -> int:
	var vis: Dictionary = _build_fish_visual(sp)
	var root: Node3D = vis["node"] as Node3D
	root.position = spawn_p
	_fish_agents.append({
		"node": root,
		"tail": vis.get("tail", null),
		"mat": vis.get("mat", null),
		"parts": vis.get("parts", []),
		"mouth": vis.get("mouth", Vector3(0.0, -0.01, 0.4)),
		"species": sp,
		"home": spawn_p,
		"pos": spawn_p,
		"yaw": randf() * TAU,
		"phase": randf() * TAU,
		"speed": float(sp.get("speed", 1.0)) * 1.35,
		"flee_timer": 0.0,
	})
	return _fish_agents.size() - 1

func cancel_fishing() -> void:
	# The presentation uses a separate mesh; don't send the lifted swimmer back through the air.
	if current_state == State.LANDING and _attracted_fish_idx >= 0 and _attracted_fish_idx < _fish_agents.size():
		var fish: Dictionary = _fish_agents[_attracted_fish_idx]
		if fish.has("home") and fish.has("node"):
			fish["pos"] = fish["home"]
			fish["node"].position = fish["home"]
			fish["node"].visible = false
			fish["flee_timer"] = 4.
	_reset_encounter()
	emit_signal("state_changed", "IDLE")

func _resume_search() -> void:
	if _attracted_fish_idx >= 0 and _attracted_fish_idx < _fish_agents.size():
		_fish_agents[_attracted_fish_idx]["flee_timer"] = 5.5
	if _is_fishable_water(_bobber_pos.x, _bobber_pos.z):
		_bob_home = _bobber_pos
	var sink := _lure_sink
	_reset_encounter()
	_lure_sink = sink
	current_state = State.WAITING
	stalk_stage = "SEARCHING"
	_bobber.visible = true
	_wait_timer = randf_range(2.5, 6.0) * wait_scale
	_search_retry = .85
	emit_signal("state_changed", "WAITING")

func _reset_encounter() -> void:
	_line_initialized = false
	technique.clear()
	rest_pose = 0.
	current_state = State.IDLE
	_wait_last_input_time = -1.0
	_wait_bob_impulse = 0.0
	_bite_age = 0.0
	_next_expected = ""
	_bobber.rotation = Vector3.ZERO
	_bite_marker.scale = Vector3.ONE
	_bobber.visible = false

	if _cast_trail != null:
		_cast_trail.emitting = false
	_bite_marker.visible = false
	_aim_ring.visible = false
	_attracted_fish_idx = -1
	charge_power = 0.0
	_charge_dir = 1.0
	perfect_cast = false
	voltaic_stun_timer = 0.0
	voltaic_charging = false
	voltaic_charge = 0.0
	_voltaic_last_key = ""
	battle_tension = 18.0
	battle_combo_streak = 0
	battle_is_jumping = false
	battle_heavy_dive = false
	battle_runic_shock = false
	battle_armor_brace = false
	battle_fish_dir = 0
	battle_is_relieving = false
	battle_wrong_tilt = false
	battle_last_ok_tilt = false
	_battle_velocity = Vector3.ZERO
	_battle_turn = 0.0
	_battle_profile.clear()
	_after_camera = Callable()
	corrida = SwimRun.new()
	linha = LinePressure.new()
	_preparing_final = false
	_planned_fish_dir = 2
	_fight_cue_left = 0.0
	battle_hook_slow_timer = 0.0
	_cast_windup = 0.0
	_cast_t = 0.0
	_lure_sink = 0.0
	if _water_fx != null:
		_water_fx.clear_effects()
	battle_dive_depth = 0.0
	wait_tech_level = 0
	wait_tech_name = ""
	wait_combo_streak = 0
	_wait_tech_buf.clear()
	_wait_tech_timer = 0.0
	strike_active = false
	strike_target_species = {}
	target_seq_idx = 0
	tech_step_buf.clear()
	tech_step_timer = 0.0
	tech_mistakes = 0
	tech_perfect_seq = true
	sinc_state = "idle"
	sinc_state_timer = 0.0
	last_done_tech = ""
	last_synergy_crit = false
	stalk_stage = "NONE"
	_search_retry = 0.0
	_wait_timer = 0.0
	_stalk_timer = 0.0
	_strike_approach_time = 0.0
	_tension_warning_active = false
	_bob_vel = Vector3.ZERO
	_bob_offset = Vector3.ZERO
	_bob_was_air = false
	if _sfx_reel != null and _sfx_reel.playing:
		_sfx_reel.stop()

func _is_fishable_water(x: float, z: float) -> bool:
	return WorldLayout.in_lake_bounds(x, z) and float(_terrain_fn.call(x, z)) < -0.18

func update_aim(cam: Camera3D, mouse_pos: Vector2, caster_pos: Vector3, rod_equipped: bool) -> void:
	if not rod_equipped or (current_state != State.IDLE and current_state != State.CHARGING):
		_aim_ring.visible = false
		_aim_valid = false
		return

	var ray_orig: Vector3 = cam.project_ray_origin(mouse_pos)
	var ray_dir: Vector3 = cam.project_ray_normal(mouse_pos)
	if absf(ray_dir.y) < 0.01:
		_aim_ring.visible = false
		_aim_valid = false
		return

	var t: float = (0.08 - ray_orig.y) / ray_dir.y
	if t < 0.5 or t > 85.0:
		_aim_ring.visible = false
		_aim_valid = false
		return

	var hit: Vector3 = ray_orig + ray_dir * t
	var dx: float = hit.x - caster_pos.x
	var dz: float = hit.z - caster_pos.z
	var dist: float = sqrt(dx * dx + dz * dz)
	var th: float = float(_terrain_fn.call(hit.x, hit.z))
	var max_cast_dist := get_cast_range()

	_aim_depth_m = maxf(0.0, 0.08 - th)
	_aim_band = FishingMotion.aim_band(dist, max_cast_dist, _is_fishable_water(hit.x, hit.z))
	_aim_valid = _aim_band != "RED"
	var water_y := float(_wave_fn.call(hit.x, hit.z, _last_elapsed)) if _wave_fn.is_valid() else 0.08
	_aim_pos = Vector3(hit.x, water_y + 0.06, hit.z)
	_aim_ring.visible = true
	_aim_ring.position = _aim_pos
	var pulse: float = 1.0 + sin(Time.get_ticks_msec() * 0.006) * 0.08
	_aim_ring.scale = Vector3(pulse, 1.0, pulse)
	if _aim_mat != null:
		var colors := {"GREEN": Color(0.24, 1.0, 0.42, 0.92), "YELLOW": Color(1.0, 0.78, 0.12, 0.92), "RED": Color(1.0, 0.20, 0.16, 0.92)}
		_aim_mat.albedo_color = colors[_aim_band]

func get_cast_range() -> float:
	return float(get_equipped_rod().get("max_dist", 8.0)) * FishingMotion.cast_range_multiplier(equipped_lure_id)

func get_cast_flight_snapshot() -> Dictionary:
	var planar := Vector2(_cast_target.x - _cast_start.x, _cast_target.z - _cast_start.z).length()
	return {"active": current_state == State.CAST_FLIGHT, "distance": planar,
		"progress": clampf(_cast_t, 0.0, 1.0), "position": _bobber_pos}

## Progresso visual do arremesso. A transição entre fases é o instante real de soltura.
func get_cast_pose_phase() -> float:
	if current_state == State.CAST_WINDUP:
		return clampf(_cast_windup / maxf(windup_seconds, 0.001), 0.0, 1.0)
	if current_state == State.CAST_FLIGHT:
		return clampf(_cast_t, 0.0, 1.0)
	return 0.0

func is_aim_visible() -> bool:
	return _aim_ring != null and _aim_ring.visible

func is_aim_valid() -> bool:
	return _aim_valid

func get_aim_pos() -> Vector3:
	return _aim_pos

func get_aim_depth_m() -> float:
	return _aim_depth_m

func get_species_catalog() -> Array:
	return _all_species

func get_cast_sweet_spot() -> Vector2:
	var tol: float = float(get_equipped_rod().get("tol", 0.15))
	return Vector2(0.50 - tol, 0.50 + tol)

func get_cast_zone() -> String:
	var sw: Vector2 = get_cast_sweet_spot()
	if charge_power < sw.x:
		return "YELLOW"
	elif charge_power <= sw.y:
		return "GREEN"
	return "RED"

func is_in_sinc_sweet_zone() -> bool:
	var extra: float = (0.14 if equipped_lure_id == "rune" else 0.0) + minf(0.24, get_reaction_bonus() * 0.5)
	return wait_sinc_phase >= (0.45 - extra * 0.5) and wait_sinc_phase <= (1.28 + extra * 0.5)

func handle_action_press(rod_tip_world: Vector3) -> bool:
	if current_state == State.IDLE:
		if caught_bag.size() >= get_bucket_max():
			if _sfx_bucket != null:
				_sfx_bucket.play()
			emit_signal("battle_feedback", "Balde cheio (%d/%d)! Venda na Loja de Iscas ou melhore o Balde." % [caught_bag.size(), get_bucket_max()])
			return false
		if _aim_valid:
			_hook_quality = 0.0
			_cast_quality = 0.0
			current_state = State.CHARGING
			charge_power = 0.06
			_charge_dir = 1.0
			_cast_start = rod_tip_world
			_bobber_pos = rod_tip_world
			_bobber.position = rod_tip_world
			_bobber.visible = true
			emit_signal("state_changed", "CHARGING")
			return true
	elif current_state == State.WAITING:
		if strike_active:
			return false
		if stalk_stage in ["OBSERVE", "NIBBLE", "FAKE_BITE"] and _attracted_fish_idx >= 0 and _attracted_fish_idx < _fish_agents.size():
			var spook_kind: String = str(_stalk_behavior.get("spook_early", "BACKOFF"))
			var lure_trait: String = str(get_equipped_lure().get("trait", ""))
			if lure_trait == "CALM_CAUTIOUS" and not _stalk_calm_used:
				_stalk_calm_used = true
				stalk_stage = "APPROACH"
				_wait_timer = 0.75
				_trigger_splash_vfx(_bobber_pos, Color(0.92, 0.88, 1.0, 0.9))
				emit_signal("battle_feedback", "Isca de Seda acalmou o peixe — execute as técnicas quando atacar!")
				return true
			if spook_kind == "FLEE":
				(_fish_agents[_attracted_fish_idx] as Dictionary)["flee_timer"] = 5.5
				emit_signal("battle_feedback", "Puxou cedo! Peixe cauteloso assustou e fugiu.")
			else:
				emit_signal("battle_feedback", "Recolheu antes do ataque!")
		if stalk_stage in ["NIBBLE", "FAKE_BITE", "OBSERVE"]:
			_fishing_audio.play_cue("escape")
			rod_impulse.emit(-0.16, 0.0)
		_resume_search()
		return true
	elif current_state == State.BATTLE:
		try_jump_crit()
		return true
	return false

func handle_action_release(rod_tip_world: Vector3) -> void:
	if current_state == State.CHARGING:
		if not _aim_valid:
			cancel_fishing()
			emit_signal("battle_feedback", "Arremesso cancelado. Mire em uma área válida da água.")
			return
		var zone: String = get_cast_zone()
		perfect_cast = (zone == "GREEN")
		var sweet := get_cast_sweet_spot()
		var miss := maxf(0.0, maxf(sweet.x - charge_power, charge_power - sweet.y))
		_cast_quality = clampf(1.0 - miss / maxf(0.01, maxf(sweet.x, 1.0 - sweet.y)), 0.0, 1.0)
		var dx: float = _aim_pos.x - rod_tip_world.x
		var dz: float = _aim_pos.z - rod_tip_world.z
		var d_aim: float = maxf(2.0, sqrt(dx * dx + dz * dz))
		var ux: float = dx / d_aim
		var uz: float = dz / d_aim
		var max_d: float = get_cast_range()
		var land_x: float = _aim_pos.x
		var land_z: float = _aim_pos.z
		if zone == "YELLOW":
			var sd: float = maxf(2.0, d_aim * (0.62 + charge_power * 0.65))
			land_x = rod_tip_world.x + ux * sd
			land_z = rod_tip_world.z + uz * sd
			emit_signal("battle_feedback", "🟡 Faltou força! Caiu curto.")
		elif zone == "RED":
			var od: float = minf(max_d, d_aim * 1.16)
			land_x = rod_tip_world.x + ux * od
			land_z = rod_tip_world.z + uz * od
			if float(_terrain_fn.call(land_x, land_z)) >= -0.18:
				land_x = _aim_pos.x
				land_z = _aim_pos.z
			emit_signal("battle_feedback", "🔴 Passou da força! Foi além.")
		else:
			if _sfx_chime: _sfx_chime.play()

		current_state = State.CAST_WINDUP
		_cast_start = rod_tip_world
		_cast_target = Vector3(land_x, 0.08, land_z)
		_cast_t = 0.0
		_cast_windup = 0.0
		_cast_duration = clampf(_cast_start.distance_to(_cast_target) / 15.0, 0.32, 0.88)
		_bobber.rotation = Vector3.ZERO
		_lure_sink = 0.0
		_bobber.visible = true
		_bobber.position = _cast_start
		_bite_marker.visible = false
		emit_signal("state_changed", "CAST_WINDUP")

func _begin_stalk_for_fish() -> void:
	_strike_approach_time = 0.0
	_battle_velocity = Vector3.ZERO
	_stalk_calm_used = false
	_stalk_orbit_angle = randf() * TAU
	if _attracted_fish_idx >= 0 and _attracted_fish_idx < _fish_agents.size():
		var ag: Dictionary = _fish_agents[_attracted_fish_idx]
		var sp: Dictionary = ag["species"]
		_stalk_behavior = Catalog.get_behavior_profile(sp)
		_battle_profile = FishingMotion.fight_profile(sp, str(_stalk_behavior.get("profile", "NIBBLER")))
		var approach := maxf(0.1, float(_stalk_behavior.get("approach_mult", 1.0)))
		if _wait_timer <= 0.0:
			_wait_timer = 1.5 * wait_scale
		_wait_timer = minf(_wait_timer, 2.65 / approach)
		var nib_min: int = int(_stalk_behavior.get("nibbles_min", 1))
		var nib_max: int = int(_stalk_behavior.get("nibbles_max", 2))
		var fake_min: int = int(_stalk_behavior.get("fake_min", 0))
		var fake_max: int = int(_stalk_behavior.get("fake_max", 1))
		var lure_trait: String = str(get_equipped_lure().get("trait", ""))
		if lure_trait == "CALM_CAUTIOUS" or lure_trait == "TRIGGER_PREDATOR":
			nib_max = maxi(nib_min, nib_max - 1)
			fake_max = maxi(0, fake_max - 1)
		_stalk_nibbles_left = randi_range(nib_min, nib_max)
		_stalk_fakes_left = randi_range(fake_min, fake_max)
		stalk_stage = "APPROACH"
	else:
		_stalk_behavior = Catalog.get_behavior_profile({})
		_stalk_nibbles_left = 1
		_stalk_fakes_left = 0
		stalk_stage = "APPROACH"
		_wait_timer = 1.5 * wait_scale

func _scare_attracted_fish(msg: String) -> void:
	_fishing_audio.play_cue("escape")
	rod_impulse.emit(-0.24, 0.0)
	if _attracted_fish_idx >= 0 and _attracted_fish_idx < _fish_agents.size():
		(_fish_agents[_attracted_fish_idx] as Dictionary)["flee_timer"] = 5.5
	_trigger_splash_vfx(_bobber_pos, Color(1.0, 0.45, 0.35, 0.90))
	emit_signal("battle_feedback", msg)
	_resume_search()

func _prepare_bite() -> void:
	stalk_stage = "READY_BITE"
	_strike_approach_time = 0.
	_bite_arrived = false

func _begin_effective_attack() -> void:
	if _attracted_fish_idx >= 0 and _attracted_fish_idx < _fish_agents.size():
		strike_target_species = (_fish_agents[_attracted_fish_idx] as Dictionary)["species"]
	else:
		_resume_search()
		return
	stalk_stage = "STRIKE"
	strike_active = true
	_battle_profile = FishingMotion.fight_profile(strike_target_species, str(Catalog.get_behavior_profile(strike_target_species).get("profile", "NIBBLER")))
	target_seq_idx = 0
	tech_step_buf.clear()
	tech_mistakes = 0
	tech_perfect_seq = true
	var stype: String = str(strike_target_species.get("type", "COMUM"))
	tech_max_mistakes = 1 if (stype == "COMUM" or stype == "RARO") else 0
	var rarity := _get_rarity_index(strike_target_species)
	var tempo := float(_battle_profile.get("tempo", 1.0))
	var base_t := (3.2 - 0.26 * rarity + (1.0 - tempo) * 0.55) * reaction_scale
	if camp_buff == "canyon_roast":
		base_t += 0.8
	tech_step_timer_max = base_t
	tech_step_timer = base_t
	sinc_state = "active"
	sinc_state_timer = 0.0
	last_done_tech = ""
	last_synergy_crit = false
	_next_expected = ""
	_wait_tech_buf.clear()
	_bite_marker.visible = true
	_bite_age = 0.0
	_wait_bob_impulse = 1.0
	rod_impulse.emit(0.29, 0.0)
	_trigger_splash_vfx(_bobber_pos, Color(1.0, 0.85, 0.40, 0.96), 1.22)
	if _sfx_big_splash != null:
		_sfx_big_splash.pitch_scale = randf_range(0.93, 1.02)
		_sfx_big_splash.play()
	_fishing_audio.play_cue("bite")
	emit_signal("state_changed", "STRIKE")

func _hook_after_techniques() -> void:
	# A qualidade vem da sequência concluída, sem uma segunda janela de reação.
	_hook_quality = 1.0 if tech_perfect_seq else clampf(1.0 - 0.2 * float(tech_mistakes), 0.55, 1.0)
	_start_battle()
	if current_state == State.BATTLE and _fishing_audio != null:
		rod_impulse.emit(0.42, 0.0)
		emit_signal("vignette_flash_requested", Color(0.98, 0.78, 0.42), 0.10)
		_fishing_audio.play_cue("hook")

func get_battle_fish_position() -> Vector3:
	if _attracted_fish_idx >= 0 and _attracted_fish_idx < _fish_agents.size():
		return (_fish_agents[_attracted_fish_idx] as Dictionary).get("pos", _bobber_pos)
	return _bobber_pos

func get_previous_fish_position() -> Vector3:
	if _attracted_fish_idx >= 0 and _attracted_fish_idx < _fish_agents.size():
		var fish: Dictionary = _fish_agents[_attracted_fish_idx]
		return fish.get("previous_pos", fish.pos)
	return _bobber_pos

func has_directional_step() -> bool:
	return _after_camera.is_valid() and not corrida.incoming

func set_battle_screen_right(right: Vector3) -> void:
	var planar := Vector2(right.x, right.z)
	if planar.length_squared() > 0.001:
		_battle_screen_right = planar.normalized()

func set_boat_collision(pos: Vector3, yaw: float, enabled: bool = true) -> void:
	_boat_collision_pos = pos
	_boat_collision_yaw = yaw
	_boat_collision_enabled = enabled

func _move_hooked_fish(ag: Dictionary, delta: float, target: Vector3, attach_lure: bool = true, swimming: bool = false) -> void:
	var node := ag.get("node") as Node3D
	if node == null:
		return
	var mouth_local: Vector3 = ag.get("mouth", Vector3(0.0, -0.01, 0.4))
	var mouth_world := node.to_global(mouth_local)
	var error := target - mouth_world
	# Steer depth relative to a level head. Using the pitched nose here feeds
	# each head rotation back into vertical velocity on the next frame.
	if current_state == State.BATTLE:
		var level := Basis.from_euler(Vector3(0.,node.rotation.y,node.rotation.z))
		var neutral_y := (level * (mouth_local * node.scale)).y
		error.y = minf(target.y - neutral_y, _surface_y - .095) - node.position.y
	var speed_limit := 4.8 * float(_battle_profile.get("speed", 1.0))
	var desired := (error * 5.5).limit_length(speed_limit)
	if swimming:
		desired = Vector3(corrida.velocity.x, clampf(error.y * 7., -4., 4.), corrida.velocity.y)
	var turn_rate := float(_battle_profile.get("turn", 3.8))
	var horizontal := Vector2(desired.x, desired.z)
	var yaw := float(ag.get("yaw", node.rotation.y))
	if horizontal.length_squared() > 0.025:
		# Aim from the body centre: the moving mouth is an unstable steering pivot.
		var toward := target - node.global_position
		var heading := Vector2(toward.x, toward.z)
		if current_state == State.BATTLE:
			turn_rate = combate.giro
			if swimming: heading = horizontal
			elif heading.length() < .24:
				heading = Vector2(sin(yaw),cos(yaw))
		var wanted_yaw := atan2(heading.x, heading.y)
		var next_yaw := rotate_toward(yaw, wanted_yaw, turn_rate * delta)
		_battle_turn = angle_difference(yaw, next_yaw) / maxf(delta, 0.001)
		yaw = next_yaw
		# Turn the head first, then propel along the body axis.
		var alignment := clampf(cos(angle_difference(yaw, wanted_yaw)) * 0.75 + 0.25, 0.10, 1.0)
		var speed := horizontal.length() * alignment
		if not attach_lure:
			speed = minf(speed, maxf(0.0, horizontal.dot(Vector2(sin(yaw), cos(yaw)))))
		desired.x = sin(yaw) * speed
		desired.z = cos(yaw) * speed
	else:
		desired.x = 0.0
		desired.z = 0.0
		_battle_turn = move_toward(_battle_turn, 0.0, 8.0 * delta)
	var velocity := _battle_velocity.move_toward(desired, (combate.aceleracao if current_state == State.BATTLE else 10.0) * delta)
	var pos: Vector3 = ag["pos"]
	if current_state == State.BATTLE and delta > 0.:
		var origin := Vector2(pos.x,pos.z)
		var step := FishingMotion.slide_step(origin,Vector2(velocity.x,velocity.z)*delta,fishing_obstacles)
		if not _is_fishable_water(origin.x+step.x,origin.y+step.y) and _is_fishable_water(origin.x,origin.y):
			step = Vector2.ZERO
		velocity.x = step.x/delta
		velocity.z = step.y/delta
	_battle_velocity = velocity
	pos += velocity * delta
	if swimming and battle_is_jumping:
		pos.y = target.y
		velocity.y = clampf((pos.y - float(ag.pos.y)) / maxf(delta, .001), -8., 8.)
		_battle_velocity.y = velocity.y
	elif current_state in [State.WAITING, State.BATTLE]:
		pos.y = minf(pos.y, _surface_y - .095)
	ag["pos"] = pos
	ag["yaw"] = yaw
	node.position = pos
	var planar_speed := Vector2(velocity.x, velocity.z).length()
	var pitch_goal := clampf(-atan2(velocity.y, maxf(.85, planar_speed)) * .48, -.48, .48)
	var pitch := lerp_angle(node.rotation.x, pitch_goal, 1. - exp(-10. * delta))
	node.rotation = Vector3(pitch, yaw, clampf(-_battle_turn * 0.07, -0.30, 0.30))
	if _fight_cue_left > 0.0 and _planned_fish_dir != 2:
		node.rotation.z += float(_planned_fish_dir) * 0.18 * sin(PI * _fight_cue_left / maxf(0.01, _fight_cue_duration))
	if current_state == State.BATTLE:
		node.rotation.z = lerpf(node.rotation.z,.66,rest_pose)
	# The lure and line share the transformed, non-deforming nose anchor.
	if attach_lure:
		_bobber_pos = node.to_global(mouth_local)
		_bobber.position = _bobber_pos
		_bobber.rotation = node.global_basis.orthonormalized().get_euler()

func _find_tech_def(style_key: String) -> Dictionary:
	for t in _techniques_catalog:
		if str(t.get("key", "")) == style_key:
			return t
	return _techniques_catalog[0] if not _techniques_catalog.is_empty() else {"key": "TWITCHING", "short": "TWITCH", "keys": ["A", "D"], "mode": "ALT", "req_dirs": ["A", "D"]}

func _advance_tech_step(buf: Array[String], key_name: String, req_style: String) -> Dictionary:
	var arr: Array[String] = buf.duplicate()
	if req_style == "TWITCHING":
		if arr.is_empty():
			if key_name == "A" or key_name == "D":
				arr.append(key_name)
				return {"ok": true, "done": false, "next_buf": arr, "expected": "D" if key_name == "A" else "A"}
			return {"ok": false, "done": false, "next_buf": [], "expected": "A ou D"}
		if (arr[0] == "A" and key_name == "D") or (arr[0] == "D" and key_name == "A"):
			return {"ok": true, "done": true, "next_buf": [], "expected": ""}
		return {"ok": false, "done": false, "next_buf": [], "expected": "D" if arr[0] == "A" else "A"}
	var cfg: Dictionary = _find_tech_def(req_style)
	var req_keys: Array = cfg.get("req_dirs", ["W", "W"])
	var idx: int = arr.size()
	var exp_k: String = str(req_keys[mini(idx, req_keys.size() - 1)])
	if key_name == exp_k:
		arr.append(key_name)
		if arr.size() >= req_keys.size():
			return {"ok": true, "done": true, "next_buf": [], "expected": ""}
		return {"ok": true, "done": false, "next_buf": arr, "expected": str(req_keys[arr.size()])}
	return {"ok": false, "done": false, "next_buf": [], "expected": exp_k}

func get_sinc_hud_snapshot() -> Dictionary:
	if current_state != State.WAITING or not strike_active:
		return {"visible": false}
	var order: Array = strike_target_species.get("tech_order", ["TWITCHING"])
	var lure: Dictionary = get_equipped_lure()
	var styles: Array = lure.get("bonus_styles", [])
	var req_style: String = str(order[mini(target_seq_idx, maxi(0, order.size() - 1))])
	var cfg: Dictionary = _find_tech_def(req_style)
	var keys_arr: Array = cfg.get("keys", ["A", "D"])
	return {
		"visible": true,
		"species_name": str(strike_target_species.get("name", "Peixe")),
		"tech_name": str(cfg.get("short", req_style)),
		"keys": keys_arr,
		"buf": tech_step_buf.duplicate(),
		"mode": str(cfg.get("mode", "EXACT")),
		"pips_done": target_seq_idx,
		"pips_total": order.size(),
		"done_steps": mini(keys_arr.size(), tech_step_buf.size()),
		"total_steps": keys_arr.size(),
		"timer_ratio": clampf(tech_step_timer / maxf(0.1, tech_step_timer_max), 0.0, 1.0),
		"state": sinc_state,
		"is_synergy": req_style in styles,
		"expected": _next_expected,
		"mistakes_left": maxi(0, tech_max_mistakes - tech_mistakes),
	}

func get_free_tech_hud_snapshot() -> Dictionary:
	if current_state != State.WAITING or strike_active:
		return {"visible": false}
	var lure: Dictionary = get_equipped_lure()
	var styles: Array = lure.get("bonus_styles", [])
	return {
		"visible": true,
		"tech_level": wait_tech_level,
		"combo_streak": wait_combo_streak,
		"last_tech": wait_tech_name,
		"buf": _wait_tech_buf.duplicate(),
		"in_sinc_sweet": is_in_sinc_sweet_zone(),
		"sinc_phase_ratio": clampf(wait_sinc_phase / 1.85, 0.0, 1.0),
		"stalk_stage": stalk_stage,
		"lure_styles": styles.duplicate(),
		"lure_name": str(lure.get("short", "Popper")),
	}

func _apply_bobber_dir_impulse(key_name: String, strength: float) -> void:
	var trait_kind := str(get_equipped_lure().get("trait", ""))
	if trait_kind == "SURFACE_SPLASH" and key_name in ["A", "D", "W"]:
		strength *= 1.16
	elif trait_kind == "BOTTOM_HOP" and key_name == "S":
		strength *= 1.25
	elif trait_kind == "MID_SWIM" and key_name in ["A", "D"]:
		strength *= 0.86
	var to_caster: Vector2 = Vector2(_cast_start.x - _bob_home.x, _cast_start.z - _bob_home.z)
	if to_caster.length_squared() < 0.01:
		to_caster = Vector2(1.0, 0.0)
	else:
		to_caster = to_caster.normalized()
	var right_xz: Vector2 = Vector2(-to_caster.y, to_caster.x)
	if key_name == "A":
		var v_l: Vector2 = to_caster * (1.15 * strength) - right_xz * (4.4 * strength)
		_bob_vel.x += v_l.x
		_bob_vel.z += v_l.y
		_bob_vel.y = maxf(_bob_vel.y, 0.95 * strength)
	elif key_name == "D":
		var v_r: Vector2 = to_caster * (1.15 * strength) + right_xz * (4.4 * strength)
		_bob_vel.x += v_r.x
		_bob_vel.z += v_r.y
		_bob_vel.y = maxf(_bob_vel.y, 0.95 * strength)
	elif key_name == "W":
		_bob_vel.x += to_caster.x * (0.95 * strength)
		_bob_vel.z += to_caster.y * (0.95 * strength)
		_bob_vel.y = 4.35 * strength
	elif key_name == "S":
		_bob_vel.x += to_caster.x * (0.45 * strength)
		_bob_vel.z += to_caster.y * (0.45 * strength)
		_bob_vel.y = -3.45 * strength

func send_wait_technique(key_name: String) -> void:
	if current_state != State.WAITING or _attracted_fish_idx < 0:
		return
	# Key echoes are filtered at the scene. Only throttle free lure movement.
	if key_name not in ["W", "A", "S", "D"]:
		return
	if not strike_active:
		var now_s := Time.get_ticks_msec() * 0.001
		if now_s - _wait_last_input_time < 0.07:
			return
		_wait_last_input_time = now_s

	var lure: Dictionary = get_equipped_lure()
	var styles: Array = lure.get("bonus_styles", [])
	if not strike_active:
		_wait_bob_impulse = 0.45
		_apply_bobber_dir_impulse(key_name, 0.78)
		_fishing_audio.play_cue("input")

	if strike_active:
		var order: Array = strike_target_species.get("tech_order", ["TWITCHING"])
		if target_seq_idx >= order.size():
			return
		var req_style: String = str(order[target_seq_idx])
		var cfg: Dictionary = _find_tech_def(req_style)
		var step_res: Dictionary = _advance_tech_step(tech_step_buf, key_name, req_style)
		if not bool(step_res["ok"]):
			_next_expected = str(step_res["expected"])
			_fishing_audio.play_cue("error")
			tech_perfect_seq = false
			tech_mistakes += 1
			if tech_mistakes > tech_max_mistakes:
				_scare_attracted_fish("Sequência interrompida • esperado %s" % _next_expected)
				return
			tech_step_timer = tech_step_timer_max
			sinc_state = "warn"
			sinc_state_timer = 0.32
			_trigger_splash_vfx(_bobber_pos, Color(0.96, 0.52, 0.38), 0.54)
			emit_signal("vignette_flash_requested", Color(0.85, 0.32, 0.20), 0.12)
			return

		_next_expected = ""
		var completed_step := bool(step_res["done"])
		if not completed_step or target_seq_idx + 1 < order.size():
			_fishing_audio.play_cue("technique" if completed_step else "input")
		var side := -1.0 if key_name == "A" else (1.0 if key_name == "D" else 0.0)
		var lift := -0.16 if key_name == "S" else 0.18
		rod_impulse.emit(lift * (1.6 if completed_step else 1.0), side * 0.30)
		_apply_bobber_dir_impulse(key_name, 0.75 if completed_step else 0.40)
		if not bool(step_res["done"]):
			var next_arr: Array = step_res["next_buf"]
			tech_step_buf.clear()
			for k in next_arr:
				tech_step_buf.append(str(k))
			tech_step_timer = tech_step_timer_max
			sinc_state = "active"
			sinc_state_timer = 0.0
			_trigger_splash_vfx(_bobber_pos, Color(0.72, 0.86, 0.82, 0.82), 0.48)
			return

		# Técnica da sequência completada!
		tech_step_buf.clear()
		var syn: bool = req_style in styles
		last_synergy_crit = syn
		last_done_tech = req_style
		wait_tech_name = req_style
		wait_combo_streak += 1
		target_seq_idx += 1
		wait_tech_level = mini(4, maxi(wait_tech_level + 1, roundi((float(target_seq_idx) / maxf(1.0, float(order.size()))) * float(order.size()))))
		var ring_c: Color = Color(1.0, 0.90, 0.32, 0.96) if syn else Color(0.32, 0.98, 0.84, 0.92)
		_trigger_splash_vfx(_bobber_pos, ring_c, 1.28 if syn or req_style == "ONDA_TRIPLA" else 0.92)
		if _sfx_chime_hi != null:
			_sfx_chime_hi.pitch_scale = 1.04 + float(target_seq_idx) * 0.10
			_sfx_chime_hi.play()
		var short_nm: String = str(cfg.get("short", req_style))
		emit_signal("float_text_requested", short_nm, _bobber_pos + Vector3.UP * 0.38, ring_c, syn)
		if syn:
			emit_signal("vignette_flash_requested", Color(1.0, 0.86, 0.28), 0.13)

		if target_seq_idx >= order.size():
			_hook_after_techniques()
			return

		sinc_state = "active"
		sinc_state_timer = technique_transition
		tech_step_timer = tech_step_timer_max
	# Técnicas livres antes do ataque (aceleram atração e carregam TECH 1..4)
	var in_sweet: bool = is_in_sinc_sweet_zone()
	_wait_tech_buf.append(key_name)
	if _wait_tech_buf.size() > 3:
		_wait_tech_buf.remove_at(0)
	_wait_tech_timer = 2.6

	var completed: String = ""
	var n: int = _wait_tech_buf.size()
	if n >= 3 and _wait_tech_buf[n - 3] == "A" and _wait_tech_buf[n - 2] == "S" and _wait_tech_buf[n - 1] == "D":
		completed = "ONDA_TRIPLA"
	elif n >= 2:
		var p1: String = _wait_tech_buf[n - 2]
		var p2: String = _wait_tech_buf[n - 1]
		if (p1 == "A" and p2 == "D") or (p1 == "D" and p2 == "A"):
			completed = "TWITCHING"
		elif p1 == "W" and p2 == "W":
			completed = "PULO_DUPLO"
		elif p1 == "S" and p2 == "S":
			completed = "QUEDA_FUNDO"

	var base_trim: float = 0.36 * (1.25 if in_sweet else 0.85)
	if completed != "":
		if _fishing_audio != null:
			_fishing_audio.play_cue("technique")
		_wait_tech_buf.clear()
		wait_tech_name = completed
		wait_combo_streak += 1
		var syn_f: bool = completed in styles
		var prev_lv_f: int = wait_tech_level
		wait_tech_level = mini(4, wait_tech_level + (2 if (syn_f and in_sweet) else 1))
		base_trim = 0.95 if syn_f else 0.72
		var f_col: Color = Color(0.40, 0.91, 0.98)
		if completed == "PULO_DUPLO":
			f_col = Color(1.0, 0.94, 0.54)
		elif completed == "QUEDA_FUNDO":
			f_col = Color(0.58, 0.78, 1.0)
		elif completed == "ONDA_TRIPLA":
			f_col = Color(0.37, 0.92, 0.83)
		var ring_cf: Color = Color(1.0, 0.90, 0.32, 0.94) if syn_f else Color(f_col.r, f_col.g, f_col.b, 0.90)
		_trigger_splash_vfx(_bobber_pos, ring_cf)
		if wait_tech_level > prev_lv_f and _sfx_chime_hi != null:
			_sfx_chime_hi.pitch_scale = 0.92 + float(wait_tech_level) * 0.14
			_sfx_chime_hi.play()
		var cfg_f: Dictionary = _find_tech_def(completed)
		var short_f: String = str(cfg_f.get("short", completed))
		emit_signal("float_text_requested", ("⚡ %s!" % short_f) if (syn_f and in_sweet) else short_f, _bobber_pos + Vector3(0.0, 0.32, 0.0), f_col, syn_f and in_sweet)
		if syn_f and in_sweet:
			emit_signal("vignette_flash_requested", f_col, 0.10)
		var dir_col: Color = Color(0.88, 0.96, 1.0, 0.78) if key_name == "W" else (Color(0.32, 0.56, 0.98, 0.80) if key_name == "S" else Color(0.42, 0.92, 0.98, 0.76))
		_trigger_splash_vfx(_bobber_pos, dir_col, 0.42)

	_last_wait_tech_key = key_name
	_wait_timer = maxf(0.18, _wait_timer - base_trim)

func trigger_voltaic_coil() -> bool:
	if current_state != State.BATTLE:
		return false
	var art: Dictionary = get_equipped_artifact()
	if art.is_empty():
		emit_signal("battle_feedback", "Bobina Voltaica requer compra na Loja + Vara Filgaia ou superior!")
		return false
	if voltaic_cooldown > 0.0:
		emit_signal("battle_feedback", "Bobina Voltaica recarregando (%.1fs)..." % voltaic_cooldown)
		return false
	if voltaic_charging:
		return true
	voltaic_charging = true
	voltaic_charge = 25.0
	_voltaic_last_key = ""
	emit_signal("battle_feedback", "⚡ Bobina Voltaica ativada! Alterne [A ↔ D] para carregar o choque!")
	return true

func send_voltaic_charge_key(key_name: String) -> bool:
	if current_state != State.BATTLE or not voltaic_charging:
		return false
	if key_name != "A" and key_name != "D":
		return false
	if key_name == _voltaic_last_key:
		return false
	_voltaic_last_key = key_name
	voltaic_charge = minf(100.0, voltaic_charge + 26.0)
	_trigger_voltaic_vfx(_bobber_pos)
	if _sfx_chime != null:
		_sfx_chime.pitch_scale = 0.95 + (voltaic_charge / 100.0) * 0.45
		_sfx_chime.play()
	if voltaic_charge >= 100.0:
		var art: Dictionary = get_equipped_artifact()
		voltaic_charging = false
		voltaic_charge = 0.0
		_voltaic_last_key = ""
		voltaic_stun_timer = float(art.get("stun_dur", 3.5))
		voltaic_cooldown = float(art.get("cooldown", 14.0))
		battle_tension = maxf(5.0, battle_tension - float(art.get("tension_drop", 28.0)))
		battle_fish_dir = 0
		battle_heavy_dive = false
		battle_runic_shock = false
		battle_armor_brace = false
		_trigger_voltaic_vfx(_bobber_pos)
		if _attracted_fish_idx >= 0 and _attracted_fish_idx < _fish_agents.size():
			_trigger_voltaic_vfx((_fish_agents[_attracted_fish_idx] as Dictionary)["pos"])
		if _sfx_voltaic != null:
			_sfx_voltaic.pitch_scale = 1.25
			_sfx_voltaic.play()
		emit_signal("float_text_requested", "⚡ CHOQUE %.1fs!" % voltaic_stun_timer, _bobber_pos, Color(0.42, 0.96, 1.0), true)
		emit_signal("vignette_flash_requested", Color(0.22, 0.92, 1.0), 0.34)
		emit_signal("battle_feedback", "⚡ CHOQUE VOLTAICO! Peixe atordoado por %.1fs (-28%% tensão)!" % voltaic_stun_timer)
	return true

func try_jump_crit() -> bool:
	if current_state != State.BATTLE or not battle_is_jumping or battle_jump_crit_used:
		return false
	if battle_air_t < 0.08 or battle_air_t > 0.88:
		return false
	battle_jump_crit_used = true
	battle_dive_depth = 0.0
	stamina = maxf(0., stamina - .25)
	battle_tension = maxf(5.0, battle_tension - 14.0)
	battle_fish_dir = 0
	_rest_fish()
	battle_dir_timer = maxf(1.6, corrida.profile.descanso)
	_trigger_splash_vfx(_bobber_pos, Color(1.0, 0.92, 0.35, 0.96))
	if _sfx_chime_hi != null:
		_sfx_chime_hi.pitch_scale = 1.32
		_sfx_chime_hi.play()
	if _sfx_big_splash != null:
		_sfx_big_splash.play()
	emit_signal("float_text_requested", "⚡ CONTRA-ATAQUE!", _bobber_pos + Vector3(0.0, 0.45, 0.0), Color(1.0, 0.92, 0.32), true)
	emit_signal("vignette_flash_requested", Color(1.0, 0.88, 0.25), 0.32)
	emit_signal("battle_feedback", "⚡ Arrancada controlada! (-14 de tensão)")
	_update_battle_progress()
	return true

func send_battle_input(_key_name: String) -> void:
	# Mantido por compatibilidade; inputs reais de batalha agora usam inclinação contínua A/D, W (pulo crítico) e V (Bobina Voltaica).
	if current_state != State.BATTLE:
		return
	if _key_name == "W":
		try_jump_crit()

func _get_rarity_index(sp: Dictionary) -> int:
	var t: String = str(sp.get("type", "COMUM"))
	if t == "LENDÁRIO":
		return 3
	if t == "ÚNICO":
		return 2
	if t == "RARO":
		return 1
	return 0

func _compute_battle_rounds(sp: Dictionary, w_dist: float) -> int:
	var r_idx: int = _get_rarity_index(sp)
	var rarity_bases := [1.0, 1.45, 1.95, 2.45]
	var rarity_base: float = float(rarity_bases[mini(r_idx, 3)])
	var dist_scale: float = pow(maxf(0.45, maxf(2.0, w_dist) / 4.2), 0.72)
	return maxi(2, roundi(rarity_base * (0.65 + 0.55 * dist_scale)))

func _get_reaction_window(sp: Dictionary) -> float:
	var r_idx: int = _get_rarity_index(sp)
	var bases := [0.58, 0.45, 0.35, 0.27]
	var spd: float = float(sp.get("speed", 1.0))
	var line_lv: int = int(upgrades.get("line", 0))
	var raw: float = float(bases[mini(r_idx, 3)]) / (0.85 + 0.15 * spd) + float(line_lv) * 0.04
	return clampf(raw * reaction_scale, 0.22, 0.80)

func _get_round_target_dist() -> float:
	var tot: int = maxi(1, battle_total_rounds)
	var r: int = mini(tot, maxi(1, battle_round_idx))
	if r >= tot:
		return 0.4
	var start_d: float = maxf(3.6, battle_start_dist)
	return maxf(0.55, start_d * (1.0 - float(r) / float(tot)))

func _reel_rate() -> float:
	match str(hooked_species.get("tier", "MEDIUM")):
		"EASY": return 3.25
		"HARD": return 1.85
	return 2.35

func _advance_battle_round() -> void:
	if battle_round_idx < battle_total_rounds:
		battle_round_idx += 1
		battle_round_target_dist = _get_round_target_dist()
		# A distância marca progresso. A energia persiste de uma rodada para a outra.
		if battle_round_idx == battle_total_rounds and not corrida.final_spent and randf() < corrida.profile.chance_fuga_final and not _special_active() and not battle_is_jumping:
			_preparing_final = true
			battle_dir_timer = minf(battle_dir_timer, combate.aviso_antecipado)
			_plan_fish_turn()
		_trigger_splash_vfx(_bobber_pos, Color(0.45, 0.98, 0.85, 0.95))
		if _sfx_big_splash != null:
			_sfx_big_splash.play()
		if _sfx_chime_hi != null:
			_sfx_chime_hi.pitch_scale = 1.08
			_sfx_chime_hi.play()
		emit_signal("battle_feedback", "Rodada %d/%d — Continue resistindo e recolhendo!" % [battle_round_idx, battle_total_rounds])

func _update_battle_progress() -> void:
	# Os marcos seguem a distância real, inclusive após golpes especiais.
	while current_state == State.BATTLE and battle_round_idx < battle_total_rounds and battle_dist <= _get_round_target_dist():
		_advance_battle_round()
	if current_state == State.BATTLE and battle_dist <= 0.4:
		current_state = State.LANDING
		_landing_time = 0.0
		_landing_start = _bobber_pos
		_landing_target = landing_bank if landing_bank != Vector3.ZERO else _bobber_pos
		_landing_duration = clampf(.95 + _landing_start.distance_to(_landing_target)*.16,1.2,2.6) if landing_bank != Vector3.ZERO else .65
		_landing_splashed = false
		battle_is_relieving = false
		battle_fish_dir = 0
		if _sfx_reel != null:
			_sfx_reel.stop()
		emit_signal("state_changed", "LANDING")

func _step_landing(delta: float, _rod_tip_world: Vector3) -> void:
	var dramatic := _get_rarity_index(hooked_species) >= 1
	_landing_time = minf(1.,_landing_time+delta/_landing_duration)
	var t := smoothstep(0.,.72,_landing_time)
	_bobber_pos = _landing_start.lerp(_landing_target,t)
	_bobber_pos.y = lerpf(_landing_start.y,_surface_y-.06,smoothstep(0.,.32,_landing_time))
	if landing_grip != Vector3.ZERO:
		if _landing_time >= .74: _bobber_pos = landing_grip
	if not _landing_splashed and _landing_time >= .74:
		_landing_splashed = true
		_trigger_splash_vfx(Vector3(_landing_target.x, _surface_y, _landing_target.z), Color(0.74, 0.90, 0.94), 1.4 if dramatic else 0.85)
	_bobber.position = _bobber_pos
	if _landing_time >= 1.0:
		_finish_catch()

func get_landing_progress() -> float:
	return _landing_time if current_state == State.LANDING else 0.0

func get_battle_hud_snapshot() -> Dictionary:
	if current_state != State.BATTLE:
		return {"visible": false}
	var art: Dictionary = get_equipped_artifact()
	var jump_window: bool = battle_is_jumping and not battle_jump_crit_used and battle_air_t >= 0.08 and battle_air_t <= 0.88
	return {
		"visible": true,
		"species_name": str(hooked_species.get("name", "Peixe")),
		"species_type": str(hooked_species.get("type", "COMUM")),
		"dist": battle_dist,
		"start_dist": battle_start_dist,
		"round": battle_round_idx,
		"total_rounds": battle_total_rounds,
		"tension": battle_tension,
		"energy": stamina,
		"target": corrida.target,
		"preview": corrida.preview if _fight_cue_left > 0.0 and combate.mostrar_previsao else Vector2.ZERO,
		"input": corrida.input,
		"alignment": corrida.alignment,
		"slack": linha.slack_time / combate.tempo_folga,
		"incoming": corrida.incoming,
		"rest": is_resting(),
		"final_run": corrida.final_run,
		"depth": get_bobber_water_depth(),
		"personality": str(_battle_profile.get("label", "")),
		"fight_phase": get_fight_phase(),
		"cue_dir": _planned_fish_dir if _fight_cue_left > 0.0 else 0,
		"cue_left": _fight_cue_left,
		"timing": _timing_label if _timing_left > 0. else "",
		"fish_dir": battle_fish_dir,
		"is_jumping": battle_is_jumping,
		"jump_window": jump_window,
		"heavy_dive": battle_heavy_dive,
		"runic_shock": battle_runic_shock,
		"armor_brace": battle_armor_brace,
		"brace_dir": battle_brace_dir,
		"is_relieving": battle_is_relieving,
		"wrong_tilt": battle_wrong_tilt,
		"stun_timer": voltaic_stun_timer,
		"has_voltaic": not art.is_empty(),
		"voltaic_cd": voltaic_cooldown,
		"voltaic_charging": voltaic_charging,
		"voltaic_charge": voltaic_charge,
	}

func get_fight_phase() -> String:
	if _get_rarity_index(hooked_species) < 2:
		return ""
	if battle_round_idx >= battle_total_rounds:
		return "Fuga final" if _get_rarity_index(hooked_species) == 3 else "Última resistência"
	return "Resistência" if battle_round_idx > 1 else "Primeiro avanço"

func update_system(delta: float, elapsed: float, rod_tip_world: Vector3, rod_equipped: bool, reel_hold: bool, tilt_input: Variant = Vector2.ZERO, wait_for_camera: bool = false) -> void:
	if _fishing_audio != null:
		_fishing_audio.gain_db = cue_gain_db
	_last_elapsed = elapsed
	if voltaic_cooldown > 0.0:
		voltaic_cooldown = maxf(0.0, voltaic_cooldown - delta)
	if voltaic_stun_timer > 0.0:
		voltaic_stun_timer = maxf(0.0, voltaic_stun_timer - delta)
		_spark_pulse_accum += delta
		if _spark_pulse_accum >= 0.22:
			_spark_pulse_accum = 0.0
			_trigger_voltaic_vfx(_bobber_pos)
	if _wait_bob_impulse > 0.0:
		_wait_bob_impulse = maxf(0.0, _wait_bob_impulse - delta * 2.8)
	if _vfx_ring_life > 0.0 and _vfx_ring != null and _vfx_ring_mat != null:
		_vfx_ring_life = maxf(0.0, _vfx_ring_life - delta)
		var prog: float = 1.0 - (_vfx_ring_life / 0.65)
		_vfx_ring.scale = Vector3.ONE * _ring_strength * (1.0 + prog * 2.4)
		var c: Color = _vfx_ring_mat.albedo_color
		_vfx_ring_mat.albedo_color = Color(c.r, c.g, c.b, (1.0 - prog) * minf(0.90, 0.85 * _ring_strength))
		if _vfx_ring_life <= 0.0:
			_vfx_ring.visible = false

	if not rod_equipped and current_state != State.IDLE:
		cancel_fishing()

	if current_state == State.CHARGING:
		charge_power += _charge_dir * delta * 1.15
		if charge_power >= 1.0:
			charge_power = 1.0
			_charge_dir = -1.0
		elif charge_power <= 0.05:
			charge_power = 0.05
			_charge_dir = 1.0
	elif current_state == State.CAST_WINDUP:
		_cast_windup += delta
		_cast_start = rod_tip_world
		_bobber_pos = rod_tip_world
		_bobber.position = _bobber_pos
		if _cast_windup >= windup_seconds:
			_fishing_audio.play_cue("cast")
			current_state = State.CAST_FLIGHT
			_cast_t = 0.0
			emit_signal("state_changed", "CAST_FLIGHT")
	elif current_state == State.CAST_FLIGHT:
		_cast_t += delta / maxf(0.1, _cast_duration)
		if _cast_t >= 1.0:
			_cast_t = 1.0
			if not _is_fishable_water(_cast_target.x, _cast_target.z):
				cancel_fishing()
				emit_signal("battle_feedback", "A isca caiu fora da água. Mire novamente.")
				return
			_bobber_pos = _cast_target
			_bob_home = _cast_target
			_bob_offset = Vector3.ZERO
			_bob_vel = Vector3.ZERO
			_bob_was_air = false
			current_state = State.WAITING
			var lure: Dictionary = get_equipped_lure()
			var att_m: float = float(lure.get("attract_mult", 1.05)) * get_attract_mult()
			_wait_timer = randf_range(1.55, 2.95) * wait_scale / maxf(0.1, att_m)
			_attracted_fish_idx = _find_best_fish_for_cast(_bobber_pos)
			if _attracted_fish_idx >= 0:
				_begin_stalk_for_fish()
			else:
				stalk_stage = "SEARCHING"
				_wait_timer = randf_range(2.5, 6.0) * wait_scale
				_search_retry = 0.0
			_trigger_splash_vfx(_bobber_pos, Color(0.84, 0.96, 1.0, 0.85))
			if _fishing_audio != null:
				_fishing_audio.play_cue(equipped_lure_id)
			emit_signal("state_changed", "WAITING")
		else:
			_bobber_pos = FishingMotion.cast_arc(_cast_start, _cast_target, _cast_t, charge_power)
		_bobber.position = _bobber_pos
	elif current_state == State.WAITING:
		var lure_cfg := get_equipped_lure()
		var sink_target := (float(lure_cfg.get("min_y", -0.55)) + float(lure_cfg.get("max_y", 0.05))) * 0.5
		var lure_trait := str(lure_cfg.get("trait", ""))
		var sink_rate := 1.65 if lure_trait == "BOTTOM_HOP" else (0.42 if lure_trait == "SURFACE_SPLASH" else 0.85)
		if lure_trait == "MID_SWIM" and not strike_active and stalk_stage not in ["READY_BITE", "NIBBLE", "FAKE_BITE"]:
			sink_target += sin(elapsed * 2.4) * 0.10
		_lure_sink = move_toward(_lure_sink, sink_target, delta * sink_rate)
		_bob_vel.x -= _bob_offset.x * 6.5 * delta
		_bob_vel.z -= _bob_offset.z * 6.5 * delta
		var h_damp: float = maxf(0.0, 1.0 - 4.4 * delta)
		_bob_vel.x *= h_damp
		_bob_vel.z *= h_damp
		if _bob_offset.y > 0.04:
			_bob_vel.y -= 13.5 * delta
			_bob_was_air = true
		elif _bob_offset.y < -0.02:
			_bob_vel.y += (-_bob_offset.y * 14.5 - _bob_vel.y * 5.0) * delta
		else:
			_bob_vel.y *= maxf(0.0, 1.0 - 7.5 * delta)
			if _bob_was_air and _bob_vel.y < -0.7:
				_bob_was_air = false
				_trigger_splash_vfx(_bobber_pos, Color(0.95, 0.96, 0.72, 0.88))
		_bob_offset += _bob_vel * delta
		_bob_offset.x = clampf(_bob_offset.x, -1.65, 1.65)
		_bob_offset.z = clampf(_bob_offset.z, -1.65, 1.65)
		_bob_offset.y = clampf(_bob_offset.y, -0.82, 1.45)

		var wh: float = float(_wave_fn.call(_bob_home.x + _bob_offset.x, _bob_home.z + _bob_offset.z, elapsed))
		var strike_dip := 0.0
		if strike_active:
			_bite_age += delta
			strike_dip = -smoothstep(0., .23, _bite_age) * (.12 + .12 * exp(-4. * _bite_age))
			_bite_marker.scale = Vector3.ONE * (1.0 + 0.36 * exp(-6.0 * _bite_age))
		elif stalk_stage == "FAKE_BITE":
			strike_dip = -0.10 * sin(PI * clampf(_stalk_timer / 0.49, 0.0, 1.0))
		_bobber_pos = Vector3(
			_bob_home.x + _bob_offset.x,
			maxf(float(_terrain_fn.call(_bob_home.x + _bob_offset.x, _bob_home.z + _bob_offset.z)) + 0.12,
				wh + _lure_sink + strike_dip + _bob_offset.y - (0.0 if strike_active else sin(_wait_bob_impulse * PI) * 0.14)),
			_bob_home.z + _bob_offset.z
		)
		_bobber.position = _bobber_pos
		if _bite_marker.visible:
			_bite_marker.rotation.y += delta * 5.0
		wait_sinc_phase = fmod(wait_sinc_phase + delta * 1.15, 1.85)
		if _wait_tech_timer > 0.0:
			_wait_tech_timer = maxf(0.0, _wait_tech_timer - delta)
			if _wait_tech_timer <= 0.0:
				_wait_tech_buf.clear()

		if _attracted_fish_idx < 0:
			_wait_timer -= delta
			_search_retry -= delta
			if _search_retry <= 0.0:
				_search_retry = 0.5
				_attracted_fish_idx = _find_best_fish_for_cast(_bobber_pos)
				if _attracted_fish_idx >= 0:
					_begin_stalk_for_fish()
			if _attracted_fish_idx < 0 and _wait_timer <= 0.0:
				_invite_common_fish()
		elif strike_active:
			if sinc_state_timer > 0.0:
				var pause := minf(delta, sinc_state_timer)
				sinc_state_timer -= pause
				if sinc_state_timer <= 0.0:
					sinc_state = "active"
					_next_expected = ""
				tech_step_timer += pause
			tech_step_timer -= delta
			if tech_step_timer <= 0.0:
				_scare_attracted_fish("Tempo esgotado! %s fugiu." % str(strike_target_species.get("name", "O peixe")))
				return
		# Máquina de estados pré-fisgada por perfil de espécie
		elif stalk_stage == "APPROACH":
			_wait_timer -= delta
			var dist_fish: float = 99.0
			if _attracted_fish_idx >= 0 and _attracted_fish_idx < _fish_agents.size():
				dist_fish = Vector2((_fish_agents[_attracted_fish_idx] as Dictionary)["pos"].x - _bobber_pos.x, (_fish_agents[_attracted_fish_idx] as Dictionary)["pos"].z - _bobber_pos.z).length()
			if _wait_timer < -14.:
				_scare_attracted_fish("O peixe se afastou.")
				return
			if dist_fish < 1.35:
				stalk_stage = "OBSERVE"
				var observe_min := float(_stalk_behavior.get("observe_min", 0.35))
				var observe_max := float(_stalk_behavior.get("observe_max", 0.85))
				_stalk_timer = randf_range(observe_min, observe_max) * wait_scale * (0.85 if perfect_cast else 1.0)
				_fishing_audio.play_cue("approach")
		elif stalk_stage == "OBSERVE":
			_stalk_orbit_angle += delta * 1.45
			_stalk_timer -= delta
			if _stalk_timer <= 0.0:
				_prepare_bite()
		elif stalk_stage == "READY_BITE":
			if _attracted_fish_idx >= _fish_agents.size():
				_resume_search()
				return
			_strike_approach_time += delta
			# Contact was verified against the same wave sample as the fish, last frame.
			if _bite_arrived:
				_strike_approach_time = 0.
				if _stalk_nibbles_left > 0:
					stalk_stage = "NIBBLE"
					_stalk_nibbles_left -= 1
					_stalk_timer = 0.36
					_wait_bob_impulse = 1.0
					_trigger_splash_vfx(_bobber_pos, Color(0.82, 0.88, 0.78), 0.36)
					rod_impulse.emit(0.05, 0.0)
					if _sfx_small_splash != null:
						_sfx_small_splash.pitch_scale = randf_range(1.10, 1.20)
						_sfx_small_splash.play()
				elif _stalk_fakes_left > 0:
					stalk_stage = "FAKE_BITE"
					_stalk_fakes_left -= 1
					_stalk_timer = 0.49
					_wait_bob_impulse = 1.0
					_bob_vel.x += cos(_stalk_orbit_angle) * 1.35
					_bob_vel.z += sin(_stalk_orbit_angle) * 1.35
					rod_impulse.emit(0.10, 0.08)
					_trigger_splash_vfx(_bobber_pos, Color(0.92, 0.73, 0.42, 0.78), 0.58)
					if _fishing_audio != null:
						_fishing_audio.play_cue("fake_bite")
				else:
					_begin_effective_attack()
			elif _strike_approach_time > 3.:
				_scare_attracted_fish("O peixe perdeu a isca.")
				return
		elif stalk_stage == "NIBBLE" or stalk_stage == "FAKE_BITE":
			_stalk_timer -= delta
			if _stalk_timer <= 0.0:
				if _stalk_nibbles_left > 0 or _stalk_fakes_left > 0:
					stalk_stage = "OBSERVE"
					_stalk_timer = randf_range(0.28, 0.48) / float(_battle_profile.get("tempo", 1.0))
				else:
					_prepare_bite()
	elif current_state == State.BATTLE:
		_step_battle(delta, elapsed, rod_tip_world, reel_hold, tilt_input, true)
		if current_state not in [State.BATTLE, State.LANDING]:
			return
	elif current_state == State.LANDING:
		_step_landing(delta, rod_tip_world)
		if current_state != State.LANDING:
			return

	_update_fish_ai(delta*.28 if not technique.is_empty() else delta, elapsed)
	if not wait_for_camera and current_state == State.BATTLE:
		finish_battle_frame()
	if _cast_trail != null:
		_cast_trail.emitting = current_state == State.CAST_FLIGHT
	if current_state in [State.WAITING, State.BATTLE, State.LANDING]:
		_surface_y = float(_wave_fn.call(_bobber_pos.x, _bobber_pos.z, elapsed))
		if _water_fx != null:
			_water_fx.update_effects(delta, current_state == State.BATTLE or strike_active, _bobber_pos, _battle_velocity, _surface_y, pull.weight if current_state == State.BATTLE else 1.)
	elif _water_fx != null:
		_water_fx.update_effects(delta, false, Vector3.ZERO, Vector3.ZERO, 0.0)

## A cena chama uma vez após o enquadramento e antes do HUD, no mesmo quadro.
func finish_battle_frame() -> void:
	var response := _after_camera
	_after_camera = Callable()
	if current_state != State.BATTLE: return
	if response.is_valid(): response.call()
	if current_state == State.BATTLE and _fight_cue_left > 0. and not corrida.next_heading.is_zero_approx():
		corrida.preview = _preview_run()
		_planned_fish_dir = -1 if corrida.preview.x < 0. else 1

func _begin_turn() -> void:
	_turn_age = 0.
	_timing_open = true
	battle_last_ok_tilt = false

func _timed_response(reel: bool, tilt: float) -> void:
	if not _timing_open:
		return
	if battle_heavy_dive or battle_runic_shock or battle_armor_brace or voltaic_charging or voltaic_stun_timer > 0. or battle_is_jumping:
		_timing_open = false
		return
	var calm := battle_fish_dir == 0
	if _turn_age > (.38 if calm else .29) * reaction_scale:
		_timing_open = false
		return
	if calm:
		if rank_lv < 3 or _previous_reel or not reel or absf(tilt) > .35:
			return
		var bonus := minf(.55, maxf(0., battle_dist - .4))
		battle_dist -= bonus
		line_retrieved.emit(bonus)
		_timing_label = "Recolhida rápida  −0,55 m"
	else:
		if rank_lv < 2 or not battle_is_relieving or (corrida.target.is_zero_approx() and (signf(tilt) != battle_fish_dir or _previous_side == battle_fish_dir)):
			return
		var relief := minf(7., maxf(0., battle_tension-combate.ideal_min))
		battle_tension -= relief
		battle_calm_bonus = minf(1.2,battle_calm_bonus+.18)
		_timing_label = "Alívio preciso  −%d tensão" % roundi(relief) if relief >= 1. else "Alívio preciso"
	_timing_open = false
	_timing_left = .82
	rod_impulse.emit(.065, .07*battle_fish_dir)
	if _sfx_chime_hi:
		_sfx_chime_hi.pitch_scale = 1.32 if calm else 1.17
		_sfx_chime_hi.play()

func rod_effort() -> float:
	var tug := .0
	if battle_fish_dir != 0:
		tug = (.07 + .26 * corrida.burst) * corrida.profile.forca * (.65 if battle_is_relieving else 1.)
		if corrida.incoming: tug *= .28
	if battle_heavy_dive or battle_armor_brace:
		tug += .26
	if battle_is_jumping:
		tug += .14*sin(PI*battle_air_t)
	return clampf(battle_tension*.009 + tug * pull.weight + .21*pull.lift + .16*pull.impact + .12*absf(pull.reaction),0.,1.)

func _special_active() -> bool:
	return battle_heavy_dive or battle_runic_shock or battle_armor_brace or voltaic_charging or voltaic_stun_timer > 0.

func _open_water(pos: Vector2) -> bool:
	if not _is_fishable_water(pos.x, pos.y) or not FishingMotion.clear_water(pos, fishing_obstacles): return false
	if _boat_collision_enabled:
		var local := (pos - Vector2(_boat_collision_pos.x, _boat_collision_pos.z)).rotated(_boat_collision_yaw)
		if Vector2(local.x, maxf(0., absf(local.y) - .85)).length() < .85: return false
	return true

func _on_screen(direction: Vector2) -> Vector2:
	return _control_direction(corrida.screen(direction, _battle_screen_right, battle_camera, get_battle_fish_position()))

func _control_direction(v: Vector2) -> Vector2:
	if combate.apenas_laterais and not v.is_zero_approx():
		return Vector2.RIGHT * (-1. if v.x < 0. else 1.)
	return v

func _line_radius() -> float:
	return battle_start_world_dist * battle_dist / maxf(.1, battle_start_dist)

func _preview_run() -> Vector2:
	var fish := get_battle_fish_position() - _battle_caster_pos
	var radial := Vector2(fish.x, fish.z)
	return _on_screen(corrida.prediction(stamina, combate, radial, _line_radius(), _preparing_final))

func _plan_fish_turn() -> void:
	var here := Vector2(_bobber_pos.x, _bobber_pos.z)
	var radial := here - Vector2(_battle_caster_pos.x, _battle_caster_pos.z)
	var away := radial.normalized() if radial.length_squared() > .01 else Vector2.UP
	corrida.plan(here, away, fishing_obstacles, _open_water, _preparing_final, radial.length())
	corrida.preview = _preview_run()
	_planned_fish_dir = -1 if corrida.preview.x < 0. else 1
	_fight_cue_duration = maxf(.01, battle_dir_timer)
	_fight_cue_left = _fight_cue_duration

func _begin_run() -> void:
	if corrida.next_heading.is_zero_approx(): _plan_fish_turn()
	var next_target := _preview_run()
	corrida.start(_preparing_final)
	_preparing_final = false
	corrida.target = next_target
	battle_fish_dir = -1 if corrida.target.x < 0. else 1
	_planned_fish_dir = 2
	_fight_cue_left = 0.
	_begin_turn()
	_turn_guard = combate.tolerancia_virada
	battle_grace_timer = _get_reaction_window(hooked_species)
	battle_dir_timer = corrida.duration(stamina, combate)
	stamina -= minf(stamina * .65, combate.custo_arrancada / corrida.profile.resistencia)
	_trigger_splash_vfx(_bobber_pos, Color(.78,.90,.84), .72 + .17 * corrida.profile.forca)
	rod_impulse.emit(.1 * corrida.profile.forca, corrida.target.x * .18)
	if _sfx_small_splash:
		_sfx_small_splash.pitch_scale = .94 + .1 * corrida.profile.velocidade
		_sfx_small_splash.play()

func _plan_swim(dt: float) -> bool:
	if battle_fish_dir == 0 or _special_active() or corrida.heading.is_zero_approx():
		corrida.velocity = Vector2.ZERO
		corrida.burst = 0.
		return false
	var fish := get_battle_fish_position()
	var at := Vector2(fish.x, fish.z)
	var caster := Vector2(_battle_caster_pos.x, _battle_caster_pos.z)
	var last_velocity := corrida.velocity
	corrida.advance(_turn_age, stamina, combate, at, caster, _line_radius())
	if _turn_age > 0. and last_velocity.length() > .35 and corrida.velocity.length() > .35:
		var direction := rotate_toward(last_velocity.angle(), corrida.velocity.angle(), deg_to_rad(combate.curva) * dt)
		corrida.velocity = Vector2.from_angle(direction) * corrida.velocity.length()
	_avoid_shore(at)
	return true

func _step_direction(dt: float, tilt_input: Variant, reel: bool) -> void:
	var lateral := not (tilt_input is Vector2)
	var gesture: Vector2 = Vector2(float(tilt_input), 0.) if lateral else tilt_input
	if voltaic_charging: gesture = Vector2.ZERO
	if combate.apenas_laterais: gesture.y = 0.
	corrida.input = gesture.limit_length()
	var moving := battle_fish_dir != 0 and not _special_active() and not battle_is_jumping
	if lateral or not moving or corrida.heading.is_zero_approx():
		corrida.target = Vector2.RIGHT * (battle_brace_dir if battle_armor_brace else battle_fish_dir)
		if battle_is_jumping: corrida.target = Vector2.ZERO
	elif absf(corrida.target.x) > .005:
		battle_fish_dir = -1 if corrida.target.x < 0. else 1
	corrida.alignment = combate.alinhamento(corrida.target, corrida.input, teclado)
	if moving and not lateral and not corrida.target.is_zero_approx():
		if _turn_guard > 0. and not corrida.previous_target.is_zero_approx():
			corrida.alignment = maxf(corrida.alignment, combate.alinhamento(corrida.previous_target, corrida.input, teclado))
		var before_rotation := _control_direction(corrida.screen_motion.protected_direction)
		if not before_rotation.is_zero_approx():
			corrida.alignment = maxf(corrida.alignment, combate.alinhamento(before_rotation, corrida.input, teclado))
	battle_is_relieving = moving and corrida.alignment >= .8 and not corrida.incoming
	battle_wrong_tilt = moving and corrida.alignment < 0. and _turn_guard <= 0.
	if battle_is_relieving and not battle_last_ok_tilt and _sfx_chime:
		_sfx_chime.pitch_scale = 1.15
		_sfx_chime.play()
	battle_last_ok_tilt = battle_is_relieving
	_timed_response(reel, gesture.x)
	_previous_reel = reel
	_previous_side = int(signf(gesture.x)) if absf(gesture.x) > .35 else 0
	_turn_age += dt

func _step_pressure(dt: float, reel: bool, ten_mult: float) -> void:
	var resting := is_resting()
	var grace := battle_hook_slow_timer > 0. or battle_grace_timer > 0. or _turn_guard > 0.
	linha.step(combate, corrida, battle_tension, reel, resting, grace, ten_mult)
	battle_tension += linha.tension_rate * dt
	if linha.energy_rate > 0.:
		stamina = minf(maxf(stamina, combate.teto_recuperacao), stamina + linha.energy_rate * dt)
	else:
		stamina = maxf(0., stamina + linha.energy_rate * dt)
	battle_dist += linha.drag_rate * dt
	if linha.winding:
		var power_res := maxf(.75, 1. - maxf(0., float(hooked_species.get("power", 1.)) - .85) * .14)
		var retrieved := _reel_rate() * get_reel_mult() * power_res * combate.recolhimento * dt * pull.take_up * linha.retrieve_ratio
		retrieved = minf(retrieved, maxf(0., battle_dist - .4))
		battle_dist -= retrieved
		line_retrieved.emit(retrieved)
	if not resting and stamina <= 0. and not battle_is_jumping and not _preparing_final:
		_rest_fish()
		battle_is_relieving = false

func _step_battle(delta: float, elapsed: float, _rod_tip_world: Vector3, reel_hold: bool, tilt_input: Variant, simulate_motion: bool = false) -> void:
	var ordinary := not (_special_active() or battle_is_jumping)
	_event_delay -= delta
	if ordinary and _events_left > 0 and _event_delay <= 0. and technique.is_empty() and battle_fish_dir != 0:
		_start_sequence()
	if not technique.is_empty():
		linha.winding = false
		corrida.screen_motion.reset()
		corrida.velocity = Vector2.ZERO
		pull.step(delta,0.,false,false,false,0.)
		technique_left -= delta
		if _sfx_reel: _sfx_reel.stop()
		if technique_left <= 0.: _end_sequence(false)
		return
	_turn_guard = maxf(0.,_turn_guard-delta)
	linha.winding = false
	if battle_hook_slow_timer > 0.0:
		battle_hook_slow_timer = maxf(0.0, battle_hook_slow_timer - delta)
	var fdt: float = delta * 0.52 if battle_hook_slow_timer > 0.0 else delta
	if battle_grace_timer > 0.0:
		battle_grace_timer = maxf(0.0, battle_grace_timer - fdt)

	if voltaic_stun_timer > 0.:
		corrida.stop()
		_fight_cue_left = 0.
		battle_fish_dir = 0
		battle_tension = maxf(combate.folga, battle_tension - 8.5 * delta)
	elif not _special_active() and not battle_is_jumping:
		battle_dir_timer -= fdt
		var lead := combate.aviso_antecipado * reaction_scale
		if corrida.next_heading.is_zero_approx() and battle_dir_timer <= lead:
			_plan_fish_turn()
		if not corrida.next_heading.is_zero_approx():
			_fight_cue_left = maxf(0., battle_dir_timer)
		if battle_dir_timer <= 0.: _begin_run()

	# Arrancada na superfície. Mantém a janela do comando de reação.
	if battle_fish_dir != 0 and corrida.profile.altura_salto > 0. and not corrida.incoming and ordinary:
		battle_jump_timer -= fdt
		if battle_jump_timer <= 0.0:
			battle_is_jumping = true
			battle_jump_crit_used = false
			battle_air_t = 0.0
			battle_air_dur = combate.duracao_salto * (1.34 if str(hooked_species.get("special_move", "")) == "ETHER_GLIDE" else 1.)
			_air_start_y = get_battle_fish_position().y - _surface_y
			stamina = maxf(0., stamina - combate.custo_salto / corrida.profile.resistencia)
			battle_jump_timer = corrida.profile.intervalo_salto * randf_range(.85, 1.18)
			_trigger_splash_vfx(_bobber_pos, Color(0.90, 0.98, 1.0, 0.95))
			if _sfx_big_splash != null:
				_sfx_big_splash.play()

	# Golpes especiais de Únicos / Lendários
	var sp_move: String = str(hooked_species.get("special_move", "")) if battle_fish_dir != 0 and not _special_active() else ""
	if sp_move == "HEAVY_DIVE" and voltaic_stun_timer <= 0.0 and not battle_is_jumping and not battle_heavy_dive:
		battle_dive_cd -= fdt
		if battle_dive_cd <= 0.0:
			battle_heavy_dive = true
			battle_dive_timer = 2.3
			battle_dive_cd = randf_range(6.0, 8.5)
			battle_fish_dir = 0
			_trigger_splash_vfx(_bobber_pos, Color(0.35, 0.95, 1.0, 0.90))
	elif (sp_move == "RUNIC_SHOCK" or sp_move == "ARMOR_BRACE") and voltaic_stun_timer <= 0.0 and not battle_is_jumping and not battle_heavy_dive and not battle_runic_shock and not battle_armor_brace:
		battle_special_cd -= fdt
		if battle_special_cd <= 0.0:
			if sp_move == "RUNIC_SHOCK":
				battle_runic_shock = true
				battle_shock_timer = 1.6
				battle_shock_clean = true
				battle_special_cd = randf_range(5.2, 7.2)
				battle_fish_dir = 0
			else:
				battle_armor_brace = true
				battle_brace_timer = 2.2
				battle_brace_dir = -1 if randf() < 0.5 else 1
				battle_special_cd = randf_range(5.4, 7.4)
				battle_fish_dir = 0

	if battle_heavy_dive or battle_runic_shock or battle_armor_brace:
		_planned_fish_dir = 2
		_fight_cue_left = 0.0
		corrida.stop()

	_timing_left = maxf(0.,_timing_left-delta)
	var swimming := _plan_swim(fdt)
	if simulate_motion and swimming and not battle_is_jumping and tilt_input is Vector2:
		# A IA ainda vai aplicar inércia, profundidade e colisões. Só depois se julga o comando.
		_position_fight(fdt, elapsed)
		_after_camera = _resolve_battle.bind(delta, fdt, elapsed, reel_hold, tilt_input, true)
		return
	_resolve_battle(delta, fdt, elapsed, reel_hold, tilt_input, false)

func _resolve_battle(delta: float, fdt: float, elapsed: float, reel_hold: bool, tilt_input: Variant, moved: bool) -> void:
	if moved and is_instance_valid(battle_camera) and _attracted_fish_idx >= 0 and _attracted_fish_idx < _fish_agents.size():
		var motion := corrida.screen_motion.sample(get_previous_fish_position(), get_battle_fish_position(), battle_camera, delta, combate)
		corrida.target = _control_direction(motion)
	else:
		corrida.screen_motion.reset()
		corrida.target = _on_screen(corrida.velocity.normalized())
	var ten_mult: float = get_tension_mult()
	if str(get_equipped_lure().get("trait", "")) == "CALM_CAUTIOUS":
		ten_mult *= 0.78
	_step_direction(fdt, tilt_input, reel_hold)
	if (combate.apenas_laterais or not (tilt_input is Vector2)) and battle_is_relieving:
		reel_hold = false
	var eff_tilt := corrida.input.x
	if is_resting():
		_rest_fx -= delta
		if _rest_fx <= 0.:
			_rest_fx = .48
			_trigger_splash_vfx(_bobber_pos,Color(.74,.97,.97),.26)
	rest_pose = move_toward(rest_pose,smoothstep(.0,.43,battle_dir_timer) if is_resting() else 0.,delta*4.5)
	pull.step(fdt,eff_tilt,battle_is_relieving,reel_hold and (is_resting() or corrida.incoming),battle_fish_dir != 0,_turn_age)
	_strain_cooldown = maxf(0.,_strain_cooldown-delta)
	if pull.splash:
		if _surface_y - _bobber_pos.y < .68 and _vfx_ring != null:
			_trigger_splash_vfx(Vector3(_bobber_pos.x,_surface_y,_bobber_pos.z),Color(.72,.96,1.,.66),.65*pull.weight)
		rod_impulse.emit(.065*pull.weight, -.055*eff_tilt)
	if rod_effort() > .74 and _strain_cooldown <= 0. and _fishing_audio:
		_fishing_audio.play_cue("strain")
		_strain_cooldown = 1.65

	if battle_heavy_dive:
		battle_dive_timer -= fdt
		if reel_hold:
			battle_tension += 40.0 * ten_mult * fdt
			battle_dist += 0.65 * fdt
		else:
			battle_tension -= 24.0 * fdt
			battle_calm_bonus = minf(1.8, battle_calm_bonus + 0.65 * fdt)
		if battle_dive_timer <= 0.0:
			battle_heavy_dive = false
			battle_fish_dir = 0
			battle_dir_timer = 2.4 + battle_calm_bonus
			battle_calm_bonus = 0.0
	elif battle_runic_shock:
		battle_shock_timer -= fdt
		if reel_hold:
			battle_shock_clean = false
			battle_tension += 42.0 * ten_mult * fdt
		else:
			battle_tension -= 26.0 * fdt
		if battle_shock_timer <= 0.0:
			battle_runic_shock = false
			battle_fish_dir = 0
			battle_dir_timer = 2.0
			if battle_shock_clean:
				battle_dist = maxf(0.5, battle_dist - 1.8)
				if _sfx_chime_hi != null:
					_sfx_chime_hi.play()
				emit_signal("battle_feedback", "⚡ Evitou Choque Rúnico! (-1.8m)")
	elif battle_armor_brace:
		battle_brace_timer -= fdt
		if signf(eff_tilt) == float(battle_brace_dir) and absf(eff_tilt) > 0.30:
			battle_armor_brace = false
			battle_brace_timer = 0.0
			battle_fish_dir = 0
			battle_dir_timer = 2.2
			battle_dist = maxf(0.5, battle_dist - 2.2)
			battle_tension = maxf(5.0, battle_tension - 12.0)
			_trigger_splash_vfx(_bobber_pos, Color(1.0, 0.90, 0.35, 0.95))
			if _sfx_chime_hi != null:
				_sfx_chime_hi.play()
			emit_signal("battle_feedback", "🛡️ Contra-golpe na Carapaça! (-2.2m)")
		else:
			if reel_hold:
				battle_tension += 34.0 * ten_mult * fdt
				battle_dist += 0.55 * fdt
			else:
				battle_tension -= 14.0 * fdt
			if battle_brace_timer <= 0.0:
				battle_armor_brace = false
				battle_fish_dir = 0
				battle_dir_timer = 1.9
	elif not voltaic_charging and not battle_is_jumping:
		_step_pressure(fdt, reel_hold, ten_mult)

	if linha.winding and _sfx_reel != null:
		var pressure := rod_effort()
		var pitch := (.73 + pressure*.41 + .52*pull.wind) * float(_battle_profile.get("sound",1.))
		_sfx_reel.pitch_scale = lerpf(_sfx_reel.pitch_scale,pitch,1.-exp(-10.*delta))
		_sfx_reel.volume_db = lerpf(-24.,-15.,pressure) + 4.*pull.wind
		if not _sfx_reel.playing:
			_sfx_reel.play()
	elif _sfx_reel != null and _sfx_reel.playing:
		_sfx_reel.stop()

	battle_tension = clampf(battle_tension, 0.0, 100.0)
	# Histerese evita repetir o aviso a cada quadro perto do limite.
	if battle_tension >= combate.perigo and not _tension_warning_active:
		_tension_warning_active = true
		if _sfx_tension_warning != null:
			_sfx_tension_warning.pitch_scale = 0.78
			_sfx_tension_warning.play()
	elif battle_tension <= combate.ideal_max:
		_tension_warning_active = false
	var slack_escape := linha.check_slack(fdt, battle_tension, combate, _special_active() or battle_is_jumping or battle_hook_slow_timer > 0.)
	if battle_tension >= 100.0 or slack_escape:
		_fishing_audio.play_cue("escape")
		rod_impulse.emit(-0.32, 0.0)
		_trigger_splash_vfx(_bobber_pos, Color(0.92, 0.70, 0.48), 1.15)
		emit_signal("battle_feedback", "O peixe soltou o anzol por excesso de folga." if slack_escape else "A linha rompeu por excesso de tensão.")
		_resume_search()
		return

	battle_dist = clampf(battle_dist, 0.0, maxf(35.0, battle_start_dist + 8.0))
	if not _special_active() and not battle_is_jumping:
		_battle_control_sum += combate.qualidade(battle_tension) * delta
		_battle_control_time += delta
	_update_battle_progress()
	if current_state == State.BATTLE and not moved:
		_position_fight(fdt, elapsed)

func _avoid_shore(at: Vector2) -> void:
	if not corrida.velocity.is_zero_approx():
		# Desvia para uma tangente antes de tocar a margem.
		var step := corrida.velocity.normalized() * .4
		if not _open_water(at + step) and _open_water(at):
			for angle in [PI*.35, -PI*.35, PI*.6, -PI*.6, PI]:
				if _open_water(at + step.rotated(angle)):
					corrida.velocity = corrida.velocity.rotated(angle)
					if battle_fish_dir != 0:
						corrida.heading = corrida.velocity.normalized()
						corrida.previous_target = corrida.target
						_turn_guard = combate.tolerancia_virada
					break

func _position_fight(dt: float, elapsed: float) -> void:
	var fish := get_battle_fish_position()
	var at := Vector2(fish.x, fish.z)
	var caster := Vector2(_battle_caster_pos.x, _battle_caster_pos.z)
	var delta_cast := at - caster
	var radius := _line_radius()
	if battle_fish_dir == 0 or _special_active():
		# Nos intervalos o recolhimento conduz o peixe até a margem, sem recuar.
		var take := maxf(0., delta_cast.length() - radius) * 5.
		if linha.winding: take = maxf(take, minf(1.1, delta_cast.length()))
		corrida.velocity = -delta_cast.normalized() * minf(5.5, take)
		if battle_armor_brace:
			corrida.velocity += _battle_screen_right * float(battle_brace_dir) * .7
		_avoid_shore(at)
	var surface := float(_wave_fn.call(fish.x, fish.z, elapsed))
	var depth := .12 + corrida.profile.profundidade * (.78 + .22 * sin(elapsed * 2.1))
	if corrida.profile.estilo == FishProfile.Estilo.MERGULHADOR and battle_fish_dir != 0:
		depth += .68 * sin(PI * minf(1., _turn_age / 1.15))
	if battle_heavy_dive: depth += .85
	depth = lerpf(depth, .065, rest_pose)
	var y := maxf(float(_terrain_fn.call(fish.x, fish.z)) + .16, surface - depth)
	if battle_is_jumping:
		battle_air_t = minf(1., battle_air_t + dt / battle_air_dur)
		y = surface + lerpf(_air_start_y, -.12, battle_air_t) + sin(PI * battle_air_t) * (corrida.profile.altura_salto + .12 - _air_start_y * .5)
		if battle_air_t >= 1.:
			battle_is_jumping = false
			_trigger_splash_vfx(Vector3(fish.x, surface, fish.z), Color(.90,.98,1.,.92), 1.25)
			if _sfx_big_splash: _sfx_big_splash.play()
	_bobber_pos = Vector3(fish.x, y, fish.z)
	_bobber.position = _bobber_pos

func is_line_active() -> bool:
	return current_state in [State.CHARGING, State.CAST_WINDUP, State.CAST_FLIGHT, State.WAITING, State.BATTLE, State.LANDING]

func _line_tint() -> Color:
	if current_state == State.BATTLE:
		if voltaic_stun_timer > 0.0: return Color(0.35, 0.98, 1.0, 0.98)
		if battle_tension >= combate.perigo: return Color(1.0, 0.36, 0.28, 0.95)
		if battle_is_relieving: return Color(0.36, 0.98, 0.72, 0.95)
	if current_state == State.WAITING and strike_active: return Color(1.0, 0.90, 0.44, 0.95)
	return Color(0.95, 0.95, 0.92, 0.93)

## A pose final da mão já foi amostrada. A linha e o anzol usam a mesma ponta neste quadro.
func present_rod(rod: Rod, delta: float, cast_load: float) -> void:
	var load := cast_load
	match current_state:
		State.BATTLE: load = rod_effort() + cast_load
		State.LANDING: load = 0.66 * (1.0 - get_landing_progress())
		State.WAITING: load += 0.045 + 0.13 * _wait_bob_impulse + (0.21 if strike_active else 0.0)
	var winding_up := current_state in [State.CHARGING, State.CAST_WINDUP] or (current_state == State.CAST_FLIGHT and _cast_t == 0.0)
	rod.set_fishing_state(_bobber_pos, load, false, is_line_active() and not winding_up)
	rod.update_rod(delta)
	if not is_line_active(): return
	var rod_tip_world := rod.tip.global_position
	if winding_up:
		_cast_start = rod_tip_world
		_bobber_pos = rod_tip_world
		_bobber.position = rod_tip_world
		rod.draw_line(PackedVector3Array(), PackedColorArray(), _line_tint())
		return
	var elapsed := _last_elapsed
	var shocked := current_state == State.BATTLE and voltaic_stun_timer > 0.0
	var steps := clampi(ceili(rod_tip_world.distance_to(_bobber_pos) * 4.0), 24, 72)
	var span := PackedVector3Array()
	var colors := PackedColorArray()
	var load_ratio := clampf(battle_tension / 100.0, 0.0, 1.0) if current_state == State.BATTLE else 0.0
	var sag_target := rod.slack_sag if current_state == State.WAITING and not strike_active else lerpf(.13,.025,load_ratio)
	if current_state == State.BATTLE:
		sag_target += (1. - smoothstep(0., combate.ideal_min, battle_tension)) * rod.slack_sag
		sag_target = clampf(sag_target + .09 * rest_pose - .105*pull.lift - .07*absf(pull.reaction) - .06*pull.wind,.012,.5)
	sag_target = minf(sag_target, rod_tip_world.distance_to(_bobber_pos) * 0.18)
	var damp := _line_initialized and current_state in [State.WAITING, State.BATTLE] and delta > 0.
	var blend := 1. - exp(-16. * delta) if damp else 1.
	_line_start = _line_start.lerp(rod_tip_world,blend)
	_line_end = _line_end.lerp(_bobber_pos,blend)
	_line_sag = lerpf(_line_sag,sag_target,blend)
	_line_initialized = true
	# Dampen only the interior. Both ends follow their physical anchors exactly.
	var start_lag := (_line_start - rod_tip_world).limit_length(.045)
	var end_lag := (_line_end - _bobber_pos).limit_length(.045)
	for i in range(1, steps + 1):
		var u: float = float(i) / float(steps)
		var straight := rod_tip_world.lerp(_bobber_pos, u)
		var p := straight
		p += start_lag.lerp(end_lag,u) * smoothstep(0.,.25,minf(u,1.-u))
		p.y -= sin(u * PI) * _line_sag
		if current_state == State.BATTLE and i < steps:
			var side := Vector3(_battle_screen_right.x,0.,_battle_screen_right.y)
			p += side * pull.deflection(u) * lerpf(.21,.07,load_ratio) * minf(1.,battle_dist*.4)
		if shocked and i < steps:
			p.x += sin(elapsed * 42.0 + float(i) * 2.7) * .018
			p.y += cos(elapsed * 37.0 + float(i) * 3.1) * .016
		# A água amortece a ondulação e sustenta parte da folga. As âncoras são fixas.
		if i < steps and current_state in [State.WAITING, State.BATTLE, State.LANDING]:
			var surface := float(_wave_fn.call(p.x, p.z, elapsed))
			var submerged := smoothstep(-0.04, 0.16, surface - p.y)
			p = p.lerp(straight, submerged * (0.68 - 0.34 * load_ratio))
		span.append(p if i < steps else _bobber_pos)
	if clear_line.is_valid():
		clear_line.call(rod_tip_world, span)
	for p in span:
		var water := float(_wave_fn.call(p.x, p.z, elapsed))
		var depth := clampf((water - p.y) / 1.65, 0.0, 1.0)
		colors.append(Color.WHITE.lerp(Color(0.40, 0.84, 1.0), depth * 0.72))
	rod.draw_line(span, colors, _line_tint())

func _invite_common_fish() -> void:
	# Only one reserve swimmer. Never move a visible fish to a spawn point.
	_wait_timer = randf_range(.8, 1.4)
	var camera := get_viewport().get_camera_3d()
	var origin := Vector2(_bobber_pos.x, _bobber_pos.z)
	var phase := randf() * TAU
	var start := Vector3.INF
	for i in range(24):
		var ray := Vector2.RIGHT.rotated(phase + TAU * i / 24.)
		for step in range(1, 39):
			var point := origin + ray * (.85 * step)
			if not _is_fishable_water(point.x,point.y) or not FishingMotion.clear_water(point, fishing_obstacles):
				break
			if step < 7: continue
			var floor_y := float(_terrain_fn.call(point.x,point.y))
			if floor_y > -.65: continue
			var p := Vector3(point.x,maxf(-.85,floor_y+.3),point.y)
			if camera != null and (camera.is_position_in_frustum(p) or camera.is_position_in_frustum(p-Vector3(ray.x,0.,ray.y)*1.5)):
				continue
			start = p
			break
		if start.is_finite(): break
	var idx := -1
	var nearest := INF
	for i in range(_fish_agents.size()):
		var ag: Dictionary = _fish_agents[i]
		var sp: Dictionary = ag["species"]
		if ag.get("reserve",false):
			idx = i
			break
		if str(sp.get("type","")) != "COMUM" or sp.get("golem_only",false) or ag.get("flee_timer",0.) > 0.: continue
		var d := _bobber_pos.distance_to(ag["pos"])
		if d < nearest:
			idx = i
			nearest = d
	var reserve := idx >= 0 and bool(_fish_agents[idx].get("reserve",false))
	if reserve and _fish_agents[idx].get("flee_timer",0.) > 0.: return
	if start.is_finite() and not reserve:
		var pool := _all_species.filter(func(sp): return sp.get("type","") == "COMUM" and not sp.get("golem_only",false) and sp.get("biome_only","") == "")
		if pool.is_empty(): return
		var sp: Dictionary = pool.pick_random()
		var fish := _build_fish_visual(sp)
		fish.merge({"species":sp,"reserve":true,"phase":randf()*TAU,"speed":1.35,"flee_timer":0.})
		idx = _fish_agents.size()
		_fish_agents.append(fish)
		reserve = true
	if idx < 0: return
	var agent: Dictionary = _fish_agents[idx]
	if reserve and start.is_finite() and (not agent.has("pos") or camera == null or not camera.is_position_in_frustum(agent["pos"])):
		agent["home"] = start
		agent["pos"] = start
		agent["node"].position = start
		agent["yaw"] = atan2(_bobber_pos.x-start.x,_bobber_pos.z-start.z)
	_attracted_fish_idx = idx
	_begin_stalk_for_fish()

func _find_best_fish_for_cast(target: Vector3) -> int:
	var best_idx: int = -1
	var best_score: float = -INF
	var lure: Dictionary = get_equipped_lure()
	var min_y: float = float(lure.get("min_y", -1.0))
	var max_y: float = float(lure.get("max_y", 0.05))
	var trait_kind: String = str(lure.get("trait", ""))
	var is_night: bool = (_phase_idx == 3)
	var attraction_radius: float = 5.0 * sqrt(get_attract_mult() * float(lure.get("attract_mult", 1.0)))

	for i in range(_fish_agents.size()):
		var ag: Dictionary = _fish_agents[i]
		if float(ag.get("flee_timer", 0.0)) > 0.0:
			continue
		var sp: Dictionary = ag["species"]
		if bool(sp.get("golem_only", false)) and not _golem_awake:
			continue
		if not str(sp.get("biome_only", "")).is_empty():
			continue
		var fish_pos: Vector3 = ag["pos"]
		var d: float = Vector2(fish_pos.x - target.x, fish_pos.z - target.z).length()
		if d > attraction_radius:
			continue
		var sp_y: float = float(sp.get("y", fish_pos.y))
		# Uma isca tem uma faixa de profundidade. A pequena margem permite a aproximação.
		if sp_y < min_y - 0.45 or sp_y > max_y + 0.30:
			continue
		var sc: float = -d
		sc += (FishingEcology.activity(sp, _phase_idx, _weather_idx) - 1.0) * 4.0
		if sp_y >= min_y - 0.55 and sp_y <= max_y + 0.35:
			sc += 1.5
		var sp_time: String = str(sp.get("time", "BOTH"))
		if (is_night and sp_time == "NIGHT") or (not is_night and sp_time == "DAY"):
			sc += 2.2
		if _weather_idx == 2 and str(sp.get("type", "")) in ["ÚNICO", "LENDÁRIO"]:
			sc += 3.2
		if camp_buff == "ether_broth" and str(sp.get("type", "")) in ["ÚNICO", "LENDÁRIO"]:
			sc += 5.5
		if trait_kind == "DEEP_VIBRATION" and str(sp.get("type", "")) in ["ÚNICO", "LENDÁRIO"]:
			sc += 2.6
		elif trait_kind == "TRIGGER_PREDATOR" and str(sp.get("type", "")) == "COMUM":
			sc += 1.6
		if sc > best_score:
			best_score = sc
			best_idx = i
	return best_idx

func _start_battle() -> void:
	_after_camera = Callable()
	if _attracted_fish_idx < 0 or _attracted_fish_idx >= _fish_agents.size():
		_resume_search()
		return
	current_state = State.BATTLE
	pull = Pull.new()
	_strain_cooldown = 0.
	stamina = 1.
	rest_pose = 0.
	_turn_guard = 0.
	technique.clear()
	_begin_turn()
	_previous_reel = false
	_previous_side = 0
	_timing_left = 0.
	_planned_fish_dir = 2
	_fight_cue_left = 0.0
	strike_active = false
	_bite_marker.visible = false
	if _attracted_fish_idx >= 0 and _attracted_fish_idx < _fish_agents.size():
		hooked_species = (_fish_agents[_attracted_fish_idx] as Dictionary)["species"]
	elif not strike_target_species.is_empty():
		hooked_species = strike_target_species
	else:
		hooked_species = _all_species[0]
	_battle_profile = FishingMotion.fight_profile(hooked_species, str(Catalog.get_behavior_profile(hooked_species).get("profile", "NIBBLER")))
	_battle_turn = 0.0

	var dx: float = _bobber_pos.x - _cast_start.x
	var dz: float = _bobber_pos.z - _cast_start.z
	var w_dist: float = maxf(2.0, sqrt(dx * dx + dz * dz))
	_battle_caster_pos = _cast_start
	battle_start_world_dist = w_dist
	battle_dist = maxf(3.6, w_dist * 1.25 * (0.85 if tech_perfect_seq else 1.0))
	battle_start_dist = battle_dist
	battle_total_rounds = _compute_battle_rounds(hooked_species, w_dist)
	var rarity := _get_rarity_index(hooked_species)
	pull.configure(hooked_species,rarity)
	_events_left = [0, 1 if randf() < .55 else 0, 1, 2][rarity]
	_event_delay = 1.9
	battle_round_idx = 1
	corrida = SwimRun.new(combate.perfil(hooked_species.get("id", "")))
	linha = LinePressure.new()
	_preparing_final = false
	battle_round_target_dist = _get_round_target_dist()
	battle_tension = lerpf(combate.ideal_min, combate.ideal_max, .30 if tech_perfect_seq else .55)
	_tension_warning_active = false
	_battle_control_sum = 0.0
	_battle_control_time = 0.0
	_begin_run()
	battle_hook_slow_timer = 0.30
	battle_grace_timer = maxf(0.45, _get_reaction_window(hooked_species) + 0.20)
	battle_calm_bonus = 0.0
	battle_is_jumping = false
	battle_air_t = 0.0
	battle_jump_timer = corrida.profile.intervalo_salto * randf_range(.52, .9)
	battle_jump_crit_used = false
	battle_heavy_dive = false
	battle_dive_timer = 0.0
	battle_dive_cd = randf_range(4.2, 6.0)
	battle_runic_shock = false
	battle_shock_timer = 0.0
	battle_armor_brace = false
	battle_brace_timer = 0.0
	battle_special_cd = randf_range(3.6, 5.4)
	battle_is_relieving = false
	battle_wrong_tilt = false
	battle_last_ok_tilt = false
	voltaic_charging = false
	voltaic_charge = 0.0
	_voltaic_last_key = ""
	_trigger_splash_vfx(_bobber_pos, Color(1.0, 0.83, 0.42, 0.92), 1.10)
	emit_signal("state_changed", "BATTLE")

func _calculate_catch_score(size_ratio: float, perfect: bool, mistakes: int, hook_quality: float, control: float, cast_quality: float = 1.0) -> Dictionary:
	var size_points := roundi(clampf(size_ratio, 0.0, 1.0) * 400.0)
	var technique_points := 200 if perfect else maxi(40, 160 - maxi(0, mistakes) * 30)
	var cast_points := roundi(100.0 * clampf(cast_quality, 0.0, 1.0))
	var hook_points := roundi(75.0 + 75.0 * clampf(hook_quality, 0.0, 1.0))
	var control_points := roundi(150.0 * clampf(control, 0.0, 1.0))
	return {
		"size": size_points, "technique": technique_points, "cast": cast_points, "hook": hook_points,
		"control": control_points,
		"total": size_points + technique_points + cast_points + hook_points + control_points
	}

func _finish_catch() -> void:
	if current_state not in [State.BATTLE, State.LANDING] or hooked_species.is_empty():
		return
	if caught_bag.size() >= get_bucket_max():
		cancel_fishing()
		emit_signal("battle_feedback", "Balde cheio. A captura não pôde ser armazenada.")
		return
	var sp: Dictionary = hooked_species
	var sid: String = str(sp.get("id", "trout"))
	var sname: String = str(sp.get("name", "Truta Cobre-Íris"))
	var stype: String = str(sp.get("type", "COMUM"))
	var min_c: int = int(sp.get("min_cm", 25))
	var max_c: int = int(sp.get("max_cm", 52))
	var base_ratio: float = randf()
	if rank_lv >= 5 and randf() < 0.25:
		base_ratio = minf(1.0, base_ratio + 0.18)
	var len_cm: int = clampi(roundi(lerpf(float(min_c), float(max_c), base_ratio)), min_c, max_c)
	var ratio: float = float(len_cm - min_c) / maxf(1.0, float(max_c - min_c))
	var control: float = _battle_control_sum / maxf(0.001, _battle_control_time)
	var score: Dictionary = _calculate_catch_score(ratio, tech_perfect_seq, tech_mistakes, _hook_quality, control, _cast_quality)
	var wt_kg: float = snappedf(lerpf(float(sp.get("min_kg", 0.4)), float(sp.get("max_kg", 2.1)), ratio), 0.01)
	var grade: String = "Troféu 👑" if ratio >= 0.88 else ("Grande ★" if ratio >= 0.64 else "Normal")
	var base_val: float = float(sp.get("val", 45)) + ratio * float(sp.get("val", 45)) * 0.45
	if tech_perfect_seq:
		base_val *= 1.20
	var score_mult: float = 0.95 + 0.10 * float(score["total"]) / 1000.0
	var val: int = roundi(base_val * get_value_mult() * score_mult)

	var is_new_sp: bool = not records.has(sname)
	var prev_rec: int = int(record_cm.get(sname, 0))
	var is_rec: bool = not is_new_sp and len_cm > prev_rec
	if is_new_sp or len_cm > prev_rec:
		record_cm[sname] = len_cm
		records[sname] = len_cm
	if grade == "Troféu 👑":
		trophy_species[sname] = true
	if caught_bag.size() < get_bucket_max():
		caught_bag.append({
			"id": sid,
			"name": sname,
			"type": stype,
			"grade": grade,
			"length_cm": len_cm,
			"weight_kg": wt_kg,
			"value": val,
			"score": int(score["total"])
		})

	var grade_xp: int = 24 if grade == "Troféu 👑" else (10 if grade == "Grande ★" else 0)
	var type_xp: int = 65 if stype == "LENDÁRIO" else (28 if stype == "ÚNICO" else (12 if stype == "RARO" else 0))
	var xp_gain: int = 22 + grade_xp + type_xp + (40 if is_new_sp else 0) + (15 if is_rec else 0)
	if wait_tech_level > 0 or tech_perfect_seq:
		xp_gain = roundi(float(xp_gain) * 1.20)
	grant_xp(xp_gain)
	_advance_order_on_catch(sid, stype, grade)

	last_catch_info = {
		"id": sid,
		"name": sname,
		"type": stype,
		"grade": grade,
		"length_cm": len_cm,
		"weight_kg": wt_kg,
		"value": val,
		"xp_gain": xp_gain,
		"is_new": is_new_sp,
		"is_record": is_rec,
		"prev_rec": prev_rec,
		"perfect_seq": tech_perfect_seq,
		"size_ratio": ratio,
		"score": int(score["total"]),
		"score_breakdown": score,
		"lore": str(sp.get("lore", "")),
	}

	if _sfx_chime != null:
		_sfx_chime.pitch_scale = 1.12 if (is_rec or is_new_sp) else 1.0
		_sfx_chime.play()
	if _sfx_catch != null:
		_sfx_catch.pitch_scale = 1.12 if is_rec or is_new_sp else 1.0
		_sfx_catch.play()
	if stype in ["ÚNICO", "LENDÁRIO"] or is_rec:
		emit_signal("vignette_flash_requested", Color(0.34, 0.88, 0.95) if stype == "LENDÁRIO" else Color(1.0, 0.78, 0.30), 0.24)
	cancel_fishing()
	emit_signal("fish_caught", sname, len_cm, val, is_rec)
	_check_bestiary_milestones()

func _check_bestiary_milestones() -> void:
	var sp_count: int = records.size()
	var tr_count: int = trophy_species.size()
	for m_raw in milestones_catalog:
		var m: Dictionary = m_raw
		var mid: String = str(m.get("id", ""))
		if mid == "" or claimed_milestones.has(mid):
			continue
		var kind: String = str(m.get("kind", "species"))
		var req: int = int(m.get("req", 999))
		var met: bool = (tr_count >= req) if kind == "trophies" else (sp_count >= req)
		if met:
			claimed_milestones.append(mid)
			var c_rew: int = int(m.get("coins", 0))
			var x_rew: int = int(m.get("xp", 0))
			coins += c_rew
			if x_rew > 0:
				grant_xp(x_rew)
			emit_signal("milestone_unlocked", str(m.get("title", mid)), c_rew, x_rew)

func sell_bag_item(index: int) -> Dictionary:
	if index < 0 or index >= caught_bag.size():
		return {"ok": false, "msg": "Captura indisponível."}
	var item: Dictionary = caught_bag[index]
	var value := maxi(0, int(item.get("value", 0)))
	var fish_id := str(item.get("id", ""))
	if fish_id != "":
		pantry[fish_id] = int(pantry.get(fish_id, 0)) + 1
	coins += value
	caught_bag.remove_at(index)
	return {"ok": true, "total": value, "count": 1, "msg": "%s vendido por %d Gella." % [str(item.get("name", "Peixe")), value]}

func sell_all_bag() -> Dictionary:
	var count: int = caught_bag.size()
	var total: int = 0
	for item in caught_bag:
		var it: Dictionary = item
		total += int(it.get("value", 0))
		var fid: String = str(it.get("id", ""))
		if fid != "":
			pantry[fid] = int(pantry.get(fid, 0)) + 1
	coins += total
	caught_bag.clear()
	if count > 0 and _sfx_bucket != null:
		_sfx_bucket.play()
	return {"count": count, "total": total}

func export_state() -> Dictionary:
	return {
		"coins": coins,
		"xp": xp,
		"rank_lv": rank_lv,
		"story_step": story_step,
		"order_id": order_id,
		"order_prog": order_prog,
		"order_done": order_done,
		"campaign_flags": campaign_flags.duplicate(true),
		"upgrades": upgrades.duplicate(true),
		"owned_rods": Array(owned_rods),
		"equipped_rod_id": equipped_rod_id,
		"owned_reels": owned_reels.duplicate(),
		"equipped_reel_id": equipped_reel_id,
		"owned_lures": Array(owned_lures),
		"equipped_lure_id": equipped_lure_id,
		"owned_artifacts": Array(owned_artifacts),
		"equipped_artifact_id": equipped_artifact_id,
		"sonar_enabled": sonar_enabled,
		"materials": materials.duplicate(true),
		"pantry": pantry.duplicate(true),
		"camp_buff": camp_buff,
		"records": records.duplicate(true),
		"trophy_species": trophy_species.duplicate(true),
		"claimed_milestones": Array(claimed_milestones),
		"caught_bag": caught_bag.duplicate(true),
	}

func restore_state(d: Dictionary) -> void:
	coins = maxi(0, int(d.get("coins", 120)))
	xp = maxi(0, int(d.get("xp", 0)))
	var rk_info: Dictionary = get_rank_info()
	rank_lv = int((rk_info["cur"] as Dictionary).get("lv", 1))
	story_step = clampi(int(d.get("story_step", 0)), 0, story_contracts.size())
	order_id = str(d.get("order_id", "c1_canal"))
	order_prog = maxi(0, int(d.get("order_prog", 0)))
	order_done = bool(d.get("order_done", false))

	var cf_raw: Variant = d.get("campaign_flags", {})
	if cf_raw is Dictionary:
		for k in campaign_flags.keys():
			if (cf_raw as Dictionary).has(k):
				campaign_flags[k] = bool((cf_raw as Dictionary)[k])

	var up_raw: Variant = d.get("upgrades", {})
	if up_raw is Dictionary:
		for k in upgrades.keys():
			if (up_raw as Dictionary).has(k):
				upgrades[k] = maxi(0, int((up_raw as Dictionary)[k]))

	var r_raw: Variant = d.get("owned_rods", ["bamboo"])
	if r_raw is Array and not (r_raw as Array).is_empty():
		owned_rods.clear()
		for item in (r_raw as Array):
			owned_rods.append(str(item))
	equipped_rod_id = str(d.get("equipped_rod_id", "bamboo"))
	var reels_raw: Variant = d.get("owned_reels", ["classic"])
	owned_reels.clear()
	if reels_raw is Array:
		for item in (reels_raw as Array):
			if not Catalog.find_by_id(Catalog.get_reels(), str(item)).is_empty():
				owned_reels.append(str(item))
	if "classic" not in owned_reels:
		owned_reels.append("classic")
	equipped_reel_id = str(d.get("equipped_reel_id", "classic"))
	if equipped_reel_id not in owned_reels:
		equipped_reel_id = "classic"

	var l_raw: Variant = d.get("owned_lures", ["popper", "minnow"])
	if l_raw is Array and not (l_raw as Array).is_empty():
		owned_lures.clear()
		for item in (l_raw as Array):
			owned_lures.append(str(item))
	equipped_lure_id = str(d.get("equipped_lure_id", "popper"))
	_refresh_bobber_tint()

	var a_raw: Variant = d.get("owned_artifacts", [])
	owned_artifacts.clear()
	if a_raw is Array:
		for item in (a_raw as Array):
			owned_artifacts.append(str(item))
	equipped_artifact_id = str(d.get("equipped_artifact_id", ""))
	sonar_enabled = bool(d.get("sonar_enabled", true))

	var mat_raw: Variant = d.get("materials", {})
	if mat_raw is Dictionary:
		for k in materials.keys():
			if (mat_raw as Dictionary).has(k):
				materials[k] = maxi(0, int((mat_raw as Dictionary)[k]))

	pantry.clear()
	var pan_raw: Variant = d.get("pantry", {})
	if pan_raw is Dictionary:
		for k in (pan_raw as Dictionary).keys():
			pantry[str(k)] = maxi(0, int((pan_raw as Dictionary)[k]))

	camp_buff = str(d.get("camp_buff", ""))

	records.clear()
	record_cm.clear()
	var rec_raw: Variant = d.get("records", {})
	if rec_raw is Dictionary:
		for k in (rec_raw as Dictionary).keys():
			var cm_val: int = int((rec_raw as Dictionary)[k])
			records[str(k)] = cm_val
			record_cm[str(k)] = cm_val

	trophy_species.clear()
	var tr_raw: Variant = d.get("trophy_species", {})
	if tr_raw is Dictionary:
		for k in (tr_raw as Dictionary).keys():
			if bool((tr_raw as Dictionary)[k]):
				trophy_species[str(k)] = true

	claimed_milestones.clear()
	var ms_raw: Variant = d.get("claimed_milestones", [])
	if ms_raw is Array:
		for item in (ms_raw as Array):
			claimed_milestones.append(str(item))

	caught_bag.clear()
	var bag_raw: Variant = d.get("caught_bag", [])
	if bag_raw is Array:
		for item in (bag_raw as Array):
			if item is Dictionary:
				caught_bag.append(item)
	_sync_special_contract()

func reset_state() -> void:
	restore_state({
		"coins": 120,
		"xp": 0,
		"story_step": 0,
		"order_id": "c1_canal",
		"order_prog": 0,
		"order_done": false,
		"campaign_flags": {"c7_riscafio": false, "c7_cascudo": false, "vesper_met": false, "c9_amber": false, "golem_awake": false},
		"upgrades": {"bucket": 0, "reel": 0, "line": 0, "lure": 0, "value": 0, "sonar": 0},
		"owned_rods": ["bamboo"],
		"equipped_rod_id": "bamboo",
		"owned_lures": ["popper", "minnow"],
		"equipped_lure_id": "popper",
		"owned_artifacts": [],
		"equipped_artifact_id": "",
		"sonar_enabled": true,
		"materials": {"coffee_beans": 0, "frontier_herbs": 0, "ether_salt": 0},
		"pantry": {},
		"camp_buff": "",
		"records": {},
		"trophy_species": {},
		"claimed_milestones": [],
		"caught_bag": [],
	})

func get_bobber_water_depth() -> float:
	if current_state != State.WAITING and current_state != State.BATTLE:
		return 0.0
	return maxf(0.0, _surface_y - _bobber_pos.y)

func get_sonar_snapshot(origin_pos: Vector3) -> Dictionary:
	var lure: Dictionary = get_equipped_lure()
	var min_y: float = float(lure.get("min_y", -1.0))
	var max_y: float = float(lure.get("max_y", 0.05))
	var blips: Array[Dictionary] = []
	var rare_hint := ""
	var nearest_rare := INF
	var max_range: float = get_sonar_range()
	var scan_origin: Vector3 = _bobber_pos if (current_state == State.WAITING or current_state == State.BATTLE) else origin_pos

	for i in range(_fish_agents.size()):
		var ag: Dictionary = _fish_agents[i]
		if float(ag.get("flee_timer", 0.0)) > 0.0:
			continue
		var sp: Dictionary = ag["species"]
		if bool(sp.get("golem_only", false)) and not _golem_awake:
			continue
		var p: Vector3 = ag["pos"]
		var d: float = Vector2(p.x - scan_origin.x, p.z - scan_origin.z).length()
		if d > max_range:
			continue
		if str(sp.get("type", "")) in ["ÚNICO", "LENDÁRIO"] and d < nearest_rare:
			nearest_rare = d
			var dx := p.x - scan_origin.x
			var dz := p.z - scan_origin.z
			var bearing := "Leste" if dx > 0.0 else "Oeste"
			if absf(dz) > absf(dx):
				bearing = "Sul" if dz > 0.0 else "Norte"
			rare_hint = "Sinal incomum a %s" % bearing
		var fy: float = float(sp.get("y", p.y))
		var in_zone: bool = fy >= min_y - 0.35 and fy <= max_y + 0.20
		var is_tgt: bool = (i == _attracted_fish_idx) and (current_state == State.WAITING or current_state == State.BATTLE)
		blips.append({
			"name": str(sp.get("name", "Peixe")),
			"type": str(sp.get("type", "COMUM")),
			"dist": d,
			"depth": absf(fy),
			"y": fy,
			"dx": p.x - scan_origin.x,
			"dz": p.z - scan_origin.z,
			"in_zone": in_zone,
			"is_target": is_tgt,
		})

	blips.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["dist"]) < float(b["dist"]))
	return {
		"enabled": sonar_enabled,
		"range_m": max_range,
		"upgraded": int(upgrades.get("sonar", 0)) >= 1,
		"lure_name": str(lure.get("short", "Popper")),
		"lure_zone": str(lure.get("zone", "Superfície")),
		"lure_min_y": min_y,
		"lure_max_y": max_y,
		"lure_tint": lure.get("tint", Color(0.42, 0.92, 1.0)),
		"rare_hint": rare_hint,
		"phase": _phase_idx,
		"weather": _weather_idx,
		"blips": blips.slice(0, 7 if int(upgrades.get("sonar", 0)) >= 1 else 6),
		"radar_blips": blips.slice(0, 18),
	}

func _update_fish_ai(delta: float, elapsed: float) -> void:
	if _ecology != null:
		_ecology.update_schools(delta, elapsed, _phase_idx, _weather_idx)
	for i in range(_fish_agents.size()):
		var ag: Dictionary = _fish_agents[i]
		var node: Node3D = ag["node"] as Node3D
		var tail: Node3D = ag.get("tail", null) as Node3D
		var sp: Dictionary = ag["species"]
		if bool(sp.get("golem_only", false)) and not _golem_awake:
			node.visible = false
			continue
		node.visible = true

		var flee_t: float = float(ag.get("flee_timer", 0.0))
		if flee_t > 0.0:
			ag["flee_timer"] = maxf(0.0, flee_t - delta)

		var pos: Vector3 = ag["pos"]
		ag["previous_pos"] = pos
		var home: Vector3 = ag["home"]
		var migration := FishingEcology.migration(home, elapsed, _phase_idx, _weather_idx, float(i) * 1.9)
		var activity := FishingEcology.activity(sp, _phase_idx, _weather_idx)
		var goal: Vector3 = Vector3(
			migration.x + cos(elapsed * 0.42 + float(i) * 1.9) * 1.5,
			home.y + sin(elapsed * 1.1 + float(i)) * 0.08,
			migration.z + sin(elapsed * 0.36 + float(i) * 2.3) * 1.5
		)
		var floor_y := float(_terrain_fn.call(goal.x, goal.z))
		if floor_y > -0.3:
			goal = home
		else:
			goal.y = maxf(goal.y, floor_y + 0.16)
		var spd: float = float(ag["speed"]) * activity
		var is_focus: bool = (i == _attracted_fish_idx) and (current_state in [State.WAITING, State.BATTLE, State.LANDING])
		if float(ag.get("flee_timer", 0.0)) > 0.0:
			var away: Vector3 = (pos - _bobber_pos)
			away.y = 0.0
			if away.length_squared() < 0.05:
				away = Vector3(-1.0, 0.0, 0.0)
			goal = pos + away.normalized() * 6.0
			goal.y = home.y
			spd = 4.6
		elif is_focus:
			var fish_y: float = maxf(float(sp.get("y", -0.45)) * 0.55, -0.85)
			if current_state == State.BATTLE:
				if battle_is_jumping:
					fish_y = _bobber_pos.y
				else:
					fish_y = minf(-0.18, _bobber_pos.y - 0.14)
				goal = Vector3(_bobber_pos.x, fish_y, _bobber_pos.z)
				spd = 1.6 if voltaic_stun_timer > 0.0 else 9.5
			elif current_state == State.WAITING and stalk_stage == "OBSERVE":
				var r_orb: float = 0.72
				goal = Vector3(_bobber_pos.x + cos(_stalk_orbit_angle) * r_orb, fish_y, _bobber_pos.z + sin(_stalk_orbit_angle) * r_orb)
				spd = float(_stalk_behavior.get("approach_mult", 1.0)) * 1.15
			else:
				goal = Vector3(_bobber_pos.x, fish_y, _bobber_pos.z)
				var app_m: float = float(_stalk_behavior.get("approach_mult", 1.0))
				var distance := pos.distance_to(goal)
				spd = lerpf(1.05, 3.4, smoothstep(1.3,5.,distance)) * app_m

		if is_focus and current_state == State.LANDING:
			var mouth: Vector3 = ag.get("mouth", Vector3(0, 0, 0.4))
			var yaw := float(ag.get("yaw", node.rotation.y))
			node.rotation = Vector3(-.12, yaw, .52)
			node.position += _bobber_pos - node.to_global(mouth)
			ag["pos"] = node.position
			pos = node.position
		elif is_focus and current_state == State.WAITING and stalk_stage in ["READY_BITE","NIBBLE","FAKE_BITE","STRIKE"]:
			# Approach along the mouth axis, then hold contact even during lure movement.
			var anchor: Vector3 = ag.get("mouth",Vector3(0,0,.4))
			if stalk_stage == "READY_BITE":
				if _strike_approach_time == 0.:
					_bite_origin = pos
					_bite_heading = float(ag["yaw"])
					var gap := node.to_global(anchor).distance_to(_bobber_pos)
					_bite_duration = clampf(.58 + gap * .46, .64, 1.48)
				var t := clampf(_strike_approach_time / _bite_duration,0.,1.)
				var toward := _bobber_pos - _bite_origin
				var yaw := lerp_angle(_bite_heading,atan2(toward.x,toward.z),smoothstep(0.,.77,t))
				ag["yaw"] = yaw
				node.rotation = Vector3(0.,yaw,0.)
				pos = _bite_origin.lerp(_bobber_pos - node.basis * anchor, smoothstep(0.,1.,t))
				_bite_arrived = t >= 1. and (pos + node.basis * anchor).distance_to(_bobber_pos) < .001
			else:
				pos = _bobber_pos - node.basis * anchor
			node.position = pos
			ag["pos"] = pos
			_bobber.rotation = node.rotation
		elif is_focus and current_state == State.BATTLE:
			_move_hooked_fish(ag, delta, _bobber_pos, true, true)
			pos = ag["pos"]
		else:
			goal.y = minf(goal.y, float(_wave_fn.call(goal.x,goal.z,elapsed)) - .14)
			var diff: Vector3 = goal - pos
			if diff.length() > 0.12:
				var dir: Vector3 = diff.normalized()
				pos += dir * minf(diff.length(), spd * delta)
				var target_yaw: float = atan2(dir.x, dir.z)
				ag["yaw"] = rotate_toward(float(ag["yaw"]), target_yaw, delta * 4.0)
			ag["pos"] = pos
			node.position = pos
			node.rotation = Vector3(0.0, float(ag["yaw"]), 0.0)

		var f_mat: ShaderMaterial = ag.get("mat", null) as ShaderMaterial
		var in_stun: bool = (i == _attracted_fish_idx and voltaic_stun_timer > 0.0)
		if f_mat != null:
			var depth_tint := clampf(-pos.y / 3.5, 0.0, 1.0)
			f_mat.set_shader_parameter("tint_mult", Color.WHITE.lerp(Color(0.55, 0.82, 0.94), depth_tint * 0.65))
			var tgt_amp: float = 0.025 if in_stun else (float(_battle_profile.get("sway", 0.20)) * 0.70 if (is_focus and current_state == State.BATTLE) else (0.11 if flee_t > 0.0 else 0.072))
			var tgt_freq: float = 2.0 if in_stun else (13.5 if (is_focus and current_state == State.BATTLE) else (6.0 + spd * 1.6))
			if is_focus and current_state == State.BATTLE:
				tgt_amp = lerpf(tgt_amp * (1. + .5 * corrida.burst),.038,rest_pose)
				tgt_freq = lerpf(9. + 4.5 * stamina + 7. * corrida.burst,2.4,rest_pose)
			# Integre a fase para variar a frequência sem saltos na animação.
			ag["swim_phase"] = fmod(float(ag.get("swim_phase", 0.)) + delta * tgt_freq, TAU * 2.)
			f_mat.set_shader_parameter("swim_time", ag.swim_phase)
			f_mat.set_shader_parameter("flex_amp", tgt_amp)
			f_mat.set_shader_parameter("flex_freq", 1.0)

		var parts_arr: Array = ag.get("parts", [])
		for pr_raw in parts_arr:
			var pr: Dictionary = pr_raw
			var pnode: Node3D = pr.get("node", null) as Node3D
			if pnode == null:
				continue
			var pkind: String = str(pr["kind"])
			var pspd: float = float(pr["speed"]) * (0.35 if in_stun else (1.55 if (is_focus and current_state == State.BATTLE) else 1.0))
			var pamp: float = float(pr["amp"])
			var pph: float = float(pr.get("phase", 0.0)) + float(ag["phase"])
			var osc: float = sin(elapsed * pspd + pph)
			if pkind == "wingL":
				pnode.rotation.z = osc * pamp
			elif pkind == "wingR":
				pnode.rotation.z = -osc * pamp
			elif pkind == "jaw":
				pnode.rotation.x = maxf(0.0, osc) * pamp
			elif pkind == "barbelL":
				pnode.rotation.y = osc * pamp
			elif pkind == "barbelR":
				pnode.rotation.y = -osc * pamp
			elif pkind == "lantern" or pkind == "clapper":
				pnode.rotation.x = osc * pamp
			elif pkind == "gear" or pkind == "turbine":
				pnode.rotation.z += delta * pspd
			elif pkind == "valve":
				var bp: Vector3 = pr["base_pos"]
				pnode.position.y = bp.y + maxf(0.0, osc) * pamp

		if tail != null:
			var wag_spd: float = 2.0 if in_stun else (7.5 + spd * 2.0)
			if is_focus and current_state == State.BATTLE:
				wag_spd = lerpf(10. + 7. * stamina + 8. * corrida.burst, 3., rest_pose)
			ag["wag_phase"] = fmod(float(ag.get("wag_phase", ag["phase"])) + delta * wag_spd, TAU)
			tail.rotation.y = sin(float(ag.wag_phase)) * 0.42
	_resolve_fish_collisions(delta)
	if _swim_fx != null:
		_swim_fx.update_swim(delta, _fish_agents, _wave_fn, elapsed)

func _resolve_fish_collisions(delta: float) -> void:
	# O peixe fisgado conserva a posição da boca enquanto os demais desviam.
	var capsules: Array[Dictionary] = []
	for ag_raw in _fish_agents:
		var ag: Dictionary = ag_raw
		var node := ag.get("node") as Node3D
		if node == null or not node.visible:
			capsules.append({})
			continue
		capsules.append(FishCollision.fish_capsule(ag["pos"], float(ag.get("yaw", 0.0)), ag["species"]))
	var offsets: Array[Vector3] = []
	offsets.resize(_fish_agents.size())
	offsets.fill(Vector3.ZERO)
	for i in range(_fish_agents.size()):
		if capsules[i].is_empty():
			continue
		for j in range(i + 1, _fish_agents.size()):
			if capsules[j].is_empty():
				continue
			var a: Dictionary = _fish_agents[i]
			var b: Dictionary = _fish_agents[j]
			if (a["pos"] as Vector3).distance_squared_to(b["pos"]) > 9.0:
				continue
			var push := FishCollision.separation(capsules[i], capsules[j], Vector3.RIGHT if i < j else Vector3.LEFT)
			var fixed_i := i == _attracted_fish_idx and current_state in [State.WAITING, State.BATTLE, State.LANDING]
			var fixed_j := j == _attracted_fish_idx and current_state in [State.WAITING, State.BATTLE, State.LANDING]
			if not fixed_i:
				offsets[i] += push * (1.0 if fixed_j else 0.5)
			if not fixed_j:
				offsets[j] -= push * (1.0 if fixed_i else 0.5)
		if _boat_collision_enabled and not (i == _attracted_fish_idx and current_state == State.LANDING):
			var boat_center := _boat_collision_pos
			boat_center.y -= 0.20
			var hull := FishCollision.capsule(boat_center, _boat_collision_yaw, 0.85, 0.65)
			offsets[i] += FishCollision.separation(capsules[i], hull, Vector3.RIGHT)
	for i in range(_fish_agents.size()):
		if capsules[i].is_empty():
			continue
		var ag: Dictionary = _fish_agents[i]
		var focused := i == _attracted_fish_idx and current_state in [State.WAITING, State.BATTLE, State.LANDING]
		var pos: Vector3 = ag["pos"]
		var candidate := pos + offsets[i].limit_length(minf(0.20, 8.0 * delta))
		if focused and current_state == State.WAITING and stalk_stage in ["READY_BITE","NIBBLE","FAKE_BITE","STRIKE"]:
			candidate = pos
		elif focused and current_state != State.LANDING and not battle_is_jumping and stalk_stage != "READY_BITE":
			candidate.y = minf(candidate.y,_surface_y - .095)
		if not focused:
			var floor_y := float(_terrain_fn.call(candidate.x, candidate.z))
			if not _is_fishable_water(candidate.x, candidate.z) or floor_y > -0.25:
				candidate = ag.get("previous_pos", ag["home"])
			else:
				candidate.y = clampf(candidate.y, floor_y + 0.13, -0.10)
		ag["pos"] = candidate
		var node := ag["node"] as Node3D
		node.position = candidate
		if focused and (current_state == State.BATTLE or strike_active):
			var mouth: Vector3 = ag.get("mouth", Vector3(0, 0, 0.4))
			_bobber_pos = node.to_global(mouth)
			_bobber.position = _bobber_pos
