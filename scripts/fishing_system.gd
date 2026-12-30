extends Node3D
class_name FishingSystem

signal fish_caught(species_name: String, length_cm: int, coins_earned: int, is_record: bool)
signal state_changed(state_name: String)
signal battle_feedback(message: String)

const Catalog := preload("res://scripts/filgaia_catalog.gd")

enum State {
	IDLE,
	CHARGING,
	CAST_FLIGHT,
	WAITING,
	BITE,
	BATTLE,
}

var current_state: int = State.IDLE
var charge_power: float = 0.0
var battle_sinc: float = 0.0
var battle_tension: float = 18.0
var battle_prompt: String = "W"
var battle_timer: float = 0.0
var battle_round_idx: int = 1
var battle_total_rounds: int = 1
var battle_round_tech: String = "TWITCHING"
var hooked_species: Dictionary = {}

var coins: int = 120
var caught_bag: Array = [] # Array of {id, name, type, length_cm, weight_kg, value}
var records: Dictionary = {} # species name -> {length_cm, weight_kg} (kept compatible with int cast if needed)
var record_cm: Dictionary = {} # species name -> int length_cm

# Equipamentos & Artefato
var rods_catalog: Array[Dictionary] = []
var lures_catalog: Array[Dictionary] = []
var artifacts_catalog: Array[Dictionary] = []
var _all_species: Array[Dictionary] = []

var owned_rods: Array[String] = ["bamboo"]
var equipped_rod_id: String = "bamboo"
var owned_lures: Array[String] = ["popper", "minnow"]
var equipped_lure_id: String = "popper"
var owned_artifacts: Array[String] = []
var equipped_artifact_id: String = ""

var voltaic_cooldown: float = 0.0
var voltaic_stun_timer: float = 0.0
var sonar_enabled: bool = true

var _phase_idx: int = 0
var _golem_awake: bool = false

var _toon_shader: Shader
var _wave_fn: Callable
var _terrain_fn: Callable

var _fish_agents: Array = []
var _bobber: Node3D
var _bobber_pos: Vector3 = Vector3.ZERO
var _bobber_mat: ShaderMaterial
var _cast_start: Vector3 = Vector3.ZERO
var _cast_target: Vector3 = Vector3.ZERO
var _cast_t: float = 0.0

var _aim_ring: MeshInstance3D
var _aim_mat: StandardMaterial3D
var _aim_pos: Vector3 = Vector3(-4.0, 0.11, 2.0)
var _aim_valid: bool = false
var _aim_depth_m: float = 1.0

var _line_mesh_inst: MeshInstance3D
var _line_mat: StandardMaterial3D
var _line_imm: ImmediateMesh
var _bite_marker: MeshInstance3D

var _sfx_small_splash: AudioStreamPlayer
var _sfx_big_splash: AudioStreamPlayer
var _sfx_chime: AudioStreamPlayer
var _sfx_bucket: AudioStreamPlayer

var _wait_timer: float = 0.0
var _wait_bob_impulse: float = 0.0
var _bite_timer: float = 0.0
var _attracted_fish_idx: int = -1
var _last_wait_tech_key: String = ""

func setup(
	toon_shader: Shader,
	wave_fn: Callable,
	terrain_fn: Callable,
	small_splash: AudioStream,
	big_splash: AudioStream,
	chime: AudioStream,
	bucket: AudioStream
) -> void:
	_toon_shader = toon_shader
	_wave_fn = wave_fn
	_terrain_fn = terrain_fn

	rods_catalog = Catalog.get_rods()
	lures_catalog = Catalog.get_lures()
	artifacts_catalog = Catalog.get_artifacts()
	_all_species = Catalog.get_species()

	_sfx_small_splash = _make_sfx(small_splash, -8.0)
	_sfx_big_splash = _make_sfx(big_splash, -5.0)
	_sfx_chime = _make_sfx(chime, -7.0)
	_sfx_bucket = _make_sfx(bucket, -7.0)

	_build_aim_ring()
	_build_bobber()
	_build_fishing_line()
	_spawn_canyon_ecosystem()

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

