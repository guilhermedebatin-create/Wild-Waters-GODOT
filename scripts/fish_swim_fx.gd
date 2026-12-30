extends Node3D
## Traços 2D pintados em tempo de carga, orientados sobre a água e no espaço 3D.

const POOL_SIZE := 32
var _pool: Array[Dictionary] = []
var _wake: ImageTexture
var _bubble: ImageTexture
var _next := 0
var _timers: Array[float] = []

func _ready() -> void:
	_wake = _make_wake()
	_bubble = _make_bubble()
	for i in range(POOL_SIZE):
		var sprite := Sprite3D.new()
		sprite.texture = _wake
		sprite.pixel_size = 0.01
		sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
		sprite.shaded = false
		sprite.visible = false
		add_child(sprite)
		_pool.append({"node": sprite, "age": 0.0, "life": 1.0, "bubble": false, "origin": Vector3.ZERO})

func _make_wake() -> ImageTexture:
	var image := Image.create(96, 96, false, Image.FORMAT_RGBA8)
	for y in range(96):
		for x in range(96):
			var u := (float(x) - 47.5) / 48.0
			var v := (float(y) - 47.5) / 48.0
			var alpha := 0.0
			# Duas linhas curvas e pequenos reflexos atrás do peixe.
			for k in range(3):
				var along := (v + 0.64 - float(k) * 0.12) / (1.35 - float(k) * 0.12)
				if along > 0.0 and along < 1.0:
					var edge := (0.09 + along * along * 0.59) * (1.0 - float(k) * 0.14)
					var d := absf(absf(u) - edge)
					alpha = maxf(alpha, exp(-pow(d / (0.023 + 0.009 * along), 2.0)) * sin(along * PI) * (0.85 - k * 0.15))
			var grain := 0.82 + 0.18 * sin(float(x * 17 + y * 31))
			image.set_pixel(x, y, Color(0.72, 0.98, 0.94, clampf(alpha * grain, 0.0, 1.0)))
	return ImageTexture.create_from_image(image)

func _make_bubble() -> ImageTexture:
	var image := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in range(32):
		for x in range(32):
			var p := Vector2(float(x) - 15.5, float(y) - 15.5) / 15.5
			var edge := 1.0 - smoothstep(0.04, 0.18, absf(p.length() - 0.69))
			var glint := 1.0 - smoothstep(0.06, 0.24, p.distance_to(Vector2(-0.30, -0.32)))
			image.set_pixel(x, y, Color(0.68, 0.94, 1.0, maxf(edge * 0.70, glint)))
	return ImageTexture.create_from_image(image)

func update_swim(delta: float, agents: Array, wave: Callable, elapsed: float) -> void:
	for entry in _pool:
		var sprite: Sprite3D = entry["node"]
		if not sprite.visible:
			continue
		entry["age"] = float(entry["age"]) + delta
		var t := float(entry["age"]) / float(entry["life"])
		if t >= 1.0:
			sprite.visible = false
			continue
		var bubble: bool = entry["bubble"]
		sprite.modulate = Color(1, 1, 1, (1.0 - t) * (0.85 if bubble else 0.75))
		if bubble:
			sprite.position = (entry["origin"] as Vector3) + Vector3.UP * t * 0.48
			sprite.scale = Vector3.ONE * (0.40 + t * 0.32)
		else:
			sprite.scale = Vector3.ONE * (0.65 + t * 1.15)
	if _timers.size() != agents.size():
		_timers.resize(agents.size())
		_timers.fill(0.0)
	var spawned := 0
	for i in range(agents.size()):
		_timers[i] -= delta
		var ag: Dictionary = agents[i]
		var node := ag.get("node") as Node3D
		if _timers[i] > 0.0 or node == null or not node.visible or not ag.has("previous_pos"):
			continue
		var pos: Vector3 = ag["pos"]
		var previous: Vector3 = ag["previous_pos"]
		var speed := pos.distance_to(previous) / maxf(delta, 0.001)
		if speed < 0.30:
			continue
		var surface := float(wave.call(pos.x, pos.z, elapsed)) if wave.is_valid() else 0.0
		var depth := surface - pos.y
		if depth > 2.2 or depth < -0.12 or spawned >= 2:
			continue
		_timers[i] = 0.22 if speed > 2.0 else 0.46
		var yaw := float(ag.get("yaw", 0.0))
		var forward := Vector3(sin(yaw), 0, cos(yaw))
		var entry: Dictionary = _pool[_next]
		_next = (_next + 1) % POOL_SIZE
		var sprite: Sprite3D = entry["node"]
		var bubble := depth > 0.65
		entry["age"] = 0.0
		entry["life"] = 0.75 if bubble else 0.62
		entry["bubble"] = bubble
		sprite.texture = _bubble if bubble else _wake
		sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED if bubble else BaseMaterial3D.BILLBOARD_DISABLED
		var origin := pos - forward * 0.28 * float((ag["species"] as Dictionary).get("scale", 1.0))
		if not bubble:
			origin.y = surface + 0.035
			sprite.basis = Basis(Vector3.UP, yaw + PI) * Basis(Vector3.RIGHT, -PI * 0.5)
		entry["origin"] = origin
		sprite.position = origin
		sprite.scale = Vector3.ONE * (0.40 if bubble else 0.65)
		sprite.modulate = Color.WHITE
		sprite.visible = true
		spawned += 1
