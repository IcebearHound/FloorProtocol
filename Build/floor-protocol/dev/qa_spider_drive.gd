extends SceneTree
## Run against SpiderBot's real console, controls and key dispatch. The phone
## link and course supply fixture states, not a world, a save or a real input.
const Bot=preload("res://scripts/campaign/spiderbot.gd")
const Caps=preload("res://scripts/pad_caps.gd")
const Axes=preload("res://scripts/pad_motion.gd")
var path=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
var tests=0
var bad=0
var bot=Bot.new()
var screen

class Course extends RefCounted:
	func in_yard(at: Vector3): return at.distance_to(Vector3.ZERO)<=1.5
	var lift=true
	var alarm=false
	var home=false
	var follow=false
	var assist=false
	func can_lift(_practice,_actor): return lift
	func alarm_available(_practice,_actor): return alarm
	func can_return(_practice,_actor): return home
	func returning(_s): return home and assist
	func going_home(_s): return home
	func can_follow(_f): return follow
	func following(_s): return follow and assist
	func navigation():
		if lift: return {"mode":"lift","title":"电池就位"}
		if alarm: return {"mode":"test","title":"保持位置","elapsed":1.5,"duration":3.,"alarm":true}
		if home or follow:
			var target=Vector3(0,0,-3)
			return {"mode":"road","title":"北巷" if follow else "返回充电座","auto":assist,"night":follow,
				"index":0,"target":target,"points":[target,Vector3(2,0,-3)]}
		return {"mode":"home","title":"已停靠"}

class Phone extends Node:
	var game: Node
	var phone_power: Node
	var five_day: Node
	var lure: Node
	var loss: Node
	var preparation={"robot":Course.new()}
	var state={"elapsed":12.}
	var pointer={"focused":true}
	var players={1:{"downed":false,"captured":false,"hidden":false,"lift_riding":false,"dev_flying":false,"dev_noclip":false,"death_until":0.,"position":Vector3.ZERO,"global_position":Vector3.ZERO}}
	var roster={1:{"name":"小林"},2:{"name":"小许"}}
	var public={"day":4,"spiderbot":{"owned":true,"paired":true,"battery":78.,"lamp":true,"packed":false,"inputs":{"1":{}}},"five_day":{"event":"D4-02","done":{"power":true},"world":{"preparation":{},"lure":{}}}}
	const Layout=preload("res://scripts/campaign/neighborhood_layout.gd")
	const Reach=preload("res://scripts/interaction_reach.gd")
	var door_nodes={}
	var targets={}
	var active=true
	var map_kind="home"
	var paused=false
	var failure=false
	var modal_key="handbook"
	var handbook={"page":"spiderbot"}
	var panel=Control.new()
	var panel_body=Control.new()
	var link=true
	var calls=[]
	func _ready():
		game=self; phone_power=self; five_day=self; lure=self; loss=self
		add_child(panel); panel.add_child(panel_body)
		panel.size=Vector2(1296,666); panel_body.size=panel.size
	func enabled(): return true
	func device_link(_at,_range,_id): return link
	func handoff_and_watch(): calls.append("handoff")
	func request(_system,action,_key): calls.append(action)
	func page(console):
		var option=CheckBox.new()
		option.text="减弱翻滚"; option.name="ReducedRobotRoll"
		console.strip.add_child(option)
		if console.dead:
			console.add_key("R","回看轨迹","trace",request.bind("spider","trace",""))
			console.add_key("Esc","收起手机","stow",request.bind("spider","stow",""))

var phone=Phone.new()

func _initialize(): call_deferred("test")

func check(ok: bool,label: String):
	tests+=1
	if not ok:
		print("MISS ",label)
		bad+=1

func open():
	if is_instance_valid(screen): screen.free()
	bot.page(phone); screen=bot.console
	screen.size=phone.panel_body.size

