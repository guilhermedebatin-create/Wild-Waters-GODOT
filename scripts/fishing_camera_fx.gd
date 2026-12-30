extends RefCounted
## Camera framing and temporary occluder fading for the fishing battle.

var _candidates: Array[MeshInstance3D] = []
var _tracked: Dictionary = {}
var _active := false

static func fit_distance(focus: Vector3, camera_basis: Basis, points: Array[Vector3], fov: float, aspect: float) -> float:
	var half_tan := tan(deg_to_rad(fov * 0.5))
	var result := 3.8
	for point in points:
		var local := camera_basis.inverse() * (point - focus)
		# Reserve room for the character, fish and HUD around each point.
		var horizontal := (absf(local.x) + 0.55) / maxf(0.01, half_tan * aspect * 0.76)
		var vertical := (absf(local.y) + 0.85) / maxf(0.01, half_tan * 0.72)
		result = maxf(result, local.z + maxf(horizontal, vertical))
	return result

func update_occlusion(delta: float, active: bool, camera_pos: Vector3, points: Array[Vector3], roots: Array[Node]) -> void:
	if active and not _active:
		_candidates.clear()
		for root in roots:
			if not is_instance_valid(root):
				continue
			if root is MeshInstance3D:
				_candidates.append(root as MeshInstance3D)
			for child in root.find_children("*", "MeshInstance3D", true, false):
				_candidates.append(child as MeshInstance3D)
	_active = active
	var blocked: Dictionary = {}
	if active:
		for mesh in _candidates:
			if not is_instance_valid(mesh) or not mesh.is_visible_in_tree():
				continue
			var bounds: AABB = (mesh.global_transform * mesh.get_aabb()).grow(0.12)
			for point in points:
				if bounds.intersects_segment(camera_pos, point) != null:
					var id := mesh.get_instance_id()
					blocked[id] = true
					if not _tracked.has(id):
						_tracked[id] = {"mesh": mesh, "base": mesh.transparency}
					break
	for id in _tracked.keys():
		var entry: Dictionary = _tracked[id]
		var mesh := entry["mesh"] as MeshInstance3D
		if not is_instance_valid(mesh):
			_tracked.erase(id)
			continue
		var base: float = entry["base"]
		var target := lerpf(base, 1.0, 0.84) if blocked.has(id) else base
		mesh.transparency = lerpf(mesh.transparency, target, 1.0 - exp(-12.0 * delta))
		if not blocked.has(id) and absf(mesh.transparency - base) < 0.005:
			mesh.transparency = base
			_tracked.erase(id)

func restore() -> void:
	for entry_raw in _tracked.values():
		var entry: Dictionary = entry_raw
		var mesh := entry["mesh"] as MeshInstance3D
		if is_instance_valid(mesh):
			mesh.transparency = float(entry["base"])
	_tracked.clear()
	_candidates.clear()
	_active = false
