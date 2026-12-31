extends RefCounted
## Bridge between three fourth-day story beats and the same physical lenses.
const Relay=preload("res://scripts/campaign/camera_watch_relay.gd")
const Posts=preload("res://scripts/campaign/camera_watch_posts.gd")
const Household=preload("res://scripts/campaign/household_tasks.gd")
const Evidence=preload("res://scripts/campaign/optical_evidence.gd")
const Work=preload("res://scripts/campaign/five_day_workflow.gd")
var line=Relay.new()
var last_fault=0

static func pending(f: Dictionary,count: int) -> bool:
	return Relay.pending(f,count)

# The recording belongs to the household. Only the later simultaneous
# watch depends on the size of the party and the daytime street lenses.
static func needs_record(f: Dictionary) -> bool:
	return f.event=="D4-03" and f.done.has("wake") and not f.done.has("record")

# The entry can be confirmed long before the upstairs lens has a subject.
# Give the same audible cue with the phone raised or lowered.
static func approach_sound(f: Dictionary) -> String:
	match f.world.get("intrusion",{}).get("phase",""):
		"garage": return "脚步声还在车库"
		"inner": return "有人在撞车库内门"
		"stairs": return "脚步声上楼了"
	return ""

static func ready(f: Dictionary) -> bool:
	match f.event:
		"D4-02": return f.done.has("cameras") and f.done.has("power") and f.world.preparation.get("backup_connected",false)
		"D4-03": return f.done.has("record")
		"D4-04": return f.done.has("fixed") and f.world.preparation.get("alarm_on",false) and f.world.lure.source=="fixed"
	return false

static func guard(c) -> String:
	var f=c.model.data.five_day
	if not pending(f,c.game.players.size()): return ""
	return "按 Tab 看自己的监控，等同伴也看清楚。"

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
	if f.event=="D4-03":
		if not f.done.has("record") or f.done.has("live") or pending(f,c.game.players.size()): return []
	elif f.event=="D4-04":
		if not prep.get("alarm_on",false) or f.done.has("clear") or pending(f,c.game.players.size()): return []
	else: return []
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

# Only an empty battery calls for a trip to the unit during the lure.
static func remote_alarm(f: Dictionary) -> bool:
	if f.get("event","")=="D4-03": return true
	if f.get("event","")!="D4-04" or f.done.has("signal") or f.done.has("close"): return false
	return float(f.world.get("preparation",{}).get("alarm_energy",100))>0

# A fresh cell restores E until the all-clear. After that the same key
# drives the robot; recalling visitors remains a deliberate double press.
static func alarm_shortcut(f: Dictionary) -> bool:
	if f.event!="D4-04" or f.done.has("clear") or f.done.has("handoff"): return false
	return remote_alarm(f) and not f.world.get("preparation",{}).get("alarm_on",false)

# The recorded crossing works offline. Don't displace it with a trip
# downstairs, or tell the driver to repair a camera after the last exit.
static func night_fault(view: Dictionary) -> String:
	var f=view.get("five_day",{})
	if f.get("event","") not in ["D4-03","D4-04"] or f.get("failed",false): return ""
	var done=f.get("done",{})
	if done.has("signal"): return ""
	var world=f.get("world",{})
	if f.event=="D4-03":
		if not done.has("wake") or done.has("live"): return ""
		var s=world.get("intrusion",{})
		if not done.has("record") and s.get("inner_broken",false):
			if s.get("frames") is Array and Evidence.recordable(s): return ""
			if s.get("phase","")=="bedrooms": return "clip"
	if Work.alarm_empty(f): return "alarm"
	if not done.has("outside"):
		var prep=world.get("preparation",{})
		if prep.get("backup_connected")==false and f.get("items",{}).get("portable_power",false): return "unplugged"
		if prep.get("backup_connected",false) and float(prep.get("backup_seconds",0))<=0. and not Household.cameras_online(view): return "backup"
	# Distance can be earned before the last pursuer has reached the robot.
	if f.event=="D4-04" and done.has("clear"):
		var bot=view.get("spiderbot",{})
		if not bot.get("packed",true) and not bot.get("destroyed",false) and float(bot.get("battery",100))<=0.: return "robot"
	return ""

