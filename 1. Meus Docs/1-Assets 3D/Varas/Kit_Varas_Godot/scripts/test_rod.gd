extends SceneTree
## Execução: godot --headless --path . --script res://scripts/test_rod.gd
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var failure := false
	var rod := FlexibleFishingRod.new()
	root.add_child(rod)
	for variant in ["artesanal","esportiva"]:
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/"+variant+".json"))
		rod.configure(load("res://assets/"+variant+".glb"),data)
		rod.set_fishing_state(Vector3(0,-2,-2.6),0.0,false)
		for i in range(120):
			rod.update_rod(1.0/120)
		var rest := rod.get_tip_global_position()
		var guide_rest := rod.get_line_guide_positions()
		rod.set_fishing_state(Vector3(0,-2,-2.6),1.0,true)
		for i in range(240):
			rod.update_rod(1.0/120)
		var bent := rod.get_tip_global_position()
		var guides_bent := rod.get_line_guide_positions()
		var crank := rod.skeleton.find_bone("Crank")
		var crank_angle := rod.skeleton.get_bone_pose_rotation(crank).get_angle()
		print(variant, " bones=",rod.skeleton.get_bone_count()," guides=", guides_bent.size()-1, " rest_tip=", rest, " bent_tip=",bent," reel_angle=",crank_angle)
		if rod.skeleton.get_bone_count() < 14 or bent.y >= rest.y-0.15 or guide_rest[0].distance_to(guides_bent[0]) > 0.001 or crank_angle < 0.1:
			push_error("Falha: flexão, cabo rígido ou manivela"); failure=true
		var mesh := rod.get_node("DynamicFishingLine") as MeshInstance3D
		var verts := mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array
		var last := Vector3.ZERO
		for j in range(6):
			last += verts[verts.size()-1-j]/6.0
		if last.distance_to(Vector3(0,-2,-2.6)) > 0.001:
			push_error("Falha: ponta da linha não chega ao alvo");failure=true
		rod.set_fishing_state(Vector3(2,-0.5,-2.6),1.0,false)
		for i in range(240):
			rod.update_rod(1.0/120)
		var sideways := rod.get_tip_global_position()
		print("  lateral_tip=",sideways," line_endpoint=",last)
		if sideways.x < rest.x+0.1:
			push_error("Falha: flexão lateral");failure=true
		rod.set_fishing_state(Vector3(2,-0.5,-2.6),0.0,false,false)
		for i in range(240):
			rod.update_rod(1.0/120)
		if rod.get_tip_global_position().distance_to(rest) > 0.01 or mesh.visible:
			push_error("Falha: retorno ao repouso ou ocultação da linha");failure=true
	print("RESULTADO:", "FALHA" if failure else "APROVADO")
	quit(1 if failure else 0)
