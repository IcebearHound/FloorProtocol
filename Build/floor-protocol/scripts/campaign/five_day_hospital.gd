extends RefCounted
const Space=preload("res://scripts/campaign/campaign_space.gd")
const BINDINGS={"linen_drop":"five_linen_drop"}
var _world: WeakRef
var w:
	get: return _world.get_ref() if _world else null
	set(value): _world=weakref(value)
var c
var carrier: Node3D
var echo=preload("res://scripts/campaign/porch_echo.gd").new()
const Carrier=preload("res://scripts/campaign/linen_carrier.gd")

func setup(world):
	w=world; c=w.c
	var at=c.Layout.home_point(c,"Visitor")-c.ORIGIN
	carrier=Carrier.new(); w.root.add_child(carrier); carrier.build(at)
	w.anchor("five_linen_drop","门外的收布箱",at+Carrier.BOTTOM+Vector3.UP*.195,at+Vector3(.105,0,.295))
	var target=c.targets.five_linen_drop
	target.get_child(0).shape.size=Vector3(.49,.36,.401)
	target.collision_layer=0

func restore():
	echo.reset()
	carrier=null

func initialize(event: String):
	if event!="D3-01": return
	echo.reset()
	var at=c.Layout.home_point(c,"Visitor")-c.ORIGIN+Vector3(0,0,4)
	w.spawn_actor("hospital_logistics",2,at,"arriving")
	var f=c.model.data.five_day
	f.world.actors.hospital_logistics.skin="cast/psx/Character_25_Doctor"
	f.world.actors.hospital_logistics["front_path"]=false
	f.world["hospital_visit"]={"verified":false,"placed":false,"collected":false,"donated":false}

func guard(event: String,task: String,_who: Dictionary) -> String:
	if event!="D3-01": return ""
	var f=c.model.data.five_day; var state=f.world.actors.hospital_logistics
	if task=="ask" and state.phase!="waiting": return "脚步声还在往这边来。"
	if task=="donate" and not f.items.get("cloth",false): return "手头没有干净帆布。可以隔门婉拒，之后再帮医院送物资。"
	if task=="place":
		if state.phase!="backed_off": return "等他放下箱子，退到台阶外。"
		if not c.model.flag("home_door_open"): return "开门，把帆布放进箱子。"
	if task=="close":
		if c.model.flag("home_door_open"): return "先回屋关好前门。"
		if c.game.players.values().any(func(p): return not c.residential_space.inside_home(c,p.global_position)): return "等出门交接的队员回到屋里，再确认关门。"
	return ""

func effect(event: String,task: String,_who: Dictionary):
	if event!="D3-01": return
	var f=c.model.data.five_day; var state=f.world.actors.hospital_logistics; var s=f.world.hospital_visit
	match task:
		"hospital": s.verified=true
		"donate":
			s.donated=true; s["put_at"]=float(c.model.data.total_time)
			state.phase="backing_off"
		"place":
			s.placed=true; s["packed_at"]=float(c.model.data.total_time)
		"close": state.phase="collecting"
		"decline": state.phase="leaving"

func door_intercept(id: int,key: String) -> bool:
	if key!="home_door" or c.model.flag("home_door_open") or c.model.data.five_day.event!="D3-01": return false
	if not c.model.data.five_day.world.hospital_visit.verified:
		c.send_message(id,"先隔门问问，再打医院总机核对。"); return true
	return false

func owns_actor(key: String) -> bool: return key=="hospital_logistics"

func move(_key: String,body: CharacterBody3D,state: Dictionary,delta: float):
	var visitor=c.Layout.home_point(c,"Visitor"); body.travel_speed=1.2; body.moving=false
	var now=float(c.model.data.total_time)
	var s=c.model.data.five_day.world.hospital_visit
	match str(state.phase):
		"arriving":
			if not state.front_path:
				body.travel(c,visitor+Vector3(0,0,3),delta)
				if body.near(visitor+Vector3(0,0,3),.5): state.front_path=true
			else:
				body.move_direct(visitor,delta)
				if body.near(visitor,.4): state.phase="waiting"; c.game.sound.spatial("door",body.global_position,-25)
		"backing_off":
			body.rotation.y=PI
			if now-float(s.get("put_at",-10.))<Carrier.LOWER: return
			body.move_direct(visitor+Vector3(0,0,3),delta)
			body.rotation.y=PI
			if body.near(visitor+Vector3(0,0,3),.4): state.phase="backed_off"
		"backed_off": body.rotation.y=PI
		"collecting":
			var beside=visitor+Carrier.BOTTOM+Vector3(0,0,.47)
			if not s.has("lift_at"):
				body.move_direct(beside,delta)
				if body.near(beside,.095):
					body.rotation.y=PI; s["lift_at"]=now; body.play_action("interact",1)
			elif now-float(s.lift_at)>=Carrier.LIFT:
				s.collected=true; state.phase="leaving"
		"leaving":
			var goal=c.ORIGIN+Space.point(c,"A02",Vector3(-22,.2,-13))
			body.travel(c,goal,delta)
			if body.near(goal,.5): state.phase="left"

func visuals(delta: float):
	if not is_instance_valid(carrier): return
	var f=c.public.five_day
	var visit=f.world.get("hospital_visit",{})
	var state=f.world.actors.get("hospital_logistics",{})
	var can_place=f.event=="D3-01" and state.get("phase","")=="backed_off" and not visit.get("placed",false)
	c.targets.five_linen_drop.collision_layer=4 if can_place else 0
	var body=w.actors.get("hospital_logistics")
	carrier.refresh(body,state,visit,float(c.public.total_time))
	if f.event=="D3-01" or is_instance_valid(echo.visitor): echo.tick(w,body,delta)

func dialogue(task: String) -> String:
	match task:
		"ask": return "医院后勤：来领社区预约的干净帆布。领取单 H03-17……证件淋湿了。你打总机转护士站，林护士知道，我等着。"
		"hospital": return "医院原总机转接林护士：今天在征集帆布，H03-17 是我们派出的后勤人员。他早上帮忙搬伤员，衣服还没来得及换。你们方便捐的话放门外就行。"
		"donate": return "后勤人员：谢谢，我退到小路上，你放门外就好。"
		"place": return "干净帆布已放在门外交接处。回屋关门后，后勤人员会上前领取。"
		"close": return "后勤人员上前取件。林护士通过原频道发来求助：方便的话帮我们送一箱社区留下的密封用品，医院洁净桌这边正等着。"
		"decline": return "后勤人员：没关系，我问问下一家。\n林护士通过原频道发来求助：方便的话帮我们送一箱社区留下的密封用品，医院洁净桌这边正等着。"
	return ""