func buy_or_equip_rod(rod_id: String) -> Dictionary:
	var r: Dictionary = Catalog.find_by_id(rods_catalog, rod_id)
	if r.is_empty():
		return {"ok": false, "msg": "Vara inválida."}
	if rod_id in owned_rods:
		equipped_rod_id = rod_id
		if int(r.get("artifact_slots", 0)) > 0 and "voltaic_coil" in owned_artifacts and equipped_artifact_id == "":
			equipped_artifact_id = "voltaic_coil"
		return {"ok": true, "msg": "Equipou: %s (Alcance %.0fm)" % [str(r["name"]), float(r["max_dist"])]}
	var price: int = int(r.get("price", 0))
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
	var price: int = int(l.get("price", 0))
	if coins < price:
		return {"ok": false, "msg": "Gella insuficiente! Precisa de %d Gella." % price}
	coins -= price
	owned_lures.append(lure_id)
	equipped_lure_id = lure_id
	_refresh_bobber_tint()
	return {"ok": true, "msg": "Comprou & equipou: %s!" % str(l["name"])}

func buy_or_toggle_voltaic() -> Dictionary:
	var art: Dictionary = artifacts_catalog[0]
	var price: int = int(art.get("price", 180))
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
		return {"ok": false, "msg": "Vara de Bambu não possui slots! Equipe Filgaia, Vapor ou Runas."}
	equipped_artifact_id = "" if equipped_artifact_id == "voltaic_coil" else "voltaic_coil"
	return {"ok": true, "msg": ("Bobina Voltaica ATIVA [V]!" if equipped_artifact_id != "" else "Bobina Voltaica desativada.")}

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
	top_m.radius = 0.11
	top_m.height = 0.22
	var top_mi: MeshInstance3D = MeshInstance3D.new()
	top_mi.mesh = top_m
	top_mi.material_override = _bobber_mat
	top_mi.position.y = 0.04
	_bobber.add_child(top_mi)

	var bot_m: SphereMesh = SphereMesh.new()
	bot_m.radius = 0.105
	bot_m.height = 0.18
	var bot_mi: MeshInstance3D = MeshInstance3D.new()
	bot_mi.mesh = bot_m
	bot_mi.material_override = _make_mat(Color(0.96, 0.94, 0.86))
	bot_mi.position.y = -0.04
	_bobber.add_child(bot_mi)

	_bite_marker = MeshInstance3D.new()
	var bm_mesh: BoxMesh = BoxMesh.new()
	bm_mesh.size = Vector3(0.14, 0.56, 0.14)
	_bite_marker.mesh = bm_mesh
	_bite_marker.material_override = _make_mat(Color(1.0, 0.86, 0.22), 1.8)
	_bite_marker.position = Vector3(0.0, 0.72, 0.0)
	_bite_marker.visible = false
	_bobber.add_child(_bite_marker)

func _build_fishing_line() -> void:
	_line_imm = ImmediateMesh.new()
	_line_mesh_inst = MeshInstance3D.new()
	_line_mesh_inst.mesh = _line_imm
	_line_mat = StandardMaterial3D.new()
	_line_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_line_mat.albedo_color = Color(0.95, 0.95, 0.92, 0.90)
	_line_mesh_inst.material_override = _line_mat
	_line_mesh_inst.visible = false
	add_child(_line_mesh_inst)

