extends SceneTree
## A sidecar can change twice within one second or be touched without an edit.
## Use a private, previously absent test folder instead of changing real assets.
const Cache=preload("res://scripts/prepared_interactions.gd")

func _initialize():
	var path="user://menu-inputs-"+str(OS.get_process_id())
	if DirAccess.make_dir_absolute(path)!=OK:
		quit(1); return
	var file=path+"/item.res.import"
	var sibling=path+"/item.res"
	var ok=write(sibling,"mesh") and write(file,"compress/mode=1")
	var initial=inputs(path)
	if not initial.has(file) or not initial.has(sibling):
		ok=false
	else:
		ok=ok and initial[file][0]==0 and not initial[file][1].is_empty()
		ok=ok and initial[sibling][0]==FileAccess.get_modified_time(sibling) and initial[sibling][0]>0
		ok=ok and write(file,"compress/mode=1") and initial==inputs(path)
		ok=ok and write(file,"compress/mode=2") and initial!=inputs(path)
	DirAccess.remove_absolute(file)
	ok=ok and initial!=inputs(path) and not inputs(path).has(file)
	DirAccess.remove_absolute(sibling)
	DirAccess.remove_absolute(path)
	print("MENU_SIDECAR content_only=",ok)
	quit(0 if ok else 1)

func inputs(path: String) -> Dictionary:
	var found={}
	Cache.collect_inputs(path,found)
	return found

func write(path: String,value: String) -> bool:
	var file=FileAccess.open(path,FileAccess.WRITE)
	if file==null: return false
	file.store_string(value)
	file.close()
	return true
