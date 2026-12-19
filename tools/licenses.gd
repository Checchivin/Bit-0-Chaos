extends SceneTree
func _initialize() -> void:
	var file := FileAccess.open("res://docs/GODOT-LICENSE.txt",FileAccess.WRITE)
	file.store_string(Engine.get_license_text()); file.close()
	file=FileAccess.open("res://docs/GODOT-THIRD-PARTY.json",FileAccess.WRITE)
	file.store_string(JSON.stringify({"copyrights":Engine.get_copyright_info(),"licenses":Engine.get_license_info()},"\t")); file.close()
	quit()