func _build_fish_visual(sp: Dictionary) -> Dictionary:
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

	return {"node": root, "tail": tail_pivot}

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
		var pt2: Vector2 = pts[idx % pts.size()]
		var spawn_y: float = maxf(float(sp.get("y", -0.8)), float(_terrain_fn.call(pt2.x, pt2.y)) + 0.35)
		spawn_y = minf(spawn_y, -0.18)
		var spawn_p: Vector3 = Vector3(pt2.x, spawn_y, pt2.y)

		var vis: Dictionary = _build_fish_visual(sp)
		var root: Node3D = vis["node"] as Node3D
		root.position = spawn_p
		_fish_agents.append({
			"node": root,
			"tail": vis["tail"],
			"species": sp,
			"home": spawn_p,
			"pos": spawn_p,
			"yaw": randf() * TAU,
			"phase": randf() * TAU,
			"speed": float(sp.get("speed", 1.0)) * 1.35,
		})

func cancel_fishing() -> void:
	current_state = State.IDLE
	_bobber.visible = false
	_bite_marker.visible = false
	_aim_ring.visible = false
	_line_mesh_inst.visible = false
	_attracted_fish_idx = -1
	charge_power = 0.0
	voltaic_stun_timer = 0.0
	battle_tension = 18.0
	if _line_mat != null:
		_line_mat.albedo_color = Color(0.95, 0.95, 0.92, 0.90)
	emit_signal("state_changed", "IDLE")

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
	var max_cast_dist: float = float(get_equipped_rod().get("max_dist", 8.0))

	_aim_depth_m = maxf(0.0, 0.08 - th)
	_aim_valid = dist >= 2.0 and dist <= max_cast_dist and th < -0.18 and hit.x > -31.8 and hit.x < 3.0 and absf(hit.z) < 20.5
	_aim_pos = Vector3(hit.x, 0.12, hit.z)
	_aim_ring.visible = _aim_valid
	if _aim_valid:
		_aim_ring.position = _aim_pos
		var pulse: float = 1.0 + sin(Time.get_ticks_msec() * 0.006) * 0.08
		_aim_ring.scale = Vector3(pulse, 1.0, pulse)
		if _aim_mat != null:
			var lcol: Color = get_equipped_lure().get("tint", Color(0.98, 0.84, 0.36))
			_aim_mat.albedo_color = Color(lcol.r, lcol.g, lcol.b, 0.88)

func is_aim_valid() -> bool:
	return _aim_valid

func get_aim_pos() -> Vector3:
	return _aim_pos

func get_aim_depth_m() -> float:
	return _aim_depth_m

func get_species_catalog() -> Array:
	return _all_species

func handle_action_press(_rod_tip_world: Vector3) -> bool:
	if current_state == State.IDLE:
		if _aim_valid:
			current_state = State.CHARGING
			charge_power = 0.15
			emit_signal("state_changed", "CHARGING")
			return true
	elif current_state == State.WAITING:
		cancel_fishing()
		return true
	elif current_state == State.BITE:
		_start_battle()
		return true
	return false

func handle_action_release(rod_tip_world: Vector3) -> void:
	if current_state == State.CHARGING:
		current_state = State.CAST_FLIGHT
		_cast_start = rod_tip_world
		_cast_target = Vector3(_aim_pos.x, 0.08, _aim_pos.z)
		_cast_t = 0.0
		_bobber.visible = true
		_bobber.position = _cast_start
		_bite_marker.visible = false
		_line_mesh_inst.visible = true
		emit_signal("state_changed", "CAST_FLIGHT")

