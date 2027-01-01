extends Node3D
## Visual do jogador. Os três GLBs Meshy compartilham a mesma hierarquia de ossos.

signal pose_updated

const BODY := preload("res://assets/characters/meshy/angler_idle.glb")
const WALK := preload("res://assets/characters/meshy/angler_walk.glb")
const CATCH := preload("res://assets/characters/meshy/angler_catch.glb")
const FISHING_LIBRARY := preload("res://assets/characters/mixamo/fishing_animations.res")

@export var facing_offset := 0.0
@export var model_scale := 1.0

var _body: Node3D
var _anim: AnimationPlayer
var _skeleton: Skeleton3D
var _state := ""
var _action_strength := 0.0
var landing_point := Vector3.ZERO
var _lean := 0.0
var _time := 0.0
var _catch_speed := 1.0
var _boat := false
var cast_charge := 0.0
var _sit_weight := 0.0
var _before_fight := {}
var pump := 0.
var surge := 0.
var winding := 0.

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
	var library := AnimationLibrary.new()
	_copy_animation(library, WALK, "Walking", "Walk", true)
	_copy_animation(library, CATCH, "Victory_Cheer", "Catch", false)
	var idle := _anim.get_animation("Idle_3")
	if idle != null:
		idle.loop_mode = Animation.LOOP_LINEAR
	_anim.add_animation_library("game", library)
	_anim.add_animation_library("fishing", FISHING_LIBRARY)
	_anim.play("Idle_3")

func _copy_animation(library: AnimationLibrary, source: PackedScene, original: String, target: String, loop: bool) -> void:
	var instance := source.instantiate()
	var player := instance.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if player != null and player.has_animation(original):
		var animation := player.get_animation(original).duplicate(true) as Animation
		animation.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
		library.add_animation(target, animation)
	instance.free()

func update_pose(state: String, sprinting: bool, boat: bool, lean: float, action_strength: float, catch_duration: float, cast_progress: float = 0.0) -> void:
	if _anim == null:
		return
	_body.rotation.y = facing_offset
	_body.rotation.x = -0.07 * cast_charge if state == "cast" else 0.0
	_body.scale = Vector3.ONE * model_scale
	_boat = boat
	var sit_weight := 1.0 if state == "sit" else 0.0
	if boat and state in ["stand_up", "sit_down"]:
		sit_weight = 1.0 - clampf(cast_progress, 0.0, 1.0)
	_sit_weight = sit_weight if boat else 0.0
	position.y = lerpf(-0.12, -0.28, _sit_weight) if boat else 0.0
	rotation.y = 0.0
	if state == "land":
		var toward_fish := get_parent_node_3d().to_local(landing_point)
		rotation.y = lerp_angle(0.,atan2(toward_fish.x,toward_fish.z),smoothstep(0.,.33,cast_progress))
		position = Vector3(0,position.y,0) + Vector3(sin(rotation.y),0,cos(rotation.y)) * (.34 if boat else .10) * sin(PI*cast_progress*.72)
	else:
		position.x = 0.
		position.z = 0.
	if state == "catch":
		var camera := get_viewport().get_camera_3d()
		if camera != null:
			var toward := get_parent_node_3d().to_local(camera.global_position)
			rotation.y = atan2(toward.x, toward.z)
	_lean = lerpf(_lean, lean, 0.22)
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
		_anim.play(clip, 0.0 if state == "land" else 0.14)
	_anim.speed_scale = speed
	if state in ["cast", "stand_up", "sit_down", "grab_rod", "stow_rod","land"]:
		var progress := cast_progress
		if state == "land": progress = .23*smoothstep(.06,.67,cast_progress) - .12*smoothstep(.76,1.,cast_progress)
		if state == "stow_rod":
			progress = 1.0 - progress
		var section := 0.20 if state in ["grab_rod", "stow_rod"] else 1.0
		_anim.seek(clampf(progress, 0.0, 1.0) * _anim.get_animation(clip).length * section, true)
		_anim.pause()
	elif not _anim.is_playing() and state != "catch":
		_anim.play(clip, 0.14)
	_body.rotation.z = -_lean * .08
	if state == "fight":
		_body.rotation.x = 0.
		_body.rotation.y += _lean * .14

# Some clips omit spine tracks. Restore additive rotations before animation sampling.
func _restore_fight_pose() -> void:
	for index in _before_fight:
		_skeleton.set_bone_pose_rotation(index,_before_fight[index])
	_before_fight.clear()

