extends SceneTree
## Costume fitting in a separate world. No campaign state or save.
const Porter=preload("res://scripts/campaign/night_porter.gd")
var dir=""
var world: Node3D
var lens: Camera3D
var fails=0
var checks=0

func _initialize(): call_deferred("run")

func expect(ok: bool,detail: String):
	checks+=1
	if not ok: push_error(detail); fails+=1

func shot(label: String):
	await process_frame; await RenderingServer.frame_post_draw
	await process_frame; await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(dir.path_join(label+".png"))

func set_view(at: Vector3,target: Vector3):
	lens.position=at
	lens.look_at(target)

func run():
	dir=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if dir.is_empty(): quit(2); return
	world=Node3D.new(); root.add_child(world)
	lens=Camera3D.new(); lens.fov=43; world.add_child(lens); lens.current=true
	var env=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("212322")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("aaa7a2")
	env.ambient_light_energy=.44
	lens.environment=env
	var ground=MeshInstance3D.new()
	ground.mesh=PlaneMesh.new(); ground.mesh.size=Vector2(30,30)
	var mat=StandardMaterial3D.new(); mat.albedo_color=Color("434442")
	ground.material_override=mat
	world.add_child(ground)
	for pair in [[Vector3(3,4,3),Color("ffdfbe"),1.18],[Vector3(-1,1,-2),Color("accbdf"),1.7]]:
		var light=DirectionalLight3D.new(); world.add_child(light)
		light.position=pair[0]; light.look_at(Vector3.ZERO)
		light.light_color=pair[1]; light.light_energy=pair[2]
		light.shadow_enabled=true
	var models=[]
	var all=[]
	for i in 4:
		var kind=["brute","watcher","listener","stalker"][i]
		var m={"pos":Vector3((i-1.5)*1.38,0,0),"yaw":0.,"key":"proof","kind":kind,"target":0,"home":i,"until":2.,"mode":"idle"}
		var v=Porter.new()
		world.add_child(v)
		var before=Time.get_ticks_usec()
		v.fit(m); v.pose(m,.12,1.)
		print("FIT ",kind," us=",Time.get_ticks_usec()-before)
		models.append(v); all.append(m)
		expect(v.head.global_position.y>1.4 and v.animated_bones>=15,"anchored "+kind)
	set_view(Vector3(0,1.35,4.8),Vector3(0,1.,0))
	await shot("line")
	for i in 4:
		var m=all[i]; var v=models[i]
		var aim=v.position+Vector3(0,1.52,0)
		set_view(aim+Vector3(.44,.123,1.21),aim)
		await shot(m.kind)
		var initial=v.head.global_position
		m.mode="windup"; m.target=1
		for tick in 60: v.pose(m,1.+tick/60.,1.)
		expect(v.head.global_position.distance_to(initial)>.04,"visual windup "+m.kind)
	set_view(Vector3(0,1.16,4.8),Vector3(0,1.,0))
	await shot("tell")
	for i in 4:
		var m=all[i]; var v=models[i]
		m.mode="charge" if i==0 else "run"
		var min_y=1.; var max_y=-1.
		var steps=0
		for tick in 90:
			m.pos.z+=(7. if i==0 else 2.7)/60.
			v.position=m.pos
			if v.pose(m,2.+tick/60.,1.): steps+=1
			var height=minf(v.limbs[0].boot.global_position.y,v.limbs[1].boot.global_position.y)-Porter.ANKLE
			min_y=minf(min_y,height); max_y=maxf(max_y,height)
		print("SOLE ",m.kind," min=",min_y," max=",max_y)
		expect(min_y>-.012 and max_y<.03,"feet stay on floor "+m.kind)
		expect(steps==(11 if i==0 else 6),"one footfall per planted step "+m.kind)
		expect(v.landings==steps,"contact variants only advance with the boot "+m.kind)
		var planted=v.phase
		expect(not v.pose(m,3.5,1.) and v.phase==planted,"no step while blocked "+m.kind)
		v.position.z=0.
		expect(not v.pose(m,3.51,1.) and v.phase==planted,"no step on warp "+m.kind)
		m.mode="inspect"
		v.position.z+=.54
		expect(not v.pose(m,3.52,1.,true) and v.phase==planted,"a bell silences even visual interpolation "+m.kind)
		var heard=0
		for j in 30:
			v.position.z+=.017
			if v.pose(m,3.53+j/60.,1.):
				heard+=1
				var boot=v.limbs[0 if v.phase<.5 else 1].boot
				expect(absf(boot.global_position.y-Porter.ANKLE)<.04,"the sounding shoe is planted "+m.kind)
		expect(heard>=1 and heard<=2,"approaching a locker has a stride "+m.kind)
		m.mode="stun"; m.until=6.
		for tick in 12: v.pose(m,4.04+tick/60.,1.)
	await shot("stun")
	set_view(Vector3(0,1.16,-4.8),Vector3(0,1.,0))
	await shot("back")
	print("FITTING checks=",checks," failures=",fails)
	quit(1 if fails else 0)
