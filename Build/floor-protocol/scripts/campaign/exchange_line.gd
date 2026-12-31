extends RefCounted
## A single copper pair feeds both sets. Only the host's temporary patch
## owns a line. Never persist a receiver, its operator or a half-dialled number.
const Desk=preload("res://scripts/campaign/desk_exchange.gd")
const Trace=preload("res://scripts/campaign/return_signal.gd")
const Sound=preload("res://scripts/campaign/night_recordings.gd")
const Physical=preload("res://scripts/campaign/physical_items.gd")
const Call=preload("res://scripts/campaign/exchange_view.gd")
const Voice=preload("res://scripts/campaign/five_day_story_feedback.gd")
const FUTURE="exchange_carbon"
const OTHER="exchange_101"
const ACTION="five_exchange"
const CLAIM=.38
const CONNECT=.62
const RING=preload("res://assets/switchboard/brass-pair.wav")
const TAP=preload("res://assets/switchboard/bell-tap.wav")
const LIFT=preload("res://assets/switchboard/hook-lift.wav")
const DOWN=preload("res://assets/switchboard/hook-down.wav")

var _world: WeakRef
var w:
	get: return _world.get_ref() if _world else null
var c
var sets={}
var party: Dictionary={}
var token=""
var serial=0
var last_input=0.
var time_left=0.
var route=""
var view
var awaiting=""
var awaiting_until=0
var last_serial=-1
var trace_rang=false
var inside_rang=false
var calls=[]

func setup(world):
	_world=weakref(world); c=w.c
	trace_rang=c.public.get("evidence",{}).has(Trace.KEY)
	bind()

func bind():
	# Live dressing can be fitted on either side of a prepared load.
	if not is_instance_valid(w.root) or not sets.is_empty(): return
	var home=c.map.get_node_or_null("Buildings/HouseA")
	if not home or not home.has_node("HallTelephone"): return
	for key in Desk.SETS:
		var body=home.get_node(Desk.SETS[key])
		var pos=body.to_global(Vector3(0,.089,-.003))
		var foot=home.to_local(body.global_position)
		foot.y=3.87 if key==Desk.BED else .57
		foot+=body.basis.z.normalized()*.73
		w.anchor(key,"床头分机" if key==Desk.BED else "玄关分机",pos-c.ORIGIN,home.to_global(foot)-c.ORIGIN)
		var zone=c.targets[key]
		zone.rotation.y=body.global_rotation.y
		zone.get_child(0).shape.size=Vector3(.25,.185,.25)*body.global_basis.get_scale()
		var bell=AudioStreamPlayer3D.new()
		bell.stream=TAP; bell.unit_size=5.; bell.max_distance=23.; bell.max_polyphony=4
		bell.bus="SFX"; bell.name="TwinBell"; zone.add_child(bell)
		sets[key]={"set":body,"bell":bell,"lift":0.,"at":Desk.ORIGIN,"use":false,"turned":false}
	availability()

static func open_line(data: Dictionary) -> bool:
	var f=data.get("five_day",{})
	return data.get("stage","")=="home" and str(f.get("event","")).begins_with("D") and f.event<"D5-01" and not f.get("failed",false)

func availability():
	var layer=4 if open_line(c.public) else 0
	for key in sets:
		var area=c.targets[key]
		if area.collision_layer!=layer: area.collision_layer=layer

static func verify(f: Dictionary) -> bool:
	return f.get("event","")=="D1-01" and f.done.has("slip") and not f.done.has("callback")

func line() -> Dictionary:
	return party if c.game.authority else c.public.get("exchange",{})

func hint(key: String) -> String:
	if not key in sets or not open_line(c.public): return ""
	var p=c.game.local_player
	if not Physical.live(p) or not c.Reach.accessible(p,c.targets[key],2.15): return ""
	if not line().is_empty(): return "分机占线"
	if not hands_ready(p,c.public): return "先腾出手"
	return "[ E ] 拨物业总机" if verify(c.public.five_day) else "[ E ] 拿起听筒"

