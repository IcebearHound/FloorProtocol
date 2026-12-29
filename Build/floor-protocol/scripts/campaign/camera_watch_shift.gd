extends RefCounted
## Bridge between three fourth-day story beats and the same physical lenses.
const Relay=preload("res://scripts/campaign/camera_watch_relay.gd")
const Posts=preload("res://scripts/campaign/camera_watch_posts.gd")
const Household=preload("res://scripts/campaign/household_tasks.gd")
var line=Relay.new()
var last_fault=0

static func pending(f: Dictionary,count: int) -> bool:
	if count<2 or f.event not in Relay.TITLES: return false
	var awards=f.get("world",{}).get("preparation",{}).get("watch",{})
	# People can still join during fitting. After lights out the original
	# bedrooms are frozen. Don't strand a pre-relay save without street lenses.
	if f.event=="D4-02": return int(awards.get(f.event,0))<count
	if f.get("done",{}).has("live" if f.event=="D4-03" else "clear"): return false
	return awards.has("D4-02") and not awards.has(f.event)

static func ready(f: Dictionary) -> bool:
	match f.event:
		"D4-02": return f.done.has("cameras") and f.world.preparation.get("backup_connected",false)
		"D4-03": return f.done.has("record")
		"D4-04": return f.done.has("fixed") and f.world.preparation.get("alarm_on",false) and f.world.lure.source=="fixed"
	return false

static func guard(c) -> String:
	var f=c.model.data.five_day
	if not pending(f,c.game.players.size()): return ""
	return "手机「家庭」→ 接岗。全员各守一路，完成「%s」。"%Relay.TITLES[f.event]

static func board(view: Dictionary) -> Dictionary:
	var f=view.get("five_day",{})
	var link=f.get("world",{}).get("watch_link",{})
	return link if link.get("event","")==f.get("event","-") else {}

static func assigned(c) -> String:
	var b=board(c.public)
	return b.posts.get(str(c.game.multiplayer.get_unique_id()),"") if not b.is_empty() else ""

static func unchecked(c) -> Array:
	var f=c.public.five_day
	var prep=f.get("world",{}).get("preparation",{})
	if not prep.get("watch",{}).has(f.event): return []
	if f.event=="D4-02":
		if pending(f,c.game.players.size()) or not f.done.has("cameras"): return []
		var required=c.five_day.preparation.surveillance.required()
		return patrol(c,required.filter(func(k): return k not in prep.get("viewed",[])))
	if f.event=="D4-03" and f.done.has("live"): return []
	if f.event=="D4-04" and (not prep.get("alarm_on",false) or f.done.has("clear")): return []
	var visited=f.world.intrusion.viewed if f.event=="D4-03" else f.world.lure.clear_views
	var remaining=[]
	for room in f.world.intrusion.rooms:
		var key="room"+str(int(room))
		if key not in visited: remaining.append(key)
	return patrol(c,remaining)

# Spread R shortcuts across the unverified doors. These are suggestions:
# any resident may finish the sweep once the simultaneous duty has ended.
static func patrol(c,remaining: Array) -> Array:
	if remaining.size()<2: return remaining
	var homes=c.public.get("housing",{})
	var peer=str(c.game.multiplayer.get_unique_id())
	if not homes.has(peer): return remaining
	var index=0
	for other in homes:
		if homes[other].slot<homes[peer].slot: index+=1
	remaining.push_front(remaining.pop_at(index%remaining.size()))
	return remaining

static func objective(c) -> String:
	var post=assigned(c)
	if not post.is_empty(): return "手机「家庭」\n接岗 · "+Posts.LABELS[post]
	var remaining=unchecked(c)
	if not remaining.is_empty(): return "手机「家庭」\n巡看 · "+Posts.LABELS[remaining[0]]
	return ""

