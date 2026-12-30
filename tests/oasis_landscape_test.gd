extends SceneTree

const Layout := preload("res://scripts/world_layout.gd")
const Canyon := preload("res://scripts/canyon_slice.gd")
const Boat := preload("res://scripts/boat_controller.gd")
const Props := preload("res://scripts/world_lake_props.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _initialize() -> void:
	var canyon := Canyon.new()
	var boat := Boat.new()
	boat._terrain_fn = canyon._terrain_height
	for point in [
		Vector2(-18.66, 30.31), Vector2(-14.33, -34.56),
		Vector2(Props.LEVER_POS.x + 2.0, Props.LEVER_POS.z), Vector2(-26, 0)
	]:
		check(boat._can_sail_at(point.x, point.y), "Rota navegável: %s" % point)
	check(not boat._can_sail_at(-75, 0), "Limite oeste")
	check(canyon._terrain_height(8, 3) > 1.2, "Acampamento preservado")
	for z in [-50.0, 50.0]:
		for x in [-70.0, -35.0, 0.0, 3.0, 4.2, 10.0]:
			check(canyon._terrain_height(x, z) > 0.2, "Solo contínuo: %s, %s" % [x, z])
	check(not Layout.camp_rock_blocked(28, 0), "Portão livre")
	check(Layout.camp_rock_blocked(28, 2.8), "Pilar sólido")
	check(Layout.road_distance(Vector2(22, 0)) < 0.1, "Estrada principal")
	check(Layout.road_distance(Vector2(14.2, 5.7)) < 0.1, "Caminho da casa")
	var wet_area := 0
	for x in range(-80, 4):
		for z in range(-55, 55):
			if canyon._terrain_height(float(x) + 0.5, float(z) + 0.5) < 0.0:
				wet_area += 1
	check(wet_area > 3300 and wet_area < 5700, "Área do lago ampliada: %s" % wet_area)
	boat.free()
	canyon.free()
	if failures == 0:
		print("Oasis landscape tests passed; water area: ", wet_area, " m²")
	quit(1 if failures else 0)
