extends RefCounted
const FieldInput=preload("res://scripts/field_mouse.gd")
## E-02 has one real platform and multiple passenger views. The world keeps
## custody of the toolbox, cards and seats; the host keeps each journey.
const Line=preload("res://scripts/campaign/night_junction.gd")
const OPEN_DOORS=10.4
const Trial=preload("res://scripts/campaign/night_trial.gd")
const Motion=preload("res://scripts/pad_motion.gd")
const SURVIVAL=["revive_hold","offer_echo","answer_echo","release_life","recall","retry","save","menu","pause_vote","leave"]
var _owner: WeakRef
var e:
	get: return _owner.get_ref() if _owner else null
var c:
	get: return e.c
var controls={}
var first_load=true
var serial=-1
var gaze=Vector2.ZERO
var sent=0.
var stick=Vector2.ZERO
var projection={}
var cinema_id=-1
var skip_hold
var skipped=false
var frame=0.
var receipt=0.
var lens
var consist
var stock=preload("res://scripts/campaign/night_forge.gd").new()
var beacon

func setup(evac):
	_owner=weakref(evac)
	controls.clear()
	serial=-1; cinema_id=-1; projection={}; first_load=true

static func junction(view: Dictionary) -> Dictionary:
	if view.get("stage","")!="home" or view.get("five_day",{}).get("event","")!="E-02": return {}
	return view.five_day.world.get("evacuation",{}).get("junction",{})

static func choosing(f: Dictionary) -> bool:
	return f.event=="E-02" and f.done.has("terminal") and f.done.has("medical") and not f.done.has("train") and f.world.evacuation.has("junction")

func current() -> Dictionary:
	return junction(c.model.data if c.game.authority else c.public)

func identity(id: int) -> String:
	return e.identity(c.public,id)

func initialize(s: Dictionary,f: Dictionary):
	if f.event!="E-02": return
	if not s.has("junction"):
		s.junction=Line.make(int(c.model.data.seed))
		# A save already cleared for boarding retains its door and seat.
		if s.observed_train or f.done.has("train"):
			while Line.train(s.junction)!=Line.SAFE: s.junction.wave+=1
	var j=s.junction
	if not j.has("dwell"): j.dwell=0.
	if f.done.has("train"): j.dwell=Line.DWELL
	if first_load:
		first_load=false
		if not s.arrived: j.film={}
		# Migrate once per room, not once per seat. A helper joining at
		# the entrance must never lower a screen behind an injured runner.
		for id in j.rooms:
			var lead=0.
			for row in j.people.values():
				if row.room==id: lead=maxf(lead,row.d)
			Line.Signals.prepare(j.rooms[id],lead)
		# Keep the knockback and grace saved by damage(), not a second
		# strike in the player's face when that save is loaded.
		for passenger in j.people.values(): passenger.hurt=0.
	if s.boarded:
		Line.register(j,s.manifest.keys())
		if float(s.ride_seconds)>=35. and not s.arrived and j.people.is_empty(): Line.first_stops(j,s.manifest)
	elif f.done.has("terminal"): Line.register(j,s.live.values())

func roster_ready(s: Dictionary) -> bool:
	if not s.has("junction"): return true
	return s.junction.people.is_empty() and s.junction.crew.keys().all(func(key): return key in s.live.values())

func guard(task: String,s: Dictionary) -> String:
	var j=s.get("junction",{})
	if task=="train":
		if j.is_empty() or j.delay>0. or j.get("dwell",0.)<Line.DWELL or Line.train(j)!=Line.SAFE: return "请等候关门铃。"
	if task in ["board","medical"] and not roster_ready(s):
		return "等同伴重连" if j.people.is_empty() else "等同伴回站台"
	if task=="arrive" and (not Line.projected(j,s.manifest) or not Line.gathered(j,s.manifest,alive())):
		return "还有人没通过接应闸。"
	return ""

func alive() -> Array:
	var result=[]
	for id in c.game.players:
		if id!=1 and not c.ready_peers.has(id): continue
		var p=c.game.players[id]
		if not p.downed and not p.captured and p.health>0: result.append(c.member_tokens.get(id,""))
	return result

