extends "res://dev/qa_registry_entry.gd"
## No pointer warps, clicked signals or gameplay callbacks. All choices, including
## joining the wireless network, go through the pad and real focused controls.
const PORT=11
var pad
var chapter
var clicks=0

func axis(code: int,n: float):
	var e=InputEventJoypadMotion.new()
	e.device=PORT; e.axis=code; e.axis_value=n
	root.push_input(e,true)

func stick(value: Vector2):
	axis(JOY_AXIS_LEFT_X,value.x)
	axis(JOY_AXIS_LEFT_Y,value.y)

func edge(code: int,down: bool):
	var e=InputEventJoypadButton.new()
	e.device=PORT; e.button_index=code; e.pressed=down
	root.push_input(e,true)

func tap(code: int):
	edge(code,true); await physics_frame
	edge(code,false); await process_frame

func until(ready: Callable,description: String,seconds=8.) -> bool:
	var limit=Time.get_ticks_msec()+int(seconds*1000)
	while Time.get_ticks_msec()<limit and not ready.call(): await process_frame
	if not ready.call(): print("PAD_WAIT ",game.phase," ",pad.mode if pad else "-"," page=",chapter.modal_key if chapter else "-"," notice=",chapter.notice.text if chapter and is_instance_valid(chapter.notice) else "-")
	return check(ready.call(),description)

func travel(target: Control,description: String) -> bool:
	var best=INF
	for i in 480:
		if not is_instance_valid(target) or not target.is_visible_in_tree() or not pad.desk.active: break
		var at=target.get_global_transform_with_canvas()*(target.size*.5)
		var d=at-pad.desk.point
		best=minf(best,d.length())
		if d.length()<minf(10.,minf(target.size.x,target.size.y)*.32):
			stick(Vector2.ZERO); await process_frame
			if not is_instance_valid(target): break
			var node=root.gui_get_hovered_control()
			if node!=target and (not is_instance_valid(node) or not target.is_ancestor_of(node)):
				print("PAD_HOVER ",description," actual=",node," expected=",target," point=",pad.desk.point," at=",at)
			clicks+=1
			if clicks<=2 or target.name=="SendRepairSMS": await shot("pointer-"+str(clicks))
			await tap(JOY_BUTTON_A)
			for j in 10: await process_frame
			return true
		var speed=.36 if d.length()<35. else .55 if d.length()<120. else .86
		stick(d.normalized()*speed)
		await process_frame
	stick(Vector2.ZERO)
	print("PAD_TRAVEL nearest=",best," at=",pad.desk.point," mode=",pad.mode)
	return check(false,"could not reach "+description)

# A hit can take the whole input route between two samples. Release the
# original controls inside the hold and start a *different* trigger there.
func interrupt_motion(player):
	edge(JOY_BUTTON_LEFT_STICK,true)
	axis(JOY_AXIS_LEFT_Y,-.83)
	Input.flush_buffered_events()
	check(Input.is_action_pressed("sprint") and pad.left.y<-.8,"hold sprint and movement before impact")
	var remaining=player.impact.left
	player.impact.left=.25
	edge(JOY_BUTTON_LEFT_STICK,false)
	axis(JOY_AXIS_LEFT_Y,0.)
	axis(JOY_AXIS_TRIGGER_RIGHT,.91)
	Input.flush_buffered_events()
	player.impact.left=remaining
	axis(JOY_AXIS_TRIGGER_RIGHT,.74)
	Input.flush_buffered_events()
	check(pad.held.is_empty() and pad.down.is_empty() and pad.left==Vector2.ZERO and not Input.is_action_pressed("sprint") and not Input.is_action_pressed("interact"),"impact consumes a new pull, not the old releases")
	axis(JOY_AXIS_TRIGGER_RIGHT,0.)
	axis(JOY_AXIS_LEFT_Y,-.74)
	check(pad.mode=="field" and pad.left.y<-.7,"a neutral sample received during impact already rearmed the stick")
	axis(JOY_AXIS_LEFT_Y,0.)

