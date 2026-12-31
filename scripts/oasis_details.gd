extends Node3D

@export_enum("Ruins","Bank","Pier") var kind := 0
var lake
var rng := RandomNumberGenerator.new()
@export var site_origin := Vector3(-51.2,0,-21.7)
@export var site_yaw := 1.15
@export var pier_origin := Vector3(0,0,3.5)
var foliage := ShaderMaterial.new()

func build(world) -> void:
	lake = world
	rng.seed = 741
	foliage.shader = preload("res://shaders/oasis_leaf.gdshader")
	match kind:
		0: ruins()
		1: bank()
		2: pier()
	preload("res://scripts/world/static_details.gd").merge(self)

func ground(x:float,z:float) -> Vector3:
	return Vector3(x,lake._terrain_fn.call(x,z),z)

func ruins():
	position = site_origin
	rotation.y = site_yaw
	var sand = [lake._make_mat(Color("cbb18a")),lake._make_mat(Color("b59873")),lake._make_mat(Color("ddc49a"))]
	for stone in sand:
		stone.set_shader_parameter("strata_strength",.29)
		stone.set_shader_parameter("sandstone_wash",.65)
	var cut = lake._make_mat(Color("735338"))
	for x in [-2.55,2.55,-5.1,5.4,7.3]:
		var z := 0.0 if absf(x)<3 else rng.randf_range(-0.6,0.6)
		var count := 7 if absf(x)<3 else (4 if x<0 else (6 if x<6 else 3))
		for i in count:
			var r := 0.84 if i==0 or i==count-1 else 0.64
			lake._add_cyl(self,Vector3(x,i*.72+.32,z),r*.95,r,.74,8,sand[i%3],Vector3(0,11+i*2,0))
		for i in [2,5]:
			if i>=count-1: continue
			for sign_x in [-1,1]:
				for sign_y in [-1,1]:
					lake._add_box(self,Vector3(x+sign_x*.1,i*.72+.32+sign_y*.13,z+.59),Vector3(.06,.36,.06),cut,Vector3(0,0,sign_x*sign_y*38))
		var p := to_global(Vector3(x,0,z))
		if ground(p.x,p.z).y<0.45:
			lake._nav_obstacles.append({"x":p.x,"z":p.z,"r":.9})
	for i in 15:
		var a := (i+.5)*PI/15
		var size := .32 if i in [3,4,12] else (1.65 if i==7 else 1.23)
		lake._add_box(self,Vector3(2.55*cos(a),5+2.55*sin(a),-.32 if i in [3,4,12] else 0.),Vector3(.59,size,.64 if i in [3,4,12] else 1.2),sand[i%3],Vector3(i%4,0,rad_to_deg(a)-90))
	for i in 15:
		var x := rng.randf_range(-6,6)
		var p := to_global(Vector3(x,0,rng.randf_range(-1,.95)))
		p.y = ground(p.x,p.z).y
		if p.y>.24:
			lake._add_box(self,to_local(p),Vector3(.98,.69,.82),sand[i%3],Vector3(i*13,i*39,16))
	var ivy = lake._make_mat(Color("788044"))
	for i in 9:
		lake._add_cyl(self,Vector3(2.13+.13*sin(i),5.53-i*.17,.69),.13,.04,.27,5,ivy,Vector3(0,0,32*sin(i)))

func blade(st:SurfaceTool,p:Vector3,a:float,length:float,h:float,bend:float,w:float,col:Color):
	var d := Vector3(cos(a),0,sin(a))
	var side := d.cross(Vector3.UP)
	var segments := 6 if length > 1. else 3
	for j in segments:
		for v in [0,1,2,2,1,3]:
			var t := (j+floorf(v*.5))/float(segments)
			var s := float(v%2)
			var width := w*(.04+sin(t*PI))*(.69 if int(t*6)%2==0 else 1.)
			st.set_color(col.srgb_to_linear())
			st.set_uv(Vector2(s,1. if p.y > .4 else t))
			st.add_vertex(p+d*t*length+Vector3.UP*(t*h+t*(1.-t)*bend)+side*(s-.5)*width)

