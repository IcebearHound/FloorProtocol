extends "res://dev/qa_economy_phone.gd"
## Compare draw submissions over the same courtyard at the same camera pose.
func sample_feed():
	await step(10)
	if DisplayServer.get_name()=="headless": return
	var calls=[]; var tris=[]
	for i in 16:
		await process_frame
		await RenderingServer.frame_post_draw
		calls.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		tris.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
	calls.sort(); tris.sort()
	print("FLIGHT_MEDIAN calls=",calls[8]," primitives=",tris[8]," resolution=",root.size)

func flight_hints():
	var cue=preload("res://scripts/campaign/flight_coach.gd").new()
	cue.takeoff()
	cue.advance(2.59,12.,Vector3.ZERO,false)
	check(cue.hint=="","no wall of hints at launch")
	cue.advance(.02,12.,Vector3.ZERO,false)
	check(cue.hint=="Space","unfamiliar climb")
	cue.advance(.28,12.,Vector3.ZERO,false)
	check(cue.opacity()>.8,"climb fades in")
	cue.advance(.27,12.,Vector3.UP,false)
	cue.advance(.26,12.4,Vector3.ZERO,false)
	check(cue.hint=="","dismiss learned climb")
	cue.advance(4.,12.4,Vector3.ZERO,false)
	cue.advance(2.21,12.4,Vector3.FORWARD,false)
	check(cue.hint=="Shift","steady travel offers boost")
	cue.advance(.1,12.4,Vector3.FORWARD,true)
	cue.pause()
	cue.advance(9.,12.4,Vector3.ZERO,false)
	cue.advance(11.9,12.4,Vector3.ZERO,false)
	check(cue.hint=="","resume resets dwell time")
	cue.advance(.2,12.4,Vector3.ZERO,false)
	check(cue.hint=="Ctrl","sustained level altitude offers descent")
	cue.advance(.1,12.4,Vector3.DOWN,false)
	cue.takeoff(); cue.advance(15.,9.,Vector3.FORWARD,false); cue.advance(15.,9.,Vector3.FORWARD,false)
	check(cue.hint=="","learned controls stay quiet")

