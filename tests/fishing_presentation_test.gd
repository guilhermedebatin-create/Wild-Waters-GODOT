extends SceneTree

const Scene := preload("res://scenes/CanyonSlice.tscn")
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _run() -> void:
	var scene = Scene.instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	var fishing: FishingSystem = scene._fishing
	check(fishing != null and not fishing._fish_agents.is_empty(), "Scene must spawn fish")
	if fishing == null or fishing._fish_agents.is_empty():
		scene.free()
		quit(1)
		return
	fishing._attracted_fish_idx = 0
	scene._player.set_rod_equipped(true)
	fishing._bobber_pos = fishing.get_battle_fish_position()
	fishing._cast_start = scene._player.pos
	fishing._start_battle()
	await process_frame
	scene._refresh_hud()
	check(scene._fight_hud.visible, "Battle must show the left tension panel")
	check(scene._fight_hud.panel.anchor_left == 0.0, "Tension panel must be left anchored")
	check(fishing.combate == scene.combate, "Scene settings must drive the fight")
	check(absf(scene._fight_hud._energy_bar.value - fishing.stamina * 100.) < 1., "Energy gauge follows the fish")
	check(is_equal_approx(scene._fight_hud._ideal_zone.anchor_left, fishing.combate.ideal_min / 100.), "HUD and physics use the same range")
	check(scene._battle_cam_dist > 0.0, "Battle camera must have a valid distance")
	var species: Dictionary = fishing.hooked_species
	fishing.cancel_fishing()
	scene._start_catch_reveal({"id": species.get("id"), "name": species.get("name")})
	check(scene._catch_modal_open and scene._catch_reveal_holder != null, "Catch reveal must show a held fish")
	scene._update_catch_reveal(0.3)
	scene._finish_catch_reveal()
	check(scene._catch_panel.visible and not scene._catch_3d_bundle.is_empty(), "Reveal must lead to the catch card")
	scene._close_catch_card()
	scene._show_catch_card({"id": species.get("id"), "name": species.get("name")})
	check(scene._catch_panel.visible and not scene._catch_3d_bundle.is_empty(), "Catch must display the species model")
	scene._close_catch_card()
	check(not scene._catch_panel.visible, "Catch card must close")
	scene.free()
	if failures == 0:
		print("Fishing presentation tests passed")
	quit(1 if failures else 0)
