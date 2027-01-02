extends Node3D
## Visual do jogador. Os três GLBs Meshy compartilham a mesma hierarquia de ossos.

signal pose_updated(delta: float)

const BODY := preload("res://assets/characters/meshy/angler_idle.glb")
const WALK := preload("res://assets/characters/meshy/angler_walk.glb")
const CATCH := preload("res://assets/characters/meshy/angler_catch.glb")
const FISHING_LIBRARY := preload("res://assets/characters/mixamo/fishing_animations.res")
const PoseProfile := preload("res://scripts/fishing/fishing_pose_profile.gd")

@export var facing_offset := 0.0
@export var model_scale := 1.0
@export var pose_profile: PoseProfile = preload("res://data/animacao/pesca_padrao.tres")

var _body: Node3D
var _hands: MeshInstance3D
var _anim: AnimationPlayer
var _skeleton: Skeleton3D
var _state := ""
var _action_strength := 0.0
var landing_point := Vector3.ZERO
var stance_offset := Vector3.ZERO
var _lean := 0.0
var _time := 0.0
var _catch_speed := 1.0
var _boat := false
var cast_charge := 0.0
var cast_arm_charge := 0.0
var cast_followthrough := 0.0
var _sit_weight := 0.0
var _before_pose := {}
var pump := 0.
var surge := 0.
var winding := 0.
var hooking := 0.0
var bite_alert := 0.0
var fish_pulse := 0.0
var fish_side := 0.0
var _grip_weight := 0.0

func _ready() -> void:
	process_priority = 100
	get_tree().process_frame.connect(_restore_fight_pose)
	_body = BODY.instantiate() as Node3D
	add_child(_body)
	_anim = _body.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_skeleton = _body.find_child("Skeleton3D", true, false) as Skeleton3D
	if _anim == null:
		push_error("O personagem Meshy não contém AnimationPlayer.")
		return
	_prepare_grip()
	var library := AnimationLibrary.new()
	_copy_animation(library, WALK, "Walking", "Walk", true)
	_copy_animation(library, CATCH, "Victory_Cheer", "Catch", false)
	var idle := _anim.get_animation("Idle_3")
	if idle != null:
		idle.loop_mode = Animation.LOOP_LINEAR
	_anim.add_animation_library("game", library)
	_anim.add_animation_library("fishing", FISHING_LIBRARY)
	_anim.play("Idle_3")

# O GLB do pescador termina nos pulsos. Cria uma pose de dedos curvos na
# malha local, sem alterar o recurso compartilhado nem os outros clipes.
func _prepare_grip() -> void:
	_hands = _body.find_children("*", "MeshInstance3D", true, false)[0]
	var skin := _hands.skin
	var source := _hands.mesh
	var arrays := source.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX].duplicate()
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL].duplicate()
	var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT].duplicate()
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	for i in vertices.size():
		var bind := bones[i * 4]
		var joint := skin.get_bind_name(bind)
		if joint != &"LeftHand" and joint != &"RightHand": continue
		var pose := skin.get_bind_pose(bind)
		var p := pose * vertices[i]
		var distance := p.y - 0.078
		if distance <= 0.: continue
		var thumb := -p.x if joint == &"LeftHand" else p.x
		var weight := 1.0 - smoothstep(0.035, 0.053, thumb)
		var angle := minf(distance / 0.034, 2.9) * weight
		var radius := 0.034 - clampf(p.z - 0.012 - distance * 0.31, -0.015, 0.015)
		var curled := Vector3(p.x, 0.078 + radius * sin(angle), 0.046 - radius * cos(angle))
		var blend := weight * smoothstep(0.0, 0.020, distance)
		vertices[i] = pose.affine_inverse() * p.lerp(curled, blend)
		var turn := Basis(pose.basis.inverse().x.normalized(), angle)
		normals[i] = turn * normals[i]
		var t := turn * Vector3(tangents[i*4], tangents[i*4+1], tangents[i*4+2])
		for j in 3: tangents[i*4+j] = t[j]
	var shape := []
	shape.resize(Mesh.ARRAY_MAX)
	shape[Mesh.ARRAY_VERTEX] = vertices
	shape[Mesh.ARRAY_NORMAL] = normals
	shape[Mesh.ARRAY_TANGENT] = tangents
	var rigged := ArrayMesh.new()
	rigged.add_blend_shape("Grip")
	rigged.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	rigged.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [shape])
	rigged.surface_set_material(0, source.surface_get_material(0))
	_hands.mesh = rigged

