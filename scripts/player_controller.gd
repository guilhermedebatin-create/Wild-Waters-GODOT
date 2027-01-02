extends Node3D
class_name PlayerController

const Layout := preload("res://scripts/world_layout.gd")

signal step_sfx_requested(on_wood: bool)

const PlayerModel := preload("res://scripts/player_model.gd")
const FlexibleRod := preload("res://scripts/flexible_rod.gd")
const PoseProfile := preload("res://scripts/fishing/fishing_pose_profile.gd")
@export_group("Animação do pescador")
@export var pose_profile: PoseProfile = preload("res://data/animacao/pesca_padrao.tres")

var pos: Vector3 = Vector3(4.3, 1.32, 3.5)
var yaw: float = -PI * 0.5
@export var walk_speed: float = 5.4
@export var sprint_speed: float = 8.0
@export var acceleration: float = 28.0
@export var braking: float = 38.0
@export var turn_response: float = 12.0

var is_on_boat := false
var is_fishing_equipped := false
var rod_cast_anim := 0.0
var is_reeling_anim := false
var rod_tilt := 0.0
var rod_pitch := 0.0
var rod_pivot: Node3D
var rod_tip: Marker3D
var _flexible_rod: FlexibleRod
var landing_progress := 0.
func prepare_landing(point: Vector3, progress: float) -> void:
	landing_progress = progress
	_model.landing_point = point

var _fishing_load := 0.0
var _rod_kick := Vector2.ZERO
var _catch_size := 0.5
var _model: PlayerModel
var _fishing: FishingSystem
var _rod_paint: ShaderMaterial
var _rod_scene: PackedScene
var _cast_load := 0.0

var _velocity := Vector3.ZERO
var _stride_phase := 0.0
var _step_distance := 0.0
var _visual_time := 0.0
var _fishing_lean := 0.0
var _reel_motion := 0.0
var _reel_phase := 0.0
var _aim_active := false
var _aim_yaw := 0.0
var _cast_charge_pose := 0.0
var _release_progress := 0.0
var _release_rod_pitch := 0.0
var _release_body_charge := 0.0
var _catch_pose_left := 0.0
var _catch_pose_duration := 1.05
var _hook_pose_left := 0.0
var _interaction_left := 0.0
var _view_yaw := 0.0
var _fishing_state: int = 0
var _terrain_fn: Callable
var _pier_node: Node3D
var _colliders: Array = []
enum BoatMode { NAVIGATE, RISING, GRABBING, FISHING, STOWING, SITTING }
var boat_mode := BoatMode.NAVIGATE
var _fight_lift := 0.
var _held_rod_rotation := Vector3.ZERO
var _pump := 0.
var _surge := 0.
var _fish_pulse := 0.0
var _fish_side := 0.0
var _pull_impact := 0.0
var _boat_turbo := false

func set_pull_pose(pull) -> void:
	_pump = pull.lift if pull != null else 0.
	_surge = pull.surge if pull != null else 0.
	_pull_impact = pull.impact if pull != null else 0.

var _boat_phase_time := 0.0
var _locomotion_pose := "walk"
var _interaction_pose := "greeting"

func boat_fishing_locked() -> bool:
	return is_on_boat and (boat_mode != BoatMode.NAVIGATE or is_fishing_equipped)

func can_cast_from_boat() -> bool:
	return not is_on_boat or boat_mode == BoatMode.FISHING

func request_rod_toggle() -> void:
	if not is_on_boat:
		set_rod_equipped(not is_fishing_equipped)
		return
	if boat_mode == BoatMode.NAVIGATE:
		boat_mode = BoatMode.RISING
	elif boat_mode == BoatMode.FISHING:
		boat_mode = BoatMode.STOWING
	else:
		return
	_boat_phase_time = 0.0

func request_boat_drive() -> bool:
	if not is_on_boat or boat_mode != BoatMode.FISHING:
		return false
	boat_mode = BoatMode.STOWING
	_boat_phase_time = 0.0
	return true

