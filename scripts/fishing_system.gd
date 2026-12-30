extends Node3D
class_name FishingSystem

signal fish_caught(species_name: String, length_cm: int, coins_earned: int, is_record: bool)
signal state_changed(state_name: String)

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
var battle_prompt: String = "W"
var battle_timer: float = 0.0
var hooked_species: Dictionary = {}

var coins: int = 120
var caught_bag: Array = [] # Array of {name, length_cm, value}
var records: Dictionary = {}

var _species_pool: Array = [
	{"id": "lambari", "name": "Lambari do Cânion", "value": 25, "min_cm": 14, "max_cm": 24, "keys": ["W", "A"], "color": Color(0.76, 0.82, 0.88), "scale": 0.72},
	{"id": "trout", "name": "Truta do Cânion", "value": 45, "min_cm": 32, "max_cm": 58, "keys": ["W", "D"], "color": Color(0.88, 0.56, 0.34), "scale": 1.0},
	{"id": "catfish", "name": "Bagre Ancestral", "value": 85, "min_cm": 56, "max_cm": 98, "keys": ["A", "S", "D"], "color": Color(0.32, 0.48, 0.56), "scale": 1.38},
	{"id": "perch", "name": "Perca Dourada", "value": 65, "min_cm": 28, "max_cm": 46, "keys": ["W", "A", "S"], "color": Color(0.92, 0.78, 0.28), "scale": 0.92},
]

var _toon_shader: Shader
var _wave_fn: Callable
var _terrain_fn: Callable

var _fish_agents: Array = []
var _bobber: Node3D
var _bobber_pos: Vector3 = Vector3.ZERO
var _cast_start: Vector3 = Vector3.ZERO
var _cast_target: Vector3 = Vector3.ZERO
var _cast_t: float = 0.0

var _aim_ring: MeshInstance3D
var _aim_pos: Vector3 = Vector3(-4.0, 0.11, 2.0)
var _aim_valid: bool = false

var _line_mesh_inst: MeshInstance3D
var _line_imm: ImmediateMesh
var _bite_marker: MeshInstance3D

var _sfx_small_splash: AudioStreamPlayer
var _sfx_big_splash: AudioStreamPlayer
var _sfx_chime: AudioStreamPlayer
var _sfx_bucket: AudioStreamPlayer

var _wait_timer: float = 0.0
var _bite_timer: float = 0.0
var _attracted_fish_idx: int = -1

func setup(toon_shader: Shader, wave_fn: Callable, terrain_fn: Callable, small_splash: AudioStream, big_splash: AudioStream, chime: AudioStream, bucket: AudioStream) -> void:
	_toon_shader = toon_shader
	_wave_fn = wave_fn
	_terrain_fn = terrain_fn

	_sfx_small_splash = _make_sfx(small_splash, -8.0)
	_sfx_big_splash = _make_sfx(big_splash, -5.0)
	_sfx_chime = _make_sfx(chime, -7.0)
	_sfx_bucket = _make_sfx(bucket, -7.0)

	_build_aim_ring()
	_build_bobber()
	_build_fishing_line()
	_spawn_swimming_fish()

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
	m.set_shader_parameter("hatch_strength", 0.18)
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
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.98, 0.84, 0.36, 0.85)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_aim_ring.material_override = mat
	_aim_ring.visible = false
	add_child(_aim_ring)

func _build_bobber() -> void:
	_bobber = Node3D.new()
	_bobber.visible = false
	add_child(_bobber)

	var top_m: SphereMesh = SphereMesh.new()
	top_m.radius = 0.11
	top_m.height = 0.22
	var top_mi: MeshInstance3D = MeshInstance3D.new()
	top_mi.mesh = top_m
	top_mi.material_override = _make_mat(Color(0.92, 0.24, 0.18), 0.15)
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

	# Yellow exclamation cone above bobber when biting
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
	var lmat: StandardMaterial3D = StandardMaterial3D.new()
	lmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lmat.albedo_color = Color(0.95, 0.95, 0.92, 0.88)
	_line_mesh_inst.material_override = lmat
	_line_mesh_inst.visible = false
	add_child(_line_mesh_inst)

