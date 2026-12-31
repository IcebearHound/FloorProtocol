extends RefCounted
## SAFE-07 uses ordinary E interactions. Host work is interruptible, personal
## care is token-owned, and only physically settled peers enter the sleep shot.
const Setting=preload("res://scripts/campaign/opposite_setting.gd")
const CounterService=preload("res://scripts/campaign/safe07_counter_service.gd")
const Afterimage=preload("res://scripts/campaign/safe07_afterimage.gd")
const Hall=preload("res://scripts/campaign/safe07_concourse.gd")
var hall=Hall.new()
var hot: Node3D
const Replacement=preload("res://scripts/campaign/replacement.gd")
const Roll=preload("res://scripts/campaign/operator_roll.gd")
const VERSION=1
const BED_KEYS=["sleep","safe_bed_1","safe_bed_2","safe_bed_3","safe_bed_4","safe_bed_5","safe_bed_6","safe_bed_7"]
const BED_POINTS=[
	Vector3(-27.983,.824,-14.69),Vector3(-24.017,.824,-14.69),Vector3(-11.983,.824,-14.69),Vector3(-8.017,.824,-14.69),
	Vector3(-27.983,.824,-19.282),Vector3(-24.017,.824,-19.282),Vector3(-11.983,.824,-19.282),Vector3(-8.017,.824,-19.282)
]
const Knock=preload("res://scripts/campaign/safe07_knock.gd")
const DOORS=Knock.DOORS
const DURATIONS={"register":2.4,"medical":4.8,"take":1.48,"eat":3.4}
const LINES={
	"register":["接待员","把清单副联放在桌上，我念一遍，你对一下姓名和物件。"],
	"medical":["陈医生","手臂伸过来。伤口在哪里？我先看一下，再换干净的敷料。"],
	"take":["配餐员","给，热的，小心烫。配餐单收着，明早还按这张核对。"],
	"medical_routine":["陈医生","来，站近一点。先做个常规检查，哪里不舒服就跟我说。"],
	"medical_routine_done":["陈医生","体检结束了，今晚好好休息。我明早八点到九点在隔离区复诊，公共区有事找林护士。"],
	"medical_done":["陈医生","伤口处理好了，今晚好好休息。我明早八点到九点在隔离区复诊，公共区有事找林护士。"]
}
var c
var transfer
var map_id=0
var work={}
var ready={}
var bowls={}
var worn={}
var serving_bowls=[]
var actors={}
var staff_work={}
var fittings
var afterimage: Afterimage
var service_view: Node3D
var counters: Node3D
const HotPlate=preload("res://scripts/campaign/pass_rail.gd")
var pending_serving={}
var own_patient=""

static func export_lines() -> Array:
	var result=[]
	for line in LINES.values(): result.append({"speaker":line[0],"text":line[1]})
	return result

func enabled() -> bool:
	return c!=null and c.active and c.map_kind=="intake" and c.public.get("stage","") in ["intake","safe_night","morning"]

# Lean toward the actual mat, never toward the view ray. Turning to
# follow the sound must not drag the player's head around the table.
func table_lean(p) -> Vector3:
	if not enabled() or not is_instance_valid(service_view): return Vector3.ZERO
	var task=c.public.safe07.activities.get(str(p.peer_id),{})
	if task.get("action","")!="eat": return Vector3.ZERO
	var t=(float(c.public.total_time)-float(task.started))/DURATIONS.eat
	var k=smoothstep(0.,.16,t)*(1.-smoothstep(.845,1.,t))
	var reach=p.to_local(service_view.place.global_position)
	reach.y=0.
	var lean=clampf(reach.length()-.705,0.,.47)
	return (reach.normalized()+Vector3.DOWN*.29)*lean*k

