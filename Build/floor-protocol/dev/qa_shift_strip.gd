extends SceneTree
## A 2D fixture and a real projection camera. No map, session, Input events
## or mouse capture. Set FLOOR_PROTOCOL_QA_DIR for the optional frame review.
const Strip=preload("res://scripts/shift_strip.gd")
const Pad=preload("res://scripts/pad_caps.gd")
const Pass=preload("res://scripts/boarding_pass.gd")
const LONG="封闭翼区 · 泵房泄压阀 · 排出滞留气体与冷却回路复检"
const MAIN={"key":"supply_2","label":"保险丝 · 备用配电室","pos":Vector3(3,1,-26)}
const SIDE={"key":"facility_dense","label":"密集库 · 核对封存目录","pos":Vector3(5,1,-12),"optional":true}
var view=SubViewport.new()
var canvas=Control.new()
var camera=Camera3D.new()
var p={"peer_id":7,"position":Vector3.ZERO,"camera":camera,"yaw":0.,"role":1,"monitor":false,"badge":false,"downed":false,"battery":76.2,"exposure":0.,"hold_key":"","detector":false,"emf_until":0.,"flashlight":true,
	"hidden":false,"traversing":false,"lift_riding":false,"revive_target":0,
	"inventory":{"equipped":"flashlight","NAMES":{"flashlight":"手电筒","battery":"备用电池","tool":"职业工具","lure":"诱饵录音机","fuse":"保险丝","case":"出楼档案","detector":"EMF 感应仪"}},
	"supplies":{"battery":2,"aid":0,"lure":1,"tool":1,"terminal":1,"flashlight":1,"badge":1},"tool_charges":1}
var state={"remaining":887.4,"elapsed":4.,"team_fuses":1,"power_done":false,"containers":{"supply_2":{"items":{"fuse":1}}}}
var game={"local_player":p,"state":state,"world":{"targets":{"supply_2":{},"facility_dense":{},"rescue":{}}},"ui_block":false}
var entries=[MAIN,SIDE]
var job=MAIN
var route_at=1.
var waypoint=Vector3(-2.6,1.25,-8)
var routed=true
var rules_visible=false
var modal=""
var backpack={"visible":false,"pack":preload("res://scripts/facility_pack.gd").new()}
var draws=0
var checks=0
var failed=0
var aim=""
var light=false

func _initialize(): run.call_deferred()
func current() -> Dictionary: return job
func walking_distance(row: Dictionary) -> int:
	if routed and route_at>0.: return 54
	return roundi(p.position.distance_to(row.pos)) if Strip.Levels.number(row.pos)==Strip.Levels.number(p.position) else -1
func blocked() -> bool: return false
func gameplay() -> bool: return true

func check(ok: bool,label: String):
	checks+=1
	if not ok:
		failed+=1
		push_error(label)

func paint():
	# Alternating backgrounds stress both an unlit hall and a bright room.
	canvas.draw_rect(Rect2(0,0,1440,900),Color("b7b8a2") if light else Color("162424"))
	canvas.draw_rect(Rect2(516,224,408,380),Color("96987f") if light else Color("292d26"))
	canvas.draw_circle(Vector2(720,450),1.4,Color.WHITE)
	Strip.draw(self,"核验访客 · 1 / 2",aim)
	draws+=1

func sample(tag: String):
	var before=draws
	canvas.queue_redraw()
	await process_frame
	await process_frame
	check(draws>before,"paint "+tag)
	var dir=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if DisplayServer.get_name()=="headless" or dir.is_empty(): return
	view.render_target_update_mode=SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	check(view.get_texture().get_image().save_webp(dir.path_join("shift-"+tag+".webp"),true,.96)==OK,"frame "+tag)

