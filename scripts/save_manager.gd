extends Node

var folder: String
var world: Dictionary

func select(id: String):
	folder = "user://worlds/" + id.validate_filename().left(40) + "/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder+"players"))
	world = read("world.json")
	if world.is_empty():
		world = {"seed":randi(),"flags":{},"stations":{"workbench":0,"med_station":0,"intel_desk":0}}

func read(path: String) -> Dictionary:
	if not FileAccess.file_exists(folder+path):
		return {}
	var data = JSON.parse_string(FileAccess.get_file_as_string(folder+path))
	return data if data is Dictionary else {}

func write(path: String,data: Dictionary):
	var file := FileAccess.open(folder+path+".tmp",FileAccess.WRITE)
	if file == null:
		push_error("Cannot save "+path)
		return
	file.store_string(JSON.stringify(data))
	file.close()
	var dir := DirAccess.open(folder)
	if dir.rename(path+".tmp",path) != OK:
		push_error("Cannot commit "+path)

func save_world():
	world.time = Time.get_unix_time_from_system()
	write("world.json",world)

func read_player(id: String) -> Dictionary:
	return read("players/"+id+".json")

func write_player(id: String,data: Dictionary):
	write("players/"+id+".json",data)
