extends RefCounted
const FieldInput=preload("res://scripts/field_mouse.gd")
## The last transfer, campaign only. Authority keeps the actual identity in
## subway.truth. A blank paper is not a negative test, even on a late join.
const NURSE="cast/psx/Character_24_Female_Doctor"
const Physical=preload("res://scripts/campaign/physical_items.gd")
const Pass=preload("res://scripts/boarding_pass.gd")
const SAMPLE=1.25
const LOOK=.52
const RANGE=3.15
const FOLLOW="ward_ticket"
const LOST=3.65
const SEATS=["A","B","C","D"]
const Replacement=preload("res://scripts/campaign/replacement.gd")
var gaze={}
var last_beat=-1
var last_ticket=-1
var handoff=-1.
var interior: Camera3D

func clear():
	end_shot()
	gaze.clear()
	last_ticket=-1; last_beat=-1; handoff=-1.

static func station(i: int) -> Vector3:
	return Vector3([-4.24,-2.78,-4.08,-2.37][i],0,47.85+i*2.46)

static func key(i: int) -> String:
	return "person_n"+str(i)

static func passenger(m: Dictionary,target: String) -> Dictionary:
	if m.has("escort") and target.begins_with("person_n"):
		for a in m.actors:
			if key(a.id)==target: return a
	return {}

# The first three offsets encode a unique issued band. The last three
# keep the short fourth beat, without allowing two peaks to overlap.
static func pattern(band: String) -> Array:
	var n=int(band.trim_prefix("S-"))
	var a=n/100
	var b=(n/10)%10
	var c=n%10
	return [5+a,22+b,39+c,57+(a+b)%8,74+(b+c)%8,91+(a+c)%5]

static func target(m: Dictionary,state: Dictionary={}) -> String:
	return m.get("reference_serial",state.get("replacement",{}).get("serial","重号"))

# Both strips are printed on the same six-tooth drum. A different patient
# must disagree by at least 11 px at two peaks even on the small foil.
# Sample only on the host, once. Stored prints (including old four-beat
# tickets) are never regenerated when changing trains or loading the save.
static func sample(m: Dictionary,copy: bool,start: int=0,worn: Dictionary={}) -> Array:
	if copy: return m.reference.duplicate()
	for step in Replacement.COUNT:
		var n=Replacement.FIRST+posmod(start+step*73,Replacement.COUNT)
		var serial_no="S-"+str(n)
		if worn.values().any(func(band): return band.get("serial")==serial_no): continue
		var trace=pattern(serial_no)
		if m.reference.size()!=trace.size(): return trace
		var clear=0
		for i in trace.size():
			if absi(int(m.reference[i])-trace[i])>=4: clear+=1
		if clear>=2: return trace
	return []

static func personal(state: Dictionary,peer: int) -> Dictionary:
	var m=state.metro
	var card=state.get("wristbands",{}).get(str(peer),{})
	if card.is_empty() and state.has("wristbands"): return {"serial":"待核","sample":[]}
	var number=card.get("serial","")
	var original=state.get("replacement",{}).get("serial",target(m))
	# A restored old ticket can carry the original, irregular print. Never
	# invalidate already observed nurse samples by drawing that print again.
	var own=m.reference if number.is_empty() or number==original else pattern(number)
	return {"serial":number if not number.is_empty() else "本人","sample":own}

static func create(s,roster: Array):
	var m=s.game.state.metro
	var count=2+mini(2,roster.size()/3)
	var real=s.game.rng.randi_range(0,count-1)
	m.escort=-1; m.issued=0
	var resident=Replacement.public_card(s.game.state)
	m.reference_serial=resident.serial
	m.reference_name=resident.name
	m.reference=pattern(resident.serial)
	m.actors=[]
	s.truth.clear()
	for i in count:
		s.truth[i]=i!=real
		m.actors.append({"id":i,"skin":NURSE,"name":"林护士","claim":roster[i%roster.size()],
			"pos":station(i),"yaw":PI/2,"mode":"waiting","step":0,"sample":[]})

static func signed_in(m,p) -> bool:
	return m.verified.get("p"+str(p.peer_id),false)

func retain_online(m: Dictionary,online: Dictionary):
	# Only project current employees. The next person to receive an old
	# connection number cannot inherit its stamp, gaze or reflection.
	for key in m.verified.keys():
		if str(key).begins_with("p") and not online.has(int(str(key).substr(1))): m.verified.erase(key)
	for id in gaze.keys():
		if not online.has(id): gaze.erase(id)
	for actor in m.actors:
		if not online.has(actor.claim): actor.claim=0

static func aimed(s,p,target: String,reach: float) -> bool:
	if p.downed or p.hidden or p.revive_target!=0: return false
	if p.focus_blocked or p.monitor or p.inventory.bag_open or p.death_until>s.game.state.elapsed: return false
	if not s.game._near(p,target,reach): return false
	return Physical.aimed(p,s.game.world.targets[target].area,reach)

