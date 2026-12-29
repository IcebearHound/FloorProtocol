extends SceneTree
const Guide=preload("res://scripts/campaign/safe07_field_guide.gd")
const Rules=preload("res://scripts/campaign/five_day_rules.gd")
const State=preload("res://scripts/campaign/campaign_state.gd")
const PhoneCamera=preload("res://scripts/campaign/phone_camera.gd")
const Player=preload("res://scripts/player.gd")
var errors=[]
var count=0
func check(value: bool,label: String):
	count+=1
	if not value: errors.append(label); push_error(label)
func _initialize(): call_deferred("run")

func run():
	var model=State.new(); model.begin(17)
	for spec in [
		["D1-02",["sms","parcel","pressure"],"invitation"],["D1-03",["ask"],"door"],
		["D2-01",["ask","label","station"],"courier"],["D3-01",["ask","hospital"],"donation"],
		["D4-01",["ask","callback","camera"],"visitors"],["D5-05",["wire","archive","radio"],"broadcast_choice"],
		["D5-07",["surface","light","kit","dress","record"],"power_priority"]
	]:
		Rules.enter(model,spec[0])
		var view=model.public_view()
		for id in spec[1]: view.five_day.done[id]=true
		var before=view.duplicate(true)
		check(Rules.objective(view)==Rules.DECISIONS[spec[2]],"one neutral instruction: "+spec[0])
		check(Rules.tasks(view).filter(func(t): return t.get("group","")==spec[2]).size()>=1 and view==before,"choice projection cannot commit or remove an option: "+spec[0])
	Rules.enter(model,"D1-01")
	var repair=model.public_view()
	for id in ["wifi_check","data_pack","repair_sms","ask","slip","callback","admit"]: repair.five_day.done[id]=true
	repair.five_day.world={"repair_tool":{"mode":"cabinet","holder":0}}
	repair.flags.cabinets={"cabinet_housea_side":{"open":false}}
	check(Rules.objective(repair,1).contains("打开弱电柜"),"open the door for the technician")
	repair.flags.cabinets.cabinet_housea_side.open=true
	for previous in ["cabinet","held","packed"]:
		repair.five_day.world.repair_tool={"mode":previous,"holder":2 if previous=="held" else 0}
		preload("res://scripts/campaign/five_day_repair_tool.gd").recover(repair)
		check(repair.five_day.world.repair_tool.mode=="packed" and repair.five_day.world.repair_tool.holder==0,"migrate pliers from "+previous)
		check(Rules.objective(repair,1).contains("背包") and Rules.objective(repair,1)==Rules.objective(repair,2),"any resident can lend personal pliers")
	repair.five_day.world.repair_tool.mode="repairing"
	check(Rules.objective(repair,1).contains("正在换接头"),"handoff is not requested during actual work")
	repair.flags.cabinets.cabinet_housea_side.open=false
	check(Rules.objective(repair,1).contains("继续维修"),"closed cabinet explains how to resume")
	repair.five_day.done.pliers=true
	check(Rules.objective(repair,1).contains("Wi-Fi"),"next check replaces repair status")
	var view={"stage":"intake","flags":{"register":false,"medical":false,"meal":false},"safe07":{"live":{},"activities":{}}}
	var receipt=Guide.brief({"stage":"intake","five_day":{"history":["E-02"]}},"register")[1]
	check(receipt.contains("B-07") and receipt.contains("副联"),"retain the luggage destination if the resident skips the train film")
	for bed in 8:
		var id=bed+1
		var row={"bed":bed,"register":false,"medical":false,"meal_taken":false,"meal":false,"ready":false}
		view.safe07.live[str(id)]=row
		for pair in [["register","register"],["medical","medical"],["meal_taken","meal"],["meal","safe_meal_table"]]:
			check(Guide.step(view,id,false).key==pair[1],"personal next desk %d: %s"%[id,pair[1]])
			row[pair[0]]=true
		var door="safe_room_left" if bed in [0,1,4,5] else "safe_room_right"
		view.flags[door+"_open"]=true
		check(Guide.step(view,id,false).key==door,"find own room %d"%id)
		check(Guide.step(view,id,true).text.contains("从里面"),"close from inside %d"%id)
		view.flags[door+"_open"]=false
		check(Guide.step(view,id,true).key==Guide.Intake.BED_KEYS[bed],"assigned bed %d"%id)
		row.ready=true
		check(Guide.step(view,id,true).key.is_empty(),"settled peer isn't sent back to a desk %d"%id)
	check(Guide.step(view,25,false).key.is_empty(),"unassigned peer cannot inherit host's task")
	var ride={"arrived":true,"card_return":{"returned":true,"token":"A"},
		"medical":{"token":"A","treated":true,"part":"前臂","time":33}}
	view.five_day={"items":{"medical_record":true},"injury":{"token":"A"},"world":{"evacuation":ride}}
	check(Guide.brief(view,"medical","A")[1].contains("还给你"),"the patient's card came back on the train")
	check(not Guide.brief(view,"medical","B")[1].contains("被咬"),"a teammate gets a routine check, not the patient's story")
	ride.card_return.returned=false
	check(Guide.brief(view,"medical","A")[0]=="接受入区体检","old arrival without a returned card stays a routine check")
	view.stage="safe_night"; view.sleep_scene={"safe07_points":{}}
	check(Guide.step(view,1,false).key.is_empty(),"sleep camera has no waypoint")
	view.stage="morning"; view.evidence={}
	check(Guide.step(view,1,false).key=="meal","breakfast before reading")
	view.evidence.morning_log={}
	check(Guide.step(view,1,false).key=="meal","reverse order leaves breakfast available")
	view.evidence={"morning_list":{}}
	check(Guide.step(view,1,false).key=="morning_log","list recorded; send to medical log")
	view.evidence.morning_log={}
	check(Guide.step(view,1,false).key=="alarm","both records present before reporting")
	look_test()
	await decision_test()
	print("FIELD_GUIDANCE ",count," checks; failures=",errors)
	quit(0 if errors.is_empty() else 1)

