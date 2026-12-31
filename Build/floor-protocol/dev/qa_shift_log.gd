extends SceneTree
## A real order book, task catalogue, HUD transform and hand controller.
## No saves, window focus changes or server are needed.
const Log=preload("res://scripts/shift_log.gd")
const Guide=preload("res://scripts/task_guidance.gd")
const Pad=preload("res://scripts/pad_caps.gd")
const Driver=preload("res://scripts/field_pad.gd")
const Orders=preload("res://scripts/work_orders.gd")
const Jobs=preload("res://scripts/facility_tasks.gd")
var g
var checks=0
var failures=0
var shots=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
var screen=false

class Player extends Node3D:
	var peer_id=1
	var captured=false
	var hidden=false
	var monitor=false
	var crouching=false
	var name_tag="梁晓秋"
	var role=1
	var tool_charges=2
	var battery=33
	var detector=false
	var exposure=0.
	var yaw=0.
	var torch=true
	func effective_flashlight() -> bool: return torch

class Desk extends Control:
	const ROLES=["接待员","安保","维修工","临时员工"]
	var phase="playing"
	var campaign
	var subway=self
	var hud=self
	var sound=self
	var director=self
	var canvas=self
	var modal=""
	var backpack={"visible":false}
	var train=false
	var ui_block=false
	var rules_visible=true
	var journal_page=0
	var journal_leaf=""
	var journal_prints={}
	var local_player=Player.new()
	var players={}
	var seen=[]
	var orders=Orders.new()
	var facilities=Jobs.new()
	var guidance=Guide.new()
	var world={"targets":{},"wing":{"RELAY_NAMES":{"relay_ward":"医务室","relay_office":"办公室","relay_pump":"泵房"}}}
	var paint=false
	var state={
		"power_done":false,"fuses_installed":false,"team_fuses":1,"fuses_inserted":1,
		"wing_relays":{"relay_ward":true,"relay_office":false,"relay_pump":false},
		"visitor_index":2,"visitor_required":3,"reception_done":false,
		"case_delivered":false,"case_ground":false,"archive_done":false,
		"orders":[],"orders_done":1,"orders_required":6,"tapes":[],"medical_uses":1,
		"overheat":false,"rules":["bell","quiet"],"elapsed":38.5,"remaining":446.3,"facility_done":{},
	}
	func _ready():
		add_child(local_player)
		players[1]=local_player
		orders.game=self; guidance.game=self; facilities.game=self
		for i in range(6):
			state.orders.append({"active":true,"seen":i in [0,1,4,5],"done":i==4,"code":[2,3,1],"values":[0,0,0],"step":0,"next":0.})
			place("order_note_"+str(i)); place("order_console_"+str(i))
		for key in ["power","reception","archive","charge","medical_station","emf","rescue","valve","dossier"]: place(key)
		for key in facilities.JOBS: place(key)
		for i in range(5): place("tape_"+str(i))
		guidance.refresh()
	func place(key: String):
		var k=world.targets.size()
		world.targets[key]={"position":Vector3(2,1.5,-4-k).rotated(Vector3.UP,k*.8)}
	func active() -> bool: return train
	func ui(key: String): seen.append(key)
	func toggle_rules(): rules_visible=not rules_visible
	func case_status(): return "档案室待封存"
	func _draw():
		if paint: Log.draw(self,self,local_player,state)
	func line(a: Vector2,b: Vector2,ink: Color,width: float=1.): draw_line(a,b,ink,width,true)
	func rect(box: Rect2,fill: Color,border: Color=Color.TRANSPARENT):
		draw_rect(box,fill)
		if border.a>0: draw_rect(box,border,false,1)
	func release():
		orders.free(); facilities.free(); guidance.free(); queue_free()

func check(ok: bool,note: String):
	checks+=1
	if not ok:
		failures+=1
		print("FAIL ",note)

func click(area: Rect2,which: int=MOUSE_BUTTON_LEFT) -> bool:
	var e=InputEventMouseButton.new()
	e.position=g.get_global_transform_with_canvas()*area.get_center()
	e.button_index=which
	e.pressed=true
	return g.guidance.input(e)

func press(code: int) -> bool:
	var event=InputEventKey.new()
	event.pressed=true
	event.physical_keycode=code
	return g.guidance.input(event)

func shot(label: String):
	if not screen: return
	g.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	if not shots.is_empty():
		check(root.get_texture().get_image().save_webp(shots.path_join(label+".webp"),false,.94)==OK,"capture "+label)

func _initialize(): proof.call_deferred()