func set_phase(p,phase: String):
	if phase==p.rail_phase: return
	p.rail_phase=phase
	p.velocity=Vector3.ZERO; p.target_pos=p.position
	p.campaign_pose_history.clear()
	if phase=="":
		p.trail_accepted_at=-1.
		if p.local: p.consume_jump()
	else:
		p.inventory.bag_open=false
		p.avatar.moving=false
		if p.local: p.pace.reset()

func bind_players(j: Dictionary):
	for id in c.game.players:
		var row=j.get("people",{}).get(identity(id),{})
		var phase="film" if not j.get("film",{}).is_empty() else row.get("phase","")
		set_phase(c.game.players[id],phase)

func blocked(p,action: String) -> bool:
	if action in SURVIVAL: return false
	return not p.rail_phase.is_empty() or (e and current().get("people",{}).has(identity(p.peer_id)))

func announce():
	bind_players(current())
	e.w.commit()

func request(id: int,action: String,value: String,command: String):
	if not e or not c.game.authority or not c.active or c.paused or c.failure or c.game.phase!="playing": return
	var j=current()
	var token=c.member_tokens.get(id,"")
	var p=c.game.players.get(id)
	if j.is_empty() or not j.crew.has(token) or not is_instance_valid(p) or p.downed or p.captured or p.revive_target: return
	var s=e.state()
	if action=="night_rescue":
		var patient=c.game.players.get(int(value))
		if not is_instance_valid(patient) or not patient.downed or p.hidden or p.lift_riding or p.monitor: return
		var target=c.member_tokens.get(patient.peer_id,"")
		if str(int(j.people.get(target,{}).get("serial",-1)))!=command: return
		if not s.boarded and (p.traversing or p.global_position.distance_to(c.ORIGIN+e.entry)>5.): return
		if Line.rendezvous(j,token,target): announce()
		return
	var row=j.people.get(token,{})
	if row.is_empty(): return
	if action=="night_seen":
		var film=j.film
		if film.is_empty() or value!=str(int(film.serial)) or film.t<Line.MOVIE or film.seen.has(token): return
		film.seen[token]=true
		c.sync_state()
		return
	if action!="night_step" or value!=str(int(row.serial)): return
	if command=="return":
		if Line.turn_back(j,token): announce()
	elif command=="pull":
		if Line.pull(j,token): announce()
	elif Trial.doors_open(row) and not Line.needs_ride(j,token):
		if command=="pass":
			Trial.close_doors(row,e.ride.aisle)
		elif command=="exit": Line.disembark(j,token)
		else: return
		announce()

func accept(id: int,key: int,axis: Vector2,look: Vector2,run: bool):
	if not e or not axis.is_finite() or not look.is_finite(): return
	var p=c.game.players.get(id)
	var token=c.member_tokens.get(id,"")
	var row=current().get("people",{}).get(token,{})
	if row.get("serial",-1)!=key or row.get("phase","") not in ["stop","gate","escape","lock"] or not is_instance_valid(p) or p.downed: return
	if Trial.caught(row): return
	controls[token]={"age":0.,"key":key,"axis":axis.limit_length(1.),"look":look.clamp(Vector2(-PI,-1.44),Vector2(PI,1.44)),"run":run}

