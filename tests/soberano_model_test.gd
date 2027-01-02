extends SceneTree

const Models := preload("res://scripts/fish_models_3d.gd")

func _initialize() -> void:
	call_deferred("_test")

func _test() -> void:
	var species := {"id": "soberano_sino_afogado", "scale": 1.0 / 1.15}
	var bundle := Models.instantiate_fish_node(species, null, null)
	var fish := bundle["root"] as Node3D
	root.add_child(fish)
	var meshes := fish.find_children("*", "MeshInstance3D", true, false)
	var valid := meshes.size() == 1
	var mat := bundle["mat"] as ShaderMaterial
	valid = valid and mat != null and mat.get_shader_parameter("albedo_tex") != null
	valid = valid and mat.get_shader_parameter("normal_tex") != null
	if valid:
		var mesh := meshes[0] as MeshInstance3D
		var bounds: AABB = mesh.global_transform * mesh.get_aabb()
		valid = absf(bounds.end.z - 0.486) < 0.02 and absf(bounds.size.z - 1.16) < 0.03
		valid = valid and mesh.material_override == mat
		mat.set_shader_parameter("swim_time", 1.0)
		mat.set_shader_parameter("flex_amp", 0.1)
		print("Soberano bounds: ", bounds, " mouth: ", bundle["mouth"])
	if not valid:
		push_error("Soberano model, materials, or orientation failed validation.")
	fish.queue_free()
	await process_frame
	quit(0 if valid else 1)
