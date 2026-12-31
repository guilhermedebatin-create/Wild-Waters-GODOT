extends RefCounted
## JSON saves with a previous valid copy for recovery.

static func read_save(path: String) -> Dictionary:
	for candidate in [path, path + ".bak"]:
		if not FileAccess.file_exists(candidate):
			continue
		var file := FileAccess.open(candidate, FileAccess.READ)
		if file == null:
			continue
		var json := JSON.new()
		var error := json.parse(file.get_as_text())
		file.close()
		if error != OK:
			continue
		var parsed: Variant = json.data
		if parsed is Dictionary and (parsed as Dictionary).get("fishing") is Dictionary:
			return parsed as Dictionary
	return {}

static func write_save(path: String, data: Dictionary) -> bool:
	var temp := path + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		push_warning("Não foi possível abrir o arquivo temporário de save: " + temp)
		return false
	file.store_string(JSON.stringify(data))
	file.flush()
	file.close()
	var destination := ProjectSettings.globalize_path(path)
	var temporary := ProjectSettings.globalize_path(temp)
	var backup := destination + ".bak"
	# Preserve the current valid save before replacing it.
	if FileAccess.file_exists(path) and not read_save(path).is_empty():
		if DirAccess.copy_absolute(destination, backup) != OK:
			push_warning("Não foi possível criar o backup do save.")
			return false
	if DirAccess.rename_absolute(temporary, destination) != OK:
		push_warning("Não foi possível finalizar o save: " + path)
		return false
	return true

static func delete_save(path: String) -> void:
	for candidate in [path, path + ".bak", path + ".tmp"]:
		if FileAccess.file_exists(candidate):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(candidate))
