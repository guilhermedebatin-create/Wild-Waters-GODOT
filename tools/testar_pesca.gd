@tool
extends "res://scripts/canyon_slice.gd"
## Execute a cena TestarPesca com F6. O treino começa na fisgada e não acessa o save.

const FishProfile := preload("res://scripts/fishing/fish_fight_profile.gd")

@export_group("Teste de pesca")
## Arraste um perfil de data/pesca/peixes para escolher a espécie.
@export var peixe: FishProfile
@export_enum("Artesanal", "Esportiva Filgaia") var vara := 0
@export_enum("Píer", "Terra", "Barco de madeira", "Barco turbo") var local_pesca := 0
## Mantém as decisões aleatórias reproduzíveis ao comparar ajustes. Zero libera o sorteio.
@export_range(0, 99999, 1) var semente := 824

func _load_progress() -> void:
	pass

func _save_progress() -> void:
	pass

func _reset_progress() -> void:
	pass

func _ready() -> void:
	super._ready()
	if Engine.is_editor_hint(): return
	_save_ready = false
	# O treino mantém o clima estável para comparar perfis com a mesma semente.
	if is_instance_valid(_weather_controller):
		_weather_controller.call("set_automatic", false)
		_weather_controller.call("set_weather", 0, false)
	if peixe == null:
		push_error("Escolha o perfil no grupo Teste de pesca.")
		return
	var sp := FilgaiaCatalog.find_by_id(_fishing.get_species_catalog(), peixe.especie)
	if sp.is_empty():
		push_error("Espécie desconhecida no perfil: " + str(peixe.especie))
		return
	# Permite experimentar uma cópia ainda não cadastrada sem mudar a lista original.
	combate = combate.duplicate()
	combate.perfis = combate.perfis.duplicate()
	combate.perfis.push_front(peixe)
	_fishing.combate = combate
	_fishing.set_world_conditions(_phase_idx, true, _weather_idx)
	_fishing.owned_rods = ["bamboo","filgaia"]
	_fishing.buy_or_equip_rod("filgaia" if vara == 1 else "bamboo")
	_player.is_on_boat = local_pesca >= 2
	if _player.is_on_boat:
		_boat_ctrl.set_turbo_mode(local_pesca == 3)
		_boat_ctrl.pos = Vector3(-10.,0.,-2.5)
		_boat_ctrl.yaw = PI/2.
		_player.boat_mode = PlayerController.BoatMode.FISHING
		_player.pos = _boat_ctrl.pos
	else:
		_player.pos = _pier.to_global(Vector3(.55,.6,5.1)) if local_pesca == 0 else Vector3(5.45,1.15,-3.)
	_player.position = _player.pos
	_player.yaw = -PI/2.
	_player.rotation.y = _player.yaw
	_player.set_rod_equipped(true)
	_cam_target = _player.pos + Vector3.UP
	_cam_yaw = 1.91 if local_pesca == 0 else 1.08
	_cam_pitch = .55
	_cam_dist = 9.8
	# Deixa a animação de empunhadura posicionar a ponta antes de medir a linha.
	await get_tree().create_timer(.45).timeout
	_fishing.cancel_fishing()
	var target := _player.pos + Vector3(-6.6, 0., -1.6)
	target.y = -.25
	var index := -1
	for i in _fishing._fish_agents.size():
		if _fishing._fish_agents[i].species.id == sp.id:
			index = i
			break
	if index == -1: index = _fishing._spawn_fish(sp, target)
	var agent: Dictionary = _fishing._fish_agents[index]
	agent.flee_timer = 0.
	agent.pos = target
	agent.yaw = PI/2.
	agent.node.position = target
	agent.node.rotation = Vector3(0., agent.yaw, 0.)
	_fishing._attracted_fish_idx = index
	_fishing._cast_start = _player.rod_tip.global_position
	_fishing._bobber_pos = agent.node.to_global(agent.mouth)
	_fishing._bobber.visible = true
	if semente > 0: seed(semente)
	_fishing._hook_after_techniques()
	print("Teste de pesca • ", sp.name, " • ", _fishing.get_equipped_rod().name, " • semente ", semente)