func send_wait_technique(key_name: String) -> void:
	if current_state != State.WAITING:
		return
	var bonus: float = 0.42
	var lure: Dictionary = get_equipped_lure()
	var styles: Array = lure.get("bonus_styles", [])
	if (key_name == "A" or key_name == "D") and key_name != _last_wait_tech_key and ("TWITCHING" in styles):
		bonus = 0.78
	elif key_name == "W" and ("PULO_DUPLO" in styles):
		bonus = 0.72
	elif key_name == "S" and ("QUEDA_FUNDO" in styles or "ONDA_TRIPLA" in styles):
		bonus = 0.72
	_last_wait_tech_key = key_name
	_wait_timer = maxf(0.25, _wait_timer - bonus)
	_wait_bob_impulse = 1.0
	if _sfx_small_splash != null:
		_sfx_small_splash.play()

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
	voltaic_stun_timer = float(art.get("stun_dur", 3.5))
	voltaic_cooldown = float(art.get("cooldown", 14.0))
	battle_tension = maxf(5.0, battle_tension - float(art.get("tension_drop", 28.0)))
	battle_sinc = minf(100.0, battle_sinc + float(art.get("sinc_bonus", 16.0)))
	if _sfx_chime != null:
		_sfx_chime.pitch_scale = 1.35
		_sfx_chime.play()
	emit_signal("battle_feedback", "CHOQUE VOLTAICO! Peixe atordoado por %.1fs (-28%% tensão)!" % voltaic_stun_timer)
	if battle_sinc >= 100.0:
		_advance_battle_round()
	return true

func send_battle_input(key_name: String) -> void:
	if current_state != State.BATTLE:
		return
	if key_name == battle_prompt:
		battle_sinc = minf(100.0, battle_sinc + 34.0)
		battle_tension = maxf(5.0, battle_tension - 12.0)
		var keys: Array = hooked_species.get("keys", ["W", "A", "S", "D"])
		battle_prompt = str(keys[randi() % keys.size()])
		if _sfx_small_splash != null:
			_sfx_small_splash.play()
		if battle_sinc >= 100.0:
			_advance_battle_round()

func _advance_battle_round() -> void:
	if battle_round_idx < battle_total_rounds:
		battle_round_idx += 1
		battle_sinc = 18.0
		battle_timer = maxf(battle_timer, 12.0)
		var order: Array = hooked_species.get("tech_order", ["TWITCHING"])
		battle_round_tech = str(order[(battle_round_idx - 1) % order.size()])
		var keys: Array = hooked_species.get("keys", ["W", "A", "S", "D"])
		battle_prompt = str(keys[randi() % keys.size()])
		if _sfx_big_splash != null:
			_sfx_big_splash.play()
		emit_signal("battle_feedback", "Rodada %d/%d — Técnica: %s!" % [battle_round_idx, battle_total_rounds, battle_round_tech])
	else:
		_finish_catch()

