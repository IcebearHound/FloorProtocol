extends SceneTree
## Only the console and the three native indices. No director or session.
## FLOOR_PROTOCOL_QA_DIR enables captures on graphical runners.
const Pad=preload("res://scripts/pad_caps.gd")
const Desk=preload("res://scripts/campaign/desk_cursor.gd")
const Plan=preload("res://scripts/floor_plan.gd")
const Monitor=preload("res://scripts/monitor_system.gd")
var checks=0
var failed=0
var out=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
var port=SubViewport.new()
var game=Host.new()
var panel=TestFace.new()
var desk=Desk.new()

class Operator extends Node3D:
	var game
	var inventory=preload("res://scripts/inventory.gd").new()
	var local=true
	var downed=false
	var revive_target=0
	func restrained() -> bool: return false
	var peer_id=4
	var channel=1
	var battery=100.
	var stationary_monitor=false
	var monitor=true
	var captured=false
	var hidden=false
	var death_until=0.
	var name_tag="丁"

class Host extends Node:
	var phase="fixture"
	var campaign
	var local_player=Operator.new()
	var players={4:local_player}
	var roster={4:{"name":"丁"}}
	var state={"elapsed":14.,"reception_done":false,"power_done":false,"verified":0,"rules":[],"lamp_tests":{},"monsters":[],"mimic_active":false,"noise_active":false,"noise_at":0.}
	var monitoring=Monitor.new()
	var world={"layout":Plan.new(),"wing":{"RELAY_POS":{}},"targets":{}}
	var sound=self
	var expedition=self
	var facilities
	var requests=[]
	var sounds=[]
	var live=[]
	func _ready():
		local_player.game=self
		add_child(local_player); add_child(world.layout)
		world.layout.set_meta("section_stream",true)
		for n in range(1,4):
			var sheet=load("res://scenes/section/b%d.tscn"%n).instantiate()
			sheet.position=sheet.get_meta("survey_offset")
			for branch in sheet.get_children():
				if branch.name not in [&"Index",&"Bodies"]: branch.free()
			world.layout.add_child(sheet)
			world.layout.register_index(sheet)
		local_player.position=Vector3(8,0,4)
		live=[{"pos":local_player.position,"type":"player","peer":4,"badge":true},{"pos":Vector3(3,0,7),"type":"monster"}]
		state.monsters=[live[1]]
		world.reception_npc={"position":Vector3(-9,0,11.27)}
		world.targets.reception=world.reception_npc
		world.targets.archive={"position":Vector3(-33.,0.,-.74)}
		world.targets.power={"position":Vector3(-18.49,-8.4,-6.67)}
		world.wing={"RELAY_POS":{"relay_pump":true},"RELAY_NAMES":{"relay_pump":"泵房回路"}}
		world.targets.relay_pump={"position":Vector3(22.516,-6.923,10.703)}
		state.containers={}
		for i in [1,2]:
			var key="supply_"+str(i)
			state.containers[key]={"items":{"fuse":1}}
			world.targets[key]={"position":Vector3(11.+i,0,16)}
		monitoring.game=self; add_child(monitoring); monitoring.reset()
	func toggle_monitor(): local_player.monitor=not local_player.monitor
	func request_action(command,value):
		requests.append([command,value]); monitoring.action(local_player,command,value)
	func _live_entities(): return live
	func objectives_done(): return false
	func _near(p,_key,r): return p.position.distance_to(Vector3(8,0,4))<=r
	func is_yellow(): return state.rules.has("light") and fmod(state.elapsed,48.)>=30. and fmod(state.elapsed,48.)<39.
	func ui(id): sounds.append(id)
	func notify_player(_peer,_message,_seconds): pass
	func broadcast(_text,_seconds): pass
	func noise(_p,pos): state.noise_pos=pos; state.noise_at=state.elapsed+3.

class TestFace extends "res://scripts/monitor_panel.gd":
	var printed=[]
	var overflow=[]
	func _draw():
		printed.clear()
		super()
	func label(at: Vector2,value: String,px: int=16,color: Color=INK):
		printed.append(value)
		var w=font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
		var limit=1335
		if at.x<240: limit=169 if at.x>=77 and at.x<172 and at.y>72 else 239
		elif at.x<1014: limit=890 if at.x==566 else 562 if at.x==332 else 1014
		if at.x+w>limit: overflow.append([value,at.x+w,limit])
		super(at,value,px,color)

func _initialize(): run.call_deferred()

func check(ok: bool,why: String):
	checks+=1
	if not ok:
		failed+=1
		printerr("FAIL ",why)

func shot(tag: String):
	if DisplayServer.get_name()!="headless" and not out.is_empty():
		await RenderingServer.frame_post_draw
		var image=port.get_texture().get_image()
		check(image.save_webp(out.path_join("console-"+tag+".webp"),false,.98)==OK,"capture "+tag)

