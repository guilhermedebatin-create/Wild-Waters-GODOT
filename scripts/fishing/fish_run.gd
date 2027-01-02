class_name FishRun
extends RefCounted
## Trajetória no plano XZ. A câmera só converte o gesto para a tela.
const FightConfig := preload("res://scripts/fishing/fight_settings.gd")
const FishProfile := preload("res://scripts/fishing/fish_fight_profile.gd")
const ScreenMotion := preload("res://scripts/fishing/fish_screen_motion.gd")
const Style := FishProfile.Estilo

var heading := Vector2.ZERO
var next_heading := Vector2.ZERO
var velocity := Vector2.ZERO
var screen_motion := ScreenMotion.new()
var target := Vector2.ZERO
var preview := Vector2.ZERO
var input := Vector2.ZERO
var incoming := false
var next_incoming := false
var final_run := false
var final_spent := false
var side := 0
var _next_side := 1
var burst := 0.0
var alignment := 0.0
var speed := 0.0
var previous_target := Vector2.ZERO
var maneuver := 0
var profile: FishProfile

func _init(p: FishProfile = null) -> void:
	profile = p if p != null else FishProfile.new()

func screen(world: Vector2, right: Vector2, camera: Camera3D, point: Vector3) -> Vector2:
	if world.is_zero_approx(): return Vector2.ZERO
	if is_instance_valid(camera) and not camera.is_position_behind(point):
		var ahead := point + Vector3(world.x, 0., world.y) * 0.1
		var on_screen := camera.unproject_position(ahead) - camera.unproject_position(point)
		if on_screen.length_squared() > 0.000001: return on_screen.normalized()
	return Vector2(world.dot(right), world.dot(Vector2(-right.y, right.x))).normalized()

func plan(origin: Vector2, away: Vector2, obstacles: Array, water: Callable, final: bool, distance: float) -> void:
	_next_side = -side if side != 0 else (-1 if randf() < 0.5 else 1)
	next_incoming = not final and maneuver > 0 and not incoming and distance > 2.5 and randf() < profile.chance_investida
	var angle := randf_range(46., 101.)
	match profile.estilo:
		Style.DARDOS: angle = randf_range(68., 118.)
		Style.RESISTENTE, Style.MERGULHADOR: angle = randf_range(15., 67.)
		Style.PLANADOR: angle = randf_range(76., 106.)
		Style.DOMINANTE: angle = randf_range(12., 54.) if maneuver % 3 == 0 else randf_range(70., 115.)
	if final: angle = randf_range(12., 48.)
	if next_incoming: angle = randf_range(150., 174.)
	var direction := away.rotated(deg_to_rad(angle * _next_side))
	# Procura a borda livre da cobertura, só antes de sinalizar a manobra.
	if not next_incoming and not final and profile.estilo == Style.ZIGUE_ZAGUE:
		var nearest := 5.0
		for obstacle in obstacles:
			var offset := Vector2(obstacle.x, obstacle.z) - origin
			var gap := offset.length() - float(obstacle.r)
			if gap > 0.7 and gap < nearest and offset.normalized().dot(direction) > 0.25:
				nearest = gap
				direction = offset.normalized().rotated(_next_side * atan2(float(obstacle.r) + .35, gap))
	# Não anuncia uma corrida para a margem, uma pedra ou o casco.
	for turn in [0., 40., -40., 85., -85., 135., -135., 180.]:
		var candidate := direction.rotated(deg_to_rad(float(turn) * _next_side))
		if water.call(origin + candidate * .45) and water.call(origin + candidate * 1.3):
			direction = candidate
			break
	next_heading = direction
	if absf(away.cross(direction)) > .01: _next_side = int(signf(away.cross(direction)))
	next_incoming = distance > 2.5 and direction.dot(away) < -.73

func start(final: bool = false) -> void:
	maneuver += 1
	side = _next_side
	previous_target = target
	heading = next_heading
	incoming = next_incoming
	next_heading = Vector2.ZERO
	preview = Vector2.ZERO
	final_run = final
	final_spent = final_spent or final
	burst = 1.0

func stop() -> void:
	screen_motion.reset()
	alignment = 0.
	heading = Vector2.ZERO
	next_heading = Vector2.ZERO
	velocity = Vector2.ZERO
	target = Vector2.ZERO
	preview = Vector2.ZERO
	burst = 0.
	speed = 0.
	incoming = false
	final_run = false

func duration(energy: float, settings: FightConfig) -> float:
	var base := profile.intervalo * randf_range(.83, 1.16) / settings.ritmo
	if incoming: base = minf(base, 1.03)
	return clampf(base * lerpf(.84, 1., energy), .76, 4.0)

func advance(age: float, energy: float, settings: FightConfig, pos: Vector2, anchor: Vector2, radius: float) -> void:
	# Direção absoluta durante a arrancada. A linha limita a distância radial,
	# mas o peixe ainda pode contornar o pescador com a energia tangencial.
	var u := age / profile.duracao_impulso
	burst = 1.0 - smoothstep(0., 1., u)
	var course := heading
	if not incoming:
		match profile.estilo:
			Style.SERPENTINA: course = heading.rotated(.47 * sin(age * 6.))
			Style.PLANADOR: course = heading.rotated(side * .38 * sin(age * 1.8))
			Style.DARDOS: course = heading.rotated(side * .24 * sin(age * 5.5))
	var scale := lerpf(.61, 1., energy) if not final_run else 1.05
	speed = profile.velocidade * scale * lerpf(1., profile.impulso, burst) * settings.ritmo
	velocity = along_line(course, speed, pos - anchor, radius, side)

func prediction(energy: float, settings: FightConfig, radial: Vector2, radius: float, final: bool) -> Vector2:
	var after_burst := energy - minf(energy * .65, settings.custo_arrancada / profile.resistencia)
	var scale := 1.05 if final else lerpf(.61, 1., after_burst)
	var next_speed := profile.velocidade * scale * profile.impulso * settings.ritmo
	return along_line(next_heading, next_speed, radial, radius, _next_side).normalized()

## A previsão e a arrancada usam o mesmo limite de linha, inclusive em arcos.
static func along_line(course: Vector2, pace: float, radial: Vector2, radius: float, turn: int) -> Vector2:
	var outward := radial.normalized()
	var straight := course.dot(outward)
	if straight > 0.:
		# Acelera ao longo do arco, em vez de bater num limite lateral.
		var room := clampf((radius - radial.length() + .35) / maxf(.28, pace * .24), 0., 1.)
		# O lado do arco permanece estável enquanto a linha estiver esticada.
		# A projeção livre troca de sinal ao cruzar o raio e faria a seta oscilar.
		if room < 1.:
			var tangent := outward.rotated(turn * PI * .5)
			course = outward * straight * room + tangent * sqrt(maxf(0., 1. - pow(straight * room, 2.)))
			pace = minf(pace, maxf(1.25, radial.length() * 2.65))
	elif radial.length() < 1.6:
		course = course.lerp(outward, 1.0 - smoothstep(.55, 1.6, radial.length())).normalized()
	var result := course * pace
	# Corrige a distância aos poucos ao recolher a linha.
	if radial.length() > radius + .35:
		result -= outward * minf(3., (radial.length() - radius) * 2.7)
	return result
