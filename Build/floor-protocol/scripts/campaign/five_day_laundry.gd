extends RefCounted
const Space=preload("res://scripts/campaign/campaign_space.gd")
const Feedback=preload("res://scripts/campaign/five_day_story_feedback.gd")
const BINDINGS={"laundry_counter":"laundry_service","laundry_washer":"five_laundry_washer","laundry_dryer":"five_laundry_dryer","laundry_back":"five_laundry_back","laundry_exit":"five_laundry_exit"}
const BACK="service_Laundry_DoorsWood"
const FRONT="service_Laundry_Door"
const COUNTER_YAW=PI*.5
const REACTION_TURN=Vector2(.18,.70)
const REACTION_RELEASE=Vector2(6.0,6.55)
var _world: WeakRef
var w:
	get: return _world.get_ref() if _world else null
	set(value): _world=weakref(value)
var c
var panels={}
var original_admin: Node3D
var machine_label: Label3D
var hint_label: Label3D
var heard_voice=false
var tap_clock=0.0
var observed={}
var listened={}

func setup(world):
	w=world; c=w.c
	w.anchor("five_laundry_washer","4号洗衣机 · 票号核对",Space.point(c,"B04",Vector3(-45.84,.8,-73.72)),Space.point(c,"B04",Vector3(-45.84,.17,-74.65)))
	w.anchor("five_laundry_dryer","4号干衣机 · 社区帆布",Space.point(c,"B04",Vector3(-46.64,.8,-75.73)),Space.point(c,"B04",Vector3(-46.64,.17,-74.8)),"canvas")
	w.anchor("five_laundry_back","员工间 · 从公共区扣闩",Space.point(c,"B04",Vector3(-48.53,1.4,-73.62)),Space.point(c,"B04",Vector3(-47.65,.17,-73.62)))
	c.targets.five_laundry_back.set_meta("door_proxy",BACK)
	w.anchor("five_laundry_exit","洗衣房门外集合",Space.point(c,"B04",Vector3(-47.25,1.35,-67.3)),Space.point(c,"B04",Vector3(-47.25,.17,-66.5)),"door_wedge")
	original_admin=c.map.get_node("Buildings/Laundry/洗衣房店员")
	for pair in [["washer","Laundry_cover_009"],["dryer","Laundry_S_conver_02_003"]]:
		var mesh=c.map.get_node("Buildings/B04/"+pair[1]); var parent=mesh.get_parent(); var original=mesh.transform
		var bounds=parent.global_transform.affine_inverse()*mesh.global_transform*mesh.mesh.get_aabb()
		var hinge=Node3D.new(); hinge.name="FiveDayDrum_"+pair[0]; parent.add_child(hinge)
		hinge.position=Vector3(bounds.position.x,bounds.get_center().y,bounds.get_center().z)
		mesh.reparent(hinge,true); panels[pair[0]]={"mesh":mesh,"parent":parent,"transform":original,"hinge":hinge}
	machine_label=label("4号机",Space.point(c,"B04",Vector3(-46.64,1.37,-75.65)))
	hint_label=label("自助领取区",Space.point(c,"B04",Vector3(-45.35,1.55,-70.98)))
	heard_voice=c.public.five_day.get("world",{}).get("laundry",{}).get("voice",false)

func label(text: String,at: Vector3) -> Label3D:
	var node=Label3D.new(); node.font=load("res://assets/fonts/NotoSansCJKsc-Regular.otf"); node.text=text; node.font_size=30; node.pixel_size=.005; node.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	w.root.add_child(node); node.position=at; return node

func restore():
	for panel in panels.values():
		if is_instance_valid(panel.mesh) and is_instance_valid(panel.parent): panel.mesh.reparent(panel.parent,true); panel.mesh.transform=panel.transform
		if is_instance_valid(panel.hinge): panel.hinge.queue_free()
	panels={}
	if is_instance_valid(original_admin): original_admin.show()
	original_admin=null; machine_label=null; hint_label=null

func initialize(event: String):
	if event!="D2-02": return
	var f=c.model.data.five_day
	f.world["laundry"]={"ready_at":-1.0,"loaded_at":-1.0,"collected":false,"voice":false,"latched":false,"intruded":false,"called_at":-1.0,"echo_at":-1.0}
	observed.clear(); listened.clear()
	w.spawn_actor("laundry_admin",4,Space.point(c,"B04",Vector3(-45.27,.17,-70.98)),"counter")
	f.world.actors.laundry_admin.skin="cast/psx/Character_35_Female"
	w.set_door(BACK,false)

func room_inside(p: Vector3) -> bool:
	var point=Space.legacy(c,"B04",p-c.ORIGIN)
	return point.y<3 and point.x< -48.95 and point.x> -54.5 and point.z< -71.9 and point.z> -78.9