func settle(dt=0.):
	game.state.elapsed+=dt
	game.monitoring.tick(dt)
	game.monitoring.cache.clear()
	panel._process(.11)
	panel.feed.queue_redraw(); panel.radar.queue_redraw()
	await process_frame
	await process_frame

func button(key: String) -> Dictionary:
	for b in panel.buttons:
		if b.command==key: return b
	return {}

func hit(at: Vector2,key=MOUSE_BUTTON_LEFT):
	var screen=panel.get_global_transform_with_canvas()*at
	var mv=InputEventMouseMotion.new(); mv.position=screen; mv.global_position=screen
	port.push_input(mv,true)
	for down in [true,false]:
		var ev=InputEventMouseButton.new(); ev.position=screen; ev.global_position=screen
		ev.button_index=key; ev.pressed=down
		port.push_input(ev,true)

func run():
	port.size=Vector2i(1440,900)
	port.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(port); port.add_child(game)
	var bg=ColorRect.new(); bg.color=Color("111919"); bg.size=port.size
	bg.mouse_filter=Control.MOUSE_FILTER_IGNORE; port.add_child(bg)
	panel.game=game; panel.position=Vector2(48,132); panel.size=Vector2(1344,716)
	panel.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	port.add_child(panel); port.add_child(desk)
	var p=game.local_player; var s=game.state; var m=game.monitoring
	panel.feed.channel=p.channel
	await settle()
	check(panel.feed.size==Vector2(760,480) and panel.feed.get_rect()==panel.radar.get_rect(),"glass alignment")
	check(panel.buttons.size()==16 and panel.feed.visible and not panel.radar.visible,"complete portable console")
	for i in 8:
		hit(Vector2(80,72+63*i+20))
		check(p.channel==i and panel.feed.channel==i and game.sounds.back()=="tab","selector "+str(i))
	hit(Vector2(402,218),MOUSE_BUTTON_WHEEL_DOWN)
	check(p.channel==0,"wheel wraps to first feed")
	hit(Vector2(402,218),MOUSE_BUTTON_WHEEL_DOWN)
	await settle()
	check(p.channel==1 and panel.printed.has("姿态异常"),"wheel on live glass and sampled abnormal posture")
	await shot("portable")
	hit(Vector2(404,613),MOUSE_BUTTON_WHEEL_DOWN)
	await settle()
	check(panel.task_offset==1 and p.channel==1,"wheel over work roll does not switch channel")
	hit(Vector2(547,676))
	await settle()
	check(game.requests==[["monitor_task","1:supply_2"]] and s.monitor_marks[4].target=="supply_2","selected job, not first")
	check(not button("monitor_alert").enabled and not button("monitor_task").enabled,"one host cooldown for alerts and jobs")
	hit(Vector2(404,615),MOUSE_BUTTON_WHEEL_UP)
	await settle(3.1)
	check(panel.task_offset==0 and button("monitor_task").value=="1:reception","wheel back to first task")
	hit(Vector2(404,615),MOUSE_BUTTON_WHEEL_DOWN)
	p.channel=2; panel._process(.001)
	check(panel.task_offset==0 and panel.feed.channel==2,"number-key channel state resets the roll before the next tick")
	p.channel=1
	await settle()
	hit(Vector2(1110,458))
	check(game.requests.back()==["monitor_alert","1"] and s.monitor_marks[4].danger,"video mark")
	hit(Vector2(1110,328))
	await settle()
	check(s.verified==1 and p.battery==92. and not button("verify").enabled,"one portable pulse")
	await settle(3.1)
	check(panel.printed.has("回灯一致") and not button("monitor_purge").enabled,"no purge on live signal")
	s.pollution=true; s.polluted_channel=1; s.replay_time=s.elapsed-7.; s.replay_entities=[]
	await settle(2.1)
	hit(Vector2(1110,328))
	await settle(3.1)
	check(button("monitor_purge").enabled and panel.printed.has("回灯失配") and not panel.printed.has("姿态异常"),"replay doesn’t borrow real posture")
	await shot("replay")
	hit(Vector2(1122,397))
	await settle()
	check(not m.available(1) and p.battery==78. and not button("verify").enabled and not button("monitor_alert").enabled,"six-second disconnection")
	await shot("reconnect")
	s.rules=["light","bell"]; s.elapsed=36.; p.battery=6.; s.overheat=true
	await settle()
	check(panel.printed.has("F 关手电") and panel.printed.has("准备停步") and panel.printed.has("过热 · 耗电加快"),"simultaneous rules, low supply and overheat")
	await shot("overheat")
	check(not button("verify").enabled and not button("monitor_lure").enabled,"not enough power or fixed link")
	var prior=game.requests.size()
	hit(Vector2(1110,328)); hit(Vector2(1110,517))
	check(game.requests.size()==prior,"locked keys do not submit commands")
	p.stationary_monitor=true
	s.reception_done=true
	await settle()
	check(button("verify").enabled and not button("monitor_lure").enabled,"external power but no mains")
	hit(Vector2(1090,584))
	await settle()
	check(panel.radar_mode and panel.radar.visible and not panel.feed.visible,"mechanical screen switch")
	check(button("monitor_scan").enabled and not button("monitor_alert").enabled,"no mark before measurement")
	hit(Vector2(1092,326))
	await settle(.55)
	check(s.radar_scans[1].pending and panel.printed.has("正在采样") and not button("monitor_reveal").enabled,"actual sampling interval")
	await settle(2.05)
	check(not button("monitor_scan").enabled and button("monitor_alert").enabled and not button("monitor_reveal").enabled,"scan returned, pulse requires mains")
	s.power_done=true
	p.stationary_monitor=false; p.battery=11.
	await settle()
	check(not button("monitor_reveal").enabled and panel.printed.has("电量不足 · 需要 12%"),"portable pulse threshold")
	p.stationary_monitor=true; p.battery=6.
	await settle()
	check(button("monitor_reveal").enabled and button("monitor_lure").enabled,"pulse and external speaker armed")
	await shot("radar")
	hit(Vector2(1105,455))
	check(game.requests.back()==["monitor_alert","1:radar"] and s.monitor_marks[4].until==s.radar_scans[1].expires,"share the sample only until expiry")
	hit(Vector2(1103,402))
	await settle()
	check(game.requests.back()==["monitor_reveal","1"] and not button("monitor_reveal").enabled and p.battery==6.,"fixed pulse cooldown and no battery use")
	await settle(15.)
	s.rules=["quiet"]; s.overheat=false
	await settle()
	check(panel.printed.has("静默中 · 播放会暴露身份") and panel.printed.has("回波已过期") and not button("monitor_alert").enabled,"live quiet warning and stale sample")
	hit(Vector2(1102,516))
	await settle()
	check(s.noise_at==s.elapsed+3. and not button("monitor_lure").enabled,"quiet warning permits original decision")
	port.size=Vector2i(1152,720)
	panel.scale=Vector2(.8,.8); panel.position=Vector2(48,132)*.8
	Pad.sight=weakref(desk); Pad.active=true; Pad.cursor=true
	desk.enter()
	desk.point=panel.get_global_transform_with_canvas()*Vector2(1138,588)
	desk.press(MOUSE_BUTTON_LEFT,true); desk.press(MOUSE_BUTTON_LEFT,false)
	s.rules=["light","bell"]; s.elapsed=84.
	await settle()
	check(not panel.radar_mode and panel.feed.visible and panel.hover.distance_to(Vector2(1138,588))<1.,"pad click at scaled monitor coordinates")
	check(panel.printed.has("Y 关手电") and panel.mouse_default_cursor_shape==Control.CURSOR_POINTING_HAND,"desk cap and hot feedback")
	desk.point=panel.get_global_transform_with_canvas()*Vector2(485,280)
	desk.move(Vector2.ZERO,1.,.05)
	await settle()
	check(p.channel==2 and panel.task_offset==0,"right stick on glass switches channel")
	desk.point=panel.get_global_transform_with_canvas()*Vector2(1211,320)
	desk.press(MOUSE_BUTTON_LEFT,true); desk.press(MOUSE_BUTTON_LEFT,false)
	await settle()
	check(game.requests.back()==["verify","2"] and p.battery==6.,"pad pointer sends exactly the current station channel")
	await shot("scaled-pad")
	desk.point=panel.get_global_transform_with_canvas()*Vector2(91,526)
	desk.press(MOUSE_BUTTON_LEFT,true); desk.press(MOUSE_BUTTON_LEFT,false)
	await settle()
	check(p.channel==7 and panel.printed.has("按住 RT 4 秒"),"task instructions use the field binding even in cursor mode")
	desk.leave(); Pad.active=false; Pad.cursor=false; Pad.sight=null
	await settle()
	check(panel.printed.has("F 关手电"),"return to keyboard")
	hit(Vector2(1190,31))
	check(not p.monitor,"original close point")
	game.toggle_monitor()
	hit(Vector2(400,204),MOUSE_BUTTON_RIGHT)
	check(not p.monitor,"right mouse routed to toggle")
	check(panel.overflow.is_empty(),"labels outside lane: "+str(panel.overflow))
	print("CONSOLE ",checks," checks ",failed," failures")
	port.free()
	await process_frame
	quit(1 if failed else 0)
