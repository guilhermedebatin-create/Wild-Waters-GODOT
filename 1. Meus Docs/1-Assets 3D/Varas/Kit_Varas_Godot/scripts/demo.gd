extends Node3D
## Cena isolada de validação; não depende do jogo principal.
const MODELS = [preload("res://assets/artesanal.glb"), preload("res://assets/esportiva.glb")]
const DATA = ["res://assets/artesanal.json", "res://assets/esportiva.json"]
var rod: FlexibleFishingRod
var target: MeshInstance3D
var tension_slider: HSlider
var side_slider: HSlider
var angle_slider: HSlider
var reel_toggle: CheckButton
var auto_toggle: CheckButton
var info: Label
var time := 0.0
var chosen := 0
var fish_distance := 2.6

func _ready() -> void:
	var environment := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#172b35")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#dce9e8")
	env.ambient_light_energy = 0.85
	environment.environment = env
	add_child(environment)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-43,-36,0)
	light.light_energy = 1.5
	light.shadow_enabled = true
	add_child(light)
	var fill := OmniLight3D.new()
	fill.position = Vector3(-2,3,1)
	fill.light_energy = 1.0
	fill.omni_range = 8
	add_child(fill)
	var camera := Camera3D.new()
	add_child(camera)
	camera.position = Vector3(4.8,2.55,2.3)
	camera.look_at(Vector3(0,0.67,-1.35))
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 4.7
	camera.current = true
	var water := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(30,30)
	water.mesh = plane
	var water_mat := StandardMaterial3D.new()
	water_mat.albedo_color = Color("#234955")
	water_mat.roughness = 0.57
	water.material_override = water_mat
	add_child(water)
	# Uma base discreta para indicar o ponto de empunhadura.
	var stand := MeshInstance3D.new()
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 0.14
	cylinder.bottom_radius = 0.19
	cylinder.height = 1.08
	stand.mesh = cylinder
	var stand_mat := StandardMaterial3D.new()
	stand_mat.albedo_color = Color("#566861")
	stand.material_override = stand_mat
	stand.position = Vector3(0,0.54,0.55)
	add_child(stand)
	rod = FlexibleFishingRod.new()
	rod.position = Vector3(0,1.12,0.55)
	add_child(rod)
	target = MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.055
	sphere.height = 0.11
	target.mesh = sphere
	var marker_mat := StandardMaterial3D.new()
	marker_mat.albedo_color = Color("#e4a35c")
	marker_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	target.material_override = marker_mat
	add_child(target)
	_build_ui()
	_select(0)

func _select(index: int) -> void:
	chosen = index
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DATA[index]))
	rod.configure(MODELS[index], meta)
	rod.stiffness = 0.85 if index == 0 else 1.18
	rod.maximum_bend_degrees = 110.0 if index == 0 else 85.0

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := PanelContainer.new()
	panel.position = Vector2(22,22)
	panel.custom_minimum_size.x = 310
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06,0.10,0.13,0.94)
	sb.corner_radius_top_left = 12
	sb.corner_radius_top_right = 12
	sb.corner_radius_bottom_left = 12
	sb.corner_radius_bottom_right = 12
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 16
	sb.content_margin_bottom = 16
	panel.add_theme_stylebox_override("panel",sb)
	layer.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation",10)
	panel.add_child(v)
	var title := Label.new()
	title.text = "Laboratório de pesca"
	title.add_theme_font_size_override("font_size",24)
	v.add_child(title)
	var option := OptionButton.new()
	option.add_item("Vara artesanal")
	option.add_item("Vara esportiva")
	option.item_selected.connect(_select)
	v.add_child(option)
	info = Label.new()
	v.add_child(info)
	tension_slider = _slider(v,"Tensão da linha",0,1,0.4,0.01)
	side_slider = _slider(v,"Direção lateral do peixe",-1.7,1.7,0.0,0.01)
	angle_slider = _slider(v,"Inclinação da vara",5,65,23,1)
	reel_toggle = CheckButton.new()
	reel_toggle.text = "Recolher linha / girar manivela"
	v.add_child(reel_toggle)
	auto_toggle = CheckButton.new()
	auto_toggle.text = "Simular peixe puxando"
	auto_toggle.button_pressed = true
	v.add_child(auto_toggle)
	var reset := Button.new()
	reset.text = "Soltar tensão"
	reset.pressed.connect(func(): auto_toggle.button_pressed = false; tension_slider.value = 0.0)
	v.add_child(reset)
	var note := Label.new()
	note.text = "Arraste os controles para testar.\nA linha segue os passadores."
	note.modulate = Color("#aac6cb")
	v.add_child(note)
func _slider(parent: VBoxContainer, caption: String, minimum: float, maximum: float, initial: float, step: float) -> HSlider:
	var label := Label.new()
	label.text = caption
	parent.add_child(label)
	var s := HSlider.new()
	s.min_value = minimum
	s.max_value = maximum
	s.value = initial
	s.step = step
	s.custom_minimum_size.x = 270
	parent.add_child(s)
	return s
func _process(delta: float) -> void:
	if not is_instance_valid(rod):
		return
	time += delta
	var tension := float(tension_slider.value)
	var side := float(side_slider.value)
	if auto_toggle.button_pressed:
		tension = clampf(tension + 0.32*sin(time*2.4) + 0.14*sin(time*5.2),0,1)
		side += 0.65*sin(time*1.25)
	fish_distance = move_toward(fish_distance, 1.2 if reel_toggle.button_pressed else 2.6, delta * 0.45)
	target.position = Vector3(side,0.055,-fish_distance+0.15*sin(time*0.8))
	rod.rotation.x = deg_to_rad(angle_slider.value)
	rod.set_fishing_state(target.global_position,tension,reel_toggle.button_pressed)
	rod.update_rod(delta)
	info.text = "Tensão atual: %d%%" % roundi(tension*100.0)