func update_system(delta: float, elapsed: float, rod_tip_world: Vector3, rod_equipped: bool, reel_hold: bool) -> void:
	if voltaic_cooldown > 0.0:
		voltaic_cooldown = maxf(0.0, voltaic_cooldown - delta)
	if voltaic_stun_timer > 0.0:
		voltaic_stun_timer = maxf(0.0, voltaic_stun_timer - delta)
	if _wait_bob_impulse > 0.0:
		_wait_bob_impulse = maxf(0.0, _wait_bob_impulse - delta * 2.8)

	if not rod_equipped and current_state != State.IDLE:
		cancel_fishing()

	if current_state == State.CHARGING:
		charge_power = minf(1.0, charge_power + delta * 1.15)
	elif current_state == State.CAST_FLIGHT:
		_cast_t += delta * 2.2
		if _cast_t >= 1.0:
			_cast_t = 1.0
			_bobber_pos = _cast_target
			current_state = State.WAITING
			var lure: Dictionary = get_equipped_lure()
			var att_m: float = float(lure.get("attract_mult", 1.05))
			_wait_timer = randf_range(2.0, 4.4) / att_m
			_attracted_fish_idx = _find_best_fish_for_cast(_bobber_pos)
			if _sfx_small_splash != null:
				_sfx_small_splash.play()
			emit_signal("state_changed", "WAITING")
		else:
			var lin: Vector3 = _cast_start.lerp(_cast_target, _cast_t)
			lin.y += sin(_cast_t * PI) * (1.8 + charge_power * 1.4)
			_bobber_pos = lin
		_bobber.position = _bobber_pos
	elif current_state == State.WAITING:
		var wh: float = float(_wave_fn.call(_bobber_pos.x, _bobber_pos.z, elapsed))
		_bobber_pos.y = wh + 0.02 - sin(_wait_bob_impulse * PI) * 0.14
		_bobber.position = _bobber_pos
		_wait_timer -= delta
		if _wait_timer <= 0.0:
			current_state = State.BITE
			_bite_timer = 1.85
			_bite_marker.visible = true
			if _sfx_big_splash != null:
				_sfx_big_splash.play()
			emit_signal("state_changed", "BITE")
	elif current_state == State.BITE:
		var wh: float = float(_wave_fn.call(_bobber_pos.x, _bobber_pos.z, elapsed))
		_bobber_pos.y = wh - 0.14 + sin(elapsed * 26.0) * 0.05
		_bobber.position = _bobber_pos
		_bite_marker.rotation.y += delta * 4.5
		_bite_timer -= delta
		if _bite_timer <= 0.0:
			cancel_fishing()
	elif current_state == State.BATTLE:
		var wh: float = float(_wave_fn.call(_bobber_pos.x, _bobber_pos.z, elapsed))
		var thrash_k: float = 0.20 if voltaic_stun_timer > 0.0 else 1.0
		_bobber_pos.x = _cast_target.x + sin(elapsed * 5.2) * (1.35 * thrash_k)
		_bobber_pos.z = _cast_target.z + cos(elapsed * 3.8) * (1.15 * thrash_k)
		_bobber_pos.y = wh - 0.06
		_bobber.position = _bobber_pos

		var rod: Dictionary = get_equipped_rod()
		var lure: Dictionary = get_equipped_lure()
		var reel_mult: float = float(rod.get("reel_mult", 1.0))
		var ten_mult: float = float(rod.get("tension_mult", 1.0))
		if str(lure.get("trait", "")) == "CALM_CAUTIOUS":
			ten_mult *= 0.78
		var sp_pow: float = float(hooked_species.get("power", 1.0))

		if reel_hold:
			battle_sinc = minf(100.0, battle_sinc + delta * 15.5 * reel_mult)
			var t_gain: float = 17.0 * sp_pow * ten_mult * (0.25 if voltaic_stun_timer > 0.0 else 1.0)
			battle_tension = minf(100.0, battle_tension + delta * t_gain)
			if battle_tension >= 100.0:
				emit_signal("battle_feedback", "A linha arrebentou sob tensão máxima!")
				cancel_fishing()
				return
			if battle_sinc >= 100.0:
				_advance_battle_round()
				return
		else:
			battle_sinc = maxf(0.0, battle_sinc - delta * 5.2)
			battle_tension = maxf(6.0, battle_tension - delta * 22.0)

		battle_timer -= delta
		if battle_timer <= 0.0:
			emit_signal("battle_feedback", "O peixe escapou!")
			cancel_fishing()

	_update_fishing_line(rod_tip_world, elapsed)
	_update_fish_ai(delta, elapsed)

func _update_fishing_line(rod_tip_world: Vector3, elapsed: float) -> void:
	if not _line_mesh_inst.visible:
		return
	var shocked: bool = current_state == State.BATTLE and voltaic_stun_timer > 0.0
	if _line_mat != null:
		if shocked:
			_line_mat.albedo_color = Color(0.35, 0.98, 1.0, 0.98)
		elif current_state == State.BATTLE and battle_tension > 72.0:
			_line_mat.albedo_color = Color(1.0, 0.36, 0.28, 0.95)
		else:
			_line_mat.albedo_color = Color(0.95, 0.95, 0.92, 0.90)

	_line_imm.clear_surfaces()
	_line_imm.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	var steps: int = 12 if shocked else 8
	for i in range(steps + 1):
		var u: float = float(i) / float(steps)
		var p: Vector3 = rod_tip_world.lerp(_bobber_pos, u)
		var sag: float = sin(u * PI) * (0.28 if current_state == State.WAITING else 0.08)
		p.y -= sag
		if shocked and i > 0 and i < steps:
			p.x += sin(elapsed * 42.0 + float(i) * 2.7) * 0.09
			p.y += cos(elapsed * 37.0 + float(i) * 3.1) * 0.08
		_line_imm.surface_add_vertex(p)
	_line_imm.surface_end()

