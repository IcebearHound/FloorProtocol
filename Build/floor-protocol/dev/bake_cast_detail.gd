extends SceneTree
## Rebuild the dressed, articulated skins in the current project. Keep the
## original bind tables and animation paths for packed and dynamic actors.
const Cast=preload("res://scripts/cast.gd")
const Library=preload("res://scripts/asset_library.gd")
const Binder=preload("res://dev/cast/bind.gd")

func _initialize(): call_deferred("run")

func run():
	var stage=Node3D.new()
	root.add_child(stage)
	var library=Library.new()
	var skins=Binder.new()
	var selected=OS.get_cmdline_user_args()
	for entry in Cast.employees():
		var id=entry.key.get_file().trim_prefix("Character_")
		if not selected.is_empty() and not id in selected: continue
		if not skins.fits.has(id):
			push_error("Missing cast measurements for "+id); quit(1); return
		var model=library.instantiate(entry.key)
		stage.add_child(model)
		Cast.fit(model,entry.key)
		var meshes=model.find_children("*","MeshInstance3D",true,false)
		if meshes.size()!=1 or meshes[0].mesh.get_surface_count()!=1:
			push_error("Unexpected body topology "+id); quit(1); return
		var node=meshes[0]
		var rig=node.get_node(node.skeleton)
		var bone=node.skin.get_bind_bone(0)
		if bone<0: bone=rig.find_bone(node.skin.get_bind_name(0))
		var rest=rig.global_transform*rig.get_bone_global_pose(bone)*node.skin.get_bind_pose(0)
		skins.collect(id,node,rest)
		model.free()
	for id in selected:
		if not skins.models.has(id): push_error("Unknown cast ID "+id); quit(1); return
	if not skins.prepare():
		skins.finish(); quit(1); return
	for id in skins.models:
		var mesh=skins.assemble(id)
		var error=ResourceSaver.save(mesh,Binder.DIR+id+".res",ResourceSaver.FLAG_COMPRESS)
		if error!=OK:
			push_error("Failed to bake "+id); skins.finish(); quit(1); return
		var count=0
		for i in mesh.get_surface_count(): count+=mesh.surface_get_array_len(i)
		print(id," vertices=",count," parts=",mesh.get_surface_count())
	skins.finish()
	print("BAKED_CAST ",skins.models.size())
	quit()