func simulate(j: Dictionary,dt: float) -> bool:
	Line.tick_lock(j,dt)
	var lift=j.get("turnback",{}).get("lift",0.)
	var protection=Line.shielded(j)
	var groups={}
	var changed=false
	var people={}
	for id in c.game.players:
		if id!=1 and not c.ready_peers.has(id): continue
		var token=c.member_tokens.get(id,"")
		var row=j.people.get(token,{})
		var p=c.game.players[id]
		if row.is_empty() or row.phase==Line.SAFE: continue
		row.hurt=maxf(0.,row.hurt-dt)
		if p.downed: continue
		people[token]=p
		if row.room!="":
			if not groups.has(row.room): groups[row.room]=[]
			groups[row.room].append(row)
	# A branch with nobody conscious cannot run away during rescue or load.
	for key in groups:
		var r=j.rooms[key]
		var act=r.get("act","")
		var marks=r.marks
		var alarm=r.get("round_time",0.)>=Line.Signals.LOOK
		var locked=r.get("drop_time",0.)>=Line.Signals.WEIGH
		r.t+=dt
		Trial.chase(groups[key],r,dt)
		if r.get("act","")!=act or marks!=r.marks: changed=true
		if alarm!=(r.get("round_time",0.)>=Line.Signals.LOOK) or locked!=(r.get("drop_time",0.)>=Line.Signals.WEIGH): changed=true
	for token in people:
		var p=people[token]
		var row=j.people[token]
		row.age+=dt
		if row.phase in ["leaving","snatch","witness","reverse","call"]:
			if Line.advance_car(j,token): changed=true
			continue
		row.guard=maxf(0.,row.guard-dt)
		if Trial.caught(row): continue
		var packet=controls.get(token,{})
		var axis=Vector2.ZERO
		if packet.get("key",-1)==row.serial:
			packet.age+=dt
			if packet.age<=.31 and not p.revive_target:
				axis=packet.axis
				row.yaw=packet.look.x; row.pitch=packet.look.y
		var room=j.rooms.get(row.room,{})
		var previous=row.step
		var aisle=e.ride.aisle if row.phase=="stop" else null
		var blocked_lane=Trial.move(row,room,axis,packet.get("run",false),dt,lift,aisle)
		if row.phase=="lock":
			if Line.through_lock(j,token): changed=true
			continue
		if Line.needs_ride(j,token): continue
		if row.phase=="stop":
			if Trial.doors_open(row) and row.d>2.:
				Line.disembark(j,token)
				changed=true
			elif row.age>=Line.STOP_TIME:
				Trial.close_doors(row,aisle)
				changed=true
			continue
		if row.phase=="gate":
			if row.d>7.68:
				Line.start(j,token,int(row.cursor),Line.SAFE)
				changed=true
			continue
		if protection: row.guard=maxf(.12,row.guard)
		if Trial.collect(row,room): changed=true
		if p.revive_target:
			row.guard=3.
			# A close pursuer cannot stay inside the helper during the
			# contact animation and down both people on the first step.
			if room.kind in ["ward","claim"]:
				room.d=maxf(-4.4,row.d-3.68)
				room.x=row.x
		if Trial.threat(row,room,row.step>previous,blocked_lane,dt) and row.guard<=0.:
			var before_hit=room.get("act","")
			Trial.repel(row,room)
			if room.get("act","")!=before_hit: changed=true
			if c.vitals.damage(p,Trial.HIT[room.kind]):
				controls.erase(token)
				# Down already publishes. Otherwise send the remote victim
				# the leading edge now, not on a later unreliable stride.
				if not p.downed and not p.local: c.sync_state()
			else:
				row.hurt=0.
		elif not p.downed and row.d>=Trial.LENGTH[room.kind] and Trial.open(room):
			Line.escaped(j,token)
			changed=true
	return changed

func tick(s: Dictionary,dt: float):
	var j=s.junction
	if not s.boarded and choosing(c.model.data.five_day):
		if e.Release.tick(e,s,dt): return
	var reached=s.boarded and float(s.ride_seconds)>=35.
	var changed=false
	if reached and j.people.size()!=s.manifest.size():
		Line.first_stops(j,s.manifest)
		changed=true
	if not j.people.is_empty():
		# Don't tunnel through a hook or a stack during a slow load frame.
		var steps=maxi(1,ceili(dt/.04))
		for i in steps:
			if simulate(j,dt/steps): changed=true
	if reached:
		var gathered=Line.gathered(j,s.manifest,alive())
		if not gathered and not j.film.is_empty():
			j.film={}; changed=true
		elif gathered and j.film.is_empty():
			j.film={"serial":Line.next(j),"t":0.,"seen":{}}
			changed=true
		elif gathered:
			j.film.t=minf(Line.MOVIE,j.film.t+dt)
			if Line.projected(j,s.manifest):
				var id=int(c.game.players.keys()[0])
				var who={"id":id,"station":"train_interior","token":identity(id),"online":c.game.players.keys(),"all_here":true}
				c.model.data.five_day.holds.arrive={"actor":id,"station":"train_interior","progress":35.0}
				e.w.finish_task("E-02","arrive",who)
				return
	if changed: announce()
	else: bind_players(j)

