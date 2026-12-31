extends SceneTree
## Optical regression: a native D1-01 load; then controlled changes to
## the public snapshot, clocks and quality. No save in the project tree.
## --script res://dev/qa_home_apertures.gd -- --development --five-day-dev
class ReviewPointer extends "res://scripts/pointer_policy.gd":
	func gameplay(): return true
	func owns_focus(): return true
	func _desktop_capture_allowed(): return false

const ROOMS={
	"landing":[Vector3(1.98,2.13,.06),Vector3(-1.4,2.16,.14)],
	"living":[Vector3(.02,2.15,4.85),Vector3(4,1.45,2.3)],
	"table":[Vector3(1.72,2.12,3.8),Vector3(3.74,1.22,-.6)],
	"counter":[Vector3(2.1,2.12,-4.01),Vector3(3.03,1.72,-4.01)],
	"bay":[Vector3(2.32,2.1,-2.58),Vector3(3.11,1.34,-5.14)],
	"opal":[Vector3(3.351,2.452,-3.02),Vector3(3.445,3.421,-3.58)],
	"west":[Vector3(-4.2,5.38,2.8),Vector3(-6.8,4.91,-.73)],
	"desk":[Vector3(-4.84,5.39,-.09),Vector3(-7.,4.38,2.2)],
	"door":[Vector3(4.76,2.16,-1.4),Vector3(.6,1.76,5.7)],
	"lounge":[Vector3(2.,2.15,2.51),Vector3(3.86,1.27,5.34)]
}
var game
var c
var p
var home
var output=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
var failures=[]
var checks=0
func _initialize(): call_deferred("run")
func run():
	root.unfocusable=true
	create_timer(192.).timeout.connect(func():push_error("APERTURES: loading or render timeout");quit(1))
	if output.is_empty(): output="user://apertures"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	game=preload("res://dev/qa_isolated_game.gd").new()
	game.name="FloorProtocol"
	root.add_child(game)
	await process_frame; await process_frame
	game.pointer=ReviewPointer.new(); game.pointer.game=game; game.pointer.focused=true
	c=game.campaign
	c.model.begin_five_day(26141001)
	c.model.save_path="user://qa-apertures.json"; c.model.save_game()
	print("APERTURES_LOADING")
	await game.campaign_loading.begin(true)
	if not c.active or not is_instance_valid(game.local_player):
		push_error("Could not open D1-01"); game.request_quit(); return
	game.set_process(false); game.set_physics_process(false); c.set_process(false)
	p=game.local_player
	p.set_physics_process(false); p.avatar.hide(); game.hud.hide(); c.ui.hide()
	c.close_panel(); c.paused=false; c.actions.finish(true)
	home=c.map.get_node("Buildings/HouseA")
	await process_frame; await process_frame
	print("APERTURES_HOME ",home.global_transform," sun=",c.map.get_node("Sun").global_basis.z," quality=",game.graphics_quality," camera=",p.camera.global_position," env=",c.environment.ssao_enabled)
	await review()
	print("APERTURES checks=",checks," failures=",failures.size())
	game.request_quit()