# The destination, lights and glass can be read just by looking. Never use
# camera time accumulated on a prior service or while reading the ticket.
func focus(id: int,k: String,cycle: int,dt: float) -> float:
	var g=gaze.get(id,{})
	if g.get("target","")!=k or g.cycle!=cycle:
		g={"target":k,"time":0.,"cycle":cycle}
		gaze[id]=g
	g.time+=dt
	return g.time

func observe(s,dt: float):
	var m=s.game.state.metro
	for p in s.game.players.values():
		var k=p.task_target
		var id=p.peer_id
		if k not in Pass.FIELDS or m.inspected.has(k) or not aimed(s,p,k,Physical.Reach.LOOK_RANGE):
			gaze.erase(id)
			continue
		if focus(id,k,m.cycle,dt)<LOOK: continue
		gaze.erase(id)
		m.inspected[k]=true
		s.game.task_complete("核对列车"+Pass.PARTS[Pass.FIELDS.find(k)],id)
		s.game.broadcast_sound("scanner",s.game.world.targets[k].position)

static func take(s,p,a,dt: float):
	var m=s.game.state.metro
	if not signed_in(m,p) or not a.sample.is_empty() or not aimed(s,p,key(a.id),RANGE):
		p.hold_progress=0.; return
	p.hold_progress+=dt
	if p.hold_progress<SAMPLE: return
	p.hold_progress=0.
	# The sample is shared. The person holding the reader may be anyone,
	# including a late arrival after the original patient disconnected.
	var first=s.game.rng.randi_range(0,Replacement.COUNT-1)
	a.sample=sample(m,s.truth[a.id],first,s.game.state.get("wristbands",{}))
	s.game.task_complete("采集脉搏样本",p.peer_id)
	s.game.broadcast_sound("recorder_arm",a.pos+Vector3.UP*1.26)
	var count=m.actors.filter(func(other): return not other.sample.is_empty()).size()
	if count<=2:
		s.game.speech.emit_line("n"+str(a.id),a.name,"你还记得我家门牌吗？" if count==1 else "一零二。她刚才问你的。")

static func serial(m,i: int) -> String:
	return "%s:%s:%s"%[m.cycle,m.issued,i]

static func input(s,p,event) -> bool:
	if FieldInput.pressed(event)!=MOUSE_BUTTON_LEFT or s.game.pointer.blocked(): return false
	var m=s.game.state.metro
	if m.stage!="docked" or not s.game.pointer.gameplay(): return false
	var a=passenger(m,p.aim_target())
	if a.is_empty() or a.sample.is_empty() or not signed_in(m,p): return false
	if m.escort!=a.id and not boarded(s): s.game.request_action(FOLLOW,serial(m,a.id))
	return true

static func station_block(s,m,p,k: String) -> String:
	if k=="metro_depart":
		if m.escort<0: return "副票还在手里  ·  回站台接她"
		if not s.onboard(p.position): return "先上车"
		if m.inspected.size()!=3: return "车票还缺  %d  个孔"%(3-m.inspected.size())
		if not signed_in(m,p): return "回电梯旁登记脉搏"
		if m.actors[m.escort].mode!="boarded": return "等林护士上车"
		if m.actors.any(func(a): return a.mode=="returning"): return "等上一位退回站台"
		for ally in s.game.players.values():
			if not ally.captured and (not s.onboard(ally.position) or not signed_in(m,ally)): return "等同伴登记后上车"
	elif k=="metro_skip":
		if boarded(s): return "全员回到站台才能换车"
		if m.actors.any(func(a):return a.mode!="waiting"): return "等林护士退回站台"
	return ""

static func boarded(s) -> bool:
	return s.game.players.values().any(func(p): return not p.captured and s.onboard(p.position))

static func issue(s,p,request: String):
	var m=s.game.state.metro
	if not m.has("escort") or m.stage!="docked" or not signed_in(m,p) or boarded(s): return
	for a in m.actors:
		if serial(m,a.id)!=request or m.escort==a.id: continue
		if a.sample.is_empty() or a.mode!="waiting" or not aimed(s,p,key(a.id),RANGE): return
		m.escort=a.id; m.issued+=1
		s.game.task_complete("交付同行票根",p.peer_id)
		s.game.broadcast_sound("pickup",a.pos+Vector3.UP*1.24)
		s.game.speech.emit_line("n"+str(a.id),a.name,"你先上。我跟着你。")
		return

