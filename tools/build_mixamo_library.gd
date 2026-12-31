extends SceneTree

func _initialize():
	var target: Node = load("res://assets/characters/meshy/angler_idle.glb").instantiate()
	var dst: Skeleton3D = target.find_child("Skeleton3D", true, false)
	var dst_path := target.get_path_to(dst)
	var names := {}
	for i in range(dst.get_bone_count()):
		names[dst.get_bone_name(i).to_lower()] = i
	var library := AnimationLibrary.new()
	for pair in [["fishing_idle", "FishingIdle"], ["fishing_cast", "FishingCast"], ["sitting", "Sitting"],
		["strafe_right", "StrafeRight"], ["strafe_left", "StrafeLeft"], ["walk_back", "WalkBack"],
		["run", "Run"], ["stand_up", "StandUp"],
		["greeting", "Greeting"], ["pickup", "Pickup"]]:
		var source: Node = load("res://assets/characters/mixamo/" + pair[0] + ".fbx").instantiate()
		var src: Skeleton3D = source.find_child("Skeleton3D", true, false)
		var player: AnimationPlayer = source.find_child("AnimationPlayer", true, false)
		var original := player.get_animation("mixamo_com")
		var result := Animation.new()
		result.length = original.length
		result.loop_mode = Animation.LOOP_NONE if pair[1] in ["FishingCast", "StandUp", "StandUpAlt", "Greeting", "Pickup"] else Animation.LOOP_LINEAR
		var count := 0
		for t in range(original.get_track_count()):
			var path := original.track_get_path(t)
			if path.get_subname_count() != 1:
				continue
			var source_name := str(path.get_subname(0))
			var bone_name := source_name.trim_prefix("mixamorig_").to_lower()
			if not names.has(bone_name):
				continue
			var si := src.find_bone(source_name)
			var di: int = names[bone_name]
			if si < 0:
				continue
			var kind := original.track_get_type(t)
			if kind != Animation.TYPE_ROTATION_3D and not (kind == Animation.TYPE_POSITION_3D and bone_name == "hips"):
				continue
			var track := result.add_track(kind)
			result.track_set_path(track, NodePath(str(dst_path) + ":" + dst.get_bone_name(di)))
			var sl := src.get_bone_rest(si).basis.orthonormalized().get_rotation_quaternion()
			var dl := dst.get_bone_rest(di).basis.orthonormalized().get_rotation_quaternion()
			var sg := src.get_bone_global_rest(si).basis.orthonormalized().get_rotation_quaternion()
			var dg := dst.get_bone_global_rest(di).basis.orthonormalized().get_rotation_quaternion()
			for k in range(original.track_get_key_count(t)):
				var value = original.track_get_key_value(t, k)
				if kind == Animation.TYPE_ROTATION_3D:
					value = (dl * dg.inverse() * sg * sl.inverse() * value * sg.inverse() * dg).normalized()
				else:
					var ratio := absf(dst.get_bone_global_rest(di).origin.y / src.get_bone_global_rest(si).origin.y)
					var delta_pos: Vector3 = value - src.get_bone_rest(si).origin
					value = dst.get_bone_rest(di).origin + Vector3(0, delta_pos.y * ratio, 0)
				result.track_insert_key(track, original.track_get_key_time(t, k), value)
			count += 1
		library.add_animation(pair[1], result)
		print(pair[1], " retargeted tracks ", count, " length ", result.length)
		source.free()
	target.free()
	var error := ResourceSaver.save(library, "res://assets/characters/mixamo/fishing_animations.res")
	print("Save result ", error)
	quit(0 if error == OK else 1)
