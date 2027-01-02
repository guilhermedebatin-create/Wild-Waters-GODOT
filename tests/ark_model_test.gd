extends SceneTree

func _initialize() -> void:
	call_deferred("_test")

func _test() -> void:
	var ark := load("res://scenes/props/Ark.tscn").instantiate() as ArkSanctuary
	root.add_child(ark)
	var model := ark.get_node_or_null("ArkVisuals/ArkGolemNPC") as Node3D
	var skeleton := model.find_child("Skeleton3D", true, false) as Skeleton3D if model else null
	var animation := model.find_child("AnimationPlayer", true, false) as AnimationPlayer if model else null
	var meshes := model.find_children("*", "MeshInstance3D", true, false) if model else []
	var mesh := meshes[0] as MeshInstance3D if not meshes.is_empty() else null
	var valid := model != null and skeleton != null and skeleton.find_bone("Head") >= 0
	valid = valid and animation != null and animation.has_animation("Running")
	valid = valid and not animation.is_playing() and mesh != null
	if valid:
		var material := mesh.get_active_material(0) as StandardMaterial3D
		valid = material != null and material.albedo_texture != null and material.normal_texture != null
	if valid:
		var head := skeleton.find_bone("Head")
		var before := skeleton.get_bone_pose_rotation(head)
		ark._process(0.016)
		valid = not before.is_equal_approx(skeleton.get_bone_pose_rotation(head))
		print("ARK: skeleton and Running animation found; head idle updated.")
	else:
		push_error("ARK model, textures, idle state, or rig validation failed.")
	ark.queue_free()
	await process_frame
	quit(0 if valid else 1)
