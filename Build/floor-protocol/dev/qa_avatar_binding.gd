extends SceneTree
var rows=[]
func _initialize(): call_deferred("run")
func inspect(n: Node,row: Dictionary):
	if n is Skeleton3D:
		row.rigs.append({"path":str(n.get_path()),"bones":n.get_bone_count()})
	if n is MeshInstance3D and n.mesh and n.is_visible_in_tree():
		var rig=n.get_node_or_null(n.skeleton) as Skeleton3D
		var info={"path":str(n.get_path()),"rig":str(n.skeleton),"resolved":rig!=null,"binds":n.skin.get_bind_count() if n.skin else 0,"vertices":0,"weighted":0}
		for s in range(n.mesh.get_surface_count()):
			var a=n.mesh.surface_get_arrays(s); info.vertices+=a[Mesh.ARRAY_VERTEX].size()
			if a[Mesh.ARRAY_WEIGHTS]!=null:
				var stride=int(a[Mesh.ARRAY_WEIGHTS].size()/a[Mesh.ARRAY_VERTEX].size())
				for v in range(a[Mesh.ARRAY_VERTEX].size()):
					var total=0.0
					for j in range(stride): total+=a[Mesh.ARRAY_WEIGHTS][v*stride+j]
					if absf(total-1)<.01: info.weighted+=1
		row.meshes.append(info)
	for c in n.get_children(): inspect(c,row)
func run():
	var failures=[]
	var keys=["characters/receptionist","characters/security","characters/technician","characters/employee"]
	for e in load("res://scripts/cast.gd").employees(): keys.append(e.key)
	for key in keys:
		var avatar=load("res://scripts/staff_avatar.gd").new(); root.add_child(avatar); avatar.build(false,3,key)
		avatar.set_process(false); avatar.animation.pause()
		var row={"key":key,"rigs":[],"meshes":[],"animated":avatar.animated_bones,"skeleton_cached":avatar.skeleton!=null}
		inspect(avatar.model,row)
		# The fifth-day service module uses the final Skin palm rather than
		# a generated grip. Check that every selectable appearance supplies it.
		if key.begins_with("cast/"):
			var pose=preload("res://scripts/actor_equipment.gd").new()
			avatar.add_child(pose)
			if avatar.skeleton:
				pose.build({"avatar":avatar},avatar.skeleton)
				if pose.chains.has("right"): pose.cache_well_palm_skin()
			row.palm_surfaces=pose.well_palm_surfaces.size()
			if row.palm_surfaces==0 or pose.well_palm_surfaces.any(func(part): return not part.source.get_ref().get_skin_reference()):
				failures.append(key)
		rows.append(row); avatar.free()
	var folder=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	var file=FileAccess.open((folder if not folder.is_empty() else "res://qa").path_join("avatar-binding.json"),FileAccess.WRITE); file.store_string(JSON.stringify(rows,"  ")); file.close()
	print("AVATAR_BINDING_AUDIT ",rows.size()," avatars; missing palm Skin: ",failures); quit(0 if failures.is_empty() else 1)