func shift() -> bool:
	var desk=game.menu_stage
	if not await until(func():return desk.room_interactive(),"the interactive duty room",40.): return false
	axis(JOY_AXIS_LEFT_X,.4); axis(JOY_AXIS_LEFT_X,0.)
	await process_frame
	pad=game.field_pad
	if not check(is_instance_valid(pad) and pad.desk.active,"controller takes the menu"): return false
	if not check(desk.atmosphere.pad_legend.is_visible_in_tree() and desk.atmosphere.directions.text.is_empty(),"stick guide replaces cursor-key copy"): return false
	await shot("duty")
	if not await travel(desk.atmosphere.row.get_node("Key_V"),"look around the duty room"): return false
	if not await until(func(): return desk.navigation.exploring and not desk.navigation.moving(),"open the interactive room"): return false
	await shot("room")
	await tap(JOY_BUTTON_B)
	if not await until(func(): return not desk.navigation.exploring and not desk.navigation.moving(),"B brings the registration page back"): return false
	if not await travel(desk.buttons.settings,"settings console"): return false
	if not await until(func():return game.hud.modal=="settings","physical settings control"): return false
	var board=game.hud.modal_controls
	if not await travel(board.find_child("SettingsTab6",true,false),"controller station"): return false
	var station=board.find_child("PadStation",true,false)
	if not check(is_instance_valid(station) and station.is_visible_in_tree(),"controller chart"): return false
	var volume=board.find_child("Slider_震动强度",true,false)
	if not await travel(volume,"change rumble without affecting the cursor"): return false
	if not check(absf(game.pad_rumble-.5)<.14 and is_equal_approx(game.pad_speed,1.),"separate live slider"): return false
	game._load_settings()
	if not check(is_equal_approx(game.pad_rumble,volume.value),"read controller preference back in the isolated profile"): return false
	await shot("controller")
	await tap(JOY_BUTTON_RIGHT_SHOULDER)
	if not await until(func():return board.find_child("SettingsTab3",true,false).has_focus() and board.find_child("SubtitlesPage",true,false).is_visible_in_tree(),"RB turns a desk tab instead of sending B"): return false
	await tap(JOY_BUTTON_LEFT_SHOULDER)
	if not await until(func():return board.find_child("SettingsTab6",true,false).has_focus() and station.is_visible_in_tree(),"LB returns to the same controller station"): return false
	await tap(JOY_BUTTON_B)
	if not await until(func():return game.hud.modal=="" and desk.room_interactive(),"exit just the settings panel"): return false
	if not await travel(desk.buttons.new,"fresh campaign"): return false
	if not await until(func():return game.campaign_loading.foreground_claimed or game.campaign_loading.busy,"a real click starts loading"): return false
	if not await until(func():return is_instance_valid(game.campaign),"chapter compiled",80.): return false
	chapter=game.campaign
	if not await until(func():return chapter.active and game.phase=="playing" and not game.campaign_loading.busy and not game.campaign_loading.foreground_claimed,"new resident enters the house",240.): return false
	if not await until(func():return pad.mode=="field" and game.pointer.gameplay(),"sticks live without a requested desktop capture"): return false
	var player=game.local_player
	interrupt_motion(player)
	await shot("first")
	var yaw=player.yaw
	axis(JOY_AXIS_RIGHT_X,.68)
	for i in 13: await physics_frame
	axis(JOY_AXIS_RIGHT_X,0.)
	if not check(absf(player.yaw-yaw)>.035,"right stick reaches the actual player heading"): return false
	await tap(JOY_BUTTON_LEFT_SHOULDER)
	if not await until(func():return pad.desk.active and chapter.modal_key=="handbook","LB raises the phone"): return false
	var intro=chapter.five_day.phone_intro
	var start=chapter.social.cents()
	for i in 18:
		if intro.current(chapter.public).is_empty(): break
		if not await until(func():return intro.current(chapter.public).is_empty() or (is_instance_valid(intro.overlay) and is_instance_valid(intro.overlay.target) and intro.overlay.target is BaseButton and intro.overlay.target.is_visible_in_tree()),"live phone control"): return false
		if intro.current(chapter.public).is_empty(): break
		var target=intro.overlay.target
		print("PAD_TARGET ",i," ",target.name," ",chapter.handbook.page)
		if not await travel(target,str(target.name)): return false
	if not check(intro.STEPS.all(func(id):return chapter.public.five_day.done.has(id)) and chapter.social.cents()==start-100 and chapter.public.five_day.world.actors.has("repair"),"check connection, buy exactly one pack, summon repair"): return false
	await shot("booked")
	await tap(JOY_BUTTON_LEFT_SHOULDER)
	if not await until(func():return pad.mode=="field" and not game.ui_block,"return to the room"): return false
	if not check(pad.binding(JOY_BUTTON_RIGHT_SHOULDER)==KEY_B and pad.binding(JOY_BUTTON_DPAD_RIGHT)==KEY_G,"same B pack and G ground bindings as the independent shift"): return false
	await tap(JOY_BUTTON_RIGHT_SHOULDER)
	if not await until(func():return pad.desk.active and game.ui_block,"backpack opens with RB"): return false
	await shot("bag")
	await tap(JOY_BUTTON_B)
	if not await until(func():return pad.mode=="field","back out of inventory"): return false
	await tap(JOY_BUTTON_BACK)
	if not check(pad.receiver.opened,"secondary keyboard controls"): return false
	await shot("field-dispatch")
	await tap(JOY_BUTTON_B)
	await tap(JOY_BUTTON_START)
	if not await until(func():return chapter.paused and pad.desk.active,"menu key pauses simulation"): return false
	await shot("pause")
	await tap(JOY_BUTTON_RIGHT_SHOULDER)
	if not await until(func():return chapter.panel_body.find_child("SettingsTab4",true,false).has_focus(),"watch graphics tab"): return false
	await tap(JOY_BUTTON_RIGHT_SHOULDER)
	if not await until(func():return chapter.panel_body.find_child("SettingsTab1",true,false).has_focus(),"watch display tab"): return false
	var exposure=chapter.panel_body.find_child("Slider_游戏亮度",true,false)
	if not await travel(exposure,"adjust display brightness on the watch"): return false
	var edited=game.game_brightness
	if not check(not is_equal_approx(edited,1.),"non-neutral display before D-pad navigation"): return false
	await tap(JOY_BUTTON_DPAD_UP)
	await tap(JOY_BUTTON_X)
	if not check(exposure.is_visible_in_tree() and is_equal_approx(game.game_brightness,edited),"D-pad Up does not reset the grade; X does not turn a page"): return false
	return check(not game.pointer.engaged and Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED,"no capture of desktop")

func run():
	if dir.is_empty() or DisplayServer.get_name()=="headless" or "--development" not in OS.get_cmdline_user_args() or FileAccess.file_exists("user://campaign-five-day-v2-dev.json"):
		quit(2); return
	root.unfocusable=true
	var boot=load("res://scenes/startup.tscn").instantiate()
	root.add_child(boot); current_scene=boot
	game=await boot.completed
	game.pointer=MenuPointer.new(); game.pointer.game=game; game.pointer.focused=true
	var ok=await shift()
	if not ok: await shot("blocked")
	print("PAD_SHIFT clicks=",clicks," failures=",failures.size()," ok=",ok)
	game.request_quit()