static func valid(data: Dictionary) -> bool:
	if data.has("safe07_dispatch"):
		var call=data.safe07_dispatch
		if not call is Dictionary or typeof(data.get("total_time")) not in [TYPE_INT,TYPE_FLOAT]: return false
		for key in ["called_at","aboard","party"]:
			if typeof(call.get(key)) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(call[key])) or call[key]<0: return false
		if call.aboard>call.party or call.party>8 or call.called_at>data.total_time: return false
		if call.has("full_at") and (typeof(call.full_at) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(call.full_at) or call.full_at<call.called_at or call.full_at>data.total_time): return false
	if not data.has("safe07"): return true
	var s=data.safe07
	if not s is Dictionary or s.get("version")!=VERSION: return false
	if s.has("knocks") and (not (data.get("total_time") is int or data.get("total_time") is float) or not Knock.valid(s,data.total_time)): return false
	if not s.get("profiles") is Dictionary or s.profiles.size()>256: return false
	if not s.get("live") is Dictionary or s.live.size()>8: return false
	if not s.get("activities") is Dictionary or s.activities.size()>8: return false
	var legacy=s.get("legacy",{})
	if not legacy is Dictionary: return false
	for field in ["register","medical","meal"]:
		if not legacy.get(field) is bool: return false
	for token in s.profiles:
		if not token is String or token.length()!=64: return false
		var row=s.profiles[token]
		if not row is Dictionary: return false
		for field in ["register","medical","meal_taken","meal"]:
			if not row.get(field) is bool: return false
		if row.meal and not row.meal_taken: return false
		if not valid_mark(row): return false
		if not row.get("bed") is int and not row.get("bed") is float: return false
		if float(row.get("bed"))!=floor(float(row.get("bed"))) or row.get("bed")<-1 or row.get("bed")>7: return false
		var injury=row.get("injury",{})
		if not injury is Dictionary: return false
		for field in ["before","after"]:
			var health=injury.get(field,0)
			if not (health is int or health is float) or not is_finite(float(health)) or health<0 or health>160: return false
		if not injury.get("arrival_record",{}) is Dictionary: return false
		var examined=injury.get("examined_at",0)
		if not (examined is int or examined is float) or not is_finite(float(examined)) or examined<0: return false
	var slots={}
	for peer in s.live:
		if not peer is String or not peer.is_valid_int() or int(peer)<1: return false
		var row=s.live[peer]
		if not row is Dictionary: return false
		for field in ["register","medical","meal_taken","meal","ready"]:
			if not row.get(field) is bool: return false
		if row.meal and not row.meal_taken: return false
		if not row.get("needs_signer",false) is bool: return false
		if not valid_mark(row): return false
		var bed=row.get("bed")
		if not (bed is int or bed is float) or not is_finite(float(bed)) or bed!=floor(float(bed)) or bed<0 or bed>7 or slots.has(int(bed)): return false
		slots[int(bed)]=true
	for peer in s.activities:
		if not peer is String or not peer.is_valid_int() or int(peer)<1: return false
		var task=s.activities[peer]
		if not task is Dictionary: return false
		var action=task.get("action","")
		if task.has("subject"):
			if action!="register" or typeof(task.subject) not in [TYPE_INT,TYPE_FLOAT]: return false
			if not is_finite(float(task.subject)) or task.subject!=int(task.subject) or not s.live.has(str(int(task.subject))): return false
		if action not in DURATIONS or task.get("station","")!={"register":"register","medical":"medical","take":"meal","eat":"safe_meal_table"}[action]: return false
		var started=task.get("started")
		if not (started is int or started is float) or not is_finite(float(started)) or started<0: return false
	var scene=data.get("sleep_scene",{})
	if scene is Dictionary and scene.has("safe07_points"):
		var points=scene.safe07_points
		if not points is Dictionary or points.size()>8: return false
		for peer in points:
			if not peer is String or not peer.is_valid_int() or int(peer)<1: return false
			var at=points[peer]
			if not at is Array or at.size()!=3: return false
			for coordinate in at:
				if not (coordinate is int or coordinate is float) or not is_finite(float(coordinate)): return false
		for field in ["started","serial","duration"]:
			var number=scene.get(field)
			if not (number is int or number is float) or not is_finite(float(number)) or number<0: return false
		if scene.duration>10 or scene.get("nightmare")!=false: return false
	return true

static func valid_mark(row: Dictionary) -> bool:
	return not row.has("rested_sticks") or (row.rested_sticks is bool and (not row.rested_sticks or row.meal and row.meal_taken))

func reset():
	for band in worn.values():
		if is_instance_valid(band): band.queue_free()
	worn.clear()
	if is_instance_valid(transfer): transfer.queue_free()
	transfer=null
	if is_instance_valid(service_view): service_view.queue_free()
	service_view=null
	if is_instance_valid(fittings): fittings.queue_free()
	fittings=null; afterimage=null; own_patient=""
	if is_instance_valid(counters): counters.queue_free()
	counters=null; pending_serving.clear()
	hall.gates.clear()
	if is_instance_valid(hot): hot.queue_free()
	hot=null
	for dish in bowls.values()+serving_bowls:
		if is_instance_valid(dish): dish.queue_free()
	map_id=0; work.clear(); ready.clear(); bowls.clear(); serving_bowls.clear(); actors.clear(); staff_work.clear()

func setup(chapter):
	c=chapter
	if not enabled() or not is_instance_valid(c.map): return
	if map_id==c.map.get_instance_id(): return
	map_id=c.map.get_instance_id(); work.clear(); ready.clear(); bowls.clear(); serving_bowls.clear(); actors.clear(); staff_work.clear()
	for actor in c.map.get_children():
		if actor.has_meta("resident_index"): actors[int(actor.get_meta("resident_index"))]=actor
	hall.setup(c)
	hot=Node3D.new(); hot.name="KitchenPass"
	c.map.add_child(hot)
	hot.transform=Hall.pass_pose(c.map)
	if c.game.authority:
		migrate()
		if c.model.data.has("safe07_dispatch"):
			# Reports survive a restart, attendance never does.
			var ride=c.model.data.safe07_dispatch
			ride.erase("full_at"); ride.aboard=0; ride.party=0
		c.model.data.safe07.activities={}; c.model.data.safe07.live={}
		# Saved peer ids and camera positions are not valid consent in a new
		# session. Preserve personal care; everyone settles again.
		if c.model.data.get("sleep_scene",{}).has("safe07_points"): c.model.data.erase("sleep_scene")
		# The initial room doors start open. Existing night saves resume with
		# the doors closed but require fresh personal bed consent after loading.
		for door in DOORS:
			if not c.model.data.flags.has(door+"_open"):
				c.model.data.flags[door+"_open"]=c.model.data.stage=="intake"
				c.model.data.flags[door+"_angle"]=PI*.5 if c.model.data.stage=="intake" else 0.0
		refresh_live()
		c.public=c.model.public_view()
	fittings=load("res://scripts/campaign/safe07_fittings.gd").new()
	c.map.add_child(fittings); fittings.install(c)
	transfer=preload("res://scripts/campaign/safe07_transfer.gd").new()
	c.map.add_child(transfer); transfer.install(c)
	counters=CounterService.new(); c.map.add_child(counters); counters.setup(actors,hot)
	service_view=load("res://scripts/campaign/intake_band.gd").new()
	c.map.add_child(service_view); service_view.setup(c)
	pending_serving.clear()
	for slot in range(8):
		var dish=bowl(); hot.add_child(dish); dish.position=rack_position(slot); serving_bowls.append(dish)
	afterimage=Afterimage.new(); fittings.add_child(afterimage); afterimage.install(self)