func _advance_boat_pose(delta: float) -> void:
	if not is_on_boat:
		return
	_boat_phase_time += delta
	match boat_mode:
		BoatMode.RISING:
			if _boat_phase_time >= pose_profile.levantar_segundos:
				boat_mode = BoatMode.GRABBING
				_boat_phase_time = 0.0
				set_rod_equipped(true)
		BoatMode.GRABBING:
			if _boat_phase_time >= pose_profile.sacar_guardar_segundos:
				boat_mode = BoatMode.FISHING
				_boat_phase_time = 0.0
		BoatMode.STOWING:
			if _boat_phase_time >= pose_profile.sacar_guardar_segundos:
				set_rod_equipped(false)
				boat_mode = BoatMode.SITTING
				_boat_phase_time = 0.0
		BoatMode.SITTING:
			if _boat_phase_time >= pose_profile.sentar_segundos:
				boat_mode = BoatMode.NAVIGATE
				_boat_phase_time = 0.0

func setup(terrain_fn: Callable, _toon_shader: Shader) -> void:
	_terrain_fn = terrain_fn
	_build_visual()
	pos.y = float(_terrain_fn.call(pos.x, pos.z))
	position = pos
	rotation.y = yaw

func set_pier_node(pier_node: Node3D) -> void:
	_pier_node = pier_node

func set_colliders(cols: Array) -> void:
	_colliders = cols

func set_rod_equipped(equipped: bool) -> void:
	is_fishing_equipped = equipped
	if not equipped and _flexible_rod:
		_stow_rod()

func bind_fishing(fishing: FishingSystem, paint: ShaderMaterial) -> void:
	_fishing = fishing
	_rod_paint = paint
	_fishing.rod_changed.connect(equip_rod)
	_fishing.line_retrieved.connect(_turn_crank)
	_flexible_rod.apply_watercolor(paint)
	equip_rod(_fishing.get_equipped_rod().prefab)

func equip_rod(prefab: PackedScene) -> void:
	if _rod_scene == prefab: return
	_rod_scene = prefab
	if _flexible_rod:
		_flexible_rod.free()
	_flexible_rod = prefab.instantiate() as FlexibleRod
	_flexible_rod.auto_update = false
	# O personagem olha para +Z. Ambos os prefabs usam -Z.
	_flexible_rod.rotation.y = PI
	rod_pivot.add_child(_flexible_rod)
	if _rod_paint: _flexible_rod.apply_watercolor(_rod_paint)
	rod_tip = _flexible_rod.tip
	_reel_phase = 0.0
	if not is_fishing_equipped: _stow_rod()

func _turn_crank(meters: float) -> void:
	# 2,35 m/s é a velocidade básica de recolhimento. Inclui molinete, pressão e câmera lenta.
	_reel_phase = fposmod(_reel_phase + meters * _flexible_rod.reel_speed / 2.35, TAU)

func _stow_rod() -> void:
	rod_pivot.transform = _stowed_rod_transform()
	_flexible_rod.set_fishing_state(Vector3.ZERO, 0.0, false, false)
	_flexible_rod.reset_bend()

func _stowed_rod_transform() -> Transform3D:
	return Transform3D(
		Basis(Quaternion(Vector3.BACK, Vector3(0.48, 0.88, 0.0).normalized())),
		Vector3(-0.22, 0.77 - (0.21 if is_on_boat else 0.0), -0.30)
	)

func set_view_yaw(camera_yaw: float) -> void:
	_view_yaw = camera_yaw

func set_fishing_state(state: int) -> void:
	if state == FishingSystem.State.CAST_WINDUP and _fishing_state != state:
		_release_progress = 0.04 + _cast_charge_pose * 0.30
		_release_rod_pitch = _charging_rod_pitch()
		_release_body_charge = _normalized_cast_charge()
	if state == FishingSystem.State.BATTLE and _fishing_state != state:
		_hook_pose_left = pose_profile.duracao_fisgada
	_fishing_state = state

func _cast_pose_progress() -> float:
	if _fishing == null:
		return lerpf(_release_progress, 1.0, 1.0 - rod_cast_anim)
	if _fishing_state == FishingSystem.State.CAST_WINDUP:
		return lerpf(_release_progress, pose_profile.ponto_soltura, pow(_fishing.get_cast_pose_phase(), pose_profile.aceleracao_preparo))
	if _fishing_state == FishingSystem.State.CAST_FLIGHT:
		return lerpf(pose_profile.ponto_soltura, 1.0, pow(_fishing.get_cast_pose_phase(), pose_profile.resposta_seguimento))
	return 0.0

