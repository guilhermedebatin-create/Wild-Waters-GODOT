extends SceneTree

const Oasis := preload("res://scripts/oasis_landscape.gd")
const Canyon := preload("res://scripts/canyon_slice.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _initialize() -> void:
	check(Oasis.shore_height(-9, 17.5, -2.35) < 0.0, "Passagem sul livre")
	check(Oasis.shore_height(-6.5, -18.6, -2.35) < 0.0, "Canal da cachoeira livre")
	check(Oasis.shore_height(-18.8, -15.8, -4.5) < -1.0, "Poço do golem submerso")
	check(Oasis.shore_height(-12, 0, -3.0) < -1.0, "Centro navegável")
	check(Oasis.shore_height(-40, 0, -2.35) > 0.8, "Margem oeste seca")
	check(is_equal_approx(Oasis.shore_height(8, 3, 1.32), 1.32), "Acampamento preservado")
	var canyon := Canyon.new()
	for point in [Vector2(-9, 17.5), Vector2(-9, 16), Vector2(-6.5, -18.6), Vector2(-6.5, -20.5), Vector2(-16.2, -12.6)]:
		check(canyon._terrain_height(point.x, point.y) < -0.22, "Rota navegável: %s" % point)
	check(canyon._terrain_height(8, 3) > 1.2, "Cota do acampamento preservada")
	canyon.free()
	if failures == 0:
		print("Oasis landscape tests passed")
	quit(1 if failures else 0)