func proof():
	screen=DisplayServer.get_name()!="headless"
	g=Desk.new()
	root.add_child(g)
	g.size=Vector2(1440,900)
	g.scale=root.get_visible_rect().size/g.size
	g.paint=screen
	var s=g.state
	var p=g.local_player
	var guide=g.guidance
	var pad=Driver.new()
	pad.game=g
	pad.mode="desk"
	check(Log.shown(g) and guide.selected=="reception","first objective matches reception placard")
	check(Log.checklist(g)[1].slice(2,5)==[2,2,false],"carried and inserted pairs do not imply calibration")
	check(Log.checklist(g)[3][5]=="facility_office","unfinished prerequisite is actionable")
	check(Log.checklist(g)[4][5]=="archive","archive is live")
	await shot("watch")
	for rule in ["bell","quiet","light","crouch"]:
		for t in [0.,29.99,30.,32.,35.99,36.,39.,40.,43.99,44.,51.99,52.,71.99,72.]:
			var model=Log.rule_state(rule,{"elapsed":t},p)
			check(model[3]>=0 and model[3]<=model[4] and model[4]<=52,"bounded timer "+rule+" "+str(t))
	check(Log.rule_state("bell",{"elapsed":40.},p)[5]==Log.RED and Log.rule_state("bell",{"elapsed":44.},p)[5]==Log.LIVE,"four-second stop")
	check(Log.rule_state("light",{"elapsed":32.},p)[5]==Log.RED and Log.rule_state("light",{"elapsed":32.,"blackout":true},p)[5]==Log.DIM,"camera outage")
	check(Log.rule_state("quiet",{"elapsed":52.},p)[3]==20. and Log.rule_state("quiet",{"elapsed":72.},p)[3]==52.,"quiet phase wraps")
	check(Log.rule_state("quiet",{"elapsed":52.},p)[0]=="避免噪音","quiet rule names the action")
	p.name_tag="陈秋实 / 东片区设备维修班代班  玩家姓名测试 / 000777"
	s.rules=["crouch","light"]
	s.elapsed=33.5; s.remaining=37.
	Pad.active=true; Pad.cursor=true
	check(click(Log.progress(3)) and guide.selected=="facility_office","relay goes to prerequisite")
	await shot("gate-pad")
	check(pad.binding(JOY_BUTTON_RIGHT_SHOULDER)==KEY_RIGHT and pad.binding(JOY_BUTTON_LEFT_SHOULDER)==KEY_LEFT,"bumpers stay out of inventory")
	check(press(pad.binding(JOY_BUTTON_RIGHT_SHOULDER)) and g.journal_page==1,"RB goes to orders")
	check(press(pad.binding(JOY_BUTTON_LEFT_SHOULDER)) and g.journal_page==0,"LB returns")
	p.name_tag="梁晓秋"
	check(click(Log.progress(2)) and g.journal_page==1,"orders lamp opens ledger")
	var jobs=Log.tickets(g)
	check(jobs[2].reading.is_empty() and jobs[3].reading.is_empty(),"no solution before inspection")
	check(Array(jobs[0].reading)==["2","3","1"] and Array(jobs[1].reading)==["A+B = 5","B+C = 4","A+C = 3"],"follow code vs balance equations")
	check(jobs[4].key=="" and jobs[4].reading.is_empty(),"completed card dormant")
	check(click(Log.ticket(2,6)) and guide.selected=="order_note_2","choose paper")
	await shot("bench")
	check(click(Log.ticket(4,6)) and guide.selected=="order_note_2","completed never replaces selection")
	g.players[2]={"captured":false,"downed":true}
	guide.refresh()
	check(guide.selected=="order_note_2" and not Log.has_stop(guide,"rescue"),"downed teammate belongs to the hands-on aid display, not the holding desk")
	g.players[2]={"captured":true,"downed":false}
	guide.refresh()
	check(guide.selected=="rescue","the holding desk interrupts the selected paper")
	s.orders[2].seen=true
	g.players.erase(2)
	guide.refresh()
	check(guide.selected=="order_console_2" and guide.waypoint==g.world.targets.order_console_2.position,"on release, resume the paper read by a teammate at its controls")
	var sounds=g.seen.size()
	s.orders[1].done=true
	Log.trace(g,"order_console_1")
	check(guide.selected=="order_console_2" and g.seen.size()==sounds and not Log.has_stop(guide,"order_console_1"),"a completed row cannot steal the pin or play confirm before the next poll")
	s.orders[1].done=false
	g.players[2]={"captured":true,"downed":false}
	guide.refresh()
	Log.trace(g,"archive")
	g.players.erase(2)
	guide.refresh()
	check(guide.selected=="archive","manual retarget during rescue takes precedence on release")
	check(click(Log.ticket(1,6)) and guide.selected=="order_console_1","trace available console")
	Pad.active=false; Pad.cursor=false
	check(click(Log.tab(2)) and g.journal_page==2,"tasks tab")
	await shot("trace")
	check(Log.pages(guide)>=2 and guide.page==0,"first set of targets")
	g.scale=Vector2(.75,.8); g.position=Vector2(73,6)
	check(click(Log.NEXT) and guide.page==1,"scaled canvas next")
	check(click(Log.target(0)) and guide.selected==guide.entries[9].key,"translated canvas row")
	check(click(Log.BACK) and guide.page==0 and press(KEY_PAGEDOWN) and guide.page==1,"keyboard and hitboxes")
	check(click(Log.BACK,MOUSE_BUTTON_WHEEL_UP) and guide.page==0 and click(Log.BACK,MOUSE_BUTTON_WHEEL_DOWN) and guide.page==1,"wheel")
	check(press(KEY_PAGEUP) and guide.page==0,"keyboard page")
	check(press(KEY_BRACKETRIGHT) and guide.page==1 and guide.selected==guide.entries[10].key,"cycle reveals selection")
	g.position=Vector2.ZERO; g.scale=root.get_visible_rect().size/g.size
	await shot("trace-two")
	check(press(KEY_1) and g.journal_page==0 and press(KEY_2) and g.journal_page==1 and press(KEY_3) and g.journal_page==2,"all numbered controls")
	check(Log.leaves(s).is_empty() and not press(KEY_4) and g.journal_page==2,"no traces of unseen procedures")
	s["imprints"]={"notices":{"valve":2.13},"refund":{"released":3.6,"claimed":5.84}}
	check(press(KEY_4) and g.journal_page==3 and Log.leaves(s).size()==2,"only the witnessed sheet and released stub")
	check(click(Log.thumb(0)) and g.journal_leaf=="measure:print:valve","original two-glass diagram")
	await shot("source")
	check(press(KEY_PAGEDOWN) and g.journal_leaf=="measure:stub","page to the pink original")
	check(click(Log.thumb(0),MOUSE_BUTTON_WHEEL_DOWN) and g.journal_leaf=="measure:print:valve","wheel wraps between two records")
	Pad.active=true; Pad.cursor=true
	check(press(KEY_RIGHT) and g.journal_page==0 and click(Log.tab(3,true)) and g.journal_page==3,"compact shoulder circuit and touch target")
	s.imprints.notices.merge({"sounding":12.,"negative":15.,"refund":9.})
	s.imprints.merge({"payroll":5.,"headline":6.,"last_copy":7.})
	check(Log.leaves(s).size()==8 and click(Log.thumb(7)) and Log.leaves(s).has(g.journal_leaf),"second row is reachable, no speculative filing")
	s.imprints.notices.merge({"asbuilt":2.,"asbuilt_recall":19.})
	s.imprints["overprint"]=19.
	s["section_file"]={"choice":"sign","filed":18.}
	var prints=Log.leaves(s)
	check(prints.size()==10 and prints.has("measure:asbuilt") and prints.has("measure:asbuilt_recall") and click(Log.thumb(9)),"both prints and tenth original fit without a third row")
	s.imprints.notices["ring"]=21.
	s.imprints["ring"]={"closed":29.,"turns":1,"reply":27.}
	prints=Log.leaves(s)
	check(prints.size()==12 and prints.has("measure:patchlog") and prints.has("measure:print:ring") and click(Log.thumb(11)) and Log.thumb(11).end.y<=678.,"both rows of six fit on the shift desk")
	if prints.has("measure:asbuilt_recall"): click(Log.thumb(prints.keys().find("measure:asbuilt_recall")))
	await shot("carbons-pad")
	s.erase("section_file")
	check(press(KEY_3) and g.journal_page==2,"resume targets")
	Pad.active=false; Pad.cursor=false
	s.erase("imprints")
	check(click(Log.CLOSE) and not g.rules_visible,"close badge")
	check(pad.binding(JOY_BUTTON_RIGHT_SHOULDER)==KEY_B,"RB returns to the unified backpack binding")
	g.rules_visible=true
	check(press(pad.binding(JOY_BUTTON_B)) and not g.rules_visible,"B closes before pause")
	g.rules_visible=true
	g.train=true
	check(not Log.shown(g) and not press(KEY_2) and not click(Log.tab(1)) and pad.binding(JOY_BUTTON_RIGHT_SHOULDER)==KEY_B,"subway owns its ticket")
	g.train=false
	g.ui_block=true
	check(not press(KEY_ESCAPE) and not click(Log.CLOSE),"modal retains control")
	g.ui_block=false
	s.orders_required=2; s.orders_done=0
	for i in range(6): s.orders[i].active=i in [0,3]
	guide.refresh()
	press(KEY_2)
	check(Log.tickets(g).size()==2 and click(Log.ticket(1,2)) and guide.selected=="order_note_3","two-order layout preserves actual number")
	await shot("short")
	for job in s.orders: job.done=true
	s.orders_done=2
	check(click(Log.ticket(1,2)) and Log.tickets(g)[0].key.is_empty(),"no active controls after final seal")
	await shot("done")
	guide.entries.clear()
	guide.page=0
	press(KEY_3)
	check(press(KEY_PAGEDOWN) and guide.page==0,"zero targets no blank pages")
	await shot("empty")
	pad.free(); g.release()
	await process_frame
	print("SHIFT_LOG %d checks %d failures"%[checks,failures])
	quit(1 if failures else 0)