# Walk the same path out in reverse if everyone disembarks. Never teleport
# a follower out of a closed door or let a superseded stub board the train.
static func follow(s,a,aboard: bool,dt: float):
	var m=s.game.state.metro
	var mark=station(a.id)
	# Step out of the line before turning toward the doors. A diagonal
	# shortcut walks through the next nurse and takes over her target ray.
	var lane=Vector3(-1.32,0,move_toward(mark.z,52.,.78))
	var path=[mark,lane,Vector3(-1,0,52),Vector3(3.2,0,52),Vector3(3.46,0,55.1)]
	var end=path.size()-1
	if aboard and m.escort==a.id:
		if a.mode=="boarded": return
		if a.mode!="boarding":
			a.step=1 if a.mode=="waiting" else mini(end,a.step+1)
			a.mode="boarding"
			s.game.speech.emit_line("n"+str(a.id),a.name,"等一下，别关门。")
	elif a.mode=="waiting":
		var nearest=6.
		for p in s.game.players.values():
			var dist=a.pos.distance_to(p.position)
			if p.captured or dist>nearest: continue
			nearest=dist
			a.yaw=lerp_angle(a.yaw,atan2(p.position.x-a.pos.x,p.position.z-a.pos.z),1.-exp(-dt*3.45))
		return
	elif a.mode!="returning":
		a.step=end-1 if a.mode=="boarded" else maxi(0,a.step-1)
		a.mode="returning"
	var dest=path[a.step]
	var delta=dest-a.pos
	if delta.length()>.02: a.yaw=atan2(delta.x,delta.z)
	a.pos=a.pos.move_toward(dest,dt*2.15)
	if a.pos.is_equal_approx(dest):
		if a.mode=="boarding":
			if a.step==end: a.mode="boarded"; a.yaw=PI
			else: a.step+=1
		elif a.step==0: a.mode="waiting"; a.yaw=PI/2
		else: a.step-=1

static func jobs(guide,out,m):
	if m.escort>=0: return
	var candidates=[]
	for a in m.actors:
		if a.sample.is_empty(): candidates.append(a)
	if candidates.is_empty():
		# No spatial objective: the needle must not choose a person for you.
		out.append({"key":"choose_nurse","label":"对照脉搏  ·  选一人交票","optional":false,"pos":guide.game.local_player.position})
	for a in candidates:
		guide.add_task(out,key(a.id),"测脉搏  ·  林护士 "+SEATS[a.id])

# Use only public hold progress and ticket ownership for the performance.
func present(s,a,view,dt: float):
	var m=s.game.state.metro
	var sleeve=view.skeleton.get_node_or_null("PulseSleeve")
	if not sleeve:
		sleeve=preload("res://scripts/campaign/pulse_sleeve.gd").new()
		sleeve.attach(view,SEATS[a.id])
	var raised=false
	if a.mode=="waiting" and m.stage=="docked":
		for p in s.game.players.values():
			if p.hold_key==key(a.id) and p.hold_progress>0.:
				raised=true; break
	sleeve.present(m.escort==a.id,raised,a.mode,m.stage,dt)

func end_shot():
	if is_instance_valid(interior):
		interior.clear_current()
		interior.queue_free()
		interior=null

# Cut on the closing doors, keeping the camera relative to the carriage.
# Nothing is written back to the player's view, position or mouse controls.
func closeup(s,m,since: float):
	if m.stage not in ["departing","ambush"] or s.game.phase!="playing" or since<.34:
		end_shot()
		return
	if not is_instance_valid(interior):
		interior=Camera3D.new()
		s.refs.train.add_child(interior)
		interior.cull_mask=s.game.local_player.camera.cull_mask
		interior.position=Vector3(-.39,3.012,1.77)
		interior.rotation=Vector3(-.058,PI+.318,0)
		interior.make_current()
		var view=s.actors.get(str(m.escort))
		if is_instance_valid(view) and m.stage=="departing": view.play_action("offer",2.45)
	interior.fov=51.-smoothstep(.34,2.56,since)*4.
	if m.stage=="ambush":
		var t=smoothstep(.48,2.38,since)
		interior.fov-=18.*t
		interior.rotation.x=lerpf(-.058,.053,t)
		if since<2.16:
			var count=floori((since-.34)/.62)
			if count!=last_beat:
				last_beat=count
				s.game.sound.effect("heart",-7.,.88)
		elif last_beat!=-2:
			last_beat=-2
			s.game.sound.effect("threat",-14.,.72)

func feedback(s,dt: float):
	var g=s.game; var m=g.state.metro; var p=g.local_player
	if last_ticket!=m.issued:
		if last_ticket>=0: handoff=g.state.elapsed
		last_ticket=m.issued
	if not is_instance_valid(p): return
	if g.ui_block or g.hud.rules_visible or m.stage!="docked" or p.captured or p.downed or p.hidden or p.revive_target!=0 or not g.pointer.gameplay():
		if not g.authority: gaze.clear()
		return
	var target=p.aim_target()
	if not g.authority:
		# Cosmetic ring only. The host's ray alone can punch the ticket.
		if target in Pass.FIELDS and not m.inspected.has(target): focus(p.peer_id,target,m.cycle,dt)
		else: gaze.clear()
	var a=passenger(m,target)
	if a.is_empty() or not signed_in(m,p) or (a.sample.is_empty() and p.hold_progress<=0.): return
	var now=g.state.elapsed
	var phase=fmod(now,3.)/3.*100.
	var beat=-1
	var heard=m.reference if a.sample.is_empty() else a.sample
	for i in heard.size():
		if phase>=heard[i]: beat=i
	var index=floori(now/3.)*10+beat
	if beat>=0 and last_beat!=index:
		last_beat=index; g.sound.effect("heart",-19.,1.18)