func migrate():
	if c.model.data.has("safe07"): return
	# Preserve the old counter stamps. A shared receipt is not a personal meal.
	var flags=c.model.data.flags
	c.model.data["safe07"]={"version":VERSION,"profiles":{},"live":{},"activities":{},"legacy":{"register":bool(flags.get("register",false)),"medical":bool(flags.get("medical",false)),"meal":bool(flags.get("meal",false))}}

func token(id: int) -> String:
	return str(c.member_tokens.get(id,"")) if c.game.players.has(id) else ""

func profile(id: int) -> Dictionary:
	var stable=token(id)
	if stable.length()!=64: return {}
	var s=c.model.data.safe07
	if not s.profiles.has(stable):
		var legacy=s.legacy
		# Only a pre-profile night already spent here is past dinner. Never
		# copy the previous party's meal onto a new wristband during intake.
		var stage=c.model.data.stage
		var saved_night=stage=="safe_night" and c.model.data.get("members",{}).get(stable,{}).get("stage","")=="safe_night"
		var ate=legacy.meal and (stage=="morning" or saved_night)
		s.profiles[stable]={"register":legacy.register,"medical":legacy.medical,"meal_taken":ate,"meal":ate,"bed":-1,"injury":{}}
	return s.profiles[stable]

func live_row(id: int) -> Dictionary:
	return c.public.get("safe07",{}).get("live",{}).get(str(id),{})

func refresh_live() -> bool:
	var s=c.model.data.safe07; var previous=s.live; var claimed={}; var next={}
	var ids=c.game.players.keys(); ids.sort()
	var bands=Replacement.project(c.model.data,c.member_tokens,c.game.roster)
	# A lower ENet number is not a claim on another resident's bed. Keep
	# live assignments first, then honour unoccupied beds from saved profiles
	# before handing out spare places. A reused peer ID needs its own band.
	var residents={}
	for id in ids:
		var row=profile(id)
		if row.is_empty(): continue
		residents[id]=row
		var bed=int(row.bed)
		var prior=previous.get(str(id),{})
		if bed>=0 and prior.get("bed")==bed and prior.get("serial")==bands[str(id)].serial:
			claimed[bed]=id
	for id in residents:
		var bed=int(residents[id].bed)
		if bed>=0 and not claimed.has(bed): claimed[bed]=id
	var injury=c.model.data.get("five_day",{}).get("injury",{})
	for id in residents:
		var row=residents[id]
		var bed=int(row.bed)
		if claimed.get(bed)!=id:
			bed=-1
			for slot in BED_KEYS.size():
				if not claimed.has(slot): bed=slot; break
		if bed<0: continue
		claimed[bed]=id; row.bed=bed
		next[str(id)]={"register":row.register,"medical":row.medical,"meal_taken":row.meal_taken,"meal":row.meal,"bed":bed,"ready":ready.has(id)}
		next[str(id)].serial=bands[str(id)].serial
		if not row.register and residents.size()>1 and injury.get("token","")==token(id):
			next[str(id)].needs_signer=true
		if row.get("rested_sticks",false): next[str(id)].rested_sticks=true
	s.live=next
	var was_fed=c.model.flag("meal")
	if c.model.data.stage=="intake": refresh_care_flags()
	return previous!=next or was_fed!=c.model.flag("meal")

static func dinners_finished(live: Dictionary) -> int:
	var count=0
	for peer in live:
		var row=live[peer]
		if row.get("meal_taken",false) and row.get("meal",false): count+=1
	return count

static func dinner_wait(view: Dictionary) -> String:
	var live=view.safe07.live
	var count=dinners_finished(live)
	if count==live.size(): return "等同伴入场"
	return "已吃完 %d/%d，等同伴用餐"%[count,live.size()]

func refresh_care_flags():
	var live=c.model.data.safe07.live
	var assigned=not live.is_empty() and live.size()==c.game.players.size()
	var rows=live.values()
	for field in ["register","medical"]:
		c.model.data.flags[field]=assigned and rows.all(func(row):return row[field])
	c.model.data.flags.meal=assigned and dinners_finished(live)==live.size()
	# A departing diner may also be the last outstanding one. Keep the
	# shared evidence separate from each person's bowl and nutrition.
	if c.model.flag("meal") and not c.model.has_fact("meal"):
		c.model.fact("meal","晚餐票 · 12",c.model.dinner_text())

func care_complete() -> bool:
	return c.model.flag("register") and c.model.flag("medical") and c.model.flag("meal")

# A restored night waits for fresh bed consent. Someone joining that wait
# may still need a counter, but a running sleep shot must finish untouched.
func reopen_intake() -> bool:
	var data=c.model.data
	if data.stage!="safe_night" or data.get("sleep_scene",{}).has("safe07_points") or data.safe07.live.is_empty(): return false
	refresh_care_flags()
	if care_complete(): return false
	c.model.transition("intake")
	return true

