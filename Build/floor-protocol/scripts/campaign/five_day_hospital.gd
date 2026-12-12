extends RefCounted
const Space=preload("res://scripts/campaign/campaign_space.gd")
const BINDINGS={"linen_drop":"five_linen_drop"}
var _world: WeakRef
var w:
	get: return _world.get_ref() if _world else null
	set(value): _world=weakref(value)
var c
var linen: Node3D
var linen_label: Label3D

func setup(world):
	w=world; c=w.c
	var at=c.Layout.home_point(c,"Visitor")-c.ORIGIN
	w.anchor("five_linen_drop","医院帆布 · 门外交接",at+Vector3(.8,.75,0),at+Vector3(.6,0,.5))
	linen=w.Assets.instantiate("canvas"); w.root.add_child(linen); linen.position=at+Vector3(.8,0,0)
	linen_label=Label3D.new(); linen_label.font=load("res://assets/fonts/NotoSansCJKsc-Regular.otf"); linen_label.font_size=28; linen_label.pixel_size=.004
	linen_label.text="医院征集 · 干净帆布\n领取单 H03-17"; linen_label.position=at+Vector3(.8,.75,0); w.root.add_child(linen_label)

func restore(): linen=null; linen_label=null

func initialize(event: String):
	if event!="D3-01": return
	var at=c.Layout.home_point(c,"Visitor")-c.ORIGIN+Vector3(0,0,4)
	w.spawn_actor("hospital_logistics",2,at,"arriving")
	var f=c.model.data.five_day
	f.world.actors.hospital_logistics.skin="cast/psx/Character_25_Doctor"
	f.world.actors.hospital_logistics["front_path"]=false
	f.world["hospital_visit"]={"verified":false,"placed":false,"collected":false,"donated":false}

func guard(event: String,task: String,_who: Dictionary) -> String:
	if event!="D3-01": return ""
	var f=c.model.data.five_day; var state=f.world.actors.hospital_logistics
	if task=="ask" and state.phase!="waiting": return "门外后勤人员正在沿小路走来。"
	if task=="donate" and not f.items.get("cloth",false): return "当前没有干净帆布，可以婉拒捐赠并继续医院求助。"
	if task=="place":
		if state.phase!="backed_off": return "等后勤人员退到小路上，再放置帆布。"
		if not c.model.flag("home_door_open"): return "核验已完成，可以开门把帆布放到门外。"
	if task=="close":
		if c.model.flag("home_door_open"): return "先回屋关好前门。"
		if c.game.players.values().any(func(p): return not c.residential_space.inside_home(c,p.global_position)): return "等出门交接的队员回到屋里，再确认关门。"
	return ""

func effect(event: String,task: String,_who: Dictionary):
	if event!="D3-01": return
	var f=c.model.data.five_day; var state=f.world.actors.hospital_logistics; var s=f.world.hospital_visit
	match task:
		"hospital": s.verified=true
		"donate": s.donated=true; state.phase="backing_off"
		"place": s.placed=true
		"close": state.phase="collecting"
		"decline": state.phase="leaving"

func door_intercept(id: int,key: String) -> bool:
	if key!="home_door" or c.model.flag("home_door_open") or c.model.data.five_day.event!="D3-01": return false
	if not c.model.data.five_day.world.hospital_visit.verified:
		c.send_message(id,"来访者愿意等候。先通过原医院总机转护士站核对人员和领取单。"); return true
	return false

func owns_actor(key: String) -> bool: return key=="hospital_logistics"

func move(_key: String,body: CharacterBody3D,state: Dictionary,delta: float):
	var visitor=c.Layout.home_point(c,"Visitor"); body.travel_speed=1.2; body.moving=false
	match str(state.phase):
		"arriving":
			if not state.front_path:
				body.travel(c,visitor+Vector3(0,0,3),delta)
				if body.near(visitor+Vector3(0,0,3),.5): state.front_path=true
			else:
				body.move_direct(visitor,delta)
				if body.near(visitor,.4): state.phase="waiting"; c.game.sound.spatial("door",body.global_position,-25)
		"backing_off":
			body.move_direct(visitor+Vector3(0,0,3),delta)
			if body.near(visitor+Vector3(0,0,3),.4): state.phase="backed_off"
		"collecting":
			body.move_direct(visitor+Vector3(.65,0,.3),delta)
			if body.near(visitor+Vector3(.65,0,.3),.5):
				c.model.data.five_day.world.hospital_visit.collected=true; state.phase="leaving"; body.play_action("interact",1)
		"leaving":
			var goal=c.ORIGIN+Space.point(c,"A02",Vector3(-22,.2,-13))
			body.travel(c,goal,delta)
			if body.near(goal,.5): state.phase="left"

func visuals():
	c.targets.five_linen_drop.collision_layer=4 if c.public.five_day.event=="D3-01" else 0
	if not is_instance_valid(linen): return
	var s=c.public.five_day.world.get("hospital_visit",{})
	linen.visible=s.get("placed",false) and not s.get("collected",false)
	linen_label.visible=linen.visible

func dialogue(task: String) -> String:
	match task:
		"ask": return "医院后勤：来领社区预约的干净帆布。领取单 H03-17……证件淋湿了。你打总机转护士站，林护士知道，我等着。"
		"hospital": return "医院原总机转接林护士：今天在征集帆布，H03-17 是我们派出的后勤人员。他早上帮忙搬伤员，衣服还没来得及换。你们方便捐的话放门外就行。"
		"donate": return "后勤人员：谢谢，我退到小路上，你放门外就好。"
		"place": return "干净帆布已放在门外交接处。回屋关门后，后勤人员会上前领取。"
		"close": return "后勤人员上前取件。林护士通过原频道发来求助：方便的话帮我们送一箱社区留下的密封用品，医院洁净桌这边正等着。"
		"decline": return "后勤人员：没关系，我问问下一家。\n林护士通过原频道发来求助：方便的话帮我们送一箱社区留下的密封用品，医院洁净桌这边正等着。"
	return ""
