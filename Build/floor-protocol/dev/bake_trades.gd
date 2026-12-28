extends SceneTree
## Run after bake_cast_detail.gd. This is a separate skin layer, not a
## character replacement. A different employee using 07 keeps their polo.
const STAFF=preload("res://scripts/staff_avatar.gd")
const OUT="res://assets/cast_detail/trades/"
const ROLES={
	"repair":["07",preload("res://dev/cast/line_vest.gd")],
	"gardenia":["29_Female",preload("res://dev/cast/gardenia.gd")],
	"returning":["29_Female",preload("res://dev/cast/gardenia.gd")],
	"nurse":["24_Female_Doctor",preload("res://dev/cast/fob.gd")],
	"double_bell":["23_Female_Doctor",preload("res://dev/cast/two_bells.gd")],
}
func _initialize(): run.call_deferred()

func run():
	if DirAccess.make_dir_recursive_absolute(OUT)!=OK: quit(1); return
	var selected=[]
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--"): continue
		if arg not in ROLES:
			push_error("Unknown trade: "+arg); quit(1); return
		if arg not in selected: selected.append(arg)
	for role in ROLES:
		if not selected.is_empty() and role not in selected: continue
		var source=ROLES[role]
		var model=STAFF.new()
		root.add_child(model)
		model.build(false,3,"cast/psx/Character_"+source[0])
		if not model.detailed_face: model.install_detail(true)
		var kit=source[1].new()
		kit.prepare(model.detailed_face)
		if role in ["gardenia","returning"]:
			kit.satchel()
			kit.brooch(-1. if role=="gardenia" else 1.)
		else: kit.cut()
		if kit.uncovered>0:
			push_error("Check garment fit: "+role+" / "+str(kit.uncovered))
			quit(1); return
		var mesh=kit.finish(role)
		mesh.set_meta("costume",model.appearance)
		if ResourceSaver.save(mesh,OUT+role+".res",ResourceSaver.FLAG_COMPRESS)!=OK:
			push_error("Could not save "+role); quit(1); return
		print(role," vertices=",mesh.surface_get_array_len(0)," faces=",mesh.surface_get_array_index_len(0)/3)
		model.free()
	quit()