func _copy_animation(library: AnimationLibrary, source: PackedScene, original: String, target: String, loop: bool) -> void:
	var instance := source.instantiate()
	var player := instance.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if player != null and player.has_animation(original):
		var animation := player.get_animation(original).duplicate(true) as Animation
		animation.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
		library.add_animation(target, animation)
	instance.free()

func update_pose(state: String, sprinting: bool, boat: bool, lean: float, action_strength: float, catch_duration: float, cast_progress: float = 0.0, delta: float = 1.0 / 60.0) -> void:
	if _anim == null:
		return
	_restore_fight_pose()
	_body.rotation.y = facing_offset
	_body.rotation.x = 0.0
	_body.scale = Vector3.ONE * model_scale
	_boat = boat
	_grip_weight = 1.0 if state in ["fishing_idle", "fight", "cast"] else 0.0
	if state == "grab_rod":
		_grip_weight = smoothstep(pose_profile.inicio_contato, pose_profile.fim_contato, cast_progress)
	elif state == "stow_rod":
		_grip_weight = 1.0 - smoothstep(pose_profile.inicio_contato, pose_profile.fim_contato, cast_progress)
	var sit_weight := 1.0 if state == "sit" else 0.0
	if boat and state in ["stand_up", "sit_down"]:
		sit_weight = 1.0 - clampf(cast_progress, 0.0, 1.0)
	_sit_weight = sit_weight if boat else 0.0
	position.y = lerpf(pose_profile.altura_em_pe, pose_profile.altura_sentado, _sit_weight) if boat else 0.0
	rotation.y = 0.0
	if state == "land":
		var toward_fish := get_parent_node_3d().to_local(landing_point)
		rotation.y = lerp_angle(0.,atan2(toward_fish.x,toward_fish.z),smoothstep(0.,.33,cast_progress))
		position = Vector3(0,position.y,0) + Vector3(sin(rotation.y),0,cos(rotation.y)) * (.34 if boat else .10) * sin(PI*cast_progress*.72)
	else:
		position.x = 0.
		position.z = 0.
	position += stance_offset
	if state == "catch":
		var camera := get_viewport().get_camera_3d()
		if camera != null:
			var toward := get_parent_node_3d().to_local(camera.global_position)
			rotation.y = atan2(toward.x, toward.z)
	_lean = lerpf(_lean, lean, 1.0 - exp(-pose_profile.resposta_inclinacao * delta))
	_action_strength = action_strength
	# A captura pesada desloca o centro de gravidade para trás.
	rotation.x = -0.09 * smoothstep(0.35, 1.0, action_strength) if state == "catch" else 0.0
	var clip := "Idle_3"
	var speed := 1.0
	if state == "catch":
		clip = "game/Catch"
		var catch_clip := _anim.get_animation(clip)
		# A comemoração original é longa. Reproduzimos o início durante a revelação.
		if catch_clip != null:
			_catch_speed = minf(2.5, catch_clip.length / maxf(catch_duration, 0.1))
		speed = _catch_speed
	elif state == "walk":
		clip = "game/Walk"
		speed = 1.45 if sprinting else 1.0
	elif state in ["run", "walk_back", "strafe_left", "strafe_right", "greeting", "pickup"]:
		var clips := {"run": "Run", "walk_back": "WalkBack", "strafe_left": "StrafeLeft", "strafe_right": "StrafeRight", "greeting": "Greeting", "pickup": "Pickup"}
		clip = "fishing/" + str(clips[state])
		if state in ["greeting", "pickup"]:
			speed = 3.0
	elif state in ["stand_up", "sit_down"]:
		clip = "fishing/StandUp"
	elif state in ["grab_rod", "stow_rod","land"]:
		clip = "fishing/Pickup"
	elif state in ["fishing_idle", "fight"]:
		clip = "fishing/FishingIdle"
	elif state == "cast":
		clip = "fishing/FishingCast"
	elif state == "sit":
		clip = "fishing/Sitting"
	if not _anim.has_animation(clip):
		clip = "Idle_3"
	if state != _state:
		_state = state
		_anim.play(clip, 0.0 if state == "land" else pose_profile.mistura_clipes)
	_anim.speed_scale = speed
	if state in ["cast", "stand_up", "sit_down", "grab_rod", "stow_rod","land"]:
		var progress := cast_progress
		if state == "land": progress = .23*smoothstep(.06,.67,cast_progress) - .12*smoothstep(.76,1.,cast_progress)
		if state == "stow_rod":
			progress = 1.0 - progress
		var section := pose_profile.trecho_pega if state in ["grab_rod", "stow_rod"] else 1.0
		_anim.seek(clampf(progress, 0.0, 1.0) * _anim.get_animation(clip).length * section, true)
		_anim.pause()
	elif not _anim.is_playing() and state != "catch":
		_anim.play(clip, pose_profile.mistura_clipes)
	if state == "cast":
		# Pose aditiva após o clipe e antes da IK que fixa as duas mãos à vara.
		var spine := -pose_profile.recuo_tronco * cast_charge + pose_profile.impulso_tronco * cast_followthrough
		for joint in ["Spine", "Spine01", "Spine02"]:
			_rotate_bone(joint, spine / 3.0)
		var arm := pose_profile.recuo_bracos * cast_arm_charge - pose_profile.impulso_bracos * cast_followthrough
		for joint in ["LeftArm", "RightArm"]:
			_rotate_bone(joint, arm)
		_skeleton.force_update_all_bone_transforms()
	_body.rotation.z = -_lean * .08
	if state == "fight":
		_body.rotation.x = 0.
		_body.rotation.y += _lean * .14

