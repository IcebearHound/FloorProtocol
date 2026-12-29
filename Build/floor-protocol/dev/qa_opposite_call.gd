extends "res://dev/qa_return_lane.gd"
## One playable night, two deliberate responses with the real held torch.
## No artificial assignment of the director's clock, stage or trigger.
const LensPointer=preload("res://dev/qa_eye_focus.gd").LensPointer
const Pages=preload("res://scripts/campaign/night_pages.gd")
const Sight=preload("res://scripts/campaign/opposite_call.gd")
var sight
var lodging

func aim(where: Vector3):
	var d=where-p.camera.global_position
	p.yaw=atan2(-d.x,-d.z)
	p.pitch=atan2(d.y,Vector2(d.x,d.z).length())

func study(value: bool):
	var e=InputEventMouseButton.new()
	e.button_index=MOUSE_BUTTON_MIDDLE
	e.position=root.get_visible_rect().size*.5
	e.pressed=value
	e.global_position=e.position
	var old=game.is_processing_input()
	game.set_process_input(true)
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	game.set_process_input(old)
	await process_frame
	await process_frame

func await_state(predicate: Callable,label: String,seconds=5.):
	var end=Time.get_ticks_msec()+int(seconds*1000.)
	while not predicate.call() and Time.get_ticks_msec()<end:
		await process_frame
	print("LOOK ",label," phase=",sight.phase," t=",sight.time," contact=",sight.held," light=",sight.light," seen=",sight.seen," beat=",sight.beat," portrait=",sight.west.silk.get_shader_parameter("call"))
	return check(predicate.call(),label)

func drill():
	await create_timer(.53).timeout
	home=c.map.get_node("Buildings/HouseA")
	room=home.get_node("FerryLane")
	var west=c.map.get_node("Buildings/A03")
	lodging=west.get_node_or_null("Shuttered")
	if not check(is_instance_valid(lodging) and lodging==c.home_lighting.memory.lodgings,"survey dressing mounted once"): return
	check(west.has_meta("decorative_only") and not c.map.has_node("Buildings/HouseB") and lodging.find_children("*","CollisionObject3D",true,false).is_empty(),"no ghost household or new colliders")
	check(not lodging.lit and lodging.driving and c.five_day.rain.weather.across==null,"no signal by day")
	var wet=west.get_meta("rain_finishes")
	var apron=wet.filter(func(m): return m.shader==lodging.Eaves.BOARDS)
	var ours=home.get_meta("rain_finishes")
	check(apron.size()==1 and apron[0] not in ours and apron[0].get_shader_parameter("stamp")!=null and apron[0].get_shader_parameter("lodgings"),"independent stamped elevation")
	c.model.data.supplies.flashlight=1
	preload("res://scripts/campaign/physical_items.gd").reconcile(c,p.peer_id)
	c.campaign_inventory.equip("none")
	c.public=c.model.public_view()
	c.item_intro.pending.clear()
	c.item_intro.current={}
	await spot("siding",Vector3(13.64,.31,.13),Vector3(23.88,3.891,-.853))
	await arrive("D2-04",2)
	sight=c.five_day.rain.weather.across
	if not check(is_instance_valid(sight) and lodging.lit and not lodging.driving,"only the offshore window lights"): return
	check(wet.all(func(m):return m.get_shader_parameter("wetness")>.7),"old paint soaks with the street")
	var baseline=Pages.pages(c.public).back()
	check("手电" in baseline.body,"the living room gives a way to answer")
	p.velocity=Vector3.ZERO
	p.global_position=home.to_global(Vector3(4.18,.56,-2.52))
	await create_timer(.34).timeout
	aim(sight.at)
	await create_timer(1.24).timeout
	print("GAZE at pier ",home.to_local(p.camera.global_position)," clear=",sight.looking(p)," phase=",sight.phase)
	check(not sight.looking(p) and sight.phase==Sight.IDLE,"solid pier between panes stops the gaze")
	p.global_position=home.to_global(Vector3(4.927,.56,.675))
	await create_timer(.25).timeout
	aim(sight.at)
	await create_timer(.18).timeout
	await capture("first-light")
	var pointer=game.pointer
	game.pointer=LensPointer.new()
	game.pointer.game=game
	game.pointer.focused=true
	await study(true)
	await study(false)
	await study(true)
	if not await await_state(func():return sight.beat==2,"two taps at the blind",7.): return
	print("HOLD focus ",p.study.phase," at ",home.to_local(p.camera.global_position)," line=",sight.looking(p))
	check(p.study.phase>.5 and sight.looking(p) and not sight.responded,"looking through real glass does not count as a signal")
	await create_timer(.28).timeout
	await capture("visitor")
	await study(false)
	aim(home.to_global(Vector3(.77,2.2,1.2)))
	await await_state(func():return sight.phase==Sight.IDLE,"a second look is possible",4.)
	check(not sight.responded and sight.phase==Sight.IDLE and sight.caption.is_empty() and room.block.get_shader_parameter("shore")==Vector3.ZERO,"turning away leaves the woodcut alone")
	aim(sight.at)
	if not await await_state(func():return sight.phase==Sight.ARRIVING and sight.beat==2,"she tries again after a turn",7.): return
	await tap(KEY_F)
	if not await await_state(func():return sight.responded,"F returns her signal"): return
	check(p.effective_flashlight() and p.lamp.visible and sight.phase==Sight.RETURNING,"real lit lens")
	if not await await_state(func():return sight.phase==Sight.ASHORE,"third knock comes from the picture frame"): return
	check(lodging.silk.get_shader_parameter("call").x==0. and room.block.get_shader_parameter("shore").x>.0,"a single location for the light")
	await tap(KEY_F)
	await create_timer(.38).timeout
	p.global_position=home.to_global(Vector3(3.722,.56,4.537))
	await create_timer(.3).timeout
	aim(home.to_global(room.FRAME))
	await create_timer(.47).timeout
	print("LANE ",home.to_local(p.camera.global_position)," eval ",sight.seeing_print(p)," wait ",game.sound.music_duck_left)
	await capture("arrival")
	if not await await_state(func():return sight.unlocked,"follow the lights across the original three sashes"): return
	await study(true)
	await create_timer(.46).timeout
	await capture("far-bank")
	await study(false)
	check("第三" in Pages.pages(c.public,sight.caption).back().body and Pages.pages(c.public).back().body==baseline.body,"local record without writing to the shared notebook")
	check(sight.timber.global_position.distance_to(sight.print_face.global_position)<1. and sight.voice.global_position.distance_to(lodging.curtain.global_position)<.82,"sounds lodged in two separate rooms")
	game.pointer=pointer
	print("GAZE input ",game.is_processing_input()," ready ",c.five_day.carbon.can_read()," capture ",game.pointer.gameplay()," UI ",game.ui_block)
	await tap(KEY_J)
	await create_timer(.49).timeout
	var ledger=c.five_day.carbon.page
	check(is_instance_valid(ledger) and ledger.is_visible_in_tree() and ledger.pages.back().body==sight.caption,"J opens on this reader’s discovery")
	await capture("on-record")
	await tap(KEY_J)
	if c.panel.visible: c.close_panel()
	await arrive("D3-01",3)
	check(c.five_day.rain.weather.across==null and not lodging.lit and lodging.driving and room.block.get_shader_parameter("shore")==Vector3.ZERO,"dawn clears the old pane and the personal ink")
