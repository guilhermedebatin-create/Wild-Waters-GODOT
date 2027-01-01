extends SceneTree
const Motion := preload("res://scripts/fishing_motion.gd")

func _initialize() -> void:
	var f := FishingSystem.new()
	f.battle_fish_dir = 1
	f.battle_tension = 50.
	f.battle_is_relieving = true
	f.rank_lv = 1
	f._begin_turn()
	f._timed_response(false,1.)
	assert(f.battle_tension == 50.)
	f.rank_lv = 2
	f._timed_response(false,1.)
	f._timed_response(false,1.)
	assert(f.battle_tension == 43.)
	f._begin_turn()
	f._turn_age = .9
	f._timed_response(false,1.)
	assert(f.battle_tension == 43.)
	f.battle_fish_dir = 0
	f.battle_dist = 8.
	f._begin_turn()
	f._timed_response(true,0.)
	assert(f.battle_dist == 8.)
	f.rank_lv = 3
	f._previous_reel = true
	f._timed_response(true,0.)
	assert(f.battle_dist == 8.)
	f._previous_reel = false
	f._timed_response(true,0.)
	f._timed_response(true,0.)
	assert(is_equal_approx(f.battle_dist,7.45))
	var rocks := [{"x":0.,"z":0.,"r":1.}]
	var point := Vector2(1.13,0.)
	var step := Motion.slide_step(point,Vector2(-.1,0.),rocks)
	assert(step.y != 0. and Motion.clear_water(point+step,rocks))
	assert(Motion.slide_step(point,Vector2(.1,0.),rocks) == Vector2(.1,0.))
	f.free()
	print("Fight response tests passed")
	quit()
