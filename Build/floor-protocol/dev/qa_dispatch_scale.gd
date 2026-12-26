extends "res://dev/qa_dispatch_rig.gd"
## Static and re-fitted B07 at campaign-scale offsets. For the actual
## host pickup, player camera and held-item change run qa_dispatch_counter.
const Street=preload("res://scripts/campaign/street_fittings.gd")
const Balance=preload("res://scripts/campaign/dispatch_balance.gd")
var spring=Balance.new()

func verify(ok: bool,what: String):
	if not ok: failed+=1
	print("PASS " if ok else "FAIL ",what)

func station() -> Node3D:
	var map=Node3D.new()
	root.add_child(map)
	map.position=Vector3(3020.,0.,86.)
	var room=map
	for key in ["Buildings","ParcelStation"]:
		var part=Node3D.new()
		part.name=key
		room.add_child(part)
		room=part
	var top=MeshInstance3D.new()
	var wood=BoxMesh.new()
	wood.size=Vector3(2.,.96,.65)
	top.name="DispatchCounter"
	top.mesh=wood
	top.position=Vector3(-42.6,.48,60.77)
	room.add_child(top)
	var courier=preload("res://scenes/neighborhood/npc_worker.tscn").instantiate()
	courier.name="驿站小方"
	room.add_child(courier)
	courier.position=top.position+Vector3(0,-.45,.39)
	var stamp=Time.get_ticks_usec()
	Street.build(map,"B07","Dispatch")
	counter=map.get_node("Dispatch/Counter")
	var hardware=counter.get_node("ParcelService")
	var triangles=0
	for i in hardware.mesh.get_surface_count(): triangles+=hardware.mesh.surface_get_array_index_len(i)/3.
	print("Dispatch build ",(Time.get_ticks_usec()-stamp)/1000.," ms surfaces=",hardware.mesh.get_surface_count()," triangles=",triangles)
	var host=map.get_node("Dispatch")
	var jobs=Street.steps(map).size()
	var digits=counter.get_node("Readout")
	digits.text="8741"
	verify(counter.global_position.distance_to(top.global_position+Vector3.UP*.48)<.002 and host.mesh.get_surface_count()<=5 and host.find_children("*","CollisionObject3D",true,false).is_empty(),"fresh V8 lot keeps the single counter anchor and no extra collision")
	var lamp=host.get_node("Downlight")
	var old_mesh=BoxMesh.new()
	host.mesh=old_mesh
	for what in ["ParcelService","WeighPlaten","PostalNeedle"]: counter.get_node(what).free()
	var updates=Street.steps(map)
	verify(updates.size()==jobs+1,"cached fixed scale needs exactly one refit")
	for update in updates:
		if update.get_method()=="refit_dispatch": update.call()
	verify(host.mesh!=old_mesh and host.get_node("Downlight")==lamp and counter.get_node("Readout")==digits and digits.text=="8741" and Street.steps(map).size()==jobs and counter.has_node("WeighPlaten"),"retire painted pointer; preserve live display, existing circuit and cache idempotency")
	var actor=preload("res://scripts/dialogue/dialogue_actor.gd").find_avatar(courier)
	actor.change_appearance("cast/psx/Character_08")
	actor.set_process(false)
	actor.animation.pause()
	shift=Shift.new()
	shift.attach(courier,actor,counter)
	box=Carton.aunt()
	counter.add_child(box)
	spring.bind(counter)
	shift.cache_palms()
	shift.rig.skeleton_updated.connect(observe)
	return map

func still(key: String,seat: float,offset: Vector3,at: Vector3,fov: float):
	box.visible=seat>=0.
	box.transform=Transform3D(Basis.IDENTITY,Shift.SCALE)*Shift.slide(maxf(0.,seat))
	camera.global_position=counter.to_global(offset)
	camera.look_at(counter.to_global(at))
	camera.fov=fov
	shift.serve(Vector3(.05,.56,1.27),box.visible,seat*.8,seat,-1.,.46)
	for i in 4: await RenderingServer.frame_post_draw
	if box.visible:
		var gap=box.position.y-Carton.HEIGHT-spring.pan.position.y-spring.pan.get_aabb().end.y
		print("DISPATCH_CONTACT ",key," surface=",gap," top=",lid," side=",side_panel)
		verify(absf(gap)<.001 and absf(lid)<.006 and absf(side_panel)<.006,"same carton touches scale and both palms")
	if not folder.is_empty(): root.get_texture().get_image().save_webp(folder.path_join(key+".webp"),false,.93)

func run():
	root.unfocusable=true
	root.position=Vector2i(-32000,-32000)
	camera=Camera3D.new()
	root.add_child(camera)
	camera.current=true
	var env=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("343338")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("dae6ff")
	env.ambient_light_energy=.41
	camera.environment=env
	var map=station()
	spring.weigh(Balance.AUNT,0.,.016)
	await still("loaded",0.,Vector3(.07,.621,1.334),Vector3(-.02,.228,0),51.)
	await still("desk",0.,Vector3(.18,.651,.984),Vector3(.37,.093,.042),39.)
	await still("glass",0.,Vector3(-.35,.41,.93),Vector3(-.715,.125,.237),33.)
	spring.weigh(Balance.AUNT,1.,.323)
	await still("slide",1.,Vector3(-.11,.572,1.01),Vector3(-.53,.292,.05),45.)
	verify(spring.reading>.6 and spring.pan.position.y==0.,"custody and sliding do not unload the scale")
	counter.get_node("Readout").text=""
	var touched=false
	var sprung=false
	var overshoot=false
	for tick in 55:
		spring.weigh(Balance.EMPTY,0.,1./60.)
		touched=touched or spring.reading<0.
		if touched: sprung=sprung or spring.reading>.037
		overshoot=overshoot or spring.pan.position.y>Balance.REST+.002
		if tick in [0,6,11,14,21,34,54]: print("BEAM ",tick," reading=",spring.reading," height=",spring.pan.position.y)
	verify(touched and sprung and overshoot and spring.reading==0. and is_equal_approx(spring.pan.position.y,Balance.REST),"red pointer bounces off zero and steel platen springs up, both settle")
	await still("empty",-1.,Vector3(-.259,.586,1.27),Vector3(-.48,.071,.074),43.)
	spring.weigh(Balance.SUPPLEMENT,0.,.03)
	verify(spring.reading>0. and spring.reading<.6 and spring.pan.position.y==0.,"later station order also rests on the same support plane")
	spring.weigh(Balance.EMPTY,0.,.074)
	spring.weigh(Balance.AUNT,0.,.053)
	verify(spring.reading>.6 and spring.pan.position.y==0.,"new load cancels a pending rebound")
	map.free()
	print("DISPATCH_SCALE failures=",failed)
	quit(0 if failed==0 else 1)
