extends SceneTree
## --headless --script res://dev/qa_juggernaut.gd
const Cast=preload("res://scripts/cast.gd")
const Library=preload("res://scripts/asset_library.gd")
const Avatar=preload("res://scripts/staff_avatar.gd")
const KEY="cast/juggernaut/Blood Juggernaut/Blood Juggernaut "
var failures=0

func _initialize(): call_deferred("run")

func check(ok: bool,message: String):
	if not ok:
		failures+=1
		push_error(message)

func run():
	var path=Library.new().manifest.models[KEY]
	var textures=[]
	for dep in ResourceLoader.get_dependencies(path): textures.append(dep.get_slice("::",2))
	for name in ["low casco dolor","cuerpo metal","hombreras","Low Rodilleras"]:
		check(path.get_base_dir()+"/Textures/"+name+".png" in textures,"Broken FBX dependency: "+name)
	for pass_index in 2:
		var actor=Avatar.new()
		root.add_child(actor)
		actor.build(true,3,KEY)
		actor.set_process(false)
		var rig=actor.skeleton
		var mesh=rig.get_child(0)
		check(actor.animated_bones==15 and mesh.skin.get_bind_count()==15,"Missing arm or ankle joints")
		if not pass_index: check_surfaces(mesh)
		for clip in ["idle","inspect","walk","run"]:
			check_contact(actor,mesh,clip)
		actor.free()
	await process_frame
	preload("res://scripts/resource_cache_lifecycle.gd").release()
	print("JUGGERNAUT cold and cached: ",failures," failures")
	quit(1 if failures else 0)

func check_surfaces(node: MeshInstance3D):
	check(node.mesh.get_surface_count()==4,"Expected four distinct materials")
	for s in node.mesh.get_surface_count():
		var a=node.mesh.surface_get_arrays(s)
		var weights=a[Mesh.ARRAY_WEIGHTS]
		var ids=a[Mesh.ARRAY_BONES]
		var good=true
		for i in a[Mesh.ARRAY_VERTEX].size():
			var total=0.
			for j in 4:
				var index=i*4+j
				total+=weights[index]
				if s==3 and weights[index]>.001 and ids[index] not in [0,7,8,9,10]:
					good=false
			if absf(total-1.)>.001: good=false
		check(good,"Incorrect skin weights on surface "+str(s))

func check_contact(actor,node,clip):
	var player=actor.animation
	player.play("motion/"+clip)
	player.pause()
	var low=INF
	var high=-INF
	var width=0.
	for i in 24:
		player.seek(player.current_animation_length*i/24.,true)
		var box=Cast.posed_bounds(node,actor)
		low=minf(low,box.position.y)
		high=maxf(high,box.position.y)
		width=maxf(width,box.size.x)
	check(low>=-.006 and high<=(.035 if clip=="run" else .006),clip+": floor contact")
	check(width<1.85,clip+": outstretched arms")
	print("CONTACT ",clip," floor in metres ",low," to ",high,", span ",width)
