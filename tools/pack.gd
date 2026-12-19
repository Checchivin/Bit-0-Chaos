extends SceneTree
func _initialize() -> void:
	var packer := PCKPacker.new()
	var result: Error = packer.pck_start("res://builds/Bit-O-Chaos Dev.app/Contents/MacOS/Bit-O-Chaos.pck")
	if result!=OK: quit(1); return
	for folder: String in ["scenes","scripts","resources","assets/sprites","assets/audio",".godot/imported"]:
		add_folder(packer,folder)
	for file: String in ["project.godot",".godot/global_script_class_cache.cfg",".godot/uid_cache.bin"]:
		if FileAccess.file_exists("res://"+file): packer.add_file("res://"+file,"res://"+file)
	result=packer.flush(); print("Development pack: ",error_string(result)); quit(0 if result==OK else 1)
func add_folder(packer: PCKPacker, path: String) -> void:
	var directory := DirAccess.open("res://"+path)
	for file: String in directory.get_files():
		var source: String="res://"+path+"/"+file
		var result: Error=packer.add_file(source,source)
		if result!=OK: push_error("Pack failed: "+source)
	for folder: String in directory.get_directories(): add_folder(packer,path+"/"+folder)