func hands_ready(p,data: Dictionary) -> bool:
	if not Physical.live(p) or p.monitor or p.lift_riding or p.inventory.busy(p) or p.inventory.bag_open: return false
	if p.revive_target!=0 or p.death_until>c.game.state.get("elapsed",0): return false
	return not p.carrying_cargo() and not w.carrying(data,p.peer_id)

func eligible(id: int,key: String) -> bool:
	var p=c.game.players.get(id)
	return id>0 and key in sets and c.game.roster.has(id) and hands_ready(p,c.model.data) and int(p.peer_id)==id and c.member_tokens.get(id,"").length()==64 and open_line(c.model.data) and c.Layout.contains_home(c,p.global_position,"HouseA") and c.Reach.accessible(p,c.targets[key],2.15)

func begin(key: String):
	if not awaiting.is_empty() or is_instance_valid(view): return
	if not hint(key).begins_with("[ E ]"): return
	awaiting=key; awaiting_until=Time.get_ticks_msec()+3000
	c.request(ACTION,"lift",key)

func release():
	party={}; route=""; token=""; time_left=0.

# The client can submit just the action, current patch, digit position and
# finger hole. It cannot choose the route, its duration or any story state.
func request(id: int,command: String,key: String):
	if key not in sets or command.length()>40 or not c.game.authority: return
	if command=="lift":
		if not party.is_empty() or not eligible(id,key): return
		if not Physical.aimed(c.game.players[id],c.targets[key],2.45): return
		serial+=1
		var f=c.model.data.five_day
		token=c.member_tokens[id]; last_input=0.
		party={"id":id,"serial":serial,"station":key,"event":f.event,"phase":"lift","prefix":"","pos":0,"step":0,"index":-1,"age":0.}
		party["repair"]=verify(f)
		time_left=CLAIM
		return
	if party.is_empty() or id!=party.id or key!=party.station or token!=c.member_tokens.get(id,""): return
	if command=="down:"+str(serial): release(); return
	if not eligible(id,key) or party.event!=c.model.data.five_day.event: release(); return
	if command=="pulse:"+str(serial):
		if not party.has("receipt_key"): last_input=0.
		return
	if party.has("receipt_key") and command==party.receipt_key:
		party.erase("receipt_key")
		last_input=0.; party.age=0.
		if party.phase=="connect": connect_call()
		elif party.phase=="play":
			party.phase="end"
			record()
		return
	var order=str(serial)+":"+str(party.step)+":"
	if not command.begins_with(order) or command.length()!=order.length()+1: return
	var digit=command.right(1)
	if digit=="!" and party.phase in ["ready","busy","end","play","connect"]:
		party.step+=1; party.pos=0; party.prefix=""; party.index=-1
		party.erase("receipt_key"); party.erase("route")
		party.repair=verify(c.model.data.five_day)
		party.phase="lift"; party.age=0.; time_left=.24; route=""
	elif digit in "0123456789" and party.phase=="ready":
		party.step+=1; party.index=(int(digit)+9)%10
		party.phase="wheel"; party.age=0.
		time_left=Desk.wind_time(party.index)+Desk.return_time(party.index)
	else: return
	last_input=0.

func connect_call():
	var f=c.model.data.five_day
	if party.prefix=="07":
		# A copper extension of the registered service, not the address
		# supplied by a caller. Verify the receipt again at connection.
		if party.repair!=verify(f):
			c.send_message(int(party.id),"物业核实进度已变化，请重新拿起听筒。","activity")
			release(); return
		if verify(f):
			var who=w.request_context(party.id,party.station)
			if who.is_empty(): release(); return
			who.station="phone"
			who["extension"]=party.station
			if not w.Rules.guard(c.model,"D1-01","callback",who).ok:
				party.phase="busy"
				return
			party.phase="verified"
			w.finish_task("D1-01","callback",who)
			if not f.done.has("callback"): party.phase="busy"
			return
		# An idle switchboard bleeds part of a future delivery into
		# the room. Only the suffix is audible, never a full pickup code.
		route=FUTURE
	else:
		route=OTHER
	party["route"]=route
	var sound=Sound.replay(f,route)
	party.phase="play"; time_left=sound.get_length()