func hands_busy(id: int) -> bool:
	var row=live_row(id)
	return row.get("meal_taken",false) and not row.get("meal",false) or c.public.get("safe07",{}).get("activities",{}).has(str(id)) or (
		is_instance_valid(service_view) and service_view.settle>0. and id==c.game.multiplayer.get_unique_id())

func owns_station(action: String,station: String) -> bool:
	return {"register":"register","medical":"medical","take":"meal","eat":"safe_meal_table"}.get(action,"")==station or action=="bed" and station in BED_KEYS

# Looking at a counter (2.5 m) and reaching across it are separate.
# The left-click intercom still uses the wider sight range.
func in_reach(p,station: String,range_limit: float=2.0) -> bool:
	if station=="meal": range_limit=minf(range_limit,1.43)
	return c.Reach.accessible(p,c.targets[station],range_limit)

func reach_tip(station: String) -> String:
	if in_reach(c.game.local_player,station): return ""
	return {"register":"靠近接待台","medical":"靠近医务台","meal":"靠近配餐口","safe_meal_table":"靠近餐桌上的蓝餐垫"}.get(station,"走近床边")

func offer(station: String,prompt: String) -> String:
	var tip=reach_tip(station)
	return prompt if tip.is_empty() else tip

func operable(id: int,station: String,range_limit: float=2.0) -> bool:
	if not enabled() or c.paused or c.failure or not c.game.players.has(id): return false
	if token(id).length()!=64 or not c.targets.has(station): return false
	if id!=1 and not c.ready_peers.has(id): return false
	var p=c.game.players[id]
	if p.downed or p.captured or p.hidden or p.traversing or p.lift_riding or p.revive_target!=0 or p.health<=0: return false
	return c.targets[station].is_visible_in_tree() and in_reach(p,station,range_limit)

func handles(action: String) -> bool:
	return enabled() and action in ["safe07","intake","sleep","wake"]

# A clerk issues the band to the applicant, not to the hand holding the
# pen. A helper first signs their own line, then the injured resident's.
static func applicant(live: Dictionary,id: int) -> int:
	var self_row=live.get(str(id),{})
	if self_row.is_empty() or self_row.get("needs_signer",false): return 0
	if not self_row.get("register",false): return id
	for peer in live:
		if live[peer].get("needs_signer",false): return int(peer)
	return 0

func valid_signature(id: int) -> bool:
	var job=work.get(id,{})
	if job.get("action","")!="register" or c.model.data.stage!="intake": return false
	var live=c.model.data.safe07.live
	if applicant(live,id)!=job.subject or token(job.subject)!=job.subject_token: return false
	if live[str(job.subject)].serial!=job.serial: return false
	if not operable(id,"register") or not operable(job.subject,"register"): return false
	return c.game.players[id].global_position.distance_to(job.position)<=.9 and not c.Household.carrying(c.model.data,id)

func perform(id: int,action: String,value: String,station: String):
	if not c.game.authority: return
	if action!="safe07":
		c.send_message(id,"请在接待台、医务台、餐桌和床边亲手办理。"); return
	if value=="knock": Knock.strike(self,id,station); return
	if value=="rest_sticks":
		if station!="safe_meal_table" or not operable(id,station): return
		var owner=profile(id)
		if not can_mark(c.model.data,owner) or work.has(id) or ready.has(id): return
		owner.rested_sticks=true
		commit()
		return
	var subject=id
	if value.begins_with("assist:"):
		subject=int(value.get_slice(":",1))
		if subject<=0 or subject==id: return
		value="register"
	if c.model.data.stage=="morning" or not owns_station(value,station) or not operable(id,station): return
	refresh_live()
	var row=profile(id)
	if row.is_empty(): return
	if work.has(id): return
	if value in DURATIONS and work.values().any(func(task):return task.station==station):
		if value=="eat": c.send_message(id,"等同伴用完这副餐具。"); return
		c.send_message(id,"医护正在照看同伴，稍等一下。" if value=="medical" else "工作人员正在接待同伴，稍等一下。"); return
	if value=="bed": settle(id,station); return
	if c.model.data.stage!="intake": return
	if value=="register":
		if Roll.pending(c.model.data) or applicant(c.model.data.safe07.live,id)!=subject: return
		if not operable(subject,station): c.send_message(id,"请伤员一起到接待台核对腕带。"); return
		if row.meal_taken and not row.meal: c.send_message(id,"先用完手里的晚餐。"); return
	if value!="register" and not row.register: c.send_message(id,"先到接待员那里核对保管清单。"); return
	if value=="medical" and row.medical: c.send_message(id,"陈医生：体检结束，去领一碗热饭吧。"); return
	if value in ["take","eat"] and not row.medical: c.send_message(id,"配餐员：先接受陈医生检查，饭给你留着。"); return
	if value=="take":
		if row.meal_taken: c.send_message(id,"配餐员：你那一份已经领过了，端到餐桌上慢慢吃。"); return
	if value=="eat" and (not row.meal_taken or row.meal):
		c.send_message(id,"先到配餐员面前领热饭。" if not row.meal_taken else "你已经吃完这份热饭了。"); return
	if c.Household.carrying(c.model.data,id): c.send_message(id,"先把手中的东西放下。"); return
	work[id]={"token":token(id),"action":value,"station":station,"elapsed":0.0,"position":c.game.players[id].global_position}
	var activity={"action":value,"station":station,"started":float(c.model.data.total_time)}
	if value=="register":
		var serial=c.model.data.safe07.live[str(subject)].serial
		if not c.signatures.start(c,id,"safe07",value,station,serial,DURATIONS.register):
			work.erase(id); return
		work[id].subject=subject; work[id].subject_token=token(subject); work[id].serial=serial
		work[id].elapsed=c.signatures.jobs[id].seconds
		activity.subject=subject
		activity.started=maxf(0.,activity.started-work[id].elapsed)
	c.model.data.safe07.activities[str(id)]=activity
	var speech=value
	if value=="medical" and CounterService.record_for(c.model.data,token(id)).is_empty():
		speech="medical_routine"
	if LINES.has(speech): say(id,LINES[speech][0],LINES[speech][1],station)
	commit()

