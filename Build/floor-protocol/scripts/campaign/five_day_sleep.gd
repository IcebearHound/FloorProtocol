extends RefCounted
## Bed consent is a live, per-peer occupation, never a proximity vote.
## The two third-night beats advance into their own wake-up sequences.
## Other nights recheck the party and house at the end of the shot.
const BEDS=["bed","bed_room_1","bed_room_2"]
const ROOMS=["西卧室","南卧室","北卧室"]
const NIGHTS=["D1-05","D2-04","D3-05","D3-06","D4-02","D4-04"]
const HANDS_FULL="先放下手里的东西，再上床。"
var _world: WeakRef
var w:
	get: return _world.get_ref() if _world else null
	set(value): _world=weakref(value)
var c
func setup(world): w=world; c=w.c

# A save made during the pre-dawn shot is a safe retry, not a vote from
# the old lobby. Keep completed dream scenes and their story progress.
static func clear_pending(data: Dictionary):
	var story=data.get("five_day",{})
	var prep=story.get("world",{}).get("preparation",{})
	var sleep=prep.get("sleep",{})
	if sleep.is_empty(): return
	if sleep.get("event","D4-02")==story.get("event",""): data.erase("sleep_scene")
	prep.sleep={}

func target(id: int) -> Node3D:
	return c.targets.get(BEDS[int(c.Layout.assignment(c,id).room)])

# A watch retry starts on the bedroom side of the locked door, never
# at the generic downstairs house spawn. Several slots can share one bed.
func return_to_beds():
	var recovery=preload("res://scripts/campaign/walking_recovery.gd")
	for id in c.game.players:
		var bed=target(id)
		if not is_instance_valid(bed): continue
		var player=c.game.players[id]
		var at=bed.get_parent().to_global(bed.get_meta("approach",bed.position))
		player.traversing=false
		player.captured=false
		player.motion_guard.air_since=-1
		player.jump_buffer=0.
		c.rehouse_player(id,recovery.beside_party(c,player,at))
		player.reset_physics_interpolation()

func bedroom_blocker(view: Dictionary) -> String:
	return bedroom_step(view).get("title","")

func _door_open(flags: Dictionary,key: String) -> bool:
	if flags.get(key+"_open",false): return true
	var leaf=c.door_pivot(key)
	return absf(leaf.rotation.y-float(leaf.get_meta("closed_angle",0.)))>.03

# Keep the bed as the tracked task. For the next step point at the actual
# handle, including the second entrance to the west bedroom, not the pillow.
func bedroom_step(view: Dictionary,peer: int=0) -> Dictionary:
	var flags=view.get("flags",{})
	var rooms=w.preparation.rooms()
	if peer>0 and rooms.size()>1:
		var own=int(c.Layout.assignment(c,peer).room)
		if own in rooms:
			rooms.erase(own)
			rooms.push_front(own)
	for room in rooms:
		var door=w.intrusion.DOORS[room]
		var open=_door_open(flags,door)
		if room==0:
			var other=_door_open(flags,"bedroom_door")
			if open and other: return {"key":door,"title":"先关好西卧室的两扇门。"}
			if open or other: return {"key":door if open else "bedroom_door","title":"西卧室还有一扇门没关好。"}
		elif open: return {"key":door,"title":"先关好"+ROOMS[room]+"的门。"}
	return {}

func pending() -> Dictionary:
	return c.model.data.five_day.world.get("preparation",{}).get("sleep",{})

func ready() -> bool:
	var event=c.model.data.five_day.event
	var sleep=pending()
	if c.game.players.is_empty(): return false
	if not sleep.is_empty(): return interruption(sleep).is_empty()
	for id in c.game.players:
		if not c.furniture.in_bed(id,event): return false
	return true