func _cast_release_whip() -> float:
	if _fishing == null:
		return 0.0
	if _fishing_state == FishingSystem.State.CAST_WINDUP:
		return smoothstep(pose_profile.inicio_chicote, 1.0, _fishing.get_cast_pose_phase())
	if _fishing_state == FishingSystem.State.CAST_FLIGHT:
		return exp(-pose_profile.retorno_chicote * _fishing.get_cast_pose_phase())
	return 0.0

func _normalized_cast_charge() -> float:
	return clampf((_cast_charge_pose - 0.05) / 0.95, 0.0, 1.0)

func _charging_rod_pitch() -> float:
	return deg_to_rad(lerpf(pose_profile.angulo_inicio, pose_profile.angulo_recuo, _normalized_cast_charge()))

func _cast_rod_pitch() -> float:
	if _fishing_state == FishingSystem.State.CHARGING:
		return _charging_rod_pitch()
	if _fishing_state == FishingSystem.State.CAST_WINDUP and _fishing != null:
		var phase := pow(_fishing.get_cast_pose_phase(), pose_profile.aceleracao_preparo)
		return lerpf(_release_rod_pitch, deg_to_rad(pose_profile.angulo_soltura), phase)
	if _fishing_state == FishingSystem.State.CAST_FLIGHT and _fishing != null:
		var phase := pow(_fishing.get_cast_pose_phase(), pose_profile.resposta_seguimento)
		return lerpf(deg_to_rad(pose_profile.angulo_soltura), deg_to_rad(pose_profile.angulo_recuperacao), phase) + sin(PI * phase) * pose_profile.seguimento_arremesso
	return -.47

func apply_rod_impulse(lift: float, side: float) -> void:
	_rod_kick = Vector2(lift, side)

func set_fishing_load(tension: float) -> void:
	_fishing_load = clampf(tension, 0.0, 1.0)

func play_interaction(action: String = "") -> void:
	_interaction_pose = "pickup" if action in ["FRAGMENT", "COLLECT", "PICKUP"] else "greeting"
	_interaction_left = 0.9

func play_catch_reveal(duration: float = 1.05, size_ratio: float = 0.5) -> void:
	_catch_size = size_ratio
	_catch_pose_duration = duration
	_catch_pose_left = duration

func stop_catch_reveal() -> void:
	_catch_pose_left = 0.0
	_catch_size = 0.5

func _build_visual() -> void:
	_model = PlayerModel.new()
	_model.name = "PlayerModel"
	_model.pose_profile = pose_profile
	add_child(_model)
	_model.pose_updated.connect(_sync_rod_to_hand)

	var shadow := MeshInstance3D.new()
	shadow.name = "GroundShadow"
	var disc := CylinderMesh.new()
	disc.top_radius = 0.31
	disc.bottom_radius = 0.31
	disc.height = 0.008
	disc.radial_segments = 24
	shadow.mesh = disc
	shadow.scale.z = 0.72
	shadow.position.y = 0.018
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var shade := StandardMaterial3D.new()
	shade.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shade.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shade.albedo_color = Color(0.10, 0.07, 0.13, 0.28)
	shadow.material_override = shade
	add_child(shadow)

	# Keep a world-space rod tip for the existing fishing and line systems.
	rod_pivot = Node3D.new()
	rod_pivot.name = "RodPivot"
	rod_pivot.position = Vector3(0.23, 1.03, 0.13)
	add_child(rod_pivot)
	equip_rod(FilgaiaCatalog.ARTESANAL)

