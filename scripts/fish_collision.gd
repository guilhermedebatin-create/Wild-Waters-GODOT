extends RefCounted
## Cápsulas orientadas para separar corpos de peixes e o casco do barco.

static func capsule(pos: Vector3, yaw: float, half_length: float, radius: float) -> Dictionary:
	var axis := Vector3(sin(yaw), 0.0, cos(yaw)) * half_length
	return {"a": pos - axis, "b": pos + axis, "r": radius}

static func fish_capsule(pos: Vector3, yaw: float, species: Dictionary) -> Dictionary:
	var scale := clampf(float(species.get("scale", 1.0)) * 1.15, 0.45, 3.0)
	var wide := 1.35 if str(species.get("body_shape", "")) == "ray" else 1.0
	return capsule(pos, yaw, 0.22 * scale, 0.13 * scale * wide)

static func separation(a: Dictionary, b: Dictionary, fallback: Vector3) -> Vector3:
	var points := Geometry3D.get_closest_points_between_segments(a["a"], a["b"], b["a"], b["b"])
	var diff: Vector3 = points[0] - points[1]
	var dist := diff.length()
	var overlap := float(a["r"]) + float(b["r"]) - dist
	if overlap <= 0.0:
		return Vector3.ZERO
	var direction := diff / dist if dist > 0.0001 else fallback.normalized()
	return direction * overlap