# The local aim is immediate. Translation is only predicted between two
# host updates; no collision, trigger, clock or damage comes from a client.
func turn(delta: Vector2):
	gaze-=delta
	gaze.x=wrapf(gaze.x,-PI,PI)
	gaze.y=clampf(gaze.y,-1.44,1.44)

func passenger_name(token: String) -> String:
	for id in c.game.players:
		if identity(id)==token: return c.game.players[id].name_tag.left(8)
	return "队友"

func target(j: Dictionary,p):
	if p.downed or p.revive_target or p.rail_phase not in ["","stop","lock","gate",Line.SAFE]: return null
	if Line.due(j,identity(p.peer_id)): return null
	var first=null
	for id in c.game.players:
		var ally=c.game.players[id]
		if not ally.downed or j.people.get(identity(id),{}).get("phase","")!="escape": continue
		if c.vitals.caller(ally): continue
		if is_instance_valid(c.game.spectator) and id==c.game.spectator.target_id: return ally
		if not first or (not ally.fully_dead() and (first.fully_dead() or ally.rescue_left<first.rescue_left)): first=ally
	return first

func rescue_hint(j: Dictionary,p) -> String:
	var key="↑" if Motion.active else "R"
	if Line.needs_ride(j,identity(p.peer_id)):
		return "%s  被剪票员拖走了    ·    %s  坐返程车去救人"%[passenger_name(j.turnback.victim),key]
	var ally=target(j,p)
	if not ally: return ""
	var row=j.people[identity(ally.peer_id)]
	var where=Line.TITLES[j.rooms[row.room].kind]
	var state="信号中断" if ally.fully_dead() else "倒地 · %d 秒"%ceili(ally.rescue_left)
	if p.rail_phase.is_empty() and p.global_position.distance_to(c.ORIGIN+e.entry)>5.:
		return "%s %s   ·   去 07 号门接入救援"%[ally.name_tag.left(8),state]
	return "%s %s   ·   %s 赶往%s救援"%[ally.name_tag.left(8),state,key,where]

func skip_receipt():
	var j=current()
	if j.is_empty() or j.film.is_empty() or j.film.serial!=cinema_id or c.paused or c.failure: return
	# Never forge a seen receipt or advance another passenger's projector.
	# The normal barrier still requires the same serial and all live tickets.
	skipped=true
	if c.solo_screening(): j.film.t=Line.MOVIE
	lens.film.previous=Line.MOVIE

func input(event: InputEvent,p) -> bool:
	if not e or c.paused or c.failure or not e.active(c.public): return false
	if p.downed or event.is_action("pause") or event.is_action("fullscreen"): return false
	var key=FieldInput.pressed(event)
	var j=junction(c.public)
	if j.is_empty(): return false
	if p.rail_phase=="film":
		if is_instance_valid(skip_hold) and not skipped and frame<Line.MOVIE: skip_hold.handle(event)
		return true
	var token=identity(p.peer_id)
	if (key==KEY_R or (key==KEY_E and p.rail_phase=="call")) and Line.needs_ride(j,token):
		c.request("night_step",str(int(j.people[token].serial)),"return")
		return true
	if key==KEY_R:
		var ally=target(j,p)
		if ally:
			var row=j.people[identity(ally.peer_id)]
			c.request("night_rescue",str(ally.peer_id),str(int(row.serial)))
			return true
	if p.rail_phase in ["",Line.SAFE]: return false
	if Trial.caught(j.people.get(identity(p.peer_id),{})): return true
	if key==MOUSE_BUTTON_LEFT and (c.game.pointer.input(event) or c.game.pointer.blocked()): return true
	if c.vitals.input(event): return true
	if event is InputEventMouseMotion and c.game.pointer.gameplay(): p.screen_look(event.screen_relative)
	if key in [KEY_E,MOUSE_BUTTON_LEFT] and not p.revive_target and c.game.pointer.gameplay():
		var row=j.people.get(identity(p.peer_id),{})
		if row.get("phase","")=="stop": c.request("night_step",str(int(row.serial)),"exit" if key==KEY_E else "pass")
		elif key==KEY_E and row.get("phase","")=="lock": c.request("night_step",str(int(row.serial)),"pull")
	return true