func finish_work(id: int,task: Dictionary):
	var row=profile(id); var p=c.game.players[id]
	match task.action:
		"register":
			row.register=true
			preload("res://scripts/campaign/night_line.gd").register(c.model)
			if c.model.flag("convoy_relief_credit") and not c.model.flag("convoy_credit_claimed"):
				c.model.data.custody.aid=int(c.model.data.custody.get("aid",0))+1; c.model.data.flags.convoy_credit_claimed=true
			c.model.fact("receipt","SAFE-07 接待",c.model.receipt_text())
			var number=str(c.model.data.safe07.live[str(id)].serial).trim_prefix("S-")
			say(id,"接待员",preload("res://scripts/dialogue/story_speech_sequence.gd").sentence("safe07_registration",number),"register")
		"medical":
			var injury=c.model.data.get("five_day",{}).get("injury",{}).duplicate(true)
			if str(injury.get("token",""))!=token(id): injury={}
			var before=float(p.health)
			row.injury={"before":before,"after":p.max_health(),"arrival_record":injury,"examined_at":float(c.model.data.total_time)}
			p.health=p.max_health(); p.stamina=p.max_stamina(); c.vitals.remember(p); row.medical=true
			c.model.fact("medic","陈医生 / 体检签名",c.model.SAFE07_EXAM)
			var summary=LINES.medical_routine_done if CounterService.record_for(c.model.data,token(id)).is_empty() else LINES.medical_done
			say(id,summary[0],summary[1],"medical")
		"take": row.meal_taken=true
		"eat":
			row.meal=true
			var n=c.Nutrition.state(c.model.data,id)
			n.hunger=minf(100,float(n.hunger)+55); n.hydration=minf(100,float(n.hydration)+45)
			p.health=minf(p.max_health(),p.health+12); p.stamina=p.max_stamina(); c.vitals.remember(p)
			c.game.sound.spatial("cloth",p.global_position,-27)
	var title={"register":"签收保管清单","medical":"入区体检","take":"领取晚餐","eat":"用完晚餐"}
	c.model.task_completed.emit(title[task.action],id)

func say(id: int,speaker: String,text: String,station: String):
	c.model.record_dialogue(speaker,text,id,station)

func commit():
	refresh_live()
	c.model.data.revision=int(c.model.data.get("revision",0))+1
	c.public=c.model.public_view(); c.model.save_game(); c.sync_state()

func room_for(bed: int) -> String:
	return Knock.room_for(bed)

func inside_room(p,bed: int) -> bool:
	var at=c.map.to_local(p.global_position)
	var room=Hall.ROOMS[DOORS.find(room_for(bed))]
	return absf(at.y)<.65 and room.has_point(Vector2(at.x,at.z))

func door_closed(door: String) -> bool:
	var pivot=c.door_pivot(door)
	return is_instance_valid(pivot) and not c.model.flag(door+"_open") and absf(pivot.rotation.y)<.06

func settle(id: int,station: String):
	var row=profile(id); var bed=int(row.bed)
	if bed<0 or station!=BED_KEYS[bed]: c.send_message(id,"这张床留给同伴，你的床在另一侧。"); return
	if not row.register or not row.medical or not row.meal: c.send_message(id,"先核对清单、检查伤口并吃过热饭，再安心睡觉。"); return
	if not ready.has(id) and not c.model.flag("meal"): c.send_message(id,dinner_wait(c.model.data)); return
	if not inside_room(c.game.players[id],bed): return
	if not door_closed(room_for(bed)): c.send_message(id,"先亲手关好寝室门，再上床休息。"); return
	if ready.has(id):
		c.furniture.release(id,false)
	else:
		if not c.furniture.session(id).is_empty(): return
		ready[id]={"token":token(id),"bed":bed}
		c.furniture.enter(c.game.players[id],{"key":"ward","bed":true,"point":c.map.to_global(BED_POINTS[bed]),"yaw":0.},"ward")
	commit()

func door_changed(id: int,key: String):
	if not enabled() or key not in DOORS or not c.game.authority: return
	Knock.opened(c.model,key)
	for peer in ready.keys():
		if room_for(int(ready[peer].bed))==key: c.furniture.release(peer,false)
	commit()

func begin_sleep():
	var points={}
	for id in c.game.players:
		var bed=int(profile(id).bed); var at=c.map.to_global(BED_POINTS[bed])
		points[str(id)]=[at.x,at.y,at.z]
	# This is the sole legacy stage transition. All individual care, physical
	# door closure and fresh bed consent have already passed the host checks.
	if c.model.data.stage=="intake": c.model.act("sleep","",{"id":1,"station":"sleep"})
	if c.model.data.stage!="safe_night": return
	c.model.data["sleep_scene"]={"serial":float(c.model.data.total_time),"started":float(c.model.data.total_time),"duration":7.2,"nightmare":false,"station":"sleep","owner":0,"safe07_points":points,"beds":c.furniture.hand_over("ward")}
	ready.clear(); commit(); c.update_stage()