func capture(prefix: String,key: String):
	var pose=ROOMS[key]
	p.camera.global_position=home.to_global(pose[0]); p.camera.look_at(home.to_global(pose[1])); p.camera.current=true
	for i in 3: await process_frame
	RenderingServer.force_draw(false)
	var img=root.get_texture().get_image()
	if img.save_webp(output.path_join(prefix+key+".webp"),false,.96)!=OK:
		push_error("Capture failed: "+prefix+key)
	var sum=0.; var count=0
	for y in range(img.get_height()/3,img.get_height()*8/9,6):
		for x in range(img.get_width()/5,img.get_width()*4/5,6):
			var color=img.get_pixel(x,y)
			sum+=color.get_luminance()
			count+=1
	print("APERTURES_IMAGE ",prefix,key," mean=",sum/count," calls=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," faces=",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	return sum/count

func check(ok: bool,title: String):
	checks+=1
	print("PASS " if ok else "FAIL ",title)
	if not ok: failures.append(title)

func grade(level: int):
	game.set_graphics_quality(level)
	var ticket=game.render_quality_ticket
	if not ticket.done: await ticket.finished
	c.home_lighting.tick()
	var room=c.home_lighting.memory
	var keys=room.find_children("Reveal_*","SpotLight3D",false,false)
	var active=keys.filter(func(light): return light.visible and light.shadow_enabled)
	check(keys.size()==4 and active.size()==(2 if level==0 else 3),"window shadow budget at level "+str(level))
	check(active.all(func(light):return not light.light_cull_mask&1 and light.shadow_caster_mask==light.light_cull_mask),"no exterior receivers or street geometry in local shadow maps")
	check(room.apertures.contact.visible!=c.environment.ssao_enabled,"one contact pass at level "+str(level))
	if level==0 and RenderingServer.get_current_rendering_method()=="forward_plus":
		# Same quality, time, weather and circuits. Nothing except the
		# AO override is allowed to invalidate this choice.
		for ao in [1,0]:
			game.set_graphics_detail("ao",ao)
			ticket=game.render_quality_ticket
			if not ticket.done: await ticket.finished
			c.home_lighting.tick()
			check(c.environment.ssao_enabled==(ao==1) and room.apertures.contact.visible==(ao==0),
				"low preset has exactly one contact pass after AO edit "+str(ao))

func event(key: String):
	c.State.FiveDay.enter(c.model,key)
	c.public=c.model.public_view(); c.update_stage(); c.home_lighting.tick()

func phone_view():
	var app=c.handbook.phone.camera_app
	app.thermal=false; app.front=false
	app.start()
	await RenderingServer.frame_post_draw
	var img=app.view.get_texture().get_image()
	check(app.camera.cull_mask&c.home_lighting.LAYER and app.camera.environment==c.environment and not img.is_empty(),"rear lens receives the optical room and its environment")
	img.save_webp(output.path_join("optical.webp"),false,.96)
	app.stop()

func torch():
	# Equip the owned light through the held-item state machine; the lens
	# must be able to cast on the same receivers during a blackout.
	c.model.data.supplies.flashlight=1
	preload("res://scripts/campaign/physical_items.gd").reconcile(c,p.peer_id)
	c.public=c.model.public_view(); c.public.day=4; c.public.power=0
	p.global_position=home.to_global(ROOMS.landing[0]-Vector3.UP*1.61)
	p.target_pos=p.position
	p.camera.global_position=home.to_global(ROOMS.landing[0])
	p.camera.look_at(home.to_global(ROOMS.landing[1]))
	p.inventory.bag_open=false; p.inventory.action_until=0; p.inventory.equipped="flashlight"
	var levels=[]
	for active in [false,true]:
		p.flashlight=active
		for i in 35:
			p.held_item.update(p,1./60.)
			p.arm_motion.update(1./60.)
		c.home_lighting.tick()
		check(p.lamp.visible==active and p.lamp.light_cull_mask&c.home_lighting.LAYER,"physical lens switched "+str(active))
		var value=await capture("torch-" if active else "unlit-","landing")
		levels.append(value)
	check(levels[1]>levels[0]+.03,"the flashlight reveals the stair return")

func review():
	var lighting=c.home_lighting
	var room=lighting.memory
	var reveal=room.apertures
	var thermal=c.handbook.phone.camera_app.thermal_scene
	for mesh in [room.get_node("Undersides"),reveal.contact,home.get_node("Orchard/apple_green/UnderApple")]:
		thermal.register(mesh)
		check(mesh.get_meta("optical_only",false) and not thermal.entries.has(mesh.get_instance_id()),str(mesh.name)+" excluded from thermal scene")
	check(p.camera.cull_mask&lighting.LAYER and not c.map.get_node("Sun").light_cull_mask&lighting.LAYER,"camera sees indoor layer, street sun does not")
	await grade(1)
	var env=c.environment
	check(env.tonemap_mode==Environment.TONE_MAPPER_AGX and env.tonemap_agx_white>env.tonemap_exposure
		and env.glow_hdr_threshold>env.tonemap_exposure,"white plaster retains highlight headroom without glow")
	var wood=0
	for node in c.map.get_node("Buildings/A02").find_children("*","MeshInstance3D",true,false):
		if not node.mesh: continue
		for i in node.mesh.get_surface_count():
			var paint=node.get_active_material(i) as StandardMaterial3D
			if not paint or not paint.resource_name.begins_with("Wood") or paint.resource_name=="WoodPlanks": continue
			if paint.normal_texture==lighting.Surface.OAK and paint.roughness_texture==lighting.Surface.OAK_ROUGH and paint.metallic==0.:
				wood+=1
	check(wood>0,"the occupied house uses paired oak normals and roughness on live surfaces")
	var day={}
	for key in ROOMS: day[key]=await capture("morning-",key)
	await phone_view()
	var original=c.public
	c.public=original.duplicate(true)
	c.public.flags.apples_taken=2
	preload("res://scripts/campaign/still_life.gd").sync(c)
	check(not home.get_node("Orchard/apple_green/UnderApple").is_visible_in_tree() and home.get_node("Orchard/apple_mac/UnderApple").is_visible_in_tree(),"fruit and the corresponding contact disappear together")
	c.public.five_day.world["preparation"]={"boarding":{"west":true}}
	lighting.tick()
	check(not reveal.west.visible and reveal.north.visible and not room.dust.west.visible,"only the screened west window loses its key and motes")
	var blocked=await capture("screen-", "west")
	check(blocked<day.west-.005,"the west bedroom really darkens")
	var patio=reveal.patio.light_energy
	c.public.five_day.world["night"]={"glass_fixed":true}
	lighting.tick()
	check(reveal.patio.light_energy>0. and reveal.patio.light_energy<patio*.75,"the repaired patio slider transmits some light")
	c.public=original; lighting.tick()
	preload("res://scripts/campaign/still_life.gd").sync(c)
	check(reveal.west.visible and room.dust.west.visible and home.get_node("Orchard/apple_green/UnderApple").is_visible_in_tree(),"snapshot rollback restores contacts and daylight")
	await grade(0)
	for key in ["counter","west","lounge"]: await capture("low-",key)
	await grade(2)
	for key in ["counter","bay","west","lounge"]: await capture("high-",key)
	event("D1-04")
	check(not reveal.west.visible and reveal.east.visible,"the afternoon light crosses to the east side")
	for key in ["living","table","lounge"]: await capture("late-",key)
	await grade(1)
	event("D3-06")
	check(lighting.windows.all(func(light):return not light.visible and light.light_energy==0.),"no residual daylight after sunset")
	var night={}
	for key in ["living","west","counter","landing","door","lounge","opal"]: night[key]=await capture("night-",key)
	check(night.living<day.living*.56 and night.west<day.west*.62,"night is distinct from the day with lights off")
	c.model.data.flags.home_lights={"home_light_living":true,"home_light_kitchen":true}
	c.public=c.model.public_view(); lighting.tick()
	for key in ["living","counter","lounge","opal"]:
		var lit=await capture("lit-",key)
		check(lit>night[key]*1.4,"lamps light the actual "+key+" view")
	c.public.day=4; c.public.power=0; lighting.tick()
	check(lighting.fixtures.values().all(func(row): return not row.on) and reveal.west.visible,"outage cuts circuits, not moonlight")
	var dark=await capture("outage-", "living")
	check(dark>night.living*.2 and dark<night.living,"a blackout removes street spill but retains moonlit shapes")
	c.public.flags.home_lights={}; c.public.power=120; lighting.tick()
	var restored=await capture("restored-", "living")
	check(absf(restored-night.living)<.015,"street spill returns without a room lamp or a clock advance")
	await torch()