func guard(event: String,task: String,who: Dictionary) -> String:
	if event!="D2-02": return ""
	var f=c.model.data.five_day; var state=f.world.laundry
	if task=="cloth" and (float(state.ready_at)<0 or float(c.model.data.total_time)<float(state.ready_at)): return "4号机器仍在运行，请在公共区等停机提示。"
	if task=="admin" and (not state.voice or not seeing_admin(int(who.id))): return "看看柜台旁的管理员。"
	if task=="voice" and (float(state.get("echo_at",-1))<0 or not listening(int(who.id)) or float(listened.get(str(c.member_tokens.get(int(who.id),"")),0))<7): return "" if f.done.has("voice") else "门后的声音仍在继续。"
	if task=="latch" and c.game.players.values().any(func(p): return room_inside(p.global_position)): return "还有队员在员工间内，先退回公共区再扣闩。"
	if task=="wedge":
		var pivot=c.door_pivot(BACK)
		if is_instance_valid(pivot) and absf(pivot.rotation.y)>.06: return "先等员工间门合实；移开门扇旁的阻挡物。"
		if f.world.actors.laundry_admin.phase!="outside": return "管理员正在沿公共通道走向门口。"
	return ""

func effect(event: String,task: String,_who: Dictionary):
	if event!="D2-02": return
	var f=c.model.data.five_day; var state=f.world.laundry
	match task:
		"ticket": w.set_door(FRONT,true)
		"load": state.loaded_at=float(c.model.data.total_time); state.ready_at=float(c.model.data.total_time)+8
		"cloth": state.collected=true
		"voice": state.voice=true
		"latch":
			state.latched=true; w.set_door(BACK,false); w.set_door(FRONT,true)
			f.world.actors.laundry_admin.phase="exit"
		"wedge": w.set_door(FRONT,false)

func door_intercept(id: int,key: String) -> bool:
	if key!=BACK or not c.model.data.five_day.world.get("laundry",{}).get("latched",false): return false
	c.send_message(id,"员工间门闩已经扣紧。请从前门退出。"); return true

func owns_actor(key: String) -> bool: return key in ["laundry_admin","laundry_shadow"]

func counter_yaw(body: Node3D) -> float:
	# Use the same saved story clock as the first call, independent of each
	# listener's subtitle queue. World movement already replicates state.yaw.
	var f: Dictionary=c.model.data.five_day
	if f.event!="D2-02": return COUNTER_YAW
	var called_at=float(f.world.get("laundry",{}).get("called_at",-1.0))
	if called_at<0.0: return COUNTER_YAW
	var elapsed=float(c.model.data.total_time)-called_at
	if elapsed<=REACTION_TURN.x or elapsed>=REACTION_RELEASE.y: return COUNTER_YAW
	var door=w.station_target("laundry_back")
	if not is_instance_valid(door): return COUNTER_YAW
	var toward: Vector3=door.global_position-body.global_position
	var turn=smoothstep(REACTION_TURN.x,REACTION_TURN.y,elapsed)*(1.0-smoothstep(REACTION_RELEASE.x,REACTION_RELEASE.y,elapsed))
	return lerp_angle(COUNTER_YAW,atan2(toward.x,toward.z),turn)

func move(key: String,body: CharacterBody3D,state: Dictionary,delta: float):
	if key=="laundry_admin":
		if state.phase=="counter": body.moving=false; body.rotation.y=counter_yaw(body)
		elif state.phase=="exit":
			body.travel_speed=1.4
			var goal=c.ORIGIN+Space.point(c,"B04",Vector3(-47.25,.17,-67.25))
			# Cross the short open front threshold outside the baked room island.
			if Space.active(c): body.move_direct(goal,delta)
			else: body.travel(c,goal,delta)
			if body.position.distance_to(Space.point(c,"B04",Vector3(-47.25,.17,-67.25)))<.45: state.phase="outside"
		elif state.phase=="outside": body.moving=false
	else:
		var target: Node3D=null
		for p in c.game.players.values():
			if room_inside(p.global_position) and body.pursuit.exposed(p): target=p; break
		if not is_instance_valid(target): body.moving=false; return
		var destination=target.global_position; destination.x=minf(destination.x,c.ORIGIN.x+Space.point(c,"B04",Vector3(-49,0,0)).x)
		body.travel_speed=2.8; body.travel(c,destination,delta)
		body.pursuit.present_target(c,body,target,1.4)

func listening(id: int) -> bool:
	var p=c.game.players.get(id); var door=w.station_target("laundry_back")
	return is_instance_valid(p) and is_instance_valid(door) and not p.downed and not p.hidden and not p.traversing and p.global_position.distance_to(door.global_position)<=18

func seeing_admin(id: int) -> bool:
	var p=c.game.players.get(id); var actor=w.actors.get("laundry_admin")
	if not listening(id) or not is_instance_valid(actor) or p.get("focus_blocked")==true or (p.local and c.game.ui_block): return false
	var eye=p.global_position+Vector3.UP*1.5; var face=actor.global_position+Vector3.UP*1.5
	var direction=face-eye
	if direction.length_squared()<.01: return true
	var forward=Vector3(0,0,-1).rotated(Vector3.RIGHT,p.pitch).rotated(Vector3.UP,p.yaw)
	return forward.dot(direction.normalized())>.94 and c.game.clear_line(eye,face)