func _find_best_fish_for_cast(target: Vector3) -> int:
	var best_idx: int = 0
	var best_score: float = -99999.0
	var lure: Dictionary = get_equipped_lure()
	var min_y: float = float(lure.get("min_y", -1.0))
	var max_y: float = float(lure.get("max_y", 0.05))
	var trait_kind: String = str(lure.get("trait", ""))
	var is_night: bool = (_phase_idx == 3)

	for i in range(_fish_agents.size()):
		var ag: Dictionary = _fish_agents[i]
		var sp: Dictionary = ag["species"]
		if bool(sp.get("golem_only", false)) and not _golem_awake:
			continue
		var d: float = (ag["pos"] as Vector3).distance_to(target)
		var sc: float = -d
		var sp_y: float = float(sp.get("y", -0.8))
		if sp_y >= min_y - 0.55 and sp_y <= max_y + 0.35:
			sc += 4.8
		var sp_time: String = str(sp.get("time", "BOTH"))
		if (is_night and sp_time == "NIGHT") or (not is_night and sp_time == "DAY"):
			sc += 2.2
		if _weather_idx == 2 and str(sp.get("type", "")) in ["ÚNICO", "LENDÁRIO"]:
			sc += 3.2
		if trait_kind == "DEEP_VIBRATION" and str(sp.get("type", "")) in ["ÚNICO", "LENDÁRIO"]:
			sc += 2.6
		elif trait_kind == "TRIGGER_PREDATOR" and str(sp.get("type", "")) == "COMUM":
			sc += 1.6
		if sc > best_score:
			best_score = sc
			best_idx = i
	return best_idx

func _start_battle() -> void:
	current_state = State.BATTLE
	_bite_marker.visible = false
	battle_sinc = 20.0
	battle_tension = 20.0
	battle_timer = 16.0
	if _attracted_fish_idx >= 0 and _attracted_fish_idx < _fish_agents.size():
		var ag: Dictionary = _fish_agents[_attracted_fish_idx]
		hooked_species = ag["species"]
	else:
		hooked_species = _all_species[0]
	var order: Array = hooked_species.get("tech_order", ["TWITCHING"])
	battle_total_rounds = maxi(1, order.size())
	battle_round_idx = 1
	battle_round_tech = str(order[0])
	var keys: Array = hooked_species.get("keys", ["W", "D"])
	battle_prompt = str(keys[0])
	emit_signal("state_changed", "BATTLE")

func _finish_catch() -> void:
	var sp: Dictionary = hooked_species
	var sid: String = str(sp.get("id", "trout"))
	var sname: String = str(sp.get("name", "Truta Cobre-Íris"))
	var stype: String = str(sp.get("type", "COMUM"))
	var min_c: int = int(sp.get("min_cm", 25))
	var max_c: int = int(sp.get("max_cm", 52))
	var len_cm: int = randi_range(min_c, max_c)
	var ratio: float = float(len_cm - min_c) / maxf(1.0, float(max_c - min_c))
	var wt_kg: float = snappedf(lerpf(float(sp.get("min_kg", 0.4)), float(sp.get("max_kg", 2.1)), ratio), 0.01)
	var val: int = int(sp.get("val", 45)) + int(ratio * float(sp.get("val", 45)) * 0.45)

	var prev_rec: int = int(record_cm.get(sname, 0))
	var is_rec: bool = len_cm > prev_rec
	if is_rec:
		record_cm[sname] = len_cm
		records[sname] = len_cm
	caught_bag.append({
		"id": sid,
		"name": sname,
		"type": stype,
		"length_cm": len_cm,
		"weight_kg": wt_kg,
		"value": val
	})
	if _sfx_chime != null:
		_sfx_chime.pitch_scale = 1.0
		_sfx_chime.play()
	if _sfx_bucket != null:
		_sfx_bucket.play()
	cancel_fishing()
	emit_signal("fish_caught", sname, len_cm, val, is_rec)