func update_fishing_aim(target: Vector3, visible: bool, state: int, charge: float, delta: float) -> void:
	var track := is_fishing_equipped and visible
	var hold_heading := is_fishing_equipped and state != FishingSystem.State.IDLE
	if track and not _aim_active:
		_aim_yaw = rotation.y
	if track:
		var direction := target - pos
		if Vector2(direction.x, direction.z).length_squared() > 0.01:
			_aim_yaw = rotate_toward(_aim_yaw, atan2(direction.x, direction.z), turn_response * delta)
	_aim_active = track or (hold_heading and _aim_active)
	if _aim_active:
		yaw = _aim_yaw
		rotation.y = yaw
	var desired_charge := charge if state == FishingSystem.State.CHARGING else 0.0
	_cast_charge_pose = lerpf(_cast_charge_pose, desired_charge, 1.0 - exp(-pose_profile.resposta_carga * delta))
	# O corpo usa a carga capturada na soltura; não acompanha o decaimento do medidor.

func _sync_rod_to_hand(delta: float) -> void:
	if is_fishing_equipped and _model != null and rod_pivot != null:
		if _model._state in ["grab_rod", "stow_rod"]:
			rod_pivot.rotation = _held_rod_rotation
		_flexible_rod.set_crank_angle(_reel_phase)
		var grip_weight := _model.rod_grip_weight()
		if grip_weight > 0.0:
			var offset := _flexible_rod.support_point() - rod_pivot.global_position
			rod_pivot.global_position = _model.hold_rod(rod_pivot.global_basis.z, offset, grip_weight)
		else:
			rod_pivot.global_position = _model.get_rod_grip_world()
		if _model._state in ["grab_rod", "stow_rod"]:
			var stowed := global_transform * _stowed_rod_transform()
			rod_pivot.global_transform = stowed.interpolate_with(rod_pivot.global_transform, grip_weight)
		if _fishing:
			_fishing.present_rod(_flexible_rod, delta, _cast_load)
		else:
			_flexible_rod.set_fishing_state(Vector3.ZERO, _fishing_load + _cast_load, false, false)
			_flexible_rod.update_rod(delta)

func _pier_local_xz(x: float, z: float) -> Vector2:
	if _pier_node != null and is_instance_valid(_pier_node):
		var lp: Vector3 = _pier_node.to_local(Vector3(x, _pier_node.global_position.y, z))
		return Vector2(lp.x, lp.z)
	return Vector2(x, z - 3.5)

func _is_on_pier(x: float, z: float) -> bool:
	var lp: Vector2 = _pier_local_xz(x, z)
	return ArtisanalPier.walkable(lp)

func _surface_height_at(x: float, z: float) -> float:
	if _is_on_pier(x, z):
		var lp: Vector2 = _pier_local_xz(x, z)
		var base_y: float = _pier_node.global_position.y if (_pier_node != null and is_instance_valid(_pier_node)) else 0.0
		var deck_y: float = base_y + 0.60
		if lp.x <= ArtisanalPier.RAMP.position.x:
			return deck_y
		var ramp_t: float = clampf((lp.x - ArtisanalPier.RAMP.position.x) / ArtisanalPier.RAMP.size.x, 0.0, 1.0)
		var shore_pt: Vector3 = Vector3(5.5, base_y, lp.y)
		if _pier_node != null and is_instance_valid(_pier_node):
			shore_pt = _pier_node.to_global(shore_pt)
		else:
			shore_pt.z += 3.5
		var end_h: float = float(_terrain_fn.call(shore_pt.x, shore_pt.z))
		return maxf(lerpf(deck_y, end_h, ramp_t), float(_terrain_fn.call(x, z)))
	return float(_terrain_fn.call(x, z))

