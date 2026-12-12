extends RefCounted
## Preparation sleep finishes only after the visible scene and host revalidation.
const BEDS=["bed","bed_room_1","bed_room_2"]
var _world: WeakRef
var w:
	get: return _world.get_ref() if _world else null
	set(value): _world=weakref(value)
var c
func setup(world): w=world; c=w.c

func target(id: int) -> Node3D:
	return c.targets.get(BEDS[int(c.Layout.assignment(c,id).room)])

func ready() -> bool:
	for id in c.game.players:
		var p=c.game.players[id]; var bed=target(id)
		if not is_instance_valid(bed) or p.downed or p.hidden or p.traversing: return false
		var at=bed.get_parent().to_global(bed.get_meta("approach",bed.position))
		if absf(p.global_position.y-at.y)>.7 or Vector2(p.global_position.x-at.x,p.global_position.z-at.z).length()>2.2: return false
	return not c.game.players.is_empty()

func start(who: Dictionary):
	var s=c.model.data.five_day.world.preparation
	if not s.get("sleep",{}).is_empty(): return
	var event=str(c.model.data.five_day.event)
	var why=w.world_guard(event,"rest",who)
	if not why.is_empty(): c.send_message(int(who.id),why); return
	var members={}
	for id in c.game.players: members[str(id)]=c.member_tokens.get(id,"")
	w.night.sleep_scene(int(who.id))
	s["sleep"]={"event":event,"owner":int(who.id),"members":members,"finish":float(c.model.data.total_time)+7.2}
	w.commit()

func tick():
	var f=c.model.data.five_day
	if f.event not in ["D4-02","D4-04"]: return
	var s=f.world.preparation; var sleep=s.get("sleep",{})
	if sleep.is_empty(): return
	var owner=int(sleep.owner); var who={"id":owner,"online":c.game.players.keys(),"station":"bed","all_here":ready(),"token":c.member_tokens.get(owner,"")}
	var changed=sleep.members.size()!=c.game.players.size()
	for id in c.game.players:
		if not sleep.members.has(str(id)) or sleep.members[str(id)]!=c.member_tokens.get(id,""): changed=true
	var reason=w.world_guard(f.event,"rest",who)
	if changed or sleep.get("event","D4-02")!=f.event or not reason.is_empty() or not f.done.has("cache"):
		s.sleep={}; c.model.data.sleep_scene.duration=0
		c.send_message(0,"入睡已中断："+("队伍成员变化，请重新集合。" if changed else reason)); w.commit(); return
	if float(c.model.data.total_time)+.001<float(sleep.finish): return
	s.sleep={}; w.finish_task(f.event,"rest",who)