func _process(delta: float) -> void:
	_time += delta
	if _skeleton == null:
		return
	if _state == "fight":
		var strength := clampf(_action_strength, 0.0, 1.0)
		# Distribute the pull up the spine instead of tipping the entire model.
		var back := -.07 - .10*strength - .34*pump - .09*winding + .20*surge
		var roll := -.49*_lean
		for joint in ["Spine","Spine01","Spine02"]:
			_rotate_bone(joint,back/3.)
			_rotate_bone(joint,roll/3.,Vector3.BACK)
		_rotate_bone("Head",-back*.56)
		_rotate_bone("Head",-roll*.47,Vector3.BACK)
		var crouch := .085 + .12*strength + .09*absf(_lean) + .11*winding*(1.-pump)
		for side in ["Left","Right"]:
			_rotate_bone(side+"UpLeg",-crouch)
			_rotate_bone(side+"Leg",2.*crouch)
			_rotate_bone(side+"Foot",-crouch)
		position.y = (-.12 if _boat else 0.) - .38*crouch*crouch
		var angle := -.11 - .12 * strength - .08*pump + .09*surge
		for bone_name in ["LeftArm", "RightArm"]:
			_rotate_bone(bone_name, angle)
	if _sit_weight > 0.0:
		_pose_seated_legs()
	_skeleton.force_update_all_bone_transforms()
	if _state == "land":
		reach_rod_support(landing_point)
	pose_updated.emit()

func landing_hand() -> Vector3:
	if _skeleton == null: return landing_point
	var idx := _skeleton.find_bone("LeftHand")
	if idx < 0: return landing_point
	return _skeleton.to_global(_skeleton.get_bone_global_pose(idx).origin)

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

func is_supporting_rod() -> bool:
	return _state in ["fishing_idle", "fight", "cast"]

func reach_rod_support(target_world: Vector3) -> void:
	if _skeleton == null:
		return
	var arm := _skeleton.find_bone("LeftArm")
	var forearm := _skeleton.find_bone("LeftForeArm")
	var hand := _skeleton.find_bone("LeftHand")
	if arm < 0 or forearm < 0 or hand < 0:
		return
	var target := _skeleton.to_local(target_world)
	var shoulder := _skeleton.get_bone_global_pose(arm).origin
	var elbow := _skeleton.get_bone_global_pose(forearm).origin
	var wrist := _skeleton.get_bone_global_pose(hand).origin
	var palm := _skeleton.get_bone_global_pose(hand).basis
	if _state != "land":
		# Mixamo: +Y follows the fingers and +Z faces the inside of the palm.
		palm = palm * Basis(Vector3.RIGHT, .34)
		var local_grip := Vector3(0.,.078,.024) * model_scale
		target -= palm.orthonormalized() * local_grip / maxf(_skeleton.global_basis.get_scale().x,.001)
	elif target.distance_squared_to(elbow) > 0.000001:
		target -= elbow.direction_to(target) * 0.045 / maxf(_skeleton.global_basis.get_scale().x, 0.001)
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
		return
	var along := (upper_length * upper_length - lower_length * lower_length + distance * distance) / (2.0 * distance)
	var side := sqrt(maxf(0.0, upper_length * upper_length - along * along))
	var desired_elbow := shoulder + direction * along + pole.normalized() * side
	_aim_bone(arm, elbow - shoulder, desired_elbow - shoulder)
	_skeleton.force_update_all_bone_transforms()
	elbow = _skeleton.get_bone_global_pose(forearm).origin
	wrist = _skeleton.get_bone_global_pose(hand).origin
	_aim_bone(forearm, wrist - elbow, shoulder + direction * distance - elbow)
	_skeleton.force_update_all_bone_transforms()
	# Keep the animated grip orientation as the arm follows the rotating knob.
	if _state != "land":
		var parent_pose := _skeleton.get_bone_global_pose(forearm).basis
		_skeleton.set_bone_pose_rotation(hand,(parent_pose.inverse() * palm).orthonormalized().get_rotation_quaternion())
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
	var wrist := _skeleton.to_global(_skeleton.get_bone_global_pose(hand).origin)
	var elbow := _skeleton.to_global(_skeleton.get_bone_global_pose(forearm).origin)
	# The hand bone starts at the wrist. Move slightly toward the palm.
	return wrist + elbow.direction_to(wrist) * 0.055 * model_scale

func _rotate_bone(bone_name: String, angle: float, axis: Vector3 = Vector3.RIGHT) -> void:
	var index := _skeleton.find_bone(bone_name)
	if index < 0:
		return
	if not _before_fight.has(index):
		_before_fight[index] = _skeleton.get_bone_pose_rotation(index)
	var pose := _skeleton.get_bone_global_pose(index)
	var rig_axis := _skeleton.global_basis.inverse() * (global_basis * axis)
	var local_axis := (pose.basis.orthonormalized().inverse() * rig_axis).normalized()
	var bone_rotation := _skeleton.get_bone_pose_rotation(index)
	_skeleton.set_bone_pose_rotation(index, bone_rotation * Quaternion(local_axis, angle))
