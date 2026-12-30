extends RefCounted
## Coordenadas compartilhadas do mapa 1.0.

const LAKE_SCALE := 1.7320508
const SHORE_X := 4.2
const TERRAIN_MIN := Vector2(-80.0, -55.0)
const TERRAIN_MAX := Vector2(32.0, 55.0)

static func terrain_axis(lo: float, hi: float, steps: int) -> PackedFloat32Array:
	var axis := PackedFloat32Array()
	for i in range(20):
		axis.append(lerpf(-190.0, lo, float(i) / 20.0))
	for i in range(steps + 1):
		axis.append(lerpf(lo, hi, float(i) / float(steps)))
	for i in range(1, 21):
		axis.append(lerpf(hi, 190.0, float(i) / 20.0))
	return axis

static func lake_to_world(p: Vector2) -> Vector2:
	return Vector2(SHORE_X + (p.x - SHORE_X) * LAKE_SCALE, p.y * LAKE_SCALE)

static func world_to_lake(p: Vector2) -> Vector2:
	return Vector2(SHORE_X + (p.x - SHORE_X) / LAKE_SCALE, p.y / LAKE_SCALE)

static func lake_point(p: Vector3) -> Vector3:
	var q := lake_to_world(Vector2(p.x, p.z))
	return Vector3(q.x, p.y, q.y)

static func road_distance(p: Vector2) -> float:
	# Distância normalizada até a borda da estrada mais próxima.
	var paths := [
		[Vector2(58, -9), Vector2(44, -4), Vector2(30, 0), Vector2(22, 0), Vector2(16, 0.3), Vector2(10, 0.1), Vector2(6.5, 3.5), Vector2(3.8, 3.5)],
		[Vector2(10, 0.1), Vector2(9, -3.4), Vector2(10.6, -6.2), Vector2(16.1, -5.9)],
		[Vector2(11.5, 0.2), Vector2(12.2, 3.0), Vector2(14.2, 5.7)],
		[Vector2(6.5, 3.5), Vector2(7.0, 8.0), Vector2(6.8, 11.5), Vector2(11.7, 12.5)]
	]
	var best := 10.0
	for i in range(paths.size()):
		var path: Array = paths[i]
		var width := 1.35 if i == 0 else 0.80
		for j in range(path.size() - 1):
			var a: Vector2 = path[j]
			var b: Vector2 = path[j + 1]
			var ab := b - a
			var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
			best = minf(best, p.distance_to(a + ab * t) / width)
	return best

static func camp_rocks() -> Array[Vector4]:
	# Centro X/Z e raios da base. A abertura leste fica livre para a estrada.
	return [
		Vector4(22, -15, 4.4, 4.0), Vector4(25, -10, 4.0, 4.7),
		Vector4(28, -5.5, 3.0, 3.4), Vector4(28, 6.8, 3.4, 3.7),
		Vector4(25, 12.5, 4.3, 4.8), Vector4(21, 18.5, 5.2, 3.6),
		Vector4(12, 22, 5.8, 3.0), Vector4(5, 23.5, 3.8, 3.0),
		Vector4(13, -20.5, 6.0, 3.4), Vector4(5.5, -23, 3.8, 3.0)
	]

static func camp_rock_blocked(x: float, z: float) -> bool:
	var p := Vector2(x, z)
	for segment in camp_wall_segments():
		var a: Vector2 = segment[0]
		var b: Vector2 = segment[1]
		var ab := b - a
		var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		if p.distance_to(a + ab * t) < 0.78:
			return true
	for gatepost in [Vector2(28, -2.8), Vector2(28, 2.8)]:
		if Vector2(x, z).distance_to(gatepost) < 1.15:
			return true
	for rock in camp_rocks():
		var d := Vector2((x - rock.x) / rock.z, (z - rock.y) / rock.w)
		if d.length_squared() < 0.65:
			return true
	return false

static func camp_wall_segments() -> Array:
	return [
		[Vector2(5.5, -23), Vector2(13, -20.5)],
		[Vector2(13, -20.5), Vector2(22, -15)],
		[Vector2(22, -15), Vector2(25, -10)],
		[Vector2(25, -10), Vector2(28, -5.5)],
		[Vector2(28, 6.8), Vector2(25, 12.5)],
		[Vector2(25, 12.5), Vector2(21, 18.5)],
		[Vector2(21, 18.5), Vector2(12, 22)],
		[Vector2(12, 22), Vector2(5, 23.5)]
	]

static func distant_relief(x: float, z: float) -> float:
	var distance := maxf(absf(x + 25.0) - 62.0, absf(z) - 46.0)
	var mask := smoothstep(0.0, 26.0, distance)
	var rolling := 1.15 + sin(x * 0.075 + z * 0.036) * 0.65
	rolling += sin(z * 0.091 - x * 0.045) * 0.46
	return mask * maxf(0.0, rolling)

static func in_lake_bounds(x: float, z: float) -> bool:
	return x > -65.0 and x < 3.2 and absf(z) < 43.0