func record():
	var f=c.model.data.five_day
	if c.model.has_fact(route): return
	var source="床头分机" if party.station==Desk.BED else "玄关分机"
	c.model.fact(route,source+" · "+party.prefix,transcript(f,route))
	# A future comparison is meaningful only if it preceded the SMS.
	if route==FUTURE and f.event=="D1-01":
		c.model.data.evidence[route]["advance"]=str(f.codes.parcel).right(4)
		c.model.data.evidence[route]["minute"]=w.Rules.minute(c.model.data)
	w.commit()

static func transcript(f: Dictionary,key: String) -> String:
	if key==FUTURE: return "尾号 "+str(f.codes.parcel).right(4)+" 的包裹，收件人一直没挂电话。"
	return "送到一〇一。麻烦您再说一遍，跟刚才一模一样。"

func host_tick(delta: float):
	if party.is_empty(): return
	var dt=minf(.25,delta)
	last_input+=dt
	if last_input>3.5 or party.event!=c.model.data.five_day.event or token!=c.member_tokens.get(party.id,"") or not eligible(party.id,party.station):
		release()
		return
	if party.has("receipt_key"): return
	party.age+=dt
	if party.phase in ["end","verified","busy","ready"]:
		if party.age>45.: release()
		return
	time_left-=dt
	if time_left>0.: return
	# This tick precedes the view's focus and hang-up checks, and may run
	# before a remote hang-up arrives. A pulse from BEFORE the end cannot
	# confirm this exact digit sequence at connection or playback end.
	if party.phase in ["connect","play"]:
		party["receipt_key"]="heard:%d:%d:%s"%[serial,party.step,party.phase]
		return
	party.age=0.
	match party.phase:
		"lift": party.phase="ready"
		"wheel":
			party.prefix+=str((party.index+1)%10)
			party.pos+=1
			if party.prefix in ["07","101"]:
				party.phase="connect"; time_left=CONNECT
			elif party.prefix in ["0","1","10"]: party.phase="ready"
			else: party.phase="busy"

func local_id() -> int: return c.game.multiplayer.get_unique_id()

func handset_at(n: Node3D,p) -> Transform3D:
	# Follow the actor's ear in the world, not the inspection camera.
	var yaw=Basis(Vector3.UP,p.yaw)
	var ear=p.global_position+yaw*Vector3(-.132,1.58-(.36 if p.crouching else 0.),-.038)
	var receiver=yaw*Basis(Vector3.UP,.79)*Basis(Vector3.BACK,-2.29)
	var axis=n.global_basis.orthonormalized().inverse()*receiver
	return Transform3D(axis,n.to_local(ear)-axis*Vector3(-.119,-.043,0))

func play_at(at: Node3D,clip,volume: float):
	var sound=AudioStreamPlayer3D.new()
	sound.stream=clip; sound.bus="SFX"; sound.volume_db=volume
	sound.unit_size=3.; sound.max_distance=18.
	at.add_child(sound)
	sound.finished.connect(sound.queue_free)
	sound.play()

func mechanical(s: Dictionary,delta: float):
	for key in sets:
		var rig=sets[key]
		var picked=s.get("station","")==key
		if not picked and not rig.use and rig.lift==0.: continue
		var n=rig.set
		if not is_instance_valid(n): continue
		if picked!=rig.use:
			rig.use=picked
			if picked:
				rig.bell.stop()
				play_at(c.targets[key],LIFT,-11.)
			else: play_at(c.targets[key],DOWN,-12.)
		if picked:
			var p=c.game.players.get(s.id)
			if is_instance_valid(p): rig.at=handset_at(n,p)
		rig.lift=move_toward(rig.lift,1. if picked else 0.,delta/.39)
		Desk.raise_handset(n,rig.lift,rig.at)
		if picked and s.phase=="wheel":
			var angle=Desk.wheel_angle(s.index,s.age)
			if s.id==local_id() and is_instance_valid(view): angle=view.dial_angle(s)
			Desk.rotate_wheel(n,angle)
			rig.turned=true
		elif rig.turned or (picked and is_instance_valid(view) and view.dragging()):
			var drag=view.drag_angle if picked and is_instance_valid(view) and view.dragging() else 0.
			Desk.rotate_wheel(n,drag)
			rig.turned=drag>0.