func refresh(command=Vector3.ZERO):
	bot.sent_motion=command
	var available=bot.update_controls()
	if not screen.dead:
		var s=bot.state()
		screen.steer(bot,s,phone.link and not s.packed and s.battery>0.,bot.connected(1))
	return available

func press(code: Key,expected: String):
	phone.calls.clear()
	var event=InputEventKey.new()
	event.physical_keycode=code; event.pressed=true
	bot.input(event)
	event.echo=true; bot.input(event)
	event.echo=false; event.pressed=false; bot.input(event)
	check(phone.calls==[expected],"single action "+expected)

func click_ui(item: Control):
	var point=item.get_global_rect().get_center()
	var view=item.get_viewport()
	var move=InputEventMouseMotion.new()
	move.position=point; move.global_position=point
	view.push_input(move,true)
	for down in [true,false]:
		var click=InputEventMouseButton.new()
		click.button_index=MOUSE_BUTTON_LEFT; click.pressed=down
		click.position=point; click.global_position=point
		view.push_input(click,true)
	await process_frame

func drag_feed(index: MouseButton,delta: Vector2,hold=false):
	var view=screen.get_viewport()
	var at=screen.feed.get_global_rect().get_center()
	var mask=MOUSE_BUTTON_MASK_LEFT if index==MOUSE_BUTTON_LEFT else MOUSE_BUTTON_MASK_RIGHT
	for down in [true,false]:
		var click=InputEventMouseButton.new()
		click.button_index=index; click.pressed=down; click.button_mask=mask if down else 0
		click.position=at; click.global_position=at
		view.push_input(click,true)
		if not down: break
		var move=InputEventMouseMotion.new()
		at+=delta
		move.position=at; move.global_position=at; move.relative=delta; move.button_mask=mask
		view.push_input(move,true)
		if hold: break

func check_mouse():
	var lens=screen.feed
	var dt=1./60.
	drag_feed(MOUSE_BUTTON_LEFT,Vector2(300,-120))
	var command=lens.advance(Vector3(0,-1,0),dt)
	check(command.y==-1 and command.z<0. and command.z>-.75 and lens.pitch>0. and lens.pitch<dt,"drag up-right tilts and steers slowly without cancelling forward")
	var turn=absf(command.z)*dt
	for i in 40: turn+=absf(lens.advance(Vector3.ZERO,dt).z)*dt
	check(turn>.04 and turn<.13 and lens.advance(Vector3.ZERO,dt)==Vector3.ZERO,"a flick settles with bounded overrun")
	drag_feed(MOUSE_BUTTON_LEFT,Vector2(-50,0))
	check(lens.advance(Vector3(0,0,-1),dt).z==-1. and lens.advance(Vector3.ZERO,dt)==Vector3.ZERO,"arrow wins and clears pending yaw")
	drag_feed(MOUSE_BUTTON_LEFT,Vector2(50,0))
	press(KEY_E,"inspect")
	check(lens.advance(Vector3.ZERO,dt)==Vector3.ZERO,"E cannot be overridden by stale mouse input")
	drag_feed(MOUSE_BUTTON_RIGHT,Vector2(-80,100),true)
	for i in 90: command=lens.advance(Vector3.ZERO,dt)
	check(command.z>0. and is_equal_approx(lens.pitch,-.5),"held right stick turns continuously and stops at the lower pitch limit")
	phone.pointer.focused=false; refresh()
	var up=InputEventMouseButton.new()
	up.button_index=MOUSE_BUTTON_RIGHT; up.position=lens.get_global_rect().get_center()
	lens.get_viewport().push_input(up,true)
	phone.pointer.focused=true; refresh()
	check(lens.pitch==0. and lens.advance(Vector3.ZERO,dt)==Vector3.ZERO,"focus loss clears stick, tilt and inertia")
	phone.public.spiderbot.inputs.clear(); refresh()
	drag_feed(MOUSE_BUTTON_LEFT,Vector2(90,70))
	phone.public.spiderbot.inputs["1"]={}; refresh()
	check(lens.advance(Vector3.ZERO,dt)==Vector3.ZERO and lens.pitch==0.,"spectator cannot queue turns before joining")

