class_name MapLibrary
extends RefCounted
## Lists, loads, saves, duplicates and deletes map files, then reloads Registry so changes are playable.
## Saving goes to res://maps in editor runs, else to the user data folder (Paths.data_dir()/maps).

var res_dir: String = "res://maps"
var user_dir: String = Paths.data_dir().path_join("maps")
var save_dir_override: String = ""  ## tests only


func save_dir() -> String:
	if not save_dir_override.is_empty():
		return save_dir_override
	return res_dir if OS.has_feature("editor") else user_dir


## [{id, name, path, editable}] sorted by id; user files override res files with the same id.
func list() -> Array[Dictionary]:
	var by_id: Dictionary = {}
	for dir: String in [res_dir, user_dir]:
		if not DirAccess.dir_exists_absolute(dir):
			continue
		for f: String in DirAccess.get_files_at(dir):
			if not f.ends_with(".json"):
				continue
			var path: String = dir.path_join(f)
			var d: Dictionary = Registry.load_json(path)
			if not d.is_empty():
				by_id[d["id"]] = {"id": d["id"], "name": str(d.get("name", d["id"])), "path": path,
					"editable": is_editable(path)}
	var ids: Array = by_id.keys()
	ids.sort()
	var out: Array[Dictionary] = []
	for id: String in ids:
		out.append(by_id[id])
	return out


func is_editable(path: String) -> bool:
	var dir: String = path.get_base_dir()
	return dir == user_dir or dir == save_dir() or (dir == res_dir and OS.has_feature("editor"))


func load_map(path: String) -> EditorMap:
	var d: Dictionary = Registry.load_json(path)
	if d.is_empty():
		return null
	var m := EditorMap.new()
	m.from_dict(d)
	return m


## Writes <save_dir>/<id>.json. Returns the error code (OK on success) and reloads Registry.
func save(m: EditorMap) -> Error:
	var id: String = str(m.meta.get("id", ""))
	if id.is_empty() or not MapValidator._id_ok(id):
		return ERR_INVALID_PARAMETER
	DirAccess.make_dir_recursive_absolute(save_dir())
	var f := FileAccess.open(save_dir().path_join(id + ".json"), FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(m.to_json())
	f.close()
	m.dirty = false
	Registry.reload()
	return OK


## Copies a map file to a new id (saved in save_dir). Returns the new id, "" on failure.
func duplicate(path: String, new_id: String) -> String:
	var m: EditorMap = load_map(path)
	if m == null:
		return ""
	m.set_id(new_id)
	m.meta["name"] = str(m.meta.get("name", "")) + " copy"
	return new_id if save(m) == OK else ""


## Deletes an editable map file. Returns false for read-only files.
func delete(path: String) -> bool:
	if not is_editable(path) or not FileAccess.file_exists(path):
		return false
	if DirAccess.remove_absolute(path) != OK:
		return false
	Registry.reload()
	return true