class Pointer:
	var engaged=true
	func input(_event): return false
	func gameplay(): return engaged

class LookGame extends Node:
	var local_player
	var pointer=Pointer.new()
	var sensitivity=.002
	var invert_y=false
	var campaign

class TaskPeer extends Node3D:
	var peer_id=1

class MapProbe extends "res://scripts/campaign/phone_ui.gd":
	var opened=""
	func open(page: String,_sound: bool=true): opened=page

func decision_test():
	var chapter=preload("res://scripts/campaign/chapter_director.gd").new()
	var shell=LookGame.new(); root.add_child(shell); chapter.game=shell
	shell.local_player=TaskPeer.new(); shell.add_child(shell.local_player)
	var handset=MapProbe.new(); var apps=handset.apps; apps.phone=handset; apps.c=chapter
	chapter.five_day.c=chapter; chapter.model.begin(18)
	for e in ["D3-01","D1-02","D1-03"]:
		chapter.panel_body=VBoxContainer.new(); chapter.panel_body.position=Vector2(110,60); chapter.panel_body.size.x=600; root.add_child(chapter.panel_body)
		chapter.panel_body.theme=apps.Glass.create(load("res://assets/fonts/NotoSansCJKsc-Regular.otf"))
		Rules.enter(chapter.model,e); chapter.public=chapter.model.public_view()
		for id in {"D1-02":["sms","parcel","question","private_call","threshold"],"D1-03":["ask"],"D3-01":["ask","hospital"]}[e]: chapter.public.five_day.done[id]=true
		var snapshot=chapter.public.duplicate(true)
		chapter.five_day.phone.render(apps,"tasks")
		check(chapter.panel_body.get_child(1).text=="第 %d 天 · 行动记录"%int(chapter.public.day),"calendar day matches the HUD without decimal digits: "+e)
		var groups=chapter.panel_body.find_children("Decision_*","VBoxContainer",true,false)
		check(groups.size()==1,"only one card for "+e)
		if groups.size()==1:
			var card=groups[0]
			var buttons=card.find_children("*","Button",true,false)
			var tasks=Rules.tasks(chapter.public).filter(func(t):return t.has("group"))
			var titles=card.find_children("*","Label",true,false).map(func(l):return l.text)
			var preview=" ".join(titles)
			var captions={"excuse":"借口离开","accuse":"当面质问","speaker":"电话外放","enter":"进屋","retreat":"退开","donate":"交出帆布","decline":"留下帆布自用","open":"开门","refuse":"留着门锁"}
			check(not tasks.is_empty() and tasks.all(func(t):return preview.contains(captions[t.id])),"all currently available responses shown: "+e)
			check(buttons.size()==(2 if e=="D1-02" else 1),"one navigation link per location: "+e)
			if e=="D1-02":
				check(preview.contains("跨进去，还是往后退？") and not buttons.is_empty() and buttons[0].text.contains("101"),"after seeing the overturned cup, lead with the threshold even without a local avatar")
				var partner=chapter.public.duplicate(true)
				partner.five_day.world={"invitation":{"observer":2}}
				check(Rules.task_instruction(partner,{},1)=="在 101 门外接应同伴" and Rules.task_instruction(partner,{},2)=="跨进去，还是往后退？","only the witness receives the doorstep decision")
			for b in buttons:
				b.pressed.emit()
				var expected=tasks[0].station if e!="D1-02" else "aunt_threshold" if b.text.contains("101") else "aunt_junction"
				check(handset.opened=="map" and chapter.handbook.tracked_event==e and chapter.handbook.tracked_place==chapter.five_day.physical_key(expected) and chapter.public==snapshot,"navigation does not choose a response: "+e+"/"+b.text)
		if e=="D3-01" and DisplayServer.get_name()!="headless" and not OS.get_environment("FLOOR_GUIDE_QA").is_empty():
			await process_frame; await process_frame; RenderingServer.force_draw(false)
			root.get_texture().get_image().save_png(OS.get_environment("FLOOR_GUIDE_QA").path_join("decision-card.png"))
		chapter.panel_body.free()
	apps.phone=null; chapter.free(); shell.free()