func sell_all_bag() -> Dictionary:
	var count: int = caught_bag.size()
	var total: int = 0
	for item in caught_bag:
		var it: Dictionary = item
		total += int(it.get("value", 0))
	coins += total
	caught_bag.clear()
	return {"count": count, "total": total}

func get_sonar_snapshot(origin_pos: Vector3) -> Dictionary:
	var lure: Dictionary = get_equipped_lure()
	var min_y: float = float(lure.get("min_y", -1.0))
	var max_y: float = float(lure.get("max_y", 0.05))
	var blips: Array[Dictionary] = []

	for ag in _fish_agents:
		var sp: Dictionary = ag["species"]
		if bool(sp.get("golem_only", false)) and not _golem_awake:
			continue
		var p: Vector3 = ag["pos"]
		var d: float = Vector2(p.x - origin_pos.x, p.z - origin_pos.z).length()
		if d > 22.0:
			continue
		var fy: float = float(sp.get("y", p.y))
		var in_zone: bool = fy >= min_y - 0.35 and fy <= max_y + 0.20
		blips.append({
			"name": str(sp.get("name", "Peixe")),
			"type": str(sp.get("type", "COMUM")),
			"dist": d,
			"depth": absf(fy),
			"dx": p.x - origin_pos.x,
			"dz": p.z - origin_pos.z,
			"in_zone": in_zone
		})

	blips.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["dist"]) < float(b["dist"]))
	return {
		"enabled": sonar_enabled,
		"lure_name": str(lure.get("short", "Popper")),
		"lure_zone": str(lure.get("zone", "Superfície")),
		"blips": blips.slice(0, 6)
	}

func _update_fish_ai(delta: float, elapsed: float) -> void:
	for i in range(_fish_agents.size()):
		var ag: Dictionary = _fish_agents[i]
		var node: Node3D = ag["node"] as Node3D
		var tail: Node3D = ag["tail"] as Node3D
		var sp: Dictionary = ag["species"]
		if bool(sp.get("golem_only", false)) and not _golem_awake:
			node.visible = false
			continue
		node.visible = true

		var pos: Vector3 = ag["pos"]
		var home: Vector3 = ag["home"]
		var goal: Vector3 = Vector3(
			home.x + cos(elapsed * 0.42 + float(i) * 1.9) * 2.8,
			home.y + sin(elapsed * 1.1 + float(i)) * 0.08,
			home.z + sin(elapsed * 0.36 + float(i) * 2.3) * 2.8
		)
		var spd: float = float(ag["speed"])
		if i == _attracted_fish_idx and (current_state == State.WAITING or current_state == State.BITE or current_state == State.BATTLE):
			goal = Vector3(_bobber_pos.x, maxf(float(sp.get("y", -0.45)) * 0.55, -0.85), _bobber_pos.z)
			spd = 3.1 if current_state != State.BATTLE else (1.0 if voltaic_stun_timer > 0.0 else 5.2)

		var diff: Vector3 = goal - pos
		if diff.length() > 0.15:
			var dir: Vector3 = diff.normalized()
			pos += dir * spd * delta
			var target_yaw: float = atan2(dir.x, dir.z)
			ag["yaw"] = lerp_angle(float(ag["yaw"]), target_yaw, minf(1.0, delta * 5.0))
		ag["pos"] = pos
		node.position = pos
		node.rotation.y = float(ag["yaw"])
		var wag_spd: float = 2.0 if (i == _attracted_fish_idx and voltaic_stun_timer > 0.0) else (7.5 + spd * 2.0)
		tail.rotation.y = sin(elapsed * wag_spd + float(ag["phase"])) * 0.42