func interruption(sleep: Dictionary) -> String:
	# The shot now owns the bodies. Their walking capsules have returned
	# to the validated bedside exits; retain the live identity and reach
	# checks until the host commits the morning.
	if sleep.get("event","D4-02")!=c.model.data.five_day.event: return "过夜任务已更新，请重新上床。"
	var changed="队伍成员有变，请全员重新上床。"
	if c.game.players.is_empty() or sleep.members.size()!=c.game.players.size(): return changed
	for id in c.game.players:
		if sleep.members.get(str(id),null)!=c.member_tokens.get(id,""): return changed
		var p=c.game.players[id]; var bed=target(id)
		if p.downed or p.health<=0: return "有人倒地，先救起同伴。"
		if p.captured: return "先救出被抓的同伴。"
		if p.hidden or p.traversing or p.lift_riding: return "等所有人回到自己的床边。"
		if not is_instance_valid(bed): return "床位有变，请确认卧室分配。"
		var at=bed.get_parent().to_global(bed.get_meta("approach",bed.position))
		if absf(p.global_position.y-at.y)>.7 or Vector2(p.global_position.x-at.x,p.global_position.z-at.z).length()>2.2:
			return "请靠近"+ROOMS[int(c.Layout.assignment(c,id).room)]+"的床边，再试一次。"
	return ""

func join(id: int):
	var event=c.furniture.night_goal(c.model.data)
	if event.is_empty() or not pending().is_empty() or c.life_view.sleeping: return
	var p=c.game.players.get(id)
	if not is_instance_valid(p) or c.model.data.get("furniture_sessions",{}).has(str(id)): return
	if p.downed or p.hidden or p.traversing or p.captured or p.lift_riding or p.revive_target!=0 or p.health<=0: return
	if p.carrying_cargo(): c.send_message(id,HANDS_FULL); return
	var item=c.furniture.furniture.get(c.furniture.assigned(id))
	if not item: c.send_message(id,"找不到分配的床位，请检查卧室分配。"); return
	if not c.furniture.enter(p,item,event):
		c.send_message(id,"这张床已满，请等同伴腾出位置。"); return
	if c.game.players.size()==1: begin(event,id)
	else: c.furniture.publish()

func notify_party(reason: String):
	c.send_message(0,reason)

func cancel(event: String,reason: String):
	# A solo refusal happens before posing. Keep the player where they pressed.
	c.furniture.hand_over(event)
	c.furniture.publish()
	notify_party("还不能入睡："+reason)

func begin(event: String,owner: int):
	if not ready(): return
	var who={"id":owner,"online":c.game.players.keys(),"station":"bed","all_here":true,"token":c.member_tokens.get(owner,"")}
	var why=w.world_guard(event,"rest",who)
	if not why.is_empty(): cancel(event,why); return
	if event in ["D3-05","D3-06"]:
		w.finish_task(event,"rest",who)
		return
	var members={}
	for id in c.game.players: members[str(id)]=c.member_tokens.get(id,"")
	w.night.sleep_scene(owner,event)
	var world=c.model.data.five_day.world
	if not world.has("preparation"): world["preparation"]={}
	world.preparation["sleep"]={"event":event,"owner":owner,"members":members,"finish":float(c.model.data.total_time)+7.2}
	w.commit()

func tick():
	var f=c.model.data.five_day
	if f.event not in NIGHTS: return
	var sleep=pending()
	if sleep.is_empty():
		var seats=c.model.data.get("furniture_sessions",{})
		if seats.size()<c.game.players.size() or not ready(): return
		var owner=0
		for id in c.game.players:
			if owner==0 or seats[str(id)].started>seats[str(owner)].started: owner=id
		if owner!=0 and c.furniture.night_goal(c.model.data)==f.event: begin(f.event,owner)
		return
	var owner=int(sleep.owner)
	var reason=interruption(sleep)
	var who={"id":owner,"online":c.game.players.keys(),"station":"bed","all_here":reason.is_empty(),"token":c.member_tokens.get(owner,"")}
	if reason.is_empty(): reason=w.world_guard(f.event,"rest",who)
	if reason.is_empty() and f.event in ["D4-02","D4-04"] and not f.done.has("cache"): reason="请重新核对一楼卫生间的储备箱。"
	if not reason.is_empty():
		f.world.preparation.sleep={}; c.model.data.sleep_scene.duration=0
		w.commit(); notify_party("入睡已中断："+reason); return
	if float(c.model.data.total_time)+.001<float(sleep.finish): return
	w.finish_task(f.event,"rest",who)
	# A precise interaction guard may have changed on the last tick.
	# Never retry a refused action every frame while the player is awake.
	if not pending().is_empty():
		clear_pending(c.model.data)
		w.commit()
