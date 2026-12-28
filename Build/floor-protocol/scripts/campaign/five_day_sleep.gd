extends RefCounted
## Bed consent is a live, per-peer occupation, never a proximity vote.
## The two third-night beats advance into their own wake-up sequences.
## Other nights recheck the party and house at the end of the shot.
const BEDS=["bed","bed_room_1","bed_room_2"]
const NIGHTS=["D1-05","D2-04","D3-05","D3-06","D4-02","D4-04"]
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

func pending() -> Dictionary:
	return c.model.data.five_day.world.get("preparation",{}).get("sleep",{})

func ready() -> bool:
	var event=c.model.data.five_day.event
	var sleep=pending()
	if c.game.players.is_empty(): return false
	if sleep.is_empty():
		for id in c.game.players:
			if not c.furniture.in_bed(id,event): return false
		return true
	# The shot now owns the bodies. Their walking capsules have returned
	# to the validated bedside exits; retain the live identity and reach
	# checks until the host commits the morning.
	if sleep.get("event","D4-02")!=event or sleep.members.size()!=c.game.players.size(): return false
	for id in c.game.players:
		if sleep.members.get(str(id),null)!=c.member_tokens.get(id,""): return false
		var p=c.game.players[id]; var bed=target(id)
		if not is_instance_valid(bed) or p.downed or p.hidden or p.captured or p.traversing or p.lift_riding or p.health<=0: return false
		var at=bed.get_parent().to_global(bed.get_meta("approach",bed.position))
		if absf(p.global_position.y-at.y)>.7 or Vector2(p.global_position.x-at.x,p.global_position.z-at.z).length()>2.2: return false
	return true

func join(id: int):
	var event=c.furniture.night_goal(c.model.data)
	if event.is_empty() or not pending().is_empty() or c.life_view.sleeping: return
	var p=c.game.players.get(id)
	if not is_instance_valid(p) or c.model.data.get("furniture_sessions",{}).has(str(id)): return
	if p.downed or p.hidden or p.traversing or p.captured or p.lift_riding or p.revive_target!=0 or p.health<=0: return
	if p.carrying_cargo(): c.send_message(id,"先放下手里的东西，再上床。"); return
	var item=c.furniture.furniture.get(c.furniture.assigned(id))
	if not item: return
	c.furniture.enter(p,item,event)
	if c.game.players.size()==1: begin(event,id)
	else: c.furniture.publish()

func cancel(event: String,reason: String):
	for id in c.game.players:
		if c.model.data.get("furniture_sessions",{}).get(str(id),{}).get("night","")==event:
			c.furniture.release(id,false)
	c.send_message(0,reason); c.furniture.publish()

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
	var who={"id":owner,"online":c.game.players.keys(),"station":"bed","all_here":ready(),"token":c.member_tokens.get(owner,"")}
	var reason=w.world_guard(f.event,"rest",who) if who.all_here else "队伍或床位发生了变化，请重新上床。"
	if f.event in ["D4-02","D4-04"] and not f.done.has("cache"): reason="先重新备齐储备箱。"
	if not reason.is_empty():
		f.world.preparation.sleep={}; c.model.data.sleep_scene.duration=0
		c.send_message(0,"入睡已中断："+reason); w.commit(); return
	if float(c.model.data.total_time)+.001<float(sleep.finish): return
	w.finish_task(f.event,"rest",who)
	# A precise interaction guard may have changed on the last tick.
	# Never retry a refused action every frame while the player is awake.
	if not pending().is_empty():
		clear_pending(c.model.data)
		w.commit()