func batch(st:SurfaceTool,poses:Array):
	if poses.is_empty(): return
	st.generate_normals()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = st.commit()
	mm.instance_count = poses.size()
	for i in poses.size(): mm.set_instance_transform(i,poses[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = foliage
	add_child(node)

func bank():
	var bark = lake._make_mat(Color("88603d"))
	var green := [Color("828d43"),Color("576c38"),Color("a3a451"),Color("738938")]
	var palm := SurfaceTool.new()
	var grass := SurfaceTool.new()
	palm.begin(Mesh.PRIMITIVE_TRIANGLES)
	grass.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 16:
		blade(palm,Vector3.ZERO,i*2.4,rng.randf_range(1.35,2.35),-.98+i*.13,3.3,.86,green[i%4])
	for i in 14:
		blade(grass,Vector3.ZERO,i*2.4,rng.randf_range(.12,.56),rng.randf_range(.2,.82),.56,.17,green[i%4])
	for i in 8:
		blade(grass,Vector3.ZERO,i*.79,.48,.23,.6,.29,green[i%4])
	blade(grass,Vector3.ZERO,0,.01,.48,0,.045,green[1])
	for i in 6:
		blade(grass,Vector3.UP*.46,i*PI/3,.145,.06,.08,.15,Color("ffda69") if i%2 else Color("fff1bc"))
	var crowns := []
	var patches := []
	for k in [2,4,5,8,11,12,15,17,19,22,24,25,28,31,34]:
		var a := float(k)*TAU/38
		var d := Vector3(cos(a),0,sin(a))
		for j in range(55):
			var q := Vector3(-26.46,0,0)+Vector3(d.x*32,0,d.z*38)*(.65+j*.015)
			var p := ground(q.x,q.z)
			if p.y<.29 or p.x>0 or absf(p.x+14)<5 and absf(p.z)>30: continue
			for i in 17:
				var b := p+Vector3(rng.randf_range(-2,2),0,rng.randf_range(-2,2))
				b = ground(b.x,b.z)
				if b.y>-.15:
					patches.append(Transform3D(Basis(Vector3.UP,i).scaled(Vector3.ONE*rng.randf_range(.48,1.47)),b-Vector3.UP*.07))
			if k in [5,11,17,22,28,34]:
				for i in (3 if k==17 else 2):
					var b := p+d*i*.68+d.cross(Vector3.UP)*i*1.68
					if k == 22: b.z += 2.0
					b = ground(b.x,b.z)-Vector3.UP*.19
					if b.y<0: continue
					var h := rng.randf_range(3.4,6.4)
					var lean := d.rotated(Vector3.UP,rng.randf_range(-1,1))*rng.randf_range(.52,1.52)
					var prev := b
					for n in 8:
						var t := (n+1)*.125
						var end := b+Vector3.UP*h*t-lean*t*t
						var trunk = lake._add_cyl(self,(prev+end)*.5,.22-.1*t,.26-.1*t,prev.distance_to(end)+.04,7,bark)
						trunk.quaternion = Quaternion(Vector3.UP,(end-prev).normalized())
						prev = end
					crowns.append(Transform3D(Basis(Vector3.UP,h).scaled(Vector3.ONE*(.53+h*.10)),prev))
			break
	batch(palm,crowns)
	batch(grass,patches)

func pier():
	position = pier_origin
	var bamboo = lake._make_mat(Color("cb9854"))
	var red = lake._make_mat(Color("af4638"))
	for z in [-5.43,5.43]:
		lake._add_box(self,Vector3(2.72,1.19,z),Vector3(.5,.18,.18),bamboo)
		for i in 3:
			var p := Vector3(2.59+i*.13,2.07,z)
			lake._add_cyl(self,p,.014,.034,1.86,6,bamboo,Vector3(0,0,4-i*4))
			lake._add_cyl(self,p+Vector3(.0,.21,0),.05,.05,.17,6,red)
		lake._add_cyl(self,Vector3(2.72,2.85,z),.047,.047,.1,7,red)
		for n in 5:
			lake._add_box(self,Vector3(2.72,2.73,z+.045+.087*n),Vector3(.035,.27-.047*n,.092),red if n!=1 else bamboo)
	var player := AudioStreamPlayer3D.new()
	player.position = Vector3(1.8,.7,0)
	player.stream = preload("res://assets/audio/step_wood_3.ogg")
	player.unit_size = 4
	player.max_distance = 17
	player.volume_db = -15
	add_child(player)
	var timer := Timer.new()
	add_child(timer)
	timer.timeout.connect(func():
		player.pitch_scale = rng.randf_range(.39,.57)
		player.play()
		timer.wait_time = rng.randf_range(17,36))
	timer.start(13)
