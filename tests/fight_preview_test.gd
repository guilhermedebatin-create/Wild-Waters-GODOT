extends SceneTree

const PREVIEW := preload("res://scenes/fishing/TestarPesca.tscn")
const FightConfig := preload("res://scripts/fishing/fight_settings.gd")
const FishProfile := preload("res://scripts/fishing/fish_fight_profile.gd")
const DEFAULT: FightConfig = preload("res://data/pesca/batalha.tres")
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _run() -> void:
	check(DEFAULT.perfis.get_typed_script() == FishProfile, "Species array must keep its resource type in the Inspector")
	var ids := ["dorado", "carp", "stone_guardian", "leviata_fenda"]
	for i in ids.size():
		var scene := PREVIEW.instantiate()
		check(scene.combate is FightConfig and scene.peixe is FishProfile, "Preview loads both exported resources")
		scene.local_pesca = i
		scene.vara = i % 2
		scene.peixe = DEFAULT.perfil(ids[i]).duplicate()
		scene.peixe.impulso = 2.35
		root.add_child(scene)
		await create_timer(.55).timeout
		await process_frame
		var f: FishingSystem = scene._fishing
		check(not scene._save_ready, "No automatic saves in preview")
		check(f.current_state == FishingSystem.State.BATTLE, "Start at hook")
		check(f.corrida.profile == scene.peixe and f.hooked_species.get("id") == ids[i], "Selected profile in scene %d" % i)
		check(f.equipped_rod_id == ("bamboo" if i%2 == 0 else "filgaia"), "Selected rod")
		check(scene._player.is_on_boat == (i >= 2), "Location")
		check(f.get_battle_fish_position().is_finite() and f._battle_velocity.length() > .01, "Fish should swim")
		check(f.combate != DEFAULT and DEFAULT.perfil(ids[i]) != scene.peixe, "Isolated profiles")
		check(f._fish_agents[f._attracted_fish_idx].node.visible, "Selected fish visible")
		# Inverte a vista entre quadros para detectar um comando calculado com a câmera antiga.
		f.combate.suavizacao_direcao = 0.
		scene._cam_yaw += PI
		await process_frame
		var ag: Dictionary = f._fish_agents[f._attracted_fish_idx]
		var camera := f.battle_camera
		var moved := camera.unproject_position(ag.pos) - camera.unproject_position(ag.previous_pos)
		var hud := f.get_battle_hud_snapshot()
		check(moved.normalized().dot(hud.target) > .9999, "Current camera and collision-resolved position at location %d" % i)
		check(hud.alignment == f.corrida.alignment, "HUD and line use the same control result")
		scene.free()
		await process_frame
	if failures == 0: print("Fight preview passed")
	quit(1 if failures else 0)
