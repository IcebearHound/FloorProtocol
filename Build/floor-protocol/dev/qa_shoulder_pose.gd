extends "res://dev/qa_slap_pose.gd"
## Exercise the actual post-animation bones, including different limb lengths.
## Optional isolated captures: set FLOOR_PROTOCOL_QA_DIR and run with a renderer.
var lift=c.shoulders

func observe(e):
	var body=e.player.perch
	if not body.bones.has("hips"): return
	var points={"hips":e.world_pose(body.bones.hips).origin}
	for side in e.chains:
		var chain=e.chains[side]
		for part in ["foot","shin","hand"]:
			if chain.has(part): points[side+part]=e.world_pose(chain[part]).origin
	seen[e.player.peer_id]=points

func box(at: Vector3,size: Vector3):
	var block=StaticBody3D.new()
	var collider=CollisionShape3D.new(); collider.shape=BoxShape3D.new(); collider.shape.size=size
	block.add_child(collider); c.game.add_child(block); block.position=at
	return block

func pose(a,b,t: float,label: String=""):
	seen.clear()
	for p in [b,a]:
		p.perch.amount=t
		p.perch.render(p,0.)
		p.avatar.animation.advance(.01)
	await process_frame; await process_frame; await process_frame
	if not label.is_empty() and DisplayServer.get_name()!="headless" and not folder.is_empty():
		await RenderingServer.frame_post_draw
		var frame=root.get_texture().get_image()
		frame.resize(1024,640,Image.INTERPOLATE_LANCZOS)
		frame.save_webp(folder.path_join("seat-"+label+".webp"),true,.94)

func run():
	var room=Room.new(); root.add_child(room)
	room.campaign=c; c.game=room; c.survival.c=c; c.furniture.c=c
	c.model.begin_five_day(7); c.model.data.five_day.world={"actors":{}}
	c.public=c.model.public_view(); c.enabled=true; c.active=true
	c.map=Node3D.new(); room.add_child(c.map)
	box(c.ORIGIN+Vector3.DOWN*.1,Vector3(8,.2,8))
	var beam=box(c.ORIGIN+Vector3(0,2.24,0),Vector3(2,.25,2))
	lens=Camera3D.new(); room.add_child(lens); lens.fov=41; lens.current=true
	var light=DirectionalLight3D.new(); room.add_child(light); light.rotation_degrees=Vector3(-40,-30,0); light.light_energy=1.4
	var env=WorldEnvironment.new(); env.environment=Environment.new(); env.environment.background_mode=Environment.BG_COLOR
	env.environment.background_color=Color("333940"); env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color=Color.WHITE; env.environment.ambient_light_energy=.65; room.add_child(env)
	for i in SKINS.size():
		var a=resident(2,SKINS[i],.95)
		var b=resident(3,SKINS[(i+1)%SKINS.size()],0.)
		a.collision_mask=9; b.collision_mask=9
		a.position+=c.ORIGIN; b.position+=c.ORIGIN
		lens.position=c.ORIGIN+Vector3(2.65,1.66,2.75)
		lens.look_at(c.ORIGIN+Vector3(0,1.28,.12))
		await physics_frame; await physics_frame
		check(lift.aimed(a,b,Vector2.ZERO) and not lift.aimed(a,b,Vector2(PI,0)),"must look at teammate")
		if i==0:
			check(not lift.headroom(b,b.position),"cannot lift under a lintel")
			beam.position.y=4.
			var wall=box(c.ORIGIN+Vector3(0,1,.46),Vector3(2,2,.08))
			await physics_frame; await physics_frame
			check(not lift.near(a,b),"no lift through door")
			wall.free()
			await physics_frame
		check(lift.headroom(b,b.position),"room for both")
		lift.pairs[2]={"base":3,"serial":1}
		a.perch.start(a,b,true,1); b.perch.start(b,a,false,1)
		check(not a.free_remote_walk() and b.free_remote_walk(),"only bearer contributes a walk trail")
		await pose(a,b,.46,"mount" if i==0 else "")
		await pose(a,b,1.,"pair"+str(i))
		if seen.has(2) and seen.has(3):
			var top=seen[2]; var below=seen[3]
			check(absf(top.hips.y-1.615)<.04,"seated hip height")
			for side in ["left","right"]:
				var boot=top[side+"foot"]-c.ORIGIN
				var knee=top[side+"shin"]-c.ORIGIN
				check(boot.y>.88 and boot.y<1.24 and absf(boot.x)>.15,"boot clear of chest")
				check(knee.y>boot.y+.2 and knee.z>boot.z,"legs folded forward")
				check(below[side+"hand"].distance_to(top[side+"foot"])<.34,"hands steady the shins")
		else: check(false,"both original skeletons updated")
		a.stamina=54.; b.stamina=63.
		c.paused=true; sample(); lift.tick(c,.5)
		check(a.stamina==54. and b.stamina==63.,"paused pair pays nothing")
		c.paused=false; sample(); lift.tick(c,.5)
		check(a.stamina==50. and b.stamina==57.,"no passive regeneration")
		b.velocity=Vector3.FORWARD*5.
		lift.tick(c,.5)
		check(a.stamina==40. and b.stamina==43.,"sprinting costs more for both")
		var blocked=box(c.ORIGIN+Vector3(-.81,1,0),Vector3(.32,2,.4))
		await physics_frame; await physics_frame
		c.ready_peers.erase(2)
		lift.leave(c,2)
		check(not b.perch.active() and not a.perch.active() and a.collision_layer==2,"disconnect releases both")
		check(a.position.x>c.ORIGIN.x+.5,"exit on the free side")
		blocked.free()
		a.free(); b.free()
	room.free(); c.free()
	print("SHOULDER_POSE ",checks," checks ",failures," failures")
	quit(1 if failures else 0)