# Some clips omit spine tracks. Restore additive rotations before animation sampling.
func _restore_fight_pose() -> void:
	for index in _before_pose:
		_skeleton.set_bone_pose_rotation(index,_before_pose[index])
	_before_pose.clear()

func _process(delta: float) -> void:
	_time += delta
	var grip := 1.0 if _state == "land" else _grip_weight
	_hands.set_blend_shape_value(0, lerpf(_hands.get_blend_shape_value(0), grip, 1.0 - exp(-pose_profile.resposta_dedos * delta)))
	if _skeleton == null:
		return
	if _state == "fight":
		var strength := clampf(_action_strength, 0.0, 1.0)
		# Distribute the pull up the spine instead of tipping the entire model.
		var back := -.07 - pose_profile.coluna_carga*strength - pose_profile.coluna_bombeio*pump - pose_profile.coluna_recolhimento*winding + .20*surge - pose_profile.coluna_arrancada*fish_pulse
		var roll := -pose_profile.coluna_lateral*_lean + pose_profile.coluna_puxao_lateral*fish_side
		_rotate_bone("Hips", -pose_profile.quadril_lateral * fish_side, Vector3.BACK)
		for joint in ["Spine","Spine01","Spine02"]:
			_rotate_bone(joint,back/3.)
			_rotate_bone(joint,roll/3.,Vector3.BACK)
		_rotate_bone("Head",-back*.56)
		_rotate_bone("Head",-roll*.47,Vector3.BACK)
		var crouch := .085 + pose_profile.agachamento_carga*strength + .09*absf(_lean) + .11*winding*(1.-pump) + pose_profile.agachamento_arrancada*fish_pulse
		for side in ["Left","Right"]:
			_rotate_bone(side+"UpLeg",-crouch)
			_rotate_bone(side+"Leg",2.*crouch)
			_rotate_bone(side+"Foot",-crouch)
		position.y = (-.12 if _boat else 0.) - .38*crouch*crouch
		var angle := -.11 - .12 * strength - .08*pump + .09*surge - pose_profile.bracos_arrancada*fish_pulse
		for bone_name in ["LeftArm", "RightArm"]:
			var side := -1.0 if bone_name == "LeftArm" else 1.0
			_rotate_bone(bone_name, angle + side * pose_profile.bracos_laterais * fish_side)
		if hooking > 0.0:
			_rotate_bone("Spine02", -pose_profile.impulso_fisgada_tronco * hooking)
			for bone_name in ["LeftArm", "RightArm"]:
				_rotate_bone(bone_name, -pose_profile.impulso_fisgada_bracos * hooking)
	elif _state == "fishing_idle" and bite_alert > 0.0:
		_rotate_bone("Spine02", -pose_profile.alerta_mordida * bite_alert)
		_rotate_bone("Head", pose_profile.alerta_mordida * 0.5 * bite_alert)
	if _sit_weight > 0.0:
		_pose_seated_legs()
	_skeleton.force_update_all_bone_transforms()
	if _state == "land":
		var palm_basis := _pose("LeftHand").basis.orthonormalized()
		var shoulder := _pose("LeftArm").origin
		var forearm := _pose("LeftForeArm").origin
		var wrist := _pose("LeftHand").origin
		var hand_target := _skeleton.to_local(landing_point) - palm_basis * LEFT_GRIP
		var reach := (shoulder.distance_to(forearm) + forearm.distance_to(wrist) - pose_profile.margem_rede) * pose_profile.alcance_rede
		var safe_target := shoulder + (hand_target - shoulder).limit_length(reach)
		_reach("Left", safe_target, palm_basis)
		# A mão esquerda pega a rede. Mantenha o cabo à direita, fora do corpo.
		var grip_position := _skeleton.to_local(to_global(Vector3(-0.34, 1.05, 0.32)))
		var hand_basis := _pose("RightHand").basis.orthonormalized()
		_reach("Right", grip_position - hand_basis * RIGHT_GRIP, hand_basis)
	pose_updated.emit(delta)