func _spawn_swimming_fish() -> void:
	var spawn_coords: Array = [
		Vector3(-4.6, -0.45, 1.5),
		Vector3(-7.4, -0.65, -2.5),
		Vector3(-10.2, -0.78, 3.8),
		Vector3(-5.8, -0.52, 7.2),
		Vector3(-12.5, -0.82, -5.0),
		Vector3(-17.0, -0.88, 3.5),
		Vector3(-14.5, -0.75, -10.2),
		Vector3(-8.8, -0.68, 12.0),
		Vector3(-21.5, -0.92, -6.5),
	]
	for i in range(spawn_coords.size()):
		var sp: Dictionary = _species_pool[i % _species_pool.size()]
		var sc: float = float(sp["scale"])
		var root: Node3D = Node3D.new()
		root.position = spawn_coords[i]
		add_child(root)

		var fish_mat: ShaderMaterial = _make_mat(sp["color"])
		var belly_mat: ShaderMaterial = _make_mat(Color(0.92, 0.88, 0.76))

		var body_m: SphereMesh = SphereMesh.new()
		body_m.radius = 0.24 * sc
		body_m.height = 0.86 * sc
		var body_mi: MeshInstance3D = MeshInstance3D.new()
		body_mi.mesh = body_m
		body_mi.material_override = fish_mat
		body_mi.rotation.x = PI * 0.5
		body_mi.scale = Vector3(0.75, 1.0, 1.15)
		root.add_child(body_mi)

		var dorsal_m: PrismMesh = PrismMesh.new()
		dorsal_m.size = Vector3(0.05 * sc, 0.26 * sc, 0.34 * sc)
		var dorsal_mi: MeshInstance3D = MeshInstance3D.new()
		dorsal_mi.mesh = dorsal_m
		dorsal_mi.material_override = belly_mat
		dorsal_mi.position = Vector3(0.0, 0.22 * sc, -0.02 * sc)
		root.add_child(dorsal_mi)

		var tail_pivot: Node3D = Node3D.new()
		tail_pivot.position = Vector3(0.0, 0.0, -0.38 * sc)
		root.add_child(tail_pivot)
		var tail_m: PrismMesh = PrismMesh.new()
		tail_m.size = Vector3(0.05 * sc, 0.36 * sc, 0.28 * sc)
		var tail_mi: MeshInstance3D = MeshInstance3D.new()
		tail_mi.mesh = tail_m
		tail_mi.material_override = fish_mat
		tail_mi.position = Vector3(0.0, 0.0, -0.14 * sc)
		tail_mi.rotation.x = -PI * 0.5
		tail_pivot.add_child(tail_mi)

		var home_p: Vector3 = spawn_coords[i]
		_fish_agents.append({
			"node": root,
			"tail": tail_pivot,
			"species": sp,
			"home": home_p,
			"pos": home_p,
			"yaw": float(i) * 1.4,
			"phase": float(i) * 1.7,
			"speed": 1.35 + float(i % 3) * 0.25,
		})

func cancel_fishing() -> void:
	current_state = State.IDLE
	_bobber.visible = false
	_bite_marker.visible = false
	_aim_ring.visible = false
	_line_mesh_inst.visible = false
	_attracted_fish_idx = -1
	charge_power = 0.0
	emit_signal("state_changed", "IDLE")

func update_aim(cam: Camera3D, mouse_pos: Vector2, caster_pos: Vector3, rod_equipped: bool) -> void:
	if not rod_equipped or current_state != State.IDLE and current_state != State.CHARGING:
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

	_aim_valid = dist >= 2.2 and dist <= 20.5 and th < -0.18 and hit.x > -31.5 and hit.x < 3.0 and absf(hit.z) < 20.5
	_aim_pos = Vector3(hit.x, 0.12, hit.z)
	_aim_ring.visible = _aim_valid
	if _aim_valid:
		_aim_ring.position = _aim_pos
		var pulse: float = 1.0 + sin(Time.get_ticks_msec() * 0.006) * 0.08
		_aim_ring.scale = Vector3(pulse, 1.0, pulse)

func is_aim_valid() -> bool:
	return _aim_valid

func get_aim_pos() -> Vector3:
	return _aim_pos

func get_species_catalog() -> Array:
	return _species_pool

func handle_action_press(rod_tip_world: Vector3) -> bool:
	# Returns true if action consumed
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

func send_battle_input(key_name: String) -> void:
	if current_state != State.BATTLE:
		return
	if key_name == battle_prompt:
		battle_sinc = minf(100.0, battle_sinc + 28.0)
		var keys: Array = hooked_species.get("keys", ["W", "A", "S", "D"])
		battle_prompt = str(keys[randi() % keys.size()])
		if _sfx_small_splash != null:
			_sfx_small_splash.play()
		if battle_sinc >= 100.0:
			_finish_catch()

