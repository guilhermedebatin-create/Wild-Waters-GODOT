extends SceneTree

const Rod := preload("res://scripts/flexible_rod.gd")
const Toon := preload("res://shaders/wa_toon.gdshader")
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func ring_center(vertices: PackedVector3Array, index: int) -> Vector3:
	var center := Vector3.ZERO
	for j in Rod.SIDES:
		center += vertices[index * Rod.SIDES + j]
	return center / Rod.SIDES

func check_line(rod: Rod, target: Vector3) -> void:
	var mesh: MeshInstance3D = rod.get_node("DynamicFishingLine")
	check(mesh.visible and mesh.mesh.get_surface_count() == 1, "Single visible tube")
	var v: PackedVector3Array = mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var guides := rod.get_line_guide_positions()
	for i in guides.size():
		check(ring_center(v, i).distance_to(guides[i]) < .001, "Tube passes through guide %d" % i)
	check(rod.to_global(guides[-1]).distance_to(rod.tip.global_position) < .001, "Tip follows final guide")
	check(rod.to_global(ring_center(v, -1)).distance_to(target) < .001, "Tube ends at hook")

func check_prefab(prefab: PackedScene, guide_count: int, fps: int) -> float:
	var rod: Rod = prefab.instantiate()
	root.add_child(rod)
	rod.position = Vector3(3.2, 1.1, -2.0)
	rod.rotation = Vector3(.26, 1.8, -.17)
	var rest := rod.tip.position
	var spool := rod.get_line_guide_positions()[0]
	var crank := rod.support_point()
	var target := rod.to_global(Vector3(1.8, -2.5, -3.0))
	rod.set_fishing_state(target, .9, true)
	for frame in fps:
		rod.update_rod(1.0 / fps)
	var deflection := rest.distance_to(rod.tip.position)
	check(rod.tip.position.x > rest.x + .1 and rod.tip.position.y < rest.y - .15, "Lateral and vertical pull")
	check(rod.skeleton.get_bone_count() == 14, "Grip, 12 flex bones and crank")
	var previous := 0.0
	for i in 12:
		var bone := rod.skeleton.find_bone("Flex_%02d" % i)
		var rest_rotation := rod.skeleton.get_bone_rest(bone).basis.get_rotation_quaternion()
		var angle := rest_rotation.angle_to(rod.skeleton.get_bone_pose_rotation(bone))
		check(angle > previous, "Progressive bend through Flex_%02d" % i)
		previous = angle
	check(rod.get_line_guide_positions().size() == guide_count + 1, "All guides loaded")
	check(rod.get_line_guide_positions()[0].distance_to(spool) < .001, "Spool is rigid")
	check(rod.support_point().distance_to(crank) > .005, "Crank turns")
	check_line(rod, target)
	rod.set_fishing_state(Vector3.ZERO, 0.0, false, false)
	for frame in fps:
		rod.update_rod(1.0 / fps)
	check(rod.tip.position.distance_to(rest) < .003, "Spring settles")
	check(not rod.get_node("DynamicFishingLine").visible, "Hide on reset")
	print(rod.name, " ", fps, " FPS, deflection ", snappedf(deflection, .001), " m")
	rod.free()
	return deflection

func check_equipment() -> void:
	var p := PlayerController.new()
	var f := FishingSystem.new()
	root.add_child(p)
	root.add_child(f)
	var silence := AudioStreamWAV.new()
	p.setup(func(_x, _z): return 1.0, Toon)
	f.setup(Toon, func(_x, _z, _t): return 0.0, func(_x, _z): return -5.0, silence, silence, silence, silence)
	var paint := ShaderMaterial.new()
	paint.shader = Toon
	p.bind_fishing(f, paint)
	p.set_rod_equipped(true)
	check(p._flexible_rod.name == "VaraArtesanal", "Initial equipment")
	f.coins = 4000
	for id in ["filgaia", "steam", "rune"]:
		check(f.buy_or_equip_rod(id).ok and p._flexible_rod.name == "VaraEsportiva", "Upgrade " + id)
		check(p.rod_pivot.get_child_count() == 1, "No duplicate rods")
	var save := f.export_state()
	f.reset_state()
	check(p._flexible_rod.name == "VaraArtesanal", "Reset restores handmade model")
	f.restore_state(save)
	check(p._flexible_rod.name == "VaraEsportiva" and f.equipped_rod_id == "rune", "Saved upgrade")
	for id in ["bamboo", "filgaia"]:
		f.buy_or_equip_rod(id)
		f._attracted_fish_idx = 0
		f._bobber_pos = Vector3(-6, -.3, 2)
		f._cast_start = Vector3(0, 1.1, 2)
		f._start_battle()
		f.battle_hook_slow_timer = 0.
		f.battle_fish_dir = 0
		f.battle_dir_timer = 5.
		p.set_fishing_state(f.current_state)
		var distance := f.battle_dist
		var dt := 1. / 60.
		for i in 15:
			f.update_system(dt, i * dt, p.rod_tip.global_position, true, true)
			p.update_on_foot(dt, Vector3.ZERO, false, true)
			p._model._anim.advance(dt)
			p._model._process(dt)
		var angle := (distance - f.battle_dist) * p._flexible_rod.reel_speed / 2.35
		check(angle > 0.0 and absf(angle_difference(angle, p._flexible_rod.reel_angle)) < .001, "Crank follows actual retrieval")
		var ag: Dictionary = f._fish_agents[0]
		check_line(p._flexible_rod, ag.node.to_global(ag.mouth))
		f.cancel_fishing()
		f.present_rod(p._flexible_rod, dt, 0.)
		check(not p._flexible_rod.get_node("DynamicFishingLine").visible, "Cancel clears tube")
	p.free()
	f.free()

func check_boat() -> void:
	var boat := BoatController.new()
	root.add_child(boat)
	boat.boat_node = Node3D.new()
	boat.add_child(boat.boat_node)
	var hull := boat.boat_node
	hull.position = Vector3(2, .15, -6)
	hull.scale = Vector3(1.12, 1., 1.12)
	hull.rotation = Vector3(.07, 1.3, -.04)
	for turbo in [false, true]:
		boat.is_turbo_mode = turbo
		var start := hull.to_global(Vector3(-2., 1.2, .74))
		for x in [.8, 2.]:
			var target := hull.to_global(Vector3(x, -.45, .74))
			var span := PackedVector3Array()
			for i in range(1, 41):
				span.append(start.lerp(target, i / 40.))
			boat.clear_line(start, span)
			check(span[-1].distance_to(target) < .001, "Keep hook fixed at hull")
			for point in span:
				var local := hull.to_local(point)
				if local.y > -.16:
					check(local.y >= boat._line_height(local) - .002, "Clear hull and turbines")
	boat.free()

func _run() -> void:
	seed(782)
	for fps in [30, 60, 120]:
		var wood := check_prefab(FilgaiaCatalog.ARTESANAL, 3, fps)
		var sport := check_prefab(FilgaiaCatalog.ESPORTIVA, 8, fps)
		check(wood > sport, "Sport rod is stiffer at equal load")
	check_equipment()
	check_boat()
	if failures == 0: print("Rod integration passed")
	quit(1 if failures else 0)