func _update_visual(delta: float, distance: float, sprinting: bool) -> void:
	_advance_boat_pose(delta)
	_visual_time += delta
	_interaction_left = maxf(0.0, _interaction_left - delta)
	_catch_pose_left = maxf(0.0, _catch_pose_left - delta)
	_hook_pose_left = maxf(0.0, _hook_pose_left - delta)
	_rod_kick *= exp(-pose_profile.decaimento_impulso * delta)
	var state := "idle"
	var strength := 0.0
	var fishing_battle := is_fishing_equipped and _fishing_state == FishingSystem.State.BATTLE
	var cast_active := is_fishing_equipped and (_fishing_state in [FishingSystem.State.CAST_WINDUP, FishingSystem.State.CAST_FLIGHT] if _fishing != null else rod_cast_anim > 0.0)
	var cast_progress := _cast_pose_progress() if cast_active else 0.0
	var hook_amount := sin(PI * _hook_pose_left / pose_profile.duracao_fisgada) if _hook_pose_left > 0.0 else 0.0
	var phase_progress := 0.0
	if is_on_boat and boat_mode in [BoatMode.RISING, BoatMode.SITTING, BoatMode.GRABBING, BoatMode.STOWING]:
		match boat_mode:
			BoatMode.RISING:
				state = "stand_up"
				phase_progress = clampf(_boat_phase_time / pose_profile.levantar_segundos, 0.0, 1.0)
			BoatMode.SITTING:
				state = "sit_down"
				phase_progress = 1.0 - clampf(_boat_phase_time / pose_profile.sentar_segundos, 0.0, 1.0)
			BoatMode.GRABBING, BoatMode.STOWING:
				state = "grab_rod" if boat_mode == BoatMode.GRABBING else "stow_rod"
				phase_progress = clampf(_boat_phase_time / pose_profile.sacar_guardar_segundos, 0.0, 1.0)
	elif _catch_pose_left > 0.0:
		state = "catch"
		strength = _catch_size
	elif cast_active:
		state = "cast"
		strength = sin(cast_progress * PI)
	elif _fishing_state == FishingSystem.State.LANDING:
		state = "land"
	elif fishing_battle:
		state = "fight"
		strength = _fishing_load
	elif is_fishing_equipped and _fishing_state == FishingSystem.State.CHARGING:
		state = "cast"
		strength = 0.6
	elif _interaction_left > 0.0:
		state = _interaction_pose
		strength = 0.6
	elif distance > 0.0001 and not is_on_boat:
		state = "run" if sprinting else _locomotion_pose
	elif is_fishing_equipped:
		state = "fishing_idle"
	elif is_on_boat:
		state = "sit"
	_fishing_lean = lerpf(_fishing_lean, rod_tilt if fishing_battle else 0.0, 1.0 - exp(-pose_profile.resposta_direcao * delta))
	var target_pulse := clampf(_surge + 0.35 * _pull_impact, 0.0, 1.0) if fishing_battle else 0.0
	_fish_pulse = lerpf(_fish_pulse, target_pulse, 1.0 - exp(-pose_profile.resposta_arrancada * delta))
	var target_side := 0.0
	if fishing_battle and _fishing != null and not _fishing.corrida.velocity.is_zero_approx():
		var swim: Vector2 = _fishing.corrida.velocity.normalized()
		target_side = clampf(Vector2(global_basis.x.x, global_basis.x.z).dot(swim) * _fishing.corrida.burst, -1.0, 1.0)
	_fish_side = lerpf(_fish_side, target_side, 1.0 - exp(-pose_profile.resposta_lateral_peixe * delta))
	var pose_lean := _fishing_lean + _rod_kick.y * 0.65
	if fishing_battle:
		pose_lean = clampf(pose_lean * (.92 + .18 * _fishing_load),-1.12,1.12)
	if not _fishing and fishing_battle and is_reeling_anim:
		_turn_crank(delta * 2.35)
	_reel_motion = lerpf(_reel_motion, 1.0 if fishing_battle and is_reeling_anim else 0.0, 1.0 - exp(-pose_profile.resposta_recolhimento * delta))
	if _model != null:
		var progress := cast_progress
		if _fishing_state == FishingSystem.State.CHARGING:
			progress = 0.04 + _cast_charge_pose * 0.30
		if state in ["stand_up", "sit_down", "grab_rod", "stow_rod"]:
			progress = phase_progress
		if state == "land": progress = landing_progress
		_model.pump = _pump
		_model.surge = _surge
		_model.winding = _reel_motion
		_model.fish_pulse = _fish_pulse
		_model.fish_side = _fish_side
		_model.hooking = hook_amount
		_model.cast_charge = 0.0
		_model.cast_arm_charge = 0.0
		_model.cast_followthrough = 0.0
		if state == "cast":
			if _fishing_state == FishingSystem.State.CHARGING:
				_model.cast_charge = _normalized_cast_charge()
				_model.cast_arm_charge = _model.cast_charge
			elif _fishing_state == FishingSystem.State.CAST_WINDUP and _fishing != null:
				var phase := _fishing.get_cast_pose_phase()
				_model.cast_charge = _release_body_charge * (1.0 - smoothstep(pose_profile.inicio_retorno_tronco, 1.0, phase))
				_model.cast_arm_charge = _release_body_charge * (1.0 - smoothstep(pose_profile.inicio_retorno_bracos, 1.0, phase))
				_model.cast_followthrough = smoothstep(pose_profile.inicio_impulso_corpo, 1.0, phase)
			elif _fishing_state == FishingSystem.State.CAST_FLIGHT and _fishing != null:
				_model.cast_followthrough = exp(-pose_profile.retorno_impulso_corpo * _fishing.get_cast_pose_phase())
		_model.bite_alert = 1.0 if _fishing != null and _fishing_state == FishingSystem.State.WAITING and _fishing.strike_active else 0.0
		_model.stance_offset = Vector3.ZERO
		if is_on_boat:
			_model.stance_offset = pose_profile.deslocamento_barco_turbo if _boat_turbo else pose_profile.deslocamento_barco_madeira
		elif _is_on_pier(pos.x, pos.z):
			_model.stance_offset = pose_profile.deslocamento_pier
		_model.update_pose(state, sprinting, is_on_boat, pose_lean, strength, _catch_pose_duration, progress, delta)
	if rod_pivot != null:
		rod_pivot.visible = _catch_pose_left <= 0.0
		if not is_fishing_equipped:
			rod_pivot.position.y = 0.56 if is_on_boat else 0.77
			rod_cast_anim = 0.0
			return
		var release_whip := _cast_release_whip() if cast_active else 0.0
		_cast_load = absf(_rod_kick.x) + (sin(cast_progress * PI) * pose_profile.elevacao_arremesso if cast_active else 0.0) + release_whip * pose_profile.chicote_arremesso + _cast_charge_pose * 0.08
		var brace := .14 + .20 * rod_pitch + .33*_fishing_load + .10*absf(_fishing_lean) + .38*_pump - .10*_surge + pose_profile.vara_arrancada * _fish_pulse
		_fight_lift = lerpf(_fight_lift, brace if fishing_battle else 0., 1. - exp(-pose_profile.resposta_elevacao * delta))
		if _fishing_state in [FishingSystem.State.CHARGING, FishingSystem.State.CAST_WINDUP, FishingSystem.State.CAST_FLIGHT]:
			rod_pivot.rotation.x = _cast_rod_pitch() - release_whip * pose_profile.chicote_arremesso
		else:
			rod_pivot.rotation.x = -.47 - _fight_lift + sin(_reel_phase) * .032 * _reel_motion + .095 * _reel_motion
		if _fishing_state == FishingSystem.State.LANDING:
			rod_pivot.rotation.x += 0.24 * smoothstep(0.,.5,landing_progress)
		rod_pivot.rotation.z = -_fishing_lean * .22
		rod_pivot.rotation.y = _model.rotation.y if _fishing_state == FishingSystem.State.LANDING else _fishing_lean * .57
		rod_pivot.rotation.x -= _rod_kick.x + pose_profile.impulso_fisgada_vara * hook_amount
		rod_pivot.rotation.y += _rod_kick.y
		if fishing_battle:
			rod_pivot.rotation.y += pose_profile.vara_lateral_peixe * _fish_side
		if _fishing_state == FishingSystem.State.WAITING:
			rod_pivot.rotation.x += sin(_visual_time * 2.3) * pose_profile.oscilacao_espera
			if _fishing != null and _fishing.strike_active:
				rod_pivot.rotation.x -= pose_profile.alerta_mordida
		_held_rod_rotation = rod_pivot.rotation
		# Reposiciona as mãos e a linha após a rotação final sem simular a flexão duas vezes.
		_sync_rod_to_hand(0.0)
	rod_cast_anim = maxf(0.0, rod_cast_anim - delta * 1.6)