func landing_hand() -> Vector3:
	if _skeleton == null: return landing_point
	var idx := _skeleton.find_bone("LeftHand")
	if idx < 0: return landing_point
	return _skeleton.to_global(_skeleton.get_bone_global_pose(idx) * LEFT_GRIP)

func _pose_seated_legs() -> void:
	var origin := _skeleton.to_local(global_position)
	var thigh_dir := (_skeleton.to_local(to_global(Vector3(0, 0.02, 1))) - origin).normalized()
	var shin_dir := (_skeleton.to_local(to_global(Vector3(0, -0.75, -0.65))) - origin).normalized()
	for side in ["Left", "Right"]:
		var thigh := _skeleton.find_bone(side + "UpLeg")
		var shin := _skeleton.find_bone(side + "Leg")
		var foot := _skeleton.find_bone(side + "Foot")
		if thigh < 0 or shin < 0 or foot < 0:
			continue
		var upper := _skeleton.get_bone_global_pose(shin).origin - _skeleton.get_bone_global_pose(thigh).origin
		_aim_bone(thigh, upper, thigh_dir, _sit_weight)
		_skeleton.force_update_all_bone_transforms()
		var lower := _skeleton.get_bone_global_pose(foot).origin - _skeleton.get_bone_global_pose(shin).origin
		_aim_bone(shin, lower, shin_dir, _sit_weight)
		_skeleton.force_update_all_bone_transforms()

func rod_grip_weight() -> float:
	return _grip_weight

const LEFT_GRIP := Vector3(0.0, 0.078, 0.024)
const RIGHT_GRIP := Vector3(0.0, 0.080, 0.045)

func _pose(joint: String) -> Transform3D:
	return _skeleton.get_bone_global_pose(_skeleton.find_bone(joint))

## Resolve as duas mãos no mesmo espaço. A posição de repouso vem do clipe.
## Se o botão fugir do alcance, o pescador traz o cabo para perto do corpo.
func hold_rod(axis_world: Vector3, knob_offset: Vector3, weight: float = 1.0) -> Vector3:
	var inverse := _skeleton.global_basis.inverse()
	var axis := (inverse * axis_world).normalized()
	var right := _pose("RightHand").basis.orthonormalized()
	var turn := Quaternion(right.x, axis)
	right = Basis(Quaternion.IDENTITY.slerp(turn, pose_profile.orientacao_pega)) * right
	var left := _pose("LeftHand").basis.orthonormalized() * Basis(Vector3.RIGHT, 0.34)
	var right_wrist := _pose("RightHand").origin
	var left_offset := right * RIGHT_GRIP + inverse * knob_offset - left * LEFT_GRIP
	var ls := _pose("LeftArm").origin
	var le := _pose("LeftForeArm").origin
	var reach := ls.distance_to(le) + le.distance_to(_pose("LeftHand").origin) - pose_profile.folga_alcance
	var target := right_wrist + left_offset
	right_wrist += ls + (target - ls).limit_length(reach) - target
	_reach("Right", right_wrist, right, weight)
	var grip := _pose("RightHand").origin + _pose("RightHand").basis.orthonormalized() * RIGHT_GRIP
	_reach("Left", grip + inverse * knob_offset - left * LEFT_GRIP, left, weight)
	return _skeleton.to_global(grip)