func ambient(task: String):
	Feedback.record(c.model,"D2-02",task,"",{"id":0},"five_laundry_back")
	w.commit()

func tick(delta: float):
	var f=c.model.data.five_day
	if f.event!="D2-02" or not f.world.has("laundry"): return
	var state=f.world.laundry; var now=float(c.model.data.total_time)
	if float(state.ready_at)>=0 and now>=float(state.ready_at) and not state.latched:
		if float(state.get("called_at",-1))<0:
			state["called_at"]=now; state.voice=true; ambient("machine_stop")
		# Keep the repeat available for a player returning to the public room.
		if not f.done.has("voice") and now-float(state.called_at)>=13 and c.game.players.keys().any(func(id): return listening(int(id))):
			if float(state.get("echo_at",-1))<0 or now-float(state.echo_at)>=18:
				state["echo_at"]=now; listened.clear(); ambient("echo")
		for id in c.game.players:
			var token=str(c.member_tokens.get(id,""))
			if token.is_empty(): continue
			if seeing_admin(int(id)): observed[token]=float(observed.get(token,0))+minf(delta,.25)
			else: observed.erase(token)
			if float(state.get("echo_at",-1))>=0 and listening(int(id)): listened[token]=float(listened.get(token,0))+minf(delta,.25)
			else: listened.erase(token)
			var task="admin" if float(observed.get(token,0))>=.8 and w.Rules.available(c.model.data,w.Rules.find_task(c.model.data,"admin")) else "voice" if float(listened.get(token,0))>=7 and w.Rules.available(c.model.data,w.Rules.find_task(c.model.data,"voice")) else ""
			if not task.is_empty():
				w.finish_task("D2-02",task,{"id":int(id),"online":c.game.players.keys(),"station":"laundry_counter" if task=="admin" else "laundry_back","token":token,"all_here":false})
				break
	if state.voice and not state.latched and not state.intruded and c.game.players.values().any(func(p): return room_inside(p.global_position)):
		state.intruded=true
		w.spawn_actor("laundry_shadow",1,Space.point(c,"B04",Vector3(-51,.17,-74.6)),"threat")
		c.model.fact("five_laundry_escape","员工间门后","听见熟悉声音后进入后区，门后的东西迎面逼近。公共区与前门仍可退回，领取物品保留。")

func visuals(delta: float):
	if not is_instance_valid(machine_label): return
	var f=c.public.five_day; var state=f.world.get("laundry",{})
	if is_instance_valid(original_admin): original_admin.visible=not f.world.actors.has("laundry_admin")
	machine_label.visible=not state.is_empty(); hint_label.visible=not state.is_empty()
	if state.is_empty(): return
	var remaining=maxf(0,float(state.ready_at)-float(c.public.total_time))
	machine_label.text="4号机 · 帆布已取走" if state.collected else "4号机 · 运转中" if remaining>0 else "4号机 · 已停机" if float(state.ready_at)>0 else "4号机"
	for key in panels:
		var opened=state.collected if key=="dryer" else float(state.loaded_at)>=0 and float(c.public.total_time)-float(state.loaded_at)<1
		var hinge=panels[key].hinge; hinge.rotation.y=move_toward(hinge.rotation.y,PI*.45 if opened else 0,delta*2)
	if state.voice and not heard_voice: c.game.sound.spatial("door",w.station_target("laundry_back").global_position,-30)
	heard_voice=state.voice
	if state.latched and f.event=="D2-02":
		tap_clock+=delta
		if tap_clock>3: tap_clock=0; c.game.sound.spatial("locker_tap",w.station_target("laundry_back").global_position-Vector3.UP*.9,-28)

func dialogue(task: String) -> String:
	match task:
		"ticket": return "管理员：票给你，4号。外套放自助机，帆布就在旁边干衣机里。\n取衣票写明：4号自助机，无员工间领取流程。"
		"load": return "玩家：帆布我等机器停了再取。\n4号机器开始最后一段运转。"
		"cloth": return "机器停转。你从指定干衣机取回社区帆布；票号与机号相符。"
		"admin": return "管理员一直在你看得见的柜台旁整理零钱。门后突然传来同样的声音：洗好了，进来拿吧。\n管理员抬头：谁在里面？"
		"voice": return "员工间内：你的衣服在这儿，进来拿。\n片刻后，它原样复述：帆布我等机器停了再取。"
		"latch": return "员工间门闩扣紧。敲击声从肩高的位置移到了贴近地面的位置。"
		"wedge": return "管理员把门楔交给你：听见声音，也先看看人在哪儿。\n帆布和门楔已带出。屋内传来一声拖动。"
	return ""