func layout(width: int,still=""):
	screen.size.x=width
	await process_frame
	await process_frame
	var rail=screen.strip
	var used=[]
	var fits=rail.position.x>=0 and rail.size.x<=width and rail.position.y>=0 and rail.get_rect().end.y<=screen.size.y
	for child in rail.get_children():
		if not child.visible: continue
		var box=child.get_rect()
		if not Rect2(Vector2.ZERO,rail.size).encloses(box): fits=false
		for other in used:
			if box.intersects(other): fits=false
		used.append(box)
	check(fits and screen.feed.get_rect().end.y==rail.position.y,"inside "+str(width)+" height "+str(rail.size.y))
	var frame=screen.image_bounds(screen.feed.size)
	check(screen.feed.stretch_mode==TextureRect.STRETCH_KEEP_ASPECT_CENTERED and frame.get_center().is_equal_approx(screen.feed.size*.5) and is_equal_approx(frame.size.aspect(),960./448.),"optical aspect "+str(width))
	check(Rect2(Vector2.ZERO,screen.feed.size).encloses(screen.detail.get_rect()),"view switch inside "+str(width))
	if width==1296: check(rail.size.y==68 and screen.feed.size.y==598,"original 598 px feed")
	if not still.is_empty() and not path.is_empty() and DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		var image=root.get_texture().get_image()
		var controls=image.get_region(Rect2i(rail.get_global_rect()))
		check(controls.save_png(path.path_join("pilot-"+still+".png"))==OK,still)
		if width==1296:
			var panel=image.get_region(Rect2i(screen.get_global_rect()))
			check(panel.save_png(path.path_join("console-"+still+".png"))==OK,"console "+still)
	return rail.size.y