func update_on_foot(delta: float, move_dir: Vector3, sprinting: bool, lock_movement: bool) -> void:
	if is_on_boat:
		return
	_boat_turbo = false
	var direction := Vector3(move_dir.x, 0.0, move_dir.z).limit_length(1.0)
	var desired := direction * (sprint_speed if sprinting else walk_speed)
	if lock_movement:
		_velocity = Vector3.ZERO
	else:
		var rate := braking if desired.length_squared() < 0.001 else acceleration
		_velocity = _velocity.move_toward(desired, rate * delta)

	var old_pos := pos
	var motion := _velocity * delta
	var steps := maxi(1, ceili(motion.length() / 0.15))
	var step := motion / float(steps)
	for i in range(steps):
		var candidate := pos + step
		if _can_stand_at(candidate.x, candidate.z):
			pos.x = candidate.x
			pos.z = candidate.z
		else:
			if _can_stand_at(pos.x + step.x, pos.z):
				pos.x += step.x
			else:
				_velocity.x = 0.0
			if _can_stand_at(pos.x, pos.z + step.z):
				pos.z += step.z
			else:
				_velocity.z = 0.0

	var displacement := Vector3(pos.x - old_pos.x, 0.0, pos.z - old_pos.z)
	var distance := displacement.length()
	_locomotion_pose = "walk"
	if distance > 0.0001:
		var facing := atan2(displacement.x, displacement.z)
		if get_viewport().get_camera_3d() != null and not sprinting:
			var camera_forward := Vector3(-sin(_view_yaw), 0.0, -cos(_view_yaw))
			var camera_right := Vector3(cos(_view_yaw), 0.0, -sin(_view_yaw))
			var forward_amount := displacement.dot(camera_forward)
			var side_amount := displacement.dot(camera_right)
			if absf(side_amount) > absf(forward_amount) * 1.4 or forward_amount < -absf(side_amount):
				facing = atan2(camera_forward.x, camera_forward.z)
				_locomotion_pose = ("strafe_right" if side_amount > 0.0 else "strafe_left") if absf(side_amount) > absf(forward_amount) * 1.4 else "walk_back"
		yaw = rotate_toward(yaw, facing, turn_response * delta)
	pos.y = lerpf(pos.y, _surface_height_at(pos.x, pos.z), 1.0 - exp(-18.0 * delta))
	position = pos
	rotation.y = yaw
	_stride_phase = fmod(_stride_phase + distance * TAU / (2.0 if sprinting else 1.8), TAU)
	_step_distance += distance
	var step_length := 1.0 if sprinting else 0.9
	if _step_distance >= step_length:
		_step_distance = fmod(_step_distance, step_length)
		step_sfx_requested.emit(_is_on_pier(pos.x, pos.z))
		if not _is_on_pier(pos.x, pos.z) and float(_terrain_fn.call(pos.x, pos.z)) < 1.36:
			_sand_step(pos, yaw)
	_update_visual(delta, distance, sprinting)