func run():
	p.game={"state":state}
	check(Strip.Brief.for_job(MAIN,state)[0]=="恢复供电","a fuse pickup explains the power objective")
	var panel={"key":"power"}
	var arrival={"campaign_mode":true,"elapsed":8.,"intake_arrival":{"trip_at":9.}}
	var rack={"key":"supply_2","cue":{"fuses":true}}
	check("两枚" in Strip.Brief.for_job(panel,state)[1] and "联锁" not in Strip.Brief.for_job(rack,arrival)[1],"neither independent duty nor a scheduled trip is a lift failure")
	arrival.elapsed=10.
	check("联锁跳脱" in Strip.Brief.for_job(rack,arrival)[1] and "备用电" in Strip.Brief.for_job(panel,arrival)[1],"the lower landing explains the reserve circuit")
	var claim=Strip.Brief.for_job({"key":"supply_campaign"},arrival)[1]
	check("B-07" in claim and "清单" in claim,"the tracked cabinet matches the intake receipt")
	arrival.fuses_inserted=1
	check("还差一枚" in Strip.Brief.for_job(panel,arrival)[1],"installation progress takes over from the incident")
	check("还差一枚" in Strip.Brief.for_job(panel,{"fuses_inserted":1})[1],"one socket left")
	check("装好了" in Strip.Brief.for_job(panel,{"fuses_installed":true})[1],"switch to calibration after fitting both fuses")
	var desk={"key":"reception"}
	var visit={"double_entry":{},"visitor_index":0}
	check("又出现" not in Strip.Brief.for_job(desk,visit)[1],"no second visitor spoiler")
	visit.visitor_index=1
	check("又出现" in Strip.Brief.for_job(desk,visit)[1],"explain why the same desk needs a second check")
	var pump={"power_done":true,"facility_done":{}}
	check("进水没关" in Strip.Brief.for_job({"key":"facility_inlet"},pump)[1],"isolate the pump before relieving pressure")
	pump.facility_done.facility_inlet=true
	check("还有压力" in Strip.Brief.for_job({"key":"facility_outlet"},pump)[1],"explain the outlet after closing the inlet")
	var train={"stage":"docked","inspected":{},"facts":{"red_lights":true}}
	check(not Pass.mismatch(train) and "红" not in Pass.brief(train,"metro_lights")[1],"never reveal an uninspected train")
	train.inspected.metro_lights=true
	check(Pass.mismatch(train) and "红" in Pass.brief(train,"metro_skip")[1],"name the observed mismatch when changing trains")
	view.size=Vector2i(1440,900)
	view.disable_3d=true
	root.add_child(view)
	view.add_child(camera)
	camera.position=Vector3(0,1.6,0)
	game.guidance=self
	game.pointer=self
	canvas.size=Vector2(view.size)
	view.add_child(canvas)
	canvas.draw.connect(paint)
	await process_frame
	var middle=Vector3(0,1.6,-10)
	check(Strip.projection(camera,middle,Vector2.ONE)==Vector2.INF,"clear the crosshair")
	check(Strip.projection(camera,camera.project_position(Vector2(530,528),10.),Vector2.ONE)==Vector2.INF,"clear interaction panel")
	check(Strip.projection(camera,Vector3(0,1,5),Vector2.ONE)==Vector2.INF,"behind camera")
	check(Strip.projection(camera,Vector3(90,1,-4),Vector2.ONE)==Vector2.INF,"outside frustum")
	var point=Strip.projection(camera,waypoint,Vector2.ONE,false)
	check(point!=Vector2.INF and point.x<650,"visible left turn")
	check(Strip.projection(camera,waypoint,Vector2.ONE,true)==Vector2.INF,"pin yields to nearby prompt")
	check(Strip.button("B")=="" and Strip.button("G")=="","keyboard caps")
	check(Strip.SLOT_KEYS=={"aid":"H","lure":"X"},"only aid and lure have dedicated shortcuts")
	check(Strip.drop_target("case",false)=="" and Strip.drop_target("none",false)=="","no stale prompt after handoff")
	check(Strip.drop_target("case",true)=="case" and Strip.drop_target("none",true)=="case","G drops the held case or the empty-hand fallback")
	check(Strip.drop_target("tool",true)=="tool" and Strip.drop_target("battery",true)=="battery","the item in hand always comes first")
	check(Strip.shortcut(p,"aid",true)=="" and Strip.shortcut(p,"lure",true)=="X","only actionable supplies have shortcut caps")
	check(Strip.shortcut(p,"lure",false)=="","no use key when the field is blocked")
	await sample("departure")
	job=MAIN.duplicate()
	job.pos=Vector3(0,Strip.Levels.datum(3),0)
	route_at=0.
	await sample("different-floor-pending")
	route_at=1.
	await sample("different-floor-walking")
	job=MAIN
	p.supplies.aid=2; p.battery=100.; p.inventory.equipped="battery"; state.noise_at=7.
	check(Strip.shortcut(p,"aid",true)=="" and Strip.shortcut(p,"lure",true)=="","stable identity and armed radio leave counts, not hotkeys")
	check(Strip.ShiftUse.verb(p,"battery")=="" and Strip.drop_target(p.inventory.equipped,false)=="battery","keep G when a charged terminal hides primary use")
	await sample("reserved")
	state.noise_at=0.
	Pad.active=true
	check(Strip.button("B")=="RB" and Strip.button("G")=="十字→" and Strip.button("R")=="十字↑","backpack, ground drop and shift log")
	check(Strip.button("H")=="View·H" and Strip.button("X")=="View·X","remote aid and lure still available")
	check(Strip.button("[")=="View·[" and Strip.button("LMB")=="LT","track and use")
	job=SIDE
	state.power_done=true
	route_at=0.
	state.elapsed=127.
	state.remaining=35.1
	state.case_carrier=7
	p.battery=3.5
	p.exposure=65.
	p.inventory.equipped="lure"
	p.role=2
	check(Strip.shortcut(p,"aid",true)=="H" and Strip.shortcut(p,"lure",true)=="X","both remote caps return with active uses")
	light=true
	await sample("low-pad")
	p.inventory.equipped="tool"
	await sample("role-pad")
	p.inventory.equipped="case"
	await sample("case-pad")
	p.inventory.equipped="battery"
	check(Strip.Ink.BODY.get_string_size(Strip.ShiftUse.verb(p,"battery"),HORIZONTAL_ALIGNMENT_LEFT,-1,15).x<=54,"primary label clears the wheel cue")
	await sample("battery-pad")
	check(Strip.fit(LONG,256,19).ends_with("…") and Strip.Ink.BODY.get_string_size(Strip.fit(LONG,256,19),HORIZONTAL_ALIGNMENT_LEFT,-1,19).x<=256,"long assignment stays inside bezel")
	check(Strip.fit(SIDE.label,256,19)==SIDE.label,"ordinary title remains whole")
	job=SIDE.duplicate()
	job.label=LONG
	job.pos=middle
	p.inventory.equipped="fuse"
	p.inventory.NAMES.fuse=LONG
	p.exposure=20.
	await sample("overlap")
	Pad.active=false
	view.size=Vector2i(1280,720)
	canvas.scale=Vector2(view.size)/canvas.size
	routed=false
	job={"key":"rescue","label":"紧急 · 解救收容同事","pos":Vector3(5,1.6,-8)}
	state.case_carrier=0
	p.inventory.equipped="case"
	light=false
	await sample("rescue")
	var projected=Strip.projection(camera,waypoint,canvas.scale,false)
	check(projected!=Vector2.INF and (projected*canvas.scale).distance_to(camera.unproject_position(waypoint))<1.,"scaled marker matches world point")
	aim="rescue"
	await sample("aim")
	job={}
	await sample("fallback")
	rules_visible=true
	await sample("covered")
	print("SHIFT_STRIP checks=",checks," failures=",failed)
	quit(1 if failed else 0)
