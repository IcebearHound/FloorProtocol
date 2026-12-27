extends "res://dev/qa_five_day_world.gd"
## Exercise the real two circuits, using isolates of each D4-02 display
## snapshot. No editor-only meshes and no change to story progression.
var panel
var kit
var fixed
var exterior
var output=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")

func circuit(mounted: bool,local: bool,remote: bool,charge: float):
	var f=c.public.five_day
	var power=f.world.preparation
	power.stock_received=true
	power.alarm_tested=mounted
	power.alarm_on=local
	power.alarm_energy=charge
	f.world.well_aid.alarm_on=remote
	c.public.total_time=200.4
	c.five_day.update_visuals(0)
	var indoor=(mounted or local)
	check(kit.visible and kit.empty.visible!=indoor and fixed.visible==indoor,"exactly one stand, before and after test")
	check(fixed.powered==(charge>0. and local) and panel.alarm_sound.playing==fixed.powered,"indoor tone and beacon use the indoor line")
	check(kit.remote==(remote and charge>0.) and kit.remote==kit.pilot.visible and (kit.lever.rotation.x>0.)==kit.remote,"rocker travel and pilot show the same live outdoor signal")
	check(exterior.alarm_model.powered==kit.remote and exterior.sound.playing==kit.remote,"outdoor lamp follows the same output as its sound")
	check(kit.bars.filter(func(segment): return segment.visible).size()==ceili(charge/20.),"one fifth per illuminated cell at "+str(charge))

func record(lens: Camera3D,tag: String,place: Vector3,target: Vector3,fov: float):
	lens.global_position=place
	lens.look_at(target)
	lens.fov=fov
	await frames(6); await RenderingServer.frame_post_draw
	var snapshot=lens.get_viewport().get_texture().get_image()
	check(snapshot!=null and not snapshot.is_empty() and snapshot.save_webp(output+"/"+tag+".webp",true,.98)==OK,"saved "+tag)

func run():
	root.unfocusable=true
	game=load("res://scenes/main.tscn").instantiate()
	root.add_child(game); await frames()
	c=game.campaign
	c.model.save_path="user://qa-pa02.json"
	await game.campaign_loading.begin(false); await frames()
	game.set_process(false); game.set_physics_process(false)
	c.set_process(false); game.local_player.set_physics_process(false)
	c.model.begin_five_day(26140929)
	c.State.FiveDay.enter(c.model,"D4-02")
	c.public=c.model.public_view(); c.Layout.assign(c)
	c.public=c.model.public_view(); c.update_stage()
	c.paused=false; c.failure=false
	panel=c.five_day.preparation; fixed=panel.alarm_model; kit=panel.beacon
	exterior=c.five_day.underground.aid
	c.five_day.update_visuals(0)
	check(not fixed.visible and not kit.visible and not exterior.alarm_model.visible,"neither case arrives before the parcel")
	check(kit.get_node("PA02").mesh.material.albedo_texture==kit.PA and kit.PA.get_image().has_mipmaps(),"shared anti-aliased PA-02 enamel")
	check(kit.empty.has_node("Clamp") and kit.empty.has_node("StandFoot") and kit.bars.size()==5,"supported even when the siren is still in the bag")
	check(kit.find_children("*","CollisionObject3D",true,false).is_empty(),"mechanism adds no false target")
	check(kit.global_position.distance_to(panel.alarm_sound.global_position)<.001,"physical sound source remains at the switch")
	circuit(false,false,false,100.)
	circuit(false,true,false,100.)
	circuit(true,false,true,40.)
	circuit(true,false,true,0.)
	circuit(true,false,false,100.)
	circuit(true,false,true,81.)
	if DisplayServer.get_name()!="headless" and not output.is_empty():
		var frame=SubViewport.new()
		frame.size=Vector2i(1280,800); frame.world_3d=c.map.get_world_3d()
		frame.render_target_update_mode=SubViewport.UPDATE_ALWAYS
		root.add_child(frame)
		var lens=Camera3D.new(); frame.add_child(lens); lens.current=true
		lens.cull_mask=1048571
		var target=kit.to_global(kit.CENTRE)
		await record(lens,"switch",kit.global_position+Vector3(.55,-.11,.08),target,33)
		await record(lens,"station",c.ORIGIN+c.targets.five_fixed_alarm.get_meta("approach")+Vector3.UP*1.25,target,48)
		frame.queue_free()
	print("PA_HOUSING ",checks," checks ",failures.size()," failures")
	game.return_menu(); game.queue_free(); await frames()
	quit(0 if failures.is_empty() else 1)