func chime(delta: float):
	# Once, after a real tap test. No ringing on loading an old tape.
	var p=c.game.local_player
	if not is_instance_valid(p): return
	var f=c.public.five_day
	var trace=c.public.evidence.get(Trace.KEY,{})
	if not trace_rang and not trace.is_empty() and not c.game.ui_block and f.event=="D1-01":
		trace_rang=true
		var key=Desk.BED if p.global_position.y-c.ORIGIN.y>3.4 else Desk.HALL
		var offsets=trace.get("offsets",[])
		if not f.done.has("repair_sms") and Trace.valid_offsets(offsets) and sets.has(key):
			var delay=.56
			for ms in offsets: calls.append([delay+.001*ms,key])
			calls.append([delay+.001*(offsets.back()+Trace.EXTRA),key])
	if f.event!="D1-01" or f.done.has("repair_sms") or not line().is_empty():
		calls.clear()
	elif not calls.is_empty():
		for row in calls: row[0]-=delta
		while not calls.is_empty() and calls.front()[0]<=0:
			var bell=sets[calls.pop_front()[1]].bell
			bell.volume_db=-16.; bell.play()
	# Dialling the vacant apartment earlier has a physical payoff on
	# approach. What answers is on the far side of its locked door.
	if not inside_rang and f.event=="D1-02" and c.public.evidence.has(OTHER) and w.invitation.greeted and not f.done.has("question") and not c.game.ui_block and is_instance_valid(w.invitation.cup):
		var host=w.invitation.welcome
		if not is_instance_valid(host) or host.reach<.7 or host.elapsed<.88: return
		inside_rang=true
		play_at(w.invitation.cup,RING,-5.)
		host.overhear(w.invitation.cup.global_position)

func tick(delta: float):
	if sets.is_empty(): bind()
	if sets.is_empty(): return
	if c.paused or c.failure: suspend(); return
	availability()
	if c.game.authority: host_tick(delta)
	var s=line()
	if not s.is_empty() and s.id==local_id():
		if is_instance_valid(view) and view.session!=s.serial: close(false)
		if not is_instance_valid(view) and last_serial!=s.serial:
			last_serial=s.serial
			if awaiting==s.station and not c.game.ui_block and c.game.pointer.gameplay() and not c.panel.visible and c.actions.talking.is_empty() and is_instance_valid(c.game.local_player):
				view=Call.new()
				view.open(self,s,sets[s.station].set)
			else: c.request(ACTION,"down:"+str(s.serial),s.station)
			awaiting=""
		if is_instance_valid(view): view.advance(s,delta)
	elif is_instance_valid(view): close(false)
	if not awaiting.is_empty() and (not s.is_empty() or Time.get_ticks_msec()>=awaiting_until):
		awaiting=""
	mechanical(s,delta)
	chime(delta)

func close(send=true):
	if not is_instance_valid(view): return
	var session=view.session
	var station=view.station
	view.leave()
	view=null
	if send and c.active: c.request(ACTION,"down:"+str(session),station)

func suspend():
	if c==null: return
	awaiting=""
	close(false)
	if c.game.authority: release()

func restore():
	suspend()
	for rig in sets.values():
		if is_instance_valid(rig.set):
			Desk.raise_handset(rig.set,0.,Desk.ORIGIN)
			Desk.rotate_wheel(rig.set,0.)
	sets.clear(); calls.clear()
	last_serial=-1; trace_rang=false; inside_rang=false; c=null; _world=null
