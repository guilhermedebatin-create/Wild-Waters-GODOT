extends SceneTree

func _initialize():
	call_deferred("run")

func run():
	var f := FishingSystem.new()
	root.add_child(f)
	var silence := AudioStreamWAV.new()
	f.setup(preload("res://shaders/wa_toon.gdshader"), func(_x,_z,_t):return 0.,func(_x,_z):return -5.,silence,silence,silence,silence)
	f.current_state = FishingSystem.State.BATTLE
	f.hooked_species = {"type":"RARO","tier":"EASY","power":1.,"speed":1.}
	f.battle_start_dist = 10.
	f.battle_dist = 9.
	f.battle_tension = 45.
	f.battle_fish_dir = 1
	f.battle_dir_timer = 20.
	f._step_battle(.08,0.,Vector3(-5,1,0),true,1.)
	assert(f.battle_is_relieving and f.battle_tension < 45.)
	f.stamina = .01
	f._step_battle(.08,.08,Vector3(-5,1,0),true,1.)
	assert(f.is_resting())
	f._events_left = 2
	f._start_sequence()
	for key in f.technique.duplicate():
		f.battle_key(key)
	assert(f.technique.is_empty())
	f._start_sequence()
	f.battle_key("D" if f.technique[0] == "A" else "A")
	assert(f.technique.is_empty() and f.current_state == FishingSystem.State.BATTLE)
	print("Angler passed")
	quit()