func sleep_point(p) -> Vector3:
	var points=c.public.get("sleep_scene",{}).get("safe07_points",{})
	var at=points.get(str(p.peer_id),[])
	return Vector3(at[0],at[1],at[2]) if at.size()==3 else p.global_position+Vector3.UP*.6

func tick(delta: float):
	if not enabled(): return
	if c.game.authority:
		var dirty=refresh_live()
		var reopened=reopen_intake()
		if c.model.data.stage=="morning":
			for row in c.model.data.safe07.get("knocks",{}).values():
				if Knock.deliver(c.model,row): dirty=true
		for id in work.keys():
			var task=work[id]
			if task.action=="register":
				if not c.signatures.jobs.has(id) or not valid_signature(id):
					c.signatures.stop(id)
					work.erase(id); c.model.data.safe07.activities.erase(str(id)); dirty=true; continue
				task.elapsed=c.signatures.jobs[id].seconds
			elif token(id)!=task.token or not operable(id,task.station) or c.game.players[id].global_position.distance_to(task.position)>.9:
				work.erase(id); c.model.data.safe07.activities.erase(str(id)); dirty=true; continue
			else: task.elapsed+=delta
			if task.elapsed>=DURATIONS[task.action]:
				if task.action=="register": c.signatures.stop(id,true)
				finish_work(task.get("subject",id),task); work.erase(id); c.model.data.safe07.activities.erase(str(id)); dirty=true
		for id in ready.keys():
			var slot=int(ready[id].bed)
			var player=c.game.players.get(id)
			var valid=is_instance_valid(player) and token(id)==ready[id].token and int(profile(id).bed)==slot and door_closed(room_for(slot))
			var row=c.model.data.get("furniture_sessions",{}).get(str(id),{})
			if not valid or row.get("night","")!="ward" or player.revive_target!=0 or player.health<=0 or (float(c.model.data.total_time)-float(row.started)>1. and player.position.distance_to(c.map.to_global(BED_POINTS[slot]))>.3):
				c.furniture.release(id,false)
				ready.erase(id); dirty=true
		if dirty or reopened: commit()
		if reopened: c.update_stage()
		var scene=c.model.data.get("sleep_scene",{})
		if c.model.data.stage=="safe_night" and scene.has("safe07_points"):
			if float(c.model.data.total_time)-float(scene.started)>=float(scene.duration):
				c.model.act("wake","",{}); commit(); c.update_stage()
		elif c.model.data.stage in ["intake","safe_night"] and not c.game.players.is_empty() and c.game.players.keys().all(func(id):return ready.has(id) and c.furniture.in_bed(id,"ward")):
			if care_complete(): begin_sleep()
	if is_instance_valid(transfer) and transfer.follow(c): return
	visuals(delta)

static func table_busy(view: Dictionary) -> bool:
	return view.safe07.get("activities",{}).values().any(func(job):return job.action=="eat")

# The empty seat is personal. A second guest still uses the real mat and
# cannot be interrupted or have their meal marked on someone else's behalf.
static func can_mark(view: Dictionary,row: Dictionary) -> bool:
	if view.stage!="intake" or not row.get("meal",false) or not row.get("meal_taken",false): return false
	if row.get("rested_sticks",false) or row.get("ready",false): return false
	return not table_busy(view)

func hint(key: String) -> String:
	if not enabled(): return ""
	var primary=station_hint(key)
	if not is_instance_valid(afterimage): return primary
	var verb=afterimage.shortcut(self,key)
	if verb.is_empty(): return primary
	return (primary+"  " if not primary.is_empty() else "")+"[ 左键 ] "+verb