func _reach(side_name: String, target: Vector3, palm := Basis.IDENTITY, weight: float = 1.0) -> void:
	var arm := _skeleton.find_bone(side_name + "Arm")
	var forearm := _skeleton.find_bone(side_name + "ForeArm")
	var hand := _skeleton.find_bone(side_name + "Hand")
	if arm < 0 or forearm < 0 or hand < 0:
		return
	for index in [arm, forearm, hand]:
		if not _before_pose.has(index):
			_before_pose[index] = _skeleton.get_bone_pose_rotation(index)
	var shoulder := _skeleton.get_bone_global_pose(arm).origin
	var elbow := _skeleton.get_bone_global_pose(forearm).origin
	var wrist := _skeleton.get_bone_global_pose(hand).origin
	var upper_length := shoulder.distance_to(elbow)
	var lower_length := elbow.distance_to(wrist)
	var offset := target - shoulder
	if minf(upper_length, lower_length) < 0.001 or offset.length() < 0.001:
		return
	var direction := offset.normalized()
	var distance := clampf(offset.length(), absf(upper_length - lower_length) + 0.001, upper_length + lower_length - 0.001)
	var pole := elbow - shoulder
	pole -= direction * pole.dot(direction)
	if pole.length_squared() < 0.000001:
		pole = direction.cross(Vector3.RIGHT if absf(direction.x) < 0.9 else Vector3.UP)
	var along := (upper_length * upper_length - lower_length * lower_length + distance * distance) / (2.0 * distance)
	var side := sqrt(maxf(0.0, upper_length * upper_length - along * along))
	var desired_elbow := shoulder + direction * along + pole.normalized() * side
	_aim_bone(arm, elbow - shoulder, desired_elbow - shoulder, weight)
	_skeleton.force_update_all_bone_transforms()
	elbow = _skeleton.get_bone_global_pose(forearm).origin
	wrist = _skeleton.get_bone_global_pose(hand).origin
	_aim_bone(forearm, wrist - elbow, shoulder + direction * distance - elbow, weight)
	_skeleton.force_update_all_bone_transforms()
	# Keep the animated grip orientation as the arm follows the rotating knob.
	if _state != "land" or side_name == "Right":
		var parent_pose := _skeleton.get_bone_global_pose(forearm).basis
		var target_rotation := (parent_pose.inverse() * palm).orthonormalized().get_rotation_quaternion()
		_skeleton.set_bone_pose_rotation(hand, _skeleton.get_bone_pose_rotation(hand).slerp(target_rotation, weight))
		_skeleton.force_update_all_bone_transforms()

func _aim_bone(index: int, current: Vector3, desired: Vector3, weight: float = 1.0) -> void:
	if current.length_squared() < 0.000001 or desired.length_squared() < 0.000001:
		return
	var turn := Quaternion(current.normalized(), desired.normalized())
	var basis := _skeleton.get_bone_global_pose(index).basis.orthonormalized()
	var local_turn := basis.get_rotation_quaternion().inverse() * turn * basis.get_rotation_quaternion()
	_skeleton.set_bone_pose_rotation(index, _skeleton.get_bone_pose_rotation(index) * Quaternion.IDENTITY.slerp(local_turn, weight))

func get_rod_grip_world() -> Vector3:
	if _skeleton == null:
		return global_position
	var hand := _skeleton.find_bone("RightHand")
	var forearm := _skeleton.find_bone("RightForeArm")
	if hand < 0 or forearm < 0:
		return global_position
	if _state == "land": return _skeleton.to_global(_pose("RightHand") * RIGHT_GRIP)
	if _state in ["grab_rod", "stow_rod"]:
		return _skeleton.to_global(_pose("RightHand") * RIGHT_GRIP)
	var wrist := _skeleton.to_global(_skeleton.get_bone_global_pose(hand).origin)
	var elbow := _skeleton.to_global(_skeleton.get_bone_global_pose(forearm).origin)
	# The hand bone starts at the wrist. Move slightly toward the palm.
	return wrist + elbow.direction_to(wrist) * 0.055 * model_scale

func _rotate_bone(bone_name: String, angle: float, axis: Vector3 = Vector3.RIGHT) -> void:
	var index := _skeleton.find_bone(bone_name)
	if index < 0:
		return
	if not _before_pose.has(index):
		_before_pose[index] = _skeleton.get_bone_pose_rotation(index)
	var pose := _skeleton.get_bone_global_pose(index)
	var rig_axis := _skeleton.global_basis.inverse() * (global_basis * axis)
	var local_axis := (pose.basis.orthonormalized().inverse() * rig_axis).normalized()
	var bone_rotation := _skeleton.get_bone_pose_rotation(index)
	_skeleton.set_bone_pose_rotation(index, bone_rotation * Quaternion(local_axis, angle))