func update_on_boat(delta: float, seat_world_pos: Vector3, boat_yaw: float, turbo: bool = false) -> void:
	_boat_turbo = turbo
	_velocity = Vector3.ZERO
	_step_distance = 0.0
	pos = seat_world_pos
	yaw = boat_yaw
	global_position = seat_world_pos
	rotation.y = boat_yaw
	_update_visual(delta, 0.0, false)
func _can_stand_at(x: float, z: float) -> bool:
	# Walkable either on the pier OR on dry land inside camp bounds (y >= 0.22)
	if not _is_on_pier(x, z):
		if _pier_local_xz(x, z).x < 5.15 and ArtisanalPier.covers(_pier_local_xz(x, z)):
			return false
		if x < -1.0 or x > 30.0 or z < -25.0 or z > 25.0:
			return false
		var h: float = float(_terrain_fn.call(x, z))
		if h < 0.22 or h > 3.6:
			return false
	# Collision checks (circles, AABBs, or OBBs extracted from scene CollisionShape3Ds)
	var player_r: float = 0.34
	for col in _colliders:
		var c: Dictionary = col
		var t: String = str(c.get("type", "circle"))
		if t == "circle":
			var dx: float = x - float(c["x"])
			var dz: float = z - float(c["z"])
			var min_d: float = float(c["r"]) + player_r
			if dx * dx + dz * dz < min_d * min_d:
				return false
		elif t == "ellipse":
			var dx := x - float(c["x"])
			var dz := z - float(c["z"])
			var ex := (dx * float(c["ux"]) + dz * float(c["uz"])) / (float(c["rx"]) + player_r)
			var ez := (dx * float(c["vx"]) + dz * float(c["vz"])) / (float(c["rz"]) + player_r)
			if ex * ex + ez * ez < 1.0:
				return false
		elif t == "box":
			var cx: float = float(c["x"])
			var cz: float = float(c["z"])
			var hx: float = float(c["hx"]) + player_r
			var hz: float = float(c["hz"]) + player_r
			if absf(x - cx) < hx and absf(z - cz) < hz:
				return false
		elif t == "obb":
			var dx: float = x - float(c["x"])
			var dz: float = z - float(c["z"])
			var local_x: float = dx * float(c["rx"]) + dz * float(c["rz"])
			var local_z: float = dx * float(c["fx"]) + dz * float(c["fz"])
			if absf(local_x) < float(c["hx"]) + player_r and absf(local_z) < float(c["hz"]) + player_r:
				return false
	return true