func route():
	flight_hints()
	OS.set_environment("FLOOR_PROTOCOL_CONTINUOUS_STOP","D1-05")
	game.set_process(true); game.pointer.engaged=true
	c.close_panel(); c.actions.finish(true); game.ui_block=false; c.paused=false
	handset=c.handbook.phone
	var d=c.model.data
	var f=d.five_day
	f.branches.network_repaired=true
	f.order={"number":f.codes.order,"camera":2,"glass":false,"due_day":2,"delivery":"door","status":"paid"}
	f.history=["D1-01","D1-02","D1-03","D1-04"]
	Rules.enter(c.model,"D1-05")
	var token=c.member_tokens[1]
	var bag=d.physical_items.bags[token]
	for item in ["drone","sandwich","water","medicine","parts","battery"]:
		bag[item]=int(bag.get(item,0))+1
		d.supplies[item]=int(d.supplies.get(item,0))+1
	c.sync_state()
	handset.open("home",false)
	await step(6)
	if not await ready_phone(): return
	c.close_panel()
	var outside=c.ORIGIN+Vector3(-13.5,.17,-9.8)
	p.global_position=outside; p.last_safe=outside; p.target_pos=outside; p.yaw=PI; p.face_yaw(PI); p.pitch=0.
	await step(12)
	var link=c.aircraft
	c.campaign_inventory.use("drone")
	await photo("pad")
	check(root.disable_3d,"opaque pad suspends world rendering")
	await press_named("DroneLaunch")
	if not check(link.fleet(d).has(token),"remote launch"): return
	var row=link.fleet(d)[token]
	var screen=link.screen
	var hud=screen.hud
	if not check(is_instance_valid(hud) and hud.live and is_instance_valid(screen.camera),"live cockpit"): return
	check(hud.size*hud.scale==c.panel.get_parent().size and screen.camera.is_current() and screen.camera.get_viewport()==root,"one full-screen world pass")
	key(KEY_S); key(KEY_S,false)
	check(screen.coach.hint=="Ctrl","first S offers descent without remapping reverse")
	hud.buttons.Devices.pressed.emit()
	hud.popup.get_node("Fleet_board").pressed.emit()
	await step(12)
	check(screen.device=="board" and screen.coach.hint=="" and p.camera.is_current() and link.rigs[token].visible,"switch restores lens and quiets tips")
	hud.buttons.Fleet_drone.pressed.emit()
	await step(12)
	check(hud.live and screen.camera.is_current() and hud.own,"return to same live feed")
	key(KEY_S); key(KEY_S,false)
	check(screen.coach.hint=="","S reminder is not repeated")
	hud.buttons.DroneLoad.pressed.emit()
	await photo("cargo")
	if not check(hud.popup!=null and hud.popup.has_node("Load_sandwich"),"load from cargo grid"): return
	hud.popup.get_node("Load_sandwich").pressed.emit()
	check(row.load=="sandwich","selected parcel")
	await step(8)
	row.at=[-13.5,17.35,4.1]; row.yaw=-PI; row.pitch=-.4
	c.sync_state()
	await step(28)
	await sample_feed()
	await step(150)
	await photo("air")
	check(not root.disable_3d and hud.buttons.DroneLow.visible and not hud.buttons.DroneUnload.visible,"too high to drop")
	check(hud.height>15 and hud.distance>15,"live altimeter and range")
	hud.buttons.Zoom.pressed.emit()
	await step(20)
	check(screen.camera.fov<43 and hud.zoom==2,"zoom without another viewport")
	key(KEY_X); key(KEY_X,false)
	await photo("zoom")
	check(hud.grid,"grid on")
	key(KEY_G); key(KEY_G,false)
	await step(90)
	check(row.pitch< -1.46,"downward gimbal")
	key(KEY_G); key(KEY_G,false); await step(105)
	check(absf(row.pitch)<.03,"gimbal levels")
	key(KEY_V); key(KEY_V,false)
	check(hud.clear_view and not hud.buttons.DronePack.visible,"clean feed")
	key(KEY_V); key(KEY_V,false)
	key(KEY_H); key(KEY_H,false)
	await photo("help")
	check(hud.page=="help","guide is optional")
	key(KEY_ESCAPE); key(KEY_ESCAPE,false)
	check(hud.page=="" and screen.camera.is_current(),"dismiss guide first")
	key(KEY_C); key(KEY_C,false)
	key(KEY_W,true,true)
	for i in 18:
		held_poll(KEY_W); await step(2)
	var speed=link.velocities[token].length()
	print("FLIGHT_PRECISION ",speed)
	check(speed>2.9 and speed<3.2,"fine positioning")
	key(KEY_W,false,true); await step(8)
	check(link.velocities[token].length()<.01,"brake on key release")
	var yaw=row.yaw
	var press=InputEventMouseButton.new()
	press.button_index=MOUSE_BUTTON_RIGHT; press.position=hud.size*.5; press.pressed=true
	hud._gui_input(press)
	var stroke=InputEventMouseMotion.new()
	stroke.button_mask=MOUSE_BUTTON_MASK_RIGHT; stroke.position=press.position+Vector2(76,0)
	hud._gui_input(stroke)
	await step(26)
	press.pressed=false
	hud._gui_input(press)
	var turn=angle_difference(yaw,row.yaw)
	print("FLIGHT_STICK ",turn)
	check(absf(turn+26*DT*link.PAN_RATE.x*.55/2.)<.03 and hud.stick==Vector2.ZERO,"right stick respects 2x zoom and fine mode")
	yaw=row.yaw
	screen.aim(Vector2(130,0)); await step(25)
	check(absf(angle_difference(yaw,row.yaw))>.15,"mouse displacement drives yaw")
	screen.aim(Vector2(900,0))
	press.pressed=true; hud._gui_input(press)
	stroke.position=press.position-Vector2(76,0); hud._gui_input(stroke)
	await step(2)
	check(screen.drag.x==0. and link.commands.has(token) and link.commands[token][1].x>0.,"opposite right stick immediately overrides a long left drag")
	press.pressed=false; hud._gui_input(press)
	hud.buttons.DroneLow.pressed.emit()
	await step(12)
	key(KEY_A,true,true); await step(3); key(KEY_A,false,true)
	check(screen.descent==0.,"stick overrides descent")
	await step(10)
	hud.buttons.DroneLow.pressed.emit()
	await step(195)
	print("FLIGHT_DROP ",hud.height)
	check(hud.height<=6. and hud.height>5. and row.load=="sandwich" and hud.buttons.DroneUnload.visible,"stop at drop height and retain cargo")
	key(KEY_W,true,true)
	held_poll(KEY_W); await step(5)
	c.close_panel()
	key(KEY_W,false,true)
	await step(22)
	check(p.camera.is_current() and screen.camera==null and link.rigs[token].visible and link.velocities[token].length()<.01,"camera restored and hover after closing handset")
	handset.open("drone",false)
	await step(12)
	await press_named("DronePack")
	check(bag.get("drone",0)==1 and not screen.hud.live and p.camera.is_current(),"return to flight pad and recover airframe")
	handset.open("home",false)
	await step(10)
	check(screen.hud==null and c.panel.modulate.a>0 and not root.disable_3d,"handset restored")
	c.close_panel()
	var unit=link.Power.selected(d.physical_items,token)
	var pad=c.ORIGIN+link.Dock.touchdown(unit)
	p.global_position=pad+Vector3(0,-.3,1.32); p.last_safe=p.global_position; p.target_pos=p.global_position
	p.yaw=0.; p.face_yaw(0.); p.pitch=-.86
	await step(18)
	p.inventory.equipped="drone"
	c.request("drone","touch","place")
	check(bag.drone==0 and p.inventory.equipped=="none" and d.members[token].personal_inventory.equipped=="none","physical placement retires the last held serial, including on reconnect")
	c.request("drone","touch","pack")
	check(bag.drone==1 and link.Power.selected(d.physical_items,token).id==unit.id,"E recovers the same serial once")
