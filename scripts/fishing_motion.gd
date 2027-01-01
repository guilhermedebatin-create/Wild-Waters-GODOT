extends RefCounted
## Shared motion parameters. Profiles describe how a fish fights and swims.

static func fight_profile(species: Dictionary, behavior: String) -> Dictionary:
	var p := {"speed": 1.0, "turn": 3.8, "sway": 0.20, "depth": 0.15, "tempo": 1.0, "jump": 1.0}
	match behavior:
		"AGGRESSIVE":
			p = {"speed": 1.30, "turn": 4.8, "sway": 0.27, "depth": 0.12, "tempo": 1.25, "jump": 1.20}
		"CAUTIOUS":
			p = {"speed": 0.82, "turn": 2.8, "sway": 0.10, "depth": 0.42, "tempo": 0.78, "jump": 0.65}
		"APEX":
			p = {"speed": 1.12, "turn": 3.1, "sway": 0.16, "depth": 0.50, "tempo": 0.90, "jump": 1.10}
	match str(species.get("body_shape", "")):
		"eel":
			p.sway *= 1.55
			p.turn *= 1.12
		"chunky", "catfish":
			p.turn *= 0.83
			p.depth *= 1.20
		"ray":
			p.sway *= 0.65
			p.turn *= 0.92
	p["label"] = {"AGGRESSIVE": "Predador", "CAUTIOUS": "Cauteloso", "APEX": "Dominante"}.get(behavior, "Arisco")
	# Signature traits tune the same motion model for individual species.
	match str(species.get("id", "")):
		"trout", "dorado", "riscafio":
			p["label"] = "Saltador"
			p.jump *= 1.35
			p.turn *= 1.12
		"catfish", "cascudo_campanario", "sand_trout":
			p["label"] = "Mergulhador"
			p.depth *= 1.55
			p.jump *= 0.55
		"rune_eel":
			p["label"] = "Serpenteante"
			p.sway *= 1.3
			p.turn *= 1.15
		"carp", "carapaca_valvula", "stone_guardian":
			p["label"] = "Resistente"
			p.speed *= 0.88
			p.depth *= 1.35
		"ether_manta":
			p["label"] = "Planador"
			p.turn *= 0.8
			p.depth *= 1.2
	# A duração da arrancada e a recuperação variam entre indivíduos do catálogo.
	var signature := float(absi(str(species.get("id","")).hash() % 101)) / 100.
	p["burst_time"] = lerpf(.29,.57,signature)
	p["burst"] = clampf(float(species.get("speed",1.))*.30,.20,.64)
	p["sound"] = lerpf(.93,1.07,signature)
	match str(species.get("id","")):
		"lambari","riscafio":
			p.label = "Dardejante"
			p.burst_time = .23
			p.burst = .58
		"bass","lucio_vidralume","dorado":
			p.burst = .78
		"raia_veu_cinzento","ether_manta":
			p.burst_time = .82
			p.burst = .20
		"catfish","cascudo_campanario","sand_trout":
			p.burst_time = .70
			p.burst = .17
	return p

# Desliza pelo contorno sem teletransportar um peixe que já esteja dentro do raio.
static func slide_step(origin: Vector2, step: Vector2, obstacles: Array) -> Vector2:
	for obstacle in obstacles:
		var radial := origin - Vector2(obstacle.x,obstacle.z)
		var radius := float(obstacle.r) + .12
		if (radial + step).length_squared() >= radius*radius or radial.dot(step) >= 0.:
			continue
		var normal := radial.normalized()
		var tangent := normal.orthogonal()
		if tangent.dot(step) < 0.: tangent = -tangent
		step = tangent * maxf(absf(step.dot(tangent)),step.length()*.55)
	return step

static func clear_water(point: Vector2, obstacles: Array) -> bool:
	for obstacle in obstacles:
		var radius := float(obstacle.r) + .12
		if point.distance_squared_to(Vector2(obstacle.x, obstacle.z)) < radius*radius:
			return false
	return true

static func cast_arc(start: Vector3, end: Vector3, t: float, power: float) -> Vector3:
	var u := clampf(t, 0.0, 1.0)
	var height := clampf(start.distance_to(end) * 0.17 + power * 0.65, 0.65, 4.0)
	return start.lerp(end, u) + Vector3.UP * (4.0 * u * (1.0 - u) * height)

static func cast_range_multiplier(lure_id: String) -> float:
	return {"popper": 0.92, "minnow": 1.0, "jigger": 1.05, "rune": 1.10,
		"silk_veil": 0.90, "bright_rapids": 1.04, "bronze_bell": 1.02}.get(lure_id, 1.0)

static func aim_band(distance: float, max_range: float, water: bool) -> String:
	if not water or distance < 2.0 or distance > max_range:
		return "RED"
	return "YELLOW" if distance >= max_range * 0.78 else "GREEN"

static func use_cast_slowdown(distance: float) -> bool:
	return distance > 6.0

static func screen_separation(focus: Vector3, yaw: float, pitch: float, distance: float, player: Vector3, fish: Vector3) -> float:
	return absf(_screen_point(focus, yaw, pitch, distance, player).x - _screen_point(focus, yaw, pitch, distance, fish).x)

static func _screen_point(focus: Vector3, yaw: float, pitch: float, distance: float, point: Vector3) -> Vector2:
	var back := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	var basis := Basis.looking_at(-back, Vector3.UP)
	var p := basis.inverse() * (point - focus)
	return Vector2(p.x, p.y) / maxf(0.5, distance - p.z)

static func side_offset(focus: Vector3, yaw: float, pitch: float, distance: float, player: Vector3, fish: Vector3, previous: float) -> float:
	var a := _screen_point(focus, yaw, pitch, distance, player)
	var b := _screen_point(focus, yaw, pitch, distance, fish)
	var gap := (a - b).abs()
	if gap.x > 0.17 or gap.y > 0.24:
		return 0.0
	var best := 0.0
	var best_score := gap.x
	for offset in [-0.95, 0.95, -1.35, 1.35, -0.55, 0.55]:
		var sep := screen_separation(focus, yaw + offset, pitch, distance, player, fish)
		var score: float = sep - absf(offset) * 0.025 - absf(offset - previous) * 0.008
		if score > best_score:
			best_score = score
			best = offset
	return best