func local_tick(dt: float):
	if not e: return
	var j=junction(c.public)
	if j.is_empty(): return
	var p=c.game.local_player
	if not is_instance_valid(p): return
	var row=j.people.get(identity(p.peer_id),{})
	if row.get("phase","") not in ["stop","gate","escape","lock"] or p.downed:
		serial=-1; projection={}
		return
	if serial!=row.serial:
		serial=int(row.serial); gaze=Vector2(row.yaw,row.pitch)
		sent=0.; projection=row.duplicate()
	if Trial.caught(row):
		gaze=Vector2(row.yaw,row.pitch)
		sent=0.; stick=Vector2.ZERO
		if not c.game.authority:
			Trial.place(projection,Trial.point(row))
		return
	var active=c.game.pointer.gameplay() and not c.game.ui_block and not p.revive_target
	var axis=Motion.walk() if active else Vector2.ZERO
	var sprint=Input.is_action_pressed("sprint") and active
	if c.game.authority:
		accept(p.peer_id,serial,axis,gaze,sprint)
		return
	sent-=dt
	if sent<=0. or stick!=axis:
		c._night_stride.rpc_id(1,c.session_clock_epoch,serial,axis,gaze,sprint)
		sent=.05
	stick=axis
	projection.yaw=gaze.x; projection.pitch=gaze.y; projection.age=row.age; projection.phase=row.phase
	projection.hurt=row.hurt
	var aisle=e.ride.aisle if row.phase=="stop" else null
	Trial.move(projection,j.rooms.get(row.room,{}),axis,sprint,minf(.075,dt),j.get("turnback",{}).get("lift",0.),aisle)
	var from=Trial.point(projection); var to=Trial.point(row)
	var corrected=to if from.distance_squared_to(to)>1. else from.lerp(to,minf(1.,dt*6.))
	if aisle: corrected=aisle.at_stop(corrected,Trial.doors_open(row))
	Trial.place(projection,corrected)

func contact(p,patient) -> bool:
	if not e: return false
	var j=current()
	if j.is_empty(): return false
	var a=j.people.get(identity(p.peer_id),{})
	var b=j.people.get(identity(patient.peer_id),{})
	return Trial.contact(a,b,j.rooms.get(a.get("room",""),{}))

func difference(p,ally) -> Vector3:
	if not e: return Vector3.INF
	var j=current()
	var a=j.get("people",{}).get(identity(p.peer_id),{})
	var b=j.get("people",{}).get(identity(ally.peer_id),{})
	if a.get("phase","")!="escape" or a.room!=b.get("room",""): return Vector3.INF
	return Vector3(b.x-a.x,0,a.d-b.d).rotated(Vector3.UP,p.yaw-a.yaw)

# The chapter stops calling visuals() on pause or failure. Retire both
# sheets even then, leaving the live room and the passenger's gaze intact.
func suspend():
	if is_instance_valid(skip_hold): skip_hold.reset()
	if is_instance_valid(beacon): beacon.hide()
	if is_instance_valid(lens) and lens.visible:
		lens.suspend()
		if cinema_id!=-1: c.game.campaign_loading.gate_approach(0.,true)