# Only offer a voluntary rollback if the saved scene can actually help.
# CampaignState revalidates the complete candidate before adopting it.
static func usable_entry(data: Dictionary,fault: String) -> bool:
	var entry=data.get("checkpoint")
	if not entry is Dictionary or entry.get("stage")!="home" or entry.get("seed")!=data.get("seed"): return false
	var f=entry.get("five_day")
	if not f is Dictionary or f.get("event")!=data.get("five_day",{}).get("event") or f.get("failed",false): return false
	var world=f.get("world")
	if not world is Dictionary: return false
	if fault=="clip":
		var s=world.get("intrusion")
		return s is Dictionary and s.get("inner_broken")==false and s.get("phase") in ["approach","shutter","garage"]
	if fault=="robot":
		var bot=entry.get("spiderbot")
		return bot is Dictionary and not bot.get("packed",true) and not bot.get("destroyed",false) and charged(bot.get("battery"))
	var prep=world.get("preparation")
	if not prep is Dictionary: return false
	if fault=="alarm": return charged(prep.get("alarm_energy"))
	return fault in ["backup","unplugged"] and prep.get("backup_connected")==true and charged(prep.get("backup_seconds"))

static func charged(level: Variant) -> bool:
	return (level is int or level is float) and is_finite(float(level)) and level>0

static func objective(c) -> String:
	if c.public.five_day.event=="D4-02": return ""
	var fault=night_fault(c.public)
	if fault in ["alarm","backup","unplugged"]: return c.five_day.preparation.night_service(fault).title
	if fault=="robot": return Work.robot_empty(c.public.five_day)
	if fault=="clip": return "车库录像不全，查手机「视频」里的自录画面\n没有拍到入口时，按 Esc 查看重试"
	var post=assigned(c)
	if not post.is_empty(): return "Tab 看"+Posts.LABELS[post]+"\n"+Relay.TITLES[c.public.five_day.event]
	var f=c.public.five_day
	if needs_record(f):
		return "Tab 回看车库断线前的录像" if f.world.intrusion.inner_broken else "Tab 看车库入口"
	if alarm_shortcut(f):
		var reason=c.five_day.lure.alarm_start_blocker(f)
		if not reason.is_empty(): return reason
		return "留在自己的卧室\nTab 打开监控，E 开启固定警报"
	var remaining=unchecked(c)
	if not remaining.is_empty(): return "Tab 看"+Posts.LABELS[remaining[0]]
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
	if not w.Rules.settle_watch(c.model):
		reset(c); return
	var b=line.board
	if f.event=="D4-02":
		# Keep the actual split, not the peers or their individual responses.
		# At night these same panes mist over again, including after a load.
		var uphill=[]; var downhill=[]
		for peer in b.posts:
			if b.clues[peer]==1: uphill.append(b.posts[peer])
			else: downhill.append(b.posts[peer])
		prep["uphill"]=uphill
		w.Rules.evidence(c.model,"watch_rain","联防记录 · 两路同时拍到",
			"%s，水往下滴。%s，水往上流。时间一秒都没差。卧室门外哪来的雨？"%[Posts.LABELS[downhill[0]],Posts.LABELS[uphill[0]]])
	elif f.event=="D4-03":
		f.world.intrusion["watch_until"]=now+12.
		for key in w.intrusion.members():
			var actor=f.world.actors[key]
			if actor.phase in ["waiting","pounding","looking"]:
				actor.phase="looking"; actor.look_started=now
		var marks={}
		for peer in b.posts: marks[b.posts[peer]]=int(b.clues[peer])
		f.world.intrusion["prints"]=marks
		var side="左" if marks.post==0 else "右"
		var line_one="驿站雨棚%s边，红伞停了。楼上的手也停了。"%side
		if f.items.get("paper_map",false): line_one+="第一晚纸地图背后写着：我一回头，红伞就停。"
		w.Rules.evidence(c.model,"watch_shadow","车库断线后 · 驿站与卧室",line_one)
	else:
		w.Rules.evidence(c.model,"watch_alarm","楼下警报 · 监控记录","警报每响一下，玻璃上的手就往中间挪一点。最后一路接通，手印都不见了。")
	reset(c)
	w.commit()
