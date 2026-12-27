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
	const ROUTE=[Vector3.ZERO]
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
		return {"mode":"home","title":"返回充电座","auto":assist}

class Phone extends Node:
	var game: Node
	var phone_power: Node
	var five_day: Node
	var lure: Node
	var loss: Node
	var preparation={"robot":Course.new()}
	var state={"elapsed":12.}
	var pointer={"focused":true}
	var players={1:{"downed":false,"captured":false,"hidden":false,"lift_riding":false,"dev_flying":false,"dev_noclip":false,"death_until":0.,"position":Vector3.ZERO}}
	var public={"spiderbot":{"owned":true,"paired":true,"battery":78.,"lamp":true,"packed":false,"inputs":{"1":{}}},"five_day":{"event":"D4-02","done":{"power":true},"world":{"preparation":{},"lure":{}}}}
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
		screen.steer(bot,s,phone.link and s.battery>0.,bot.connected(1))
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
	if width==1296: check(rail.size.y==68 and screen.feed.size.y==598,"original 598 px feed")
	if not still.is_empty() and not path.is_empty() and DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		var image=root.get_texture().get_image().get_region(Rect2i(rail.get_global_rect()))
		check(image.save_png(path.path_join("pilot-"+still+".png"))==OK,still)
	return rail.size.y

func test():
	var context=root
	if DisplayServer.get_name()=="headless":
		context=SubViewport.new()
		context.size=Vector2i(1296,720)
		context.render_target_update_mode=SubViewport.UPDATE_DISABLED
		root.add_child(context)
	context.add_child(phone)
	bot.c=phone; bot.actor=Node3D.new(); phone.add_child(bot.actor)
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
	if DisplayServer.get_name()=="headless":
		await layout(1296)
		await click_ui(screen.buttons.inspect)
		check(phone.calls==["inspect"],"click passes through the rail to the real key")
		var option=screen.strip.get_node("ReducedRobotRoll")
		await click_ui(option)
		check(option.button_pressed,"camera preference remains clickable")
		await click_ui(drive)
		check(not drive.has_focus() and phone.calls==["inspect"],"axes steal neither command nor focus")
	check(screen.buttons.inspect.caption=="装载电池" and not screen.buttons.alarm.visible,"battery controls")
	var heights={}
	for w in [1296,1136,960,736,640]:
		heights[w]=await layout(w)
	for row in [[Vector3(0,-1,0),"前进","转向"],[Vector3(0,1,0),"后退","转向"],[Vector3(-1,0,1),"左移","左转"],[Vector3(1,0,-1),"右移","右转"],[Vector3(-1,-1,-1),"左前","右转"]]:
		refresh(row[0])
		check(drive.motion==row[0] and drive.travel==row[1] and drive.yaw==row[2],"local "+row[1]+row[2])
	await layout(1296,"keys")
	press(KEY_SPACE,"jump"); press(KEY_F,"lamp"); press(KEY_E,"inspect")
	course.lift=false; course.home=true; course.assist=true
	bot.input_vector=Vector3.RIGHT
	refresh()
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
	refresh(Axes.pilot())
	await layout(1296,"sticks")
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
	check(not drive.visible and screen.buttons.connect.visible and not screen.buttons.jump.visible,"spectator")
	press(KEY_SPACE,"connect")
	s.inputs["1"]={}; refresh(Vector3.LEFT)
	phone.link=false; refresh(Vector3.LEFT)
	check(not drive.visible and drive.motion==Vector3.ZERO and not screen.buttons.alarm.visible,"offline")
	phone.link=true; s.battery=0.; refresh()
	check(not drive.visible and not screen.buttons.lamp.visible,"empty battery")
	s.battery=70.; f.event="D4-04"; f.done={"clear":true,"bot":true}
	f.world.lure.route_index=1; f.world.preparation.alarm_on=true
	open()
	refresh()
	check(screen.buttons.handoff.visible and not screen.buttons.inspect.visible,"only handoff owns E")
	check(screen.buttons.alarm.caption=="停止鸣笛" and "楼内" in screen.buttons.handoff.caption,"the robot must keep sounding when the player cuts the alarm indoors")
	var handoff_heights={}
	for w in [1296,1136,960,736,640]: handoff_heights[w]=await layout(w,"handoff-"+str(w))
	press(KEY_E,"handoff")
	f.done.handoff=true; course.follow=true
	refresh()
	for w in handoff_heights:
		var height=await layout(w)
		check(height==handoff_heights[w],"same feed after relay "+str(w))
	check(not screen.buttons.handoff.visible and screen.buttons.inspect.caption=="沿线行驶","follow after handoff")
	course.assist=true; refresh()
	check(screen.buttons.inspect.caption=="手动接管","cancel follow")
	press(KEY_Q,"release")
	s.destroyed=true
	open(); refresh()
	check(screen.dead and not is_instance_valid(screen.legends) and is_instance_valid(screen.badge),"no pilot in recorder")
	press(KEY_R,"trace")
	print("SPIDER_DRIVE checks=",tests," failures=",bad," heights=",heights)
	phone.free()
	if context!=root: context.free()
	quit(1 if bad else 0)