func visuals(s: Dictionary,delta: float):
	if not e: return
	var j=junction(c.public)
	if j.is_empty():
		if lens or beacon or consist or stock.cursor: clear()
		return
	bind_players(j)
	var g=c.game
	var p=g.local_player
	if not is_instance_valid(p): return
	var suspended=c.paused or c.failure or g.phase!="playing" or g.campaign_loading.busy
	var show=not suspended and not g.ui_block and not c.panel.visible
	var dt=clampf(delta,0.,.12) if not suspended else 0.
	var platform=choosing(c.public.five_day)
	if show and DisplayServer.get_name()!="headless": stock.warm()
	if (platform or s.get("observed_train",false)) and not consist:
		consist=preload("res://scripts/campaign/night_train.gd").new()
		e.train_frame.add_child(consist)
		consist.install(e)
	if consist: consist.sync(e,j,platform,p.camera if show and not p.downed and p.rail_phase.is_empty() else null)
	var observing=p.rail_phase==Line.SAFE or p.fully_dead()
	var person=p
	if observing and is_instance_valid(g.spectator):
		var tracked=g.players.get(g.spectator.target_id)
		if tracked: person=tracked
	var token=identity(person.peer_id)
	var row=j.people.get(token,{})
	var on_stage=not row.is_empty()
	if not s.boarded and not beacon and (platform or not j.people.is_empty()):
		beacon=preload("res://scripts/campaign/night_guide.gd").new()
		c.ui.add_child(beacon)
		beacon.open()
	if beacon:
		beacon.platform(self,j,p,show and not on_stage and not p.downed and not observing and not s.boarded)
	if cinema_id!=-1 and (not show or not on_stage or j.film.is_empty()):
		# A pause or a missing passenger must never hide a live platform.
		g.campaign_loading.gate_approach(0.,true)
		if is_instance_valid(skip_hold): skip_hold.reset()
		if j.film.is_empty(): cinema_id=-1; skipped=false
	if not on_stage or not show:
		if lens: lens.suspend()
		return
	if not lens:
		lens=preload("res://scripts/campaign/night_lens.gd").new()
		lens.store=stock
		c.add_child(lens)
		lens.install()
	var opening=not j.film.is_empty() and cinema_id!=j.film.serial
	if not j.film.is_empty():
		if opening:
			cinema_id=int(j.film.serial)
			frame=0.; receipt=0.; skipped=false
			if not is_instance_valid(skip_hold):
				skip_hold=preload("res://scripts/media_skip.gd").mount(lens.guide,g,skip_receipt)
			skip_hold.reset()
		# Freeze on the open doors, not a black screen, during the other
		# passengers' film. Retain the normal shutter and receipt handoff.
		if skipped: frame=maxf(frame,maxf(OPEN_DOORS,float(j.film.t)))
		else: frame=minf(Line.MOVIE,frame+dt)
		receipt-=dt
		# The last shot of the receipt sequence is the only safe cut.
		# The end of the seated ride still has interactive stops ahead.
		var remaining=Line.MOVIE-frame
		if remaining<=4.:
			if not e.sound_arrived:
				e.sound_arrived=true
				g.sound.effect("metro_arrival",-19.)
			g.campaign_loading.gate_approach(remaining)
		# A late peer still gets their own reel. Even after a local cut,
		# wait for both the screen and the authority clock.
		if frame>=Line.MOVIE and j.film.t>=Line.MOVIE and receipt<=0. and not j.film.seen.has(token):
			c.request.call_deferred("night_seen",str(cinema_id))
			receipt=.65
	var camera=row.duplicate()
	if not observing and not p.downed and serial==row.serial and not Trial.caught(row):
		camera.yaw=gaze.x; camera.pitch=gaze.y
		if not g.authority and not projection.is_empty():
			Trial.place(camera,Trial.point(projection))
	lens.present(self,j,token,person,camera,observing,dt)
	if opening: skip_hold.hint()
	if skipped and not j.film.is_empty() and j.film.t<OPEN_DOORS:
		lens.guide.prompt="等待接应　%d 秒"%ceili(Line.MOVIE-j.film.t)
	if not observing and not p.downed and row.phase in ["escape","gate","lock","stop","call"] and j.film.is_empty() and not g.pointer.gameplay() and not g.pointer.blocked():
		lens.guide.prompt="点击鼠标左键恢复操作    ·    Esc 暂停"
		lens.guide.progress=-1.
		lens.guide.urgent=false

func clear():
	if e and is_instance_valid(e.c) and is_instance_valid(e.c.game):
		for p in e.c.game.players.values(): set_phase(p,"")
	if is_instance_valid(consist): consist.reset_trim()
	for object in [lens,beacon,consist]:
		if is_instance_valid(object): object.queue_free()
	lens=null; beacon=null; consist=null
	skip_hold=null; skipped=false
	stock.release()
	controls.clear(); projection={}
	serial=-1; cinema_id=-1
