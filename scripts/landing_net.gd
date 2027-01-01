extends Node3D
## Passaguá. A abertura acompanha o peixe e o cabo termina na mão.
var shaft := MeshInstance3D.new()
var hoop := Node3D.new()

func _ready() -> void:
	hide()
	add_child(hoop)
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color("ba8145")
	var rim := TorusMesh.new()
	rim.inner_radius = .32
	rim.outer_radius = .345
	rim.rings = 28
	rim.ring_segments = 6
	var frame := MeshInstance3D.new()
	frame.mesh = rim
	frame.material_override = brass
	hoop.add_child(frame)
	var wire := ImmediateMesh.new()
	wire.surface_begin(Mesh.PRIMITIVE_LINES)
	for i in 24:
		for j in 5:
			var a := TAU*i/24.
			var r := .33 - .011*j*j
			var v := Vector3(cos(a)*r,-j*.061,sin(a)*r)
			wire.surface_add_vertex(v)
			wire.surface_add_vertex(v.rotated(Vector3.UP,TAU/24.))
			wire.surface_add_vertex(v)
			wire.surface_add_vertex(Vector3(cos(a)*(.33-.011*(j+1)*(j+1)),-(j+1)*.061,sin(a)*(.33-.011*(j+1)*(j+1))))
	wire.surface_end()
	var net := MeshInstance3D.new()
	net.mesh = wire
	var cord := StandardMaterial3D.new()
	cord.albedo_color = Color("513929")
	net.material_override = cord
	hoop.add_child(net)
	var wood := CylinderMesh.new()
	wood.top_radius = .023
	wood.bottom_radius = .029
	wood.height = 1.
	wood.radial_segments = 8
	shaft.mesh = wood
	shaft.material_override = brass
	add_child(shaft)

func scoop(hand: Vector3, target: Vector3, t: float) -> Vector3:
	visible = t > .25
	var raised := target.lerp(hand,.84)
	var center := raised.lerp(target,smoothstep(.25,.66,t))
	center = center.lerp(raised,smoothstep(.74,1.,t))
	var reach := smoothstep(.25,.41,t)
	hoop.global_position = center
	hoop.scale = Vector3.ONE*maxf(.001,reach)
	var joint := center + Vector3(hand.x-center.x,0,hand.z-center.z).normalized()*.33*reach
	shaft.global_position = (hand+joint)*.5
	shaft.quaternion = Quaternion(Vector3.UP,joint.direction_to(hand)) if joint.distance_to(hand)>.001 else Quaternion.IDENTITY
	shaft.scale = Vector3(reach,hand.distance_to(joint),reach)
	return center