func look_test():
	if not InputMap.has_action("fullscreen"): InputMap.add_action("fullscreen")
	var p=Player.new(); var game=LookGame.new(); game.local_player=p
	# Player.game is the real owner's reference; this test only exercises input,
	# not a live camera, character controller or display latency.
	p.game=game
	var cam=PhoneCamera.new(); cam.phone={"c":{"game":game}}; cam.live=true
	var motion=InputEventMouseMotion.new(); motion.screen_relative=Vector2(60,-30)
	for scale_factor in [.5,1.0,1.5]:
		motion.relative=motion.screen_relative*scale_factor
		p.yaw=0; p.pitch=0
		check(cam.input(motion) and is_equal_approx(p.yaw,-.12) and is_equal_approx(p.pitch,.06),"phone view uses unscaled aim at %s"%scale_factor)
	game.invert_y=true
	p.pitch=0; p.yaw=0
	check(cam.input(motion) and is_equal_approx(p.yaw,-.12) and is_equal_approx(p.pitch,-.06),"inverting the phone's Y axis leaves horizontal aim and speed alone")
	p.hidden=true; p.hide_cabinet={"key":"test"}; p.hide_look=Vector2.ZERO
	cam.input(motion); check(p.hide_look.is_equal_approx(Vector2(-.12,-.06)),"cabinet inherits the same Y axis")
	game.invert_y=false; p.hide_look=Vector2.ZERO
	cam.input(motion); check(p.hide_look.is_equal_approx(Vector2(-.12,.06)),"cabinet look uses same sensitivity")
	game.pointer.engaged=false; cam.input(motion)
	check(p.hide_look.is_equal_approx(Vector2(-.12,.06)),"released pointer does not turn view")
	cam.free(); p.free(); game.free()