func station_hint(key: String) -> String:
	if c.public.stage=="morning":
		if key in DOORS:
			var prompt="[ E ] 关门" if c.public.flags.get(key+"_open",false) else "[ E ] 开门"
			if Knock.local(self,key) and Knock.listening(c.public.safe07.get("knocks",{}).get(key,{}),c.public.total_time):
				prompt+="  [ 左键 ] 敲门"
			return prompt
		match key:
			"register": return "窗口已关闭"
			"medical": return "陈医生不在。桌上立着换班牌。"
			"meal": return "[ E ] 看看剩下的那一份" if not c.public.evidence.has("morning_list") else "[ E ] 找配餐员"
			"morning_log": return "[ E ] 核对门禁时间" if not c.public.evidence.has("morning_log") else "08:20    陈医生在隔离区"
			"alarm": return "七号梯已放行" if c.public.has("safe07_dispatch") else "[ E ] 接听 · 查看录像" if c.public.evidence.has("morning_log") and c.public.evidence.has("morning_list") else "[ E ] 接通值守台"
		return ""
	if key not in ["register","medical","meal","safe_meal_table"] and key not in BED_KEYS: return ""
	var id=c.game.multiplayer.get_unique_id()
	var row=live_row(id)
	if row.is_empty(): return "等候分配床位"
	var activity=c.public.safe07.get("activities",{}).get(str(id),{})
	if not activity.is_empty() and activity.station==key:
		return {"register":"按住 E 签名，松开停笔","medical":"伸出手臂…","take":"接过热饭…","eat":"热气扑在脸上。"}[activity.action]
	if key!="register" and not row.get("register",false): return "先到接待台登记"
	if key not in ["register","medical"] and not row.get("medical",false): return "先到医务台找陈医生"
	if key=="register":
		if row.get("needs_signer",false): return "在台前等队友代签，核对你的腕带"
		if Roll.pending(c.public): return offer(key,"[ E ] 翻开昨晚的交班簿")
		var subject=applicant(c.public.safe07.live,id)
		if subject==0: return ""
		if subject!=id: return offer(key,"[ 按住 E ] 替伤员 "+live_row(subject).serial+" 签接待登记单")
		return offer(key,"[ 按住 E ] 核对清单，签接待登记单")
	if key=="medical": return offer(key,"[ E ] 接受陈医生检查") if not row.get("medical",false) else ""
	if key=="meal": return offer(key,"[ E ] 接过碗和餐票") if not row.get("meal_taken",false) else ""
	if key=="safe_meal_table":
		if row.get("meal",false): return offer(key,"[ 左键 ] 在对面的碗上横放筷子") if can_mark(c.public,row) else ""
		if not row.get("meal_taken",false): return "先到配餐台领饭"
		if table_busy(c.public): return "同伴正在吃饭，稍等一下"
		return offer(key,"[ E ] 放下饭碗吃饭")
	if key in BED_KEYS:
		if BED_KEYS.find(key)!=int(row.get("bed",-1)): return "同伴的床"
		if not row.get("meal",false): return "吃过热饭，再回床边休息"
		if not row.get("ready",false) and not c.public.flags.get("meal",false): return dinner_wait(c.public)
		if c.public.flags.get(room_for(int(row.bed))+"_open",false): return "先从里面关好寝室门"
		return "[ Esc ] 起身" if row.get("ready",false) else offer(key,"[ E ] 上床休息")
	return ""

func input(key: String,code: int) -> bool:
	if not enabled(): return false
	if code==MOUSE_BUTTON_LEFT and is_instance_valid(afterimage) and afterimage.touch(self,key): return true
	if c.public.stage=="morning":
		if code!=MOUSE_BUTTON_LEFT or not Knock.local(self,key): return false
		if Knock.listening(c.public.safe07.get("knocks",{}).get(key,{}),c.public.total_time):
			c.request("safe07","knock",key)
		return true
	if key=="safe_meal_table" and code in [KEY_E,MOUSE_BUTTON_LEFT]:
		var row=live_row(c.game.multiplayer.get_unique_id())
		if row.get("meal",false):
			if code==MOUSE_BUTTON_LEFT and can_mark(c.public,row):
				var tip=reach_tip(key)
				if tip.is_empty(): c.request("safe07","rest_sticks",key)
				else: c.message(tip,2.,"activity")
			return true
	if code!=KEY_E: return false
	var action={"register":"register","medical":"medical","meal":"take","safe_meal_table":"eat"}.get(key,"")
	if key in BED_KEYS: action="bed"
	if action.is_empty(): return false
	var row=live_row(c.game.multiplayer.get_unique_id())
	var completed={"register":"register","medical":"medical","take":"meal_taken"}.get(action,"")
	var opening=key=="register" and Roll.pending(c.public)
	if key!="register" and not completed.is_empty() and row.get(completed,false): return true
	if key=="register" and row.get("needs_signer",false): return true
	var tip=reach_tip(key)
	if not tip.is_empty(): c.message(tip,2.,"activity")
	elif opening: c.open_panel(Roll.KEY)
	elif key=="register":
		var id=c.game.multiplayer.get_unique_id()
		var subject=applicant(c.public.safe07.live,id)
		if subject>0: c.signatures.press(c,"safe07","register" if subject==id else "assist:"+str(subject),key)
	else: c.request("safe07",action,key)
	return true

func bowl() -> Node3D:
	var root=Node3D.new()
	var vessel=Setting.porcelain()
	# Stamps from the pass and the opposite setting face the actual guest.
	vessel.rotation.y=-PI*.5
	root.add_child(vessel)
	CounterService.fill_bowl(root)
	return root

# The same motion may start again before its old deadline. Release the
# previous actor as soon as the host drops that job, even on a client.
func release_counters(active: Dictionary,live: Dictionary):
	for peer in staff_work.keys():
		var old=staff_work[peer]
		if active.get(peer,{}).get("started",-1)==old.started: continue
		staff_work.erase(peer)
		var actor=actors.get(old.index)
		if is_instance_valid(actor) and actor.action==old.motion:
			actor.action_until=actor.clock
		var field="meal_taken" if old.action=="take" else old.action
		if not live.get(str(old.get("subject",peer)),{}).get(field,false):
			c.dialogue_audio.cancel_service(int(peer),old.station)