var _sand_left := false

func _sand_point(p: Vector3) -> Vector3:
	return Vector3(p.x, float(_terrain_fn.call(p.x, p.z)) + 0.04, p.z)

func _sand_step(p: Vector3, facing: float) -> void:
	_sand_left = not _sand_left
	var right := Vector3(cos(facing), 0.0, -sin(facing))
	var forward := Vector3(sin(facing), 0.0, cos(facing))
	var center := p + right * (0.14 if _sand_left else -0.14)
	var root := Node3D.new()
	get_parent().add_child(root)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_normal(Vector3.UP)
	for i in range(16):
		var a := TAU * float(i) / 16.0
		var b := TAU * float(i + 1) / 16.0
		surface.add_vertex(_sand_point(center))
		surface.add_vertex(_sand_point(center + right * sin(a) * 0.10 * (0.85 + 0.15 * cos(a)) + forward * cos(a) * 0.16))
		surface.add_vertex(_sand_point(center + right * sin(b) * 0.10 * (0.85 + 0.15 * cos(b)) + forward * cos(b) * 0.16))
	var mark := MeshInstance3D.new()
	mark.mesh = surface.commit()
	root.add_child(mark)
	var ink := StandardMaterial3D.new()
	ink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.cull_mode = BaseMaterial3D.CULL_DISABLED
	ink.albedo_color = Color(0.30, 0.19, 0.11, 0.58)
	mark.material_override = ink
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var fade := create_tween()
	fade.tween_interval(7.0)
	fade.tween_property(ink, "albedo_color:a", 0.0, 2.5)
	fade.tween_callback(root.queue_free)
	var dust := Node3D.new()
	root.add_child(dust)
	var dust_mat := StandardMaterial3D.new()
	dust_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dust_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dust_mat.albedo_color = Color(0.76, 0.61, 0.40, 0.40)
	var puff_mesh := SphereMesh.new()
	puff_mesh.radius = 0.08
	puff_mesh.height = 0.16
	puff_mesh.radial_segments = 8
	puff_mesh.rings = 4
	for i in range(4):
		var puff := MeshInstance3D.new()
		puff.mesh = puff_mesh
		puff.material_override = dust_mat
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		dust.add_child(puff)
		puff.position = _sand_point(center) + Vector3(randf_range(-0.08, 0.08), 0.06, randf_range(-0.08, 0.08))
		var motion := create_tween().set_parallel(true)
		motion.tween_property(puff, "position", puff.position + Vector3(randf_range(-0.18, 0.18), randf_range(0.15, 0.28), randf_range(-0.18, 0.18)), 0.7)
		motion.tween_property(puff, "scale", Vector3.ONE * 1.8, 0.7)
	var dust_fade := create_tween()
	dust_fade.tween_property(dust_mat, "albedo_color:a", 0.0, 0.7)
	dust_fade.tween_callback(dust.queue_free)
