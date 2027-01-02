class_name FishScreenMotion
extends RefCounted
## Estado por fisgada. Todas as projeções usam o centro do corpo, depois das colisões.
const FightConfig := preload("res://scripts/fishing/fight_settings.gd")

var direction := Vector2.ZERO
var protected_direction := Vector2.ZERO
var quiet := false
var _guard_left := 0.
var _last_from := Vector3.ZERO
var _last_to := Vector3.ZERO
var _last_pixel := Vector2.ZERO
var _last_motion := Vector2.ZERO

func reset() -> void:
	direction = Vector2.ZERO
	protected_direction = Vector2.ZERO
	_guard_left = 0.
	quiet = false

func sample(start: Vector3, end: Vector3, camera: Camera3D, dt: float, cfg: FightConfig) -> Vector2:
	if dt <= 0. or camera.is_position_behind(start) or camera.is_position_behind(end):
		return _pause()
	# A mesma câmera nos dois pontos cancela translação, órbita, zoom e recuo.
	var origin := camera.unproject_position(start)
	var pixel := camera.unproject_position(end)
	var motion := pixel - origin
	var height := camera.get_viewport().get_visible_rect().size.y
	var minimum := maxf(.0001, cfg.velocidade_minima_tela * height / 1080. * dt)
	if motion.length() < minimum:
		return _pause()

	var wanted := motion
	var rotation := 0.
	if not direction.is_zero_approx() and start.is_equal_approx(_last_to) and not camera.is_position_behind(_last_from):
		# Reprojeta o passo anterior para distinguir um giro da câmera de uma curva do peixe.
		var previous := origin - camera.unproject_position(_last_from)
		if previous.length_squared() > .000001:
			rotation = _last_motion.angle_to(previous)
		var camera_shift := origin - _last_pixel
		wanted += camera_shift * (1. - cfg.compensacao_camera * .01)
		if wanted.length() < minimum:
			return _pause()
	else:
		reset()

	_guard_left = maxf(0., minf(_guard_left, cfg.tolerancia_camera) - dt)
	if _guard_left <= 0.:
		protected_direction = Vector2.ZERO
		if absf(rotation) >= deg_to_rad(cfg.giro_minimo_camera) * dt and cfg.tolerancia_camera > 0.:
			protected_direction = direction
			_guard_left = cfg.tolerancia_camera

	quiet = false
	_last_from = start
	_last_to = end
	_last_pixel = pixel
	_last_motion = motion
	# O filtro acompanha imediatamente a rotação da vista. Só suaviza o nado.
	var target := wanted.normalized()
	var lag := target.angle_to(direction.rotated(rotation))
	if direction.is_zero_approx() or absf(lag) >= PI * .5 or cfg.suavizacao_direcao <= 0.:
		direction = target
	else:
		var limit := deg_to_rad(cfg.atraso_maximo)
		direction = target.rotated(clampf(lag * exp(-dt / cfg.suavizacao_direcao), -limit, limit))
	return direction

func _pause() -> Vector2:
	reset()
	quiet = true
	return Vector2.ZERO
