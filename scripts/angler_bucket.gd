extends Node3D
## Visual only. The inventory remains authoritative.
const Models := preload("res://scripts/fish_models_3d.gd")
var contents := Node3D.new()
var water := MeshInstance3D.new()
var _signature := ""
var _wave := 0.

func build(make_material: Callable) -> void:
	name = "BaldeDePesca"
	position = Vector3(.405,.18,-.32)
	var hoop: Material = make_material.call(Color("665041"))
	var oak: Material = make_material.call(Color("bd824b"))
	var cedar: Material = make_material.call(Color("996037"))
	for i in 14:
		var angle := TAU*i/14.
		var slat := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(.088,.37,.025)
		slat.mesh = box
		slat.material_override = cedar if i%3 == 0 else oak
		slat.position = Vector3(sin(angle)*.19,.185,cos(angle)*.19)
		slat.rotation.y = angle
		add_child(slat)
	for height in [.055,.313]:
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.outer_radius = .216
		torus.inner_radius = .184
		torus.rings = 14
		torus.ring_segments = 6
		ring.mesh = torus
		ring.position.y = height
		ring.material_override = hoop
		add_child(ring)
	var disc := CylinderMesh.new()
	disc.top_radius = .184
	disc.bottom_radius = .184
	disc.height = .012
	water.mesh = disc
	water.material_override = make_material.call(Color("428987"))
	add_child(water)
	add_child(contents)

func update_bag(f, elapsed: float, delta: float) -> void:
	var bag: Array = f.caught_bag
	var count := mini(5,bag.size())
	var key := str(bag.size())+"-"+str(f.get_bucket_max())
	for i in count: key += "/"+str(bag[-1-i].get("id",""))
	if key != _signature:
		_signature = key
		_wave = 1.
		for child in contents.get_children():
			contents.remove_child(child)
			child.queue_free()
		water.position.y = .19+.13*clampf(float(bag.size())/maxi(1,f.get_bucket_max()),0.,1.)
		for i in count:
			for sp in f.get_species_catalog():
				if sp.id != bag[-1-i].get("id",""): continue
				var fish: Node3D = Models.instantiate_fish_node(sp,f._fish_shader,f._fish_atlas).root
				fish.scale = Vector3.ONE*.21
				fish.position = Vector3((i%3-1)*.057,water.position.y+.023-i*.008,0)
				fish.rotation = Vector3(.16+i*.08,i*2.36,1.15)
				contents.add_child(fish)
				break
	_wave = maxf(0.,_wave-delta)
	water.rotation.x = sin(elapsed*14.)*.075*_wave
	contents.position.y = sin(elapsed*3.)*.004 + sin(elapsed*15.)*.013*_wave
