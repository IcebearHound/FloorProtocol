extends RefCounted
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

static func create(s):
	var m=s.game.state.metro
	var real=s.game.rng.randi_range(0,m.actors.size()-1)
	m.escort=-1; m.issued=0
	m.reference=[8,27,41,49,71,91] if s.game.rng.randf()<.5 else [7,25,45,65,73,92]
	for a in m.actors:
		s.truth[a.id]=a.id!=real
		a.skin=NURSE; a.name="林护士"; a.pos=station(a.id); a.yaw=PI/2
		a.sample=[]

static func signed_in(m,p) -> bool:
	return m.verified.get("p"+str(p.peer_id),false)

static func aimed(s,p,target: String,reach: float) -> bool:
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
		if k not in Pass.FIELDS or m.inspected.has(k) or not aimed(s,p,k,4.6):
			gaze.erase(id)
			continue
		if focus(id,k,m.cycle,dt)<LOOK: continue
		gaze.erase(id)
		m.inspected[k]=true
		s.game.broadcast_sound("scanner",s.game.world.targets[k].position)

static func take(s,p,a,dt: float):
	var m=s.game.state.metro
	if not signed_in(m,p) or not a.sample.is_empty() or not aimed(s,p,key(a.id),RANGE):
		p.hold_progress=0.; return
	p.hold_progress+=dt
	if p.hold_progress<SAMPLE: return
	p.hold_progress=0.
	# An echo even copies the short beat on the original registration slip.
	a.sample=m.reference.duplicate() if s.truth[a.id] else [14,36,58,80]
	s.game.broadcast_sound("recorder_arm",a.pos+Vector3.UP*1.26)
	var count=m.actors.filter(func(other): return not other.sample.is_empty()).size()
	if count<=2:
		s.game.speech.emit_line("n"+str(a.id),a.name,"你还记得我家门牌吗？" if count==1 else "一零二。她刚才问你的。")

static func serial(m,i: int) -> String:
	return "%s:%s:%s"%[m.cycle,m.issued,i]

static func input(s,p,event) -> bool:
	if not event is InputEventKey or not event.pressed or event.echo or (event.physical_keycode if event.physical_keycode else event.keycode)!=KEY_Q: return false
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

# One real paper tag in the scene, seen by everyone, not a screen marker.
func present(s,a,view,dt: float):
	var m=s.game.state.metro
	if not view.has_node("TransferStub"):
		var tag=Node3D.new(); view.add_child(tag); tag.name="TransferStub"; tag.visible=false
		var b=preload("res://scripts/campaign/residential_mesh.gd").new()
		b.box(Vector3.ZERO,Vector3(.115,.17,.006),Color("f6e2ad"))
		b.box(Vector3(0,.054,.004),Vector3(.114,.026,.002),Color("b83925"))
		b.box(Vector3(0,.083,0),Vector3(.05,.032,.012),Color("858073"),b.METAL)
		for k in 6: b.box(Vector3((k-2.5)*.016,-.054,.004),Vector3(.008,.003,.0015),Color("544136"))
		b.mount(tag,"Stub")
		var num=Label3D.new(); tag.add_child(num); num.text="07 "+SEATS[a.id]
		num.position=Vector3(0,0,.006); num.font_size=50; num.pixel_size=.0009; num.modulate=Color("562b24")
		var light=OmniLight3D.new(); view.add_child(light); light.name="GateLight"
		light.position=Vector3(0,1.83,.83); light.omni_range=1.95
		light.light_color=Color("b0d1c6"); light.light_energy=.42
	var tag=view.get_node("TransferStub")
	if not tag.visible and m.escort==a.id and a.mode=="waiting": view.play_action("offer",1.15)
	tag.visible=m.escort==a.id
	tag.scale=Vector3.ONE*.73
	tag.position=Vector3(-.088,1.376,.151)
	tag.rotation_degrees=Vector3(-7,0,5+sin(s.game.state.elapsed*3.3)*3)
	var light=view.get_node("GateLight")
	light.light_energy=lerpf(light.light_energy,.66 if tag.visible else .42,1.-exp(-dt*4.))
	if m.stage=="ambush": light.light_color=Color("fc503c")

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
	if g.ui_block or g.hud.rules_visible or m.stage!="docked" or p.captured or not g.pointer.gameplay():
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
	for i in m.reference.size():
		if phase>=m.reference[i]: beat=i
	var index=floori(now/3.)*10+beat
	if beat>=0 and last_beat!=index:
		last_beat=index; g.sound.effect("heart",-19.,1.18)