func test():
	var context=root
	if DisplayServer.get_name()=="headless":
		context=SubViewport.new()
		context.size=Vector2i(1296,720)
		context.render_target_update_mode=SubViewport.UPDATE_DISABLED
		root.add_child(context)
	context.add_child(phone)
	bot.c=phone; bot.actor=CharacterBody3D.new(); phone.add_child(bot.actor)
	bot.viewport=SubViewport.new(); bot.viewport.size=Vector2i(960,448)
	bot.viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
	phone.add_child(bot.viewport)
	bot.camera=Camera3D.new(); bot.viewport.add_child(bot.camera)
	var s=phone.public.spiderbot
	var f=phone.public.five_day
	var course=phone.preparation.robot
	open()
	refresh()
	var drive=screen.legends
	check(drive.visible and not drive.pad and drive.mouse_filter==Control.MOUSE_FILTER_IGNORE and drive.focus_mode==Control.FOCUS_NONE,"display cannot receive mouse or focus")
	check(screen.status.text=="手动操控" and screen.buttons.lamp.active,"remote reports the current lamp state")
	if DisplayServer.get_name()=="headless":
		await layout(1296)
		await click_ui(screen.detail)
		check(screen.minimal and screen.nav.mode=="lift" and screen.buttons.inspect.visible and phone.calls.is_empty(),"compact view keeps task and does not send commands")
		await click_ui(screen.detail)
		check(not screen.minimal,"restore full instruments")
		await click_ui(screen.buttons.inspect)
		check(phone.calls==["inspect"],"click passes through the rail to the real key")
		var option=screen.strip.get_node("ReducedRobotRoll")
		await click_ui(option)
		check(option.button_pressed,"camera preference remains clickable")
		await click_ui(drive)
		check(not drive.has_focus() and phone.calls==["inspect"],"axes steal neither command nor focus")
		check_mouse()
	check(screen.buttons.inspect.caption=="装载电池" and not screen.buttons.alarm.visible,"battery controls")
	check(Bot.recall_mode(phone.public)=="direct","an earlier outing can return before picking up the cell")
	f.world.preparation.cargo=true
	check(Bot.recall_mode(phone.public)=="course","the delivery must travel the real course")
	refresh()
	check("0.12 / 3 kg" in screen.cargo_text and not screen.cargo_label.is_empty() and screen.cargo_label in screen.horizon.accessibility_name,"story battery and mass on the same telemetry")
	f.world.preparation.erase("cargo")
	refresh()
	check(screen.cargo_text.is_empty(),"empty saddle clears cargo telemetry")
	var heights={}
	for w in [1296,1136,960,736,640]:
		heights[w]=await layout(w)
	for row in [[Vector3(0,-1,0),"前进","转向"],[Vector3(0,1,0),"后退","转向"],[Vector3(-1,0,1),"左移","左转"],[Vector3(1,0,-1),"右移","右转"],[Vector3(-1,-1,-1),"左前","右转"]]:
		refresh(row[0])
		check(drive.motion==row[0] and drive.travel==row[1] and drive.yaw==row[2],"local "+row[1]+row[2])
	await layout(1296,"keys")
	press(KEY_SPACE,"jump"); press(KEY_F,"lamp"); press(KEY_E,"inspect")
	course.lift=false
	var inner=Node3D.new(); phone.add_child(inner)
	phone.targets.hall_door=inner; phone.door_nodes.hall_door=inner
	phone.public.flags={}; inner.position=Vector3(0,.28,-1)
	refresh()
	check(screen.leaf=="hall_door" and screen.buttons.inspect.caption=="开门","ordinary door from the robot camera")
	press(KEY_E,"door_open")
	phone.public.flags.hall_door_open=true; refresh()
	check(screen.buttons.inspect.caption=="关门","opened door switches action")
	press(KEY_E,"door_close")
	inner.position.z=1; refresh()
	check(screen.leaf.is_empty() and not screen.buttons.inspect.visible,"no door behind the robot")
	phone.door_nodes.clear(); phone.targets.clear(); inner.free()
	course.home=true; course.assist=true
	bot.input_vector=Vector3.RIGHT
	refresh()
	check(screen.status.text=="自动回充","assisted return is not manual drive")
	check(drive.motion==Vector3.ZERO and screen.buttons.inspect.caption=="手动接管","assist and crew motion are not local input")
	Caps.active=true; Axes.active=true
	Axes.stride=Vector2(.4,-.6); Axes.turn=.7
	refresh(Axes.pilot())
	check(drive.pad and drive.travel=="右前" and drive.yaw=="右转" and is_equal_approx(drive.motion.z,-.7),"LS and rightward RS")
	Axes.turn=-.87
	refresh(Axes.pilot())
	check(drive.yaw=="左转","RS reverse")
	course.home=false; course.assist=false; course.alarm=true
	f.world.preparation.bot_alarm=true
	s.battery=9.2; s.speed=1.25; s.lamp=false
	phone.players[1].position=Vector3(55,0,0)
	phone.players[1].global_position=phone.players[1].position
	s.inputs["1"]={"motion":[0,0,0],"action":""}
	s.inputs["2"]={"motion":[0,-1,0],"action":""}
	phone.players[2]={}
	refresh(Axes.pilot())
	check(screen.status.text=="协同操控" and screen.team.visible and "小许：前进" in screen.team.text and "小许：前进" in screen.horizon.accessibility_name,"crew commands and local axes stay separate")
	check(screen.speed==1.25 and screen.separation==55 and screen.charge==10 and not screen.buttons.lamp.active,"actual telemetry, not the input vector")
	check(screen.buttons.alarm.active and screen.alerts.size()==3,"alarm, near limit and critical battery coexist")
	await layout(1296,"sticks")
	var view_key=InputEventKey.new()
	view_key.physical_keycode=KEY_V; view_key.pressed=true
	phone.calls.clear()
	bot.input(view_key)
	view_key.echo=true; bot.input(view_key)
	view_key.pressed=false; view_key.echo=false; bot.input(view_key)
	check(screen.minimal and phone.calls.is_empty(),"V toggles once without dispatching robot input")
	refresh()
	check(not screen.team.visible and screen.alerts.size()==3 and screen.nav.mode=="test","compact view keeps warnings and timer")
	await layout(1296,"compact")
	screen.detail.pressed.emit()
	phone.players.erase(2); s.inputs.erase("2")
	phone.players[1].global_position=Vector3.ZERO; phone.players[1].position=Vector3.ZERO
	s.battery=78.; s.speed=0.
	refresh()
	press(KEY_R,"alarm")
	for w in heights:
		var height=await layout(w)
		check(height==heights[w],"no video jump "+str(w))
	phone.pointer.focused=false
	refresh(Axes.pilot())
	check(drive.motion==Vector3.ZERO,"no latched axes after focus loss")
	phone.pointer.focused=true; Axes.clear(); Axes.active=false; Caps.active=false
	s.inputs.clear()
	refresh()
	check(screen.status.text=="旁观模式" and screen.alerts.size()==1,"spectator sees the live siren without owning the controls")
	check(not drive.visible and screen.buttons.connect.visible and not screen.buttons.jump.visible,"spectator")
	press(KEY_SPACE,"connect")
	s.inputs["1"]={}; refresh(Vector3.LEFT)
	phone.link=false; refresh(Vector3.LEFT)
	check(not drive.visible and drive.motion==Vector3.ZERO and not screen.buttons.alarm.visible,"offline")
	phone.link=true; s.battery=0.; refresh()
	check(not drive.visible and not screen.buttons.lamp.visible,"empty battery")
	check(not screen.live and not screen.detail.visible and screen.status.text=="机身电量耗尽","no stale video controls on flat battery")
	screen.steer(bot,s,false,false,true,false)
	check("断电" in screen.offline_hint and "按左键" in screen.offline_hint,"flat robot at a dead pad points to a physical battery swap")
	screen.steer(bot,s,false,false,true,true)
	check("已接通" in screen.offline_hint,"flat robot at a powered pad can wait for charging")
	s.battery=70.; s.packed=true; refresh()
	check(not screen.live and screen.status.text=="机器狗已收起","packed is distinct from an empty battery")
	s.packed=false; f.event="D4-04"; f.done={"clear":true,"bot":true}
	check(Bot.recall_mode(phone.public)=="night","night handoff cannot be replaced by a recall")
	f.world.lure.route_index=1; f.world.preparation.alarm_on=true
	open()
	refresh()
	check(screen.buttons.handoff.visible and not screen.buttons.inspect.visible,"only handoff owns E")
	check(screen.buttons.alarm.caption=="停止鸣笛" and "楼内" in screen.buttons.handoff.caption,"the robot must keep sounding when the player cuts the alarm indoors")
	var handoff_heights={}
	for w in [1296,1136,960,736,640]: handoff_heights[w]=await layout(w,"handoff-"+str(w))
	press(KEY_E,"handoff")
	f.done.handoff=true; course.alarm=false; course.follow=true
	refresh()
	for w in handoff_heights:
		var height=await layout(w)
		check(height==handoff_heights[w],"same feed after relay "+str(w))
	check(not screen.buttons.handoff.visible and screen.buttons.inspect.caption=="沿线行驶","follow after handoff")
	course.assist=true; refresh()
	check(screen.status.text=="沿线行驶" and screen.buttons.inspect.caption=="手动接管","cancel follow")
	press(KEY_Q,"release")
	s.destroyed=true
	open(); refresh()
	check(screen.dead and not is_instance_valid(screen.legends) and is_instance_valid(screen.badge),"no pilot in recorder")
	press(KEY_R,"trace")
	print("SPIDER_DRIVE checks=",tests," failures=",bad," heights=",heights)
	phone.free()
	if context!=root: context.free()
	quit(1 if bad else 0)