func visuals(delta: float):
	if is_instance_valid(fittings):
		fittings.sync(c.public)
		for slot in fittings.slots.values(): slot.sync(c)
		fittings.ward.sync(c)
		fittings.intercom.sync(c)
	var live=c.public.get("safe07",{}).get("live",{}); var active_work=c.public.get("safe07",{}).get("activities",{})
	release_counters(active_work,live)
	var taken=live.values().filter(func(row):return row.get("meal_taken",false)).size()
	# The particular serving moved by the attendant becomes this player's
	# carried bowl only after the host has committed that real portion.
	if not pending_serving.is_empty():
		var peer=int(pending_serving.peer)
		var row=live.get(str(peer),{})
		var slot=int(pending_serving.slot)
		if row.get("meal_taken",false) and not row.get("meal",false) and c.game.players.has(peer) and not bowls.has(peer):
			bowls[peer]=serving_bowls[slot]
			serving_bowls[slot]=bowl(); hot.add_child(serving_bowls[slot])
		if not active_work.has(str(peer)) or active_work[str(peer)].action!="take":
			pending_serving.clear()
	for slot in range(serving_bowls.size()):
		if is_instance_valid(serving_bowls[slot]):
			serving_bowls[slot].position=rack_position(slot)
			if c.public.stage=="morning":
				if slot==0: serving_bowls[slot].position=HotPlate.EXTRA
				serving_bowls[slot].visible=slot==0 and Afterimage.on_pan(c.public)
			else: serving_bowls[slot].visible=slot>=taken
	for id in bowls.keys():
		if not c.game.players.has(id) or not live.has(str(id)) or not live[str(id)].meal_taken or live[str(id)].meal:
			if is_instance_valid(bowls[id]): bowls[id].queue_free()
			bowls.erase(id)
	for id in worn.keys():
		if not c.game.players.has(id) or not live.get(str(id),{}).get("register",false):
			if is_instance_valid(worn[id]): worn[id].queue_free()
			worn.erase(id)
	for id in c.game.players:
		var row=live.get(str(id),{}); var p=c.game.players[id]
		if row.get("register",false) and not p.local and is_instance_valid(p.avatar):
			if not is_instance_valid(worn.get(id)) or worn[id].get_parent()!=p.avatar:
				worn[id]=preload("res://scripts/campaign/ward_band.gd").wear(p.avatar,Replacement.personal(c.public,id).serial)
		if not row.get("meal_taken",false) or row.get("meal",false): continue
		if not is_instance_valid(bowls.get(id)):
			# A reconnect reconstructs only an already-authorized uneaten dish.
			bowls[id]=bowl(); c.map.add_child(bowls[id])
		var yaw=p.yaw if p.local else p.target_yaw
		var task=active_work.get(str(id),{})
		var at=p.global_position+Vector3(.20,1.02,-.32).rotated(Vector3.UP,yaw)
		var dish=bowls[id]
		dish.global_basis=c.map.global_basis
		var food=dish.get_node("RiceAndStew")
		if task.get("action","")=="eat":
			at=service_view.place.to_global(Vector3(0,.041,0))
			var bite=clampf((float(c.public.total_time)-float(task.started))/DURATIONS.eat,0.,1.)
			var portion=1.-(smoothstep(.14,.28,bite)+smoothstep(.44,.56,bite)+smoothstep(.72,.89,bite))/3.
			Setting.set_portion(food,portion)
		else: Setting.set_portion(food,1.)
		dish.global_position=at; dish.visible=not p.downed and not p.hidden
	var registering=false; var medical_active=false; var meal_active=false
	for id in active_work:
		var task=active_work[id]
		if task.action=="eat":
			# A diner at the table is not being served at the distant counter.
			continue
		var index=0 if task.action=="register" else 1 if task.action=="medical" else 2
		var actor=actors.get(index)
		if not is_instance_valid(actor): continue
		if not staff_work.has(id):
			var motion="inspect" if index==1 else "offer"
			staff_work[id]={"index":index,"motion":motion,"started":task.started,"action":task.action,"station":task.station}
			if task.has("subject"): staff_work[id].subject=task.subject
			actor.play_action(motion,DURATIONS[task.action])
		if not is_instance_valid(counters): continue
		var age=maxf(0,float(c.public.total_time)-float(task.started))
		if index==0:
			registering=true
			counters.sign(actor,fittings.ward.form,age,DURATIONS.register)
		elif index==1:
			medical_active=true
			var patient=patient_token(int(id))
			counters.mark_medical(actor,c.game.players.get(int(id)),CounterService.record_for(c.public,patient),age,DURATIONS.medical)
		elif index==2 and taken<serving_bowls.size():
			meal_active=true
			pending_serving={"peer":int(id),"slot":taken}
			counters.serve(actor,serving_bowls[taken],rack_position(taken),age,DURATIONS.take)
	if is_instance_valid(counters):
		if not registering: counters.idle(0,actors.get(0))
		if not medical_active: counters.idle(1,actors.get(1))
		if c.public.stage=="morning": counters.breakfast(actors.get(2))
		elif not meal_active: counters.idle(2,actors.get(2))
	if is_instance_valid(fittings):
		fittings.ward.pass_rail.follow(c.public,serving_bowls)
	if is_instance_valid(service_view):
		var local_id=c.game.multiplayer.get_unique_id()
		var local_task=active_work.get(str(local_id),{})
		for activity in active_work.values():
			if activity.get("subject",0)==local_id: local_task=activity
		var local_record=CounterService.record_for(c.public,patient_token(local_id))
		service_view.sync(c,local_task,live.get(str(local_id),{}),bowls.get(local_id),not local_record.is_empty(),delta)
	if is_instance_valid(afterimage): afterimage.sync(self,registering)

func patient_token(id: int) -> String:
	if c.game.authority: return token(id)
	if id==c.game.multiplayer.get_unique_id():
		if own_patient.is_empty() and not c.game.reconnect_token.is_empty():
			own_patient=preload("res://scripts/campaign/five_day_care_identity.gd").token(c,id)
		return own_patient
	return str(c.public.get("five_day",{}).get("world",{}).get("evacuation",{}).get("live",{}).get(str(id),""))

func rack_position(slot: int) -> Vector3:
	return HotPlate.well(slot)
