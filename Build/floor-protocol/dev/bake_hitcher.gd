extends SceneTree
const Cast=preload("res://dev/sculpt_hitcher.gd")

func _initialize():
	var parts=MeshLibrary.new()
	for name in ["mask","marble","case"]:
		var index=parts.get_last_unused_item_id()
		parts.create_item(index)
		parts.set_item_name(index,name)
		parts.set_item_mesh(index,Cast.new().make(name))
	if ResourceSaver.save(parts,"res://assets/plus_one/hitcher.res",ResourceSaver.FLAG_COMPRESS)!=OK:
		quit(1)
		return
	print("PLUS_OK hitcher")
	quit()