func update_system(delta: float, elapsed: float, rod_tip_world: Vector3, rod_equipped: bool, reel_hold: bool) -> void:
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
			_wait_timer = randf_range(2.2, 4.8)
			_attracted_fish_idx = _find_nearest_fish(_bobber_pos)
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
		_bobber_pos.y = wh + 0.02
		_bobber.position = _bobber_pos
		_wait_timer -= delta
		if _wait_timer <= 0.0:
			current_state = State.BITE
			_bite_timer = 1.75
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
		_bobber_pos.x = _cast_target.x + sin(elapsed * 5.2) * 1.35
		_bobber_pos.z = _cast_target.z + cos(elapsed * 3.8) * 1.15
		_bobber_pos.y = wh - 0.06
		_bobber.position = _bobber_pos
		if reel_hold:
			battle_sinc = minf(100.0, battle_sinc + delta * 14.0)
			if battle_sinc >= 100.0:
				_finish_catch()
				return
		else:
			battle_sinc = maxf(0.0, battle_sinc - delta * 6.5)
		battle_timer -= delta
		if battle_timer <= 0.0:
			cancel_fishing()

	_update_fishing_line(rod_tip_world)
	_update_fish_ai(delta, elapsed)

func _update_fishing_line(rod_tip_world: Vector3) -> void:
	if not _line_mesh_inst.visible:
		return
	_line_imm.clear_surfaces()
	_line_imm.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	var steps: int = 8
	for i in range(steps + 1):
		var u: float = float(i) / float(steps)
		var p: Vector3 = rod_tip_world.lerp(_bobber_pos, u)
		var sag: float = sin(u * PI) * (0.28 if current_state == State.WAITING else 0.08)
		p.y -= sag
		_line_imm.surface_add_vertex(p)
	_line_imm.surface_end()

func _find_nearest_fish(target: Vector3) -> int:
	var best_idx: int = 0
	var best_d: float = 99999.0
	for i in range(_fish_agents.size()):
		var ag: Dictionary = _fish_agents[i]
		var d: float = (ag["pos"] as Vector3).distance_to(target)
		if d < best_d:
			best_d = d
			best_idx = i
	return best_idx

func _start_battle() -> void:
	current_state = State.BATTLE
	_bite_marker.visible = false
	battle_sinc = 22.0
	battle_timer = 14.0
	if _attracted_fish_idx >= 0 and _attracted_fish_idx < _fish_agents.size():
		var ag: Dictionary = _fish_agents[_attracted_fish_idx]
		hooked_species = ag["species"]
	else:
		hooked_species = _species_pool[0]
	var keys: Array = hooked_species.get("keys", ["W", "D"])
	battle_prompt = str(keys[0])
	emit_signal("state_changed", "BATTLE")

func _finish_catch() -> void:
	var sp: Dictionary = hooked_species
	var sname: String = str(sp.get("name", "Truta do Cânion"))
	var min_c: int = int(sp.get("min_cm", 30))
	var max_c: int = int(sp.get("max_cm", 60))
	var len_cm: int = randi_range(min_c, max_c)
	var val: int = int(sp.get("value", 45)) + int((len_cm - min_c) * 0.6)
	var prev_rec: int = int(records.get(sname, 0))
	var is_rec: bool = len_cm > prev_rec
	if is_rec:
		records[sname] = len_cm
	caught_bag.append({"name": sname, "length_cm": len_cm, "value": val})
	if _sfx_chime != null:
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

func _update_fish_ai(delta: float, elapsed: float) -> void:
	for i in range(_fish_agents.size()):
		var ag: Dictionary = _fish_agents[i]
		var node: Node3D = ag["node"] as Node3D
		var tail: Node3D = ag["tail"] as Node3D
		var pos: Vector3 = ag["pos"]
		var home: Vector3 = ag["home"]
		var goal: Vector3 = Vector3(
			home.x + cos(elapsed * 0.42 + float(i) * 1.9) * 2.8,
			home.y + sin(elapsed * 1.1 + float(i)) * 0.08,
			home.z + sin(elapsed * 0.36 + float(i) * 2.3) * 2.8
		)
		var spd: float = float(ag["speed"])
		if i == _attracted_fish_idx and (current_state == State.WAITING or current_state == State.BITE or current_state == State.BATTLE):
			goal = Vector3(_bobber_pos.x, -0.32, _bobber_pos.z)
			spd = 2.9 if current_state != State.BATTLE else 5.2

		var diff: Vector3 = goal - pos
		if diff.length() > 0.15:
			var dir: Vector3 = diff.normalized()
			pos += dir * spd * delta
			var target_yaw: float = atan2(dir.x, dir.z)
			ag["yaw"] = lerp_angle(float(ag["yaw"]), target_yaw, minf(1.0, delta * 5.0))
		ag["pos"] = pos
		node.position = pos
		node.rotation.y = float(ag["yaw"])
		tail.rotation.y = sin(elapsed * (7.5 + spd * 2.0) + float(ag["phase"])) * 0.42