static func live(c,id: int,key: String) -> bool:
	var p=c.game.players.get(id)
	if not is_instance_valid(p) or p.downed or p.hidden or p.traversing or p.captured: return false
	if not c.model.data.cameras.has(key) or not Household.camera_online(c.model.data,key): return false
	if not is_instance_valid(c.optical_views.get(key)) or not is_instance_valid(c.cameras.get(key)): return false
	if c.phone_power.modes.get(id,"")!="monitor" or not c.phone_power.carried(id) or float(c.phone_power.state(id).get("level",0))<=0: return false
	return c.phone_power.household_link(id) or c.phone_power.online(id)

func reset(c):
	line.reset(); last_fault=0
	if c!=null: c.model.watch_link={}

func tick(w):
	var c=w.c; var f=c.model.data.five_day
	if not pending(f,c.game.players.size()) or not ready(f):
		if not line.board.is_empty(): reset(c)
		return
	var seats=c.model.data.get("housing",{})
	var people={}
	for id in c.game.players:
		var peer=str(id)
		var token=c.member_tokens.get(id,"")
		if token.is_empty() or not seats.has(peer):
			reset(c); return
		people[peer]=token
	if line.board.get("event","")!=f.event or people!=line.identities:
		last_fault=0
		line.bind(f.event,Posts.assign(seats,c.game.players.keys()),people)
		c.model.watch_link=line.board
	for peer in line.beats.keys():
		if not live(c,int(peer),line.board.posts[peer]): line.release(peer)
	# The garage recording can finish before the last intruder has climbed
	# the stairs. Don't spend the team's diversion on an empty landing.
	if f.event=="D4-03" and line.board.phase=="waiting":
		line.board.approaching=f.world.intrusion.rooms.any(func(room):
			return f.world.actors.get("intruder_"+str(int(room)),{}).get("phase","") not in ["waiting","looking","pounding"])
	var now=float(c.model.data.total_time)
	line.advance(now)
	if line.faults>last_fault:
		last_fault=line.faults
		var prep=f.world.preparation
		var cost=minf(8.,maxf(0.,float(prep.get("backup_seconds",0))-360.)) if line.faults<=3 else 0.
		if cost>0:
			prep.backup_seconds-=cost
			line.board.reason+=" · 备用电源 −%d 秒"%ceili(cost)
		if f.event=="D4-03":
			for key in w.intrusion.members():
				var actor=f.world.actors[key]
				if actor.phase=="pounding": actor.next_hit=now
	if line.board.phase=="sealed":
		# Verify all the leases again in this physics step before persisting.
		if line.board.live.size()!=people.size(): reset(c); return
		seal(w,now)

func receive(c,id: int,action: String,key: String):
	if line.board.is_empty() or line.board.event!=c.model.data.five_day.event: return
	var peer=str(id)
	if not line.board.posts.has(peer): return
	if action=="stop":
		if key==line.board.posts[peer]: line.release(peer)
		return
	if key!=line.board.posts[peer] or not live(c,id,key):
		if action in ["watch","pulse","start"]: line.release(peer)
		return
	var token=c.member_tokens.get(id,"")
	var now=float(c.model.data.total_time)
	if action in ["watch","pulse"]: line.heartbeat(peer,key,token,now)
	elif action.begins_with("signal:"):
		var fields=action.split(":")
		if fields.size()!=3 or not fields[1].is_valid_int() or fields[2] not in ["0","1"]: return
		line.answer(peer,key,token,int(fields[1]),int(fields[2]),now)

func seal(w,now: float):
	var c=w.c; var f=c.model.data.five_day; var prep=f.world.preparation
	if not prep.has("watch"): prep.watch={}
	prep.watch[f.event]=line.board.posts.size()
	if f.event=="D4-03":
		f.world.intrusion["watch_until"]=now+12.
		for key in w.intrusion.members():
			var actor=f.world.actors[key]
			if actor.phase in ["waiting","pounding","looking"]:
				actor.phase="looking"; actor.look_started=now
	var result=Relay.REWARDS[f.event]
	c.model.record_activity(Relay.TITLES[f.event],result,0)
	reset(c)
	for id in c.game.players: c.send_message(id,result)
	w.commit()
