extends RefCounted
const FieldInput=preload("res://scripts/field_mouse.gd")
## Pressure is measured from held input at distinct physical edges, never task flags.
const Handle=preload("res://scripts/campaign/second_handle.gd")
const BINDINGS={"hatch_edge":"five_pressure_0","hatch_tools":"five_final_bar","hatch_pin":"five_final_pin"}
var _world: WeakRef
var w:
	get: return _world.get_ref() if _world else null
var c
var at=Vector3.ZERO
var pressers={}
var local_edge=""
var planted_at=Vector3.ZERO
var pulse=0.0
var last_knock=-1
var fittings_parked=false
var peers=[]
# One bounded assembly window for the lobby roster only. A late join cannot
# stop an ongoing struggle. Neither the roster nor its deadline is saved.
var waiting=[]
var wait_until=0
const BAR_SEAT=Vector3(0,.1,-.124)
var rod: Node3D
var rod_supports: Node3D
var rod_rack: Node3D
var fittings
var cover_pose=Transform3D.IDENTITY
var edges=[]
var pin_visual: Node3D
var bar_mesh=preload("res://scripts/campaign/five_day_hatch_bar_mesh.gd").new()
var sliding_pin: Node3D
var sliding_pose=Transform3D.IDENTITY
var handle: Node3D
var handle_pose=Transform3D.IDENTITY
var old_lock: Node3D
var old_lock_pose=Transform3D.IDENTITY
var escape=preload("res://scripts/campaign/five_day_hatch_escape.gd").new()
func state() -> Dictionary: return c.model.data.five_day.world.get("hatch_struggle",{})
func participants() -> Array:
	if not c.game.authority:
		return c.public.get("five_day",{}).get("world",{}).get("hatch_struggle",{}).get("active_peers",[1]).filter(func(id): return c.game.players.has(int(id)))
	# A registered ENet peer cannot work until its campaign map is ready.
	return c.game.players.keys().filter(func(id): return int(id)==1 or c.ready_peers.has(int(id)))
func begin_attempt():
	waiting.clear(); wait_until=0; last_knock=-1
	if c.game.authority and not c.game.practice:
		for id in c.game.players:
			if id!=1 and not c.ready_peers.has(id): waiting.append(id)

func awaiting_crew() -> bool:
	if waiting.is_empty(): return false
	var now=Time.get_ticks_msec()
	if not wait_until: wait_until=now+90000
	for id in waiting.duplicate():
		if not c.game.players.has(id) or c.ready_peers.has(id): waiting.erase(id)
	if now>=wait_until: waiting.clear()
	return not waiting.is_empty()

func required() -> int:
	var f=c.model.data.five_day if c.game.authority else c.public.five_day
	return w.Rules.required_pressers(participants().size(),f.branches.get("extra_bar",false))
func setup(world):
	fittings_parked=false
	_world=weakref(world); c=w.c; pressers={}; local_edge=""; peers=participants()
	escape.setup(self)
	at=c.map.get_node("Entrances/A02_Bathroom").get_meta("shaft_center")
	cover_pose=w.underground.cover.transform
	for i in 3:
		var key="five_pressure_"+str(i); edges.append(key)
		var shift=[Vector3(.095,.18,.40),Vector3(.45,.18,.25),Vector3(.25,.18,-.40)][i]
		var stand=[Vector3(.15,.10,.70),Vector3(.55,.10,.25),Vector3(.60,.10,-.70)][i]
		# Preserve separate work positions while keeping every pressure station
		# inside the original bathroom after its door has been locked.
		if not c.Layout.in_bathroom(c,c.ORIGIN+at+stand):
			stand=[Vector3(.60,.10,-.40),Vector3(.75,.10,-.25),Vector3(.60,.10,-.70)][i]
		w.anchor(key,"黄踏片",at+shift,at+stand)
		# In co-op all three shoes remain live while another player reaches
		# for the final latch. No two triggers should share that ray.
		for shape in c.targets[key].get_children():
			if shape is CollisionShape3D:
				shape.shape.size=Vector3(.24,.36,.29) if i==1 else Vector3(.29,.36,.23)
	w.anchor("five_final_bar","红把横杆",at+Vector3(.35,.65,-1.05),at+Vector3(0,.10,-.80))
	w.anchor("five_final_pin","横杆销座",at+Vector3(-.10,.22,-.17),at+Vector3(.65,.10,.10))
	mount_final_pin(at+Vector3(-.10,0,-.17))
	sliding_pin=pin_visual.get_node_or_null("SlidingPin"); handle=pin_visual.get_node_or_null("ReleaseHandle")
	if sliding_pin: sliding_pose=sliding_pin.transform
	if handle: handle_pose=handle.transform
	old_lock=w.underground.lock_fittings[2].get_node("SlidingPin")
	if old_lock: old_lock_pose=old_lock.transform
	rod=bar_mesh.build(w.Assets.instantiate("hatch_brace_pipe")); w.root.add_child(rod)
	build_rod_supports()
	build_rod_rack()
	fittings=preload("res://scripts/campaign/hatch_fittings.gd").new()
	fittings.build(self)

func fraction(task: String) -> float:
	var row=w.Rules.find_task(c.public,task)
	var work=c.public.five_day.holds.get(task,{})
	if not work.get("engaged",true): return 0.
	return clampf(float(work.get("progress",0))/maxf(.01,float(row.get("seconds",1))),0.,1.)

func holding_for_crew() -> bool:
	return not local_edge.is_empty() and Input.is_physical_key_pressed(KEY_E) and participants().size()>1

func goal() -> String:
	var f=c.public.five_day
	var s=f.world.get("hatch_struggle",{})
	var team=participants().size()>1
	var peer=c.game.local_player.peer_id
	if s.get("grabbed",false):
		if int(f.injury.get("actor",0))==peer: return "抽回手臂"
		if escape.aid_key:
			return "撑住垫片，留意盖板" if escape.aid_key==MOUSE_BUTTON_LEFT else "拉住同伴，留意盖板"
		if holding_for_crew() and needed(s,required()+1)>0: return "踩住别松，等同伴挣脱"
		if needed(s,required())>0: return "踩住黄踏片，稳住盖板"
		return "松开踏片，去拉同伴" if holding_for_crew() else "靠近销座，拉住同伴"
	if not f.done.has("press") or not team and not s.get("stop",false):
		if not team: return "踩住黄踏片"
		return "各压一块黄踏片  ·  %d 人"%required() if required()>1 else "一人踩住黄踏片"
	if team:
		if holding_for_crew(): return "踩稳，等同伴落锁" if s.get("released",false) else "压住别松，让同伴操作"
		if needed(s,required())>0 and int(f.injury.get("actor",0))!=peer and int(s.get("holder",0))!=peer:
			return "还差 %d 人压住亮着的踏片"%needed(s,required())
	if not f.done.has("bar"): return "拔出箱边的红把横杆"
	if not f.done.has("pin"):
		return "压住踏片，让同伴插销" if s.get("holder",0)!=peer else "把横杆压进亮着的销座"
	if not f.done.has("release"): return "抓住同伴，拉他一把" if int(f.injury.get("actor",0))!=peer else "抽回手臂"
	return "扳下红色锁扣"

# Visual receipt only. The authority still checks token, distance and
# freshness through live() on every request rather than trusting a save.
static func needed(s: Dictionary,minimum: int) -> int:
	var remaining=minimum-(1 if s.get("stop",false) else 0)
	for i in 3:
		if int(s.get("pressed_pads",0)) & (1<<i): remaining-=1
	return maxi(0,remaining)

func mount_final_pin(point: Vector3):
	var cover: Node3D=w.underground.cover
	var plank: MeshInstance3D=cover.get_node("WoodenPanelThickness")
	var leaf_top=(plank.transform*plank.mesh.get_aabb()).end.y
	# Use the closed hinge frame for the installation coordinates. The wood,
	# plate and screws then move together even if a warm view is already open.
	var closed_frame: Transform3D=cover.get_parent().global_transform*Transform3D(Basis.from_scale(cover.scale),cover.position)
	pin_visual=w.Assets.instantiate("hatch_final_pin")
	var seat: Vector3=closed_frame.affine_inverse()*c.map.to_global(point)
	var base: MeshInstance3D=pin_visual.get_node("LatchBase")
	seat.y=leaf_top-(Transform3D(Basis(Vector3.RIGHT,-PI/2),Vector3.ZERO)*base.transform*base.mesh.get_aabb()).position.y
	cover.add_child(pin_visual)
	pin_visual.position=seat; pin_visual.rotation.x=-PI/2
	pin_visual.hide()
func build_rod_supports():
	# These two sockets are installed on the stationary rim, not the sprung
	# leaf. Their feet land beyond the opening; the top cantilevers to the pipe.
	var base: MeshInstance3D=pin_visual.get_node("LatchBase")
	var bolt: MeshInstance3D=pin_visual.get_node("LatchBaseBolt-1-1")
	rod_supports=Node3D.new(); rod_supports.name="FinalBarRimSockets"; w.root.add_child(rod_supports)
	rod_supports.position=at+BAR_SEAT-Vector3.UP*.101
	for side in [-1,1]:
		var socket=Node3D.new(); socket.name="SocketWest" if side<0 else "SocketEast"
		rod_supports.add_child(socket)
		socket.position.x=side*bar_mesh.half_length
		if side<0: socket.rotation.y=PI
		support_piece(socket,"Sole",Vector3(.055,.005,0),Vector3(.072,.010,.104),base.material_override)
		support_piece(socket,"Heel",Vector3(.053,.036,0),Vector3(.040,.054,.078),base.material_override)
		support_piece(socket,"Seat",Vector3(.015,.060,0),Vector3(.102,.018,.071),base.material_override)
		for side_z in [-1,1]:
			support_piece(socket,"Collar",Vector3(-.008,.080,side_z*.037),Vector3(.053,.022,.012),base.material_override)
			var screw=MeshInstance3D.new(); screw.mesh=bolt.mesh; screw.material_override=bolt.material_override
			socket.add_child(screw); screw.position=Vector3(.081,.010,side_z*.028)
	rod_supports.hide()
func build_rod_rack():
	# One empty socket for each original bar; the two stems are a clear
	# 18 cm apart and share existing solid floor behind the hatch.
	var steel: Material=pin_visual.get_node("LatchBase").material_override
	var stock: Vector3=c.targets.five_final_bar.position
	rod_rack=Node3D.new(); rod_rack.name="FinalBarRackFoot"; w.root.add_child(rod_rack)
	rod_rack.position=Vector3(stock.x,at.y-.001,stock.z)
	add_rack_socket(rod_rack,steel)
	var spare=Node3D.new(); spare.name="SpareSocket"; rod_rack.add_child(spare); spare.position.x=-.18
	add_rack_socket(spare,steel)
	rod_rack.hide()
func add_rack_socket(mount: Node3D,steel: Material):
	support_piece(mount,"FloorPlate",Vector3(0,.0075,0),Vector3(.115,.015,.115),steel)
	var boot=MeshInstance3D.new(); boot.name="RodSocket"; boot.mesh=CylinderMesh.new()
	boot.mesh.height=.091; boot.mesh.top_radius=.047; boot.mesh.bottom_radius=.041; boot.mesh.radial_segments=12
	boot.material_override=steel; mount.add_child(boot); boot.position.y=.059
static func dawn_braces_stowed(f: Dictionary) -> bool:
	var event=f.get("event","")
	return event=="E-02" or (event=="E-01" and f.get("done",{}).has("open"))
static func spare_dock(final_target: Vector3) -> Vector3:
	# Both ends contact the same socket height; the spare is 15 cm longer.
	return final_target+Vector3(-.18,.075,0)
func support_piece(parent: Node3D,label: String,point: Vector3,dimensions: Vector3,material: Material):
	var part=MeshInstance3D.new(); part.name=label; part.mesh=BoxMesh.new()
	part.mesh.size=dimensions; part.material_override=material
	parent.add_child(part); part.position=point
func initialize():
	if c.model.data.five_day.event!="D5-06" or not state().is_empty(): return
	c.model.data.five_day.world.hatch_struggle={"stop":false,"bar":"stock","holder":0,"token":"","grabbed":false,"released":false,"latched":false,"pin_spent":false,"grab_started":0.0,"release_seconds":0.0,"bar_bend":0.0,"lock_strain":0.0,"load_seconds":0.0,"settle_seconds":0.0}
	peers=participants(); state()["active_peers"]=peers.duplicate(); c.remember_members(); c.model._checkpoint()
func usable(id: int,key: String) -> bool:
	var p=c.game.players.get(id); var target=c.targets.get(key)
	return is_instance_valid(p) and is_instance_valid(target) and not p.downed and not p.hidden and not p.traversing and c.Reach.accessible(p,target,2.1) and p.global_position.distance_to(target.global_position)<1.35
func request(id: int,key: String):
	if key=="lift":
		pressers.erase(id)
		w.transact(id,"five_hold_stop","D5-06/press","")
		return
	if c.model.data.five_day.event!="D5-06" or id not in participants() or key not in edges or not usable(id,key): return
	var token=str(c.member_tokens.get(id,""))
	if token.is_empty(): return
	for other in pressers:
		if other!=id and pressers[other].key==key and live(int(other)): return
	waiting.clear()
	pressers[id]={"key":key,"token":token,"at":float(c.model.data.total_time)}
	if participants().size()==1 and c.model.data.five_day.done.has("press"): state().stop=true
	# First-time edge work still completes through Rules' hold transaction.
	if not c.model.data.five_day.done.has("press"):
		w.transact(id,"five_hold","D5-06/press","hatch_edge")
func live(id: int) -> bool:
	var row=pressers.get(id,{})
	return id in participants() and not row.is_empty() and row.token==c.member_tokens.get(id,"!") and float(c.model.data.total_time)-float(row.at)<=.35 and usable(id,row.key)
func count() -> int:
	if c.model.data.five_day.event!="D5-06" or state().is_empty(): return 0
	var n=0
	for id in pressers:
		if live(int(id)): n+=1
	return n+(1 if state().stop else 0)
func context(id: int,who: Dictionary) -> Dictionary:
	who.online=participants()
	who.pressure_held=count()>=required()
	who.assisting=usable(id,"five_final_pin") and state().get("grabbed",false)
	return who
func guard(task: String,id: int) -> String:
	var s=state()
	if s.is_empty(): return "盖板尚未进入争夺状态。"
	if task=="press" and count()==0: return "踩住黄踏片。"
	if task=="bar" and not context(id,{}).pressure_held: return "有人压住盖板才能拔杆。"
	if task=="pin":
		if s.bar!="carried" or s.holder!=id or s.token!=c.member_tokens.get(id,"!"): return "让拿横杆的人来插销。"
		if int(w.preparation.reserve.state().goods.get("parts",0))<1: return "储备中缺少最终固定销材料。"
	if task=="release":
		if not s.grabbed: return "伤者已经脱离抓握。"
		if not s.get("escape",{}).get("ready",false): return "伤者按现场方向借力挣脱；H 可切换持续按住辅助。队友在肩侧持续拉扶或用垫片撑开抓握。"
	if task=="latch" and (not s.released or count()<required()): return "先挣脱手臂，再压住受力边落闩；单人止挡仍能承力。"
	return ""
func effect(task: String,who: Dictionary):
	var s=state(); var id=int(who.id)
	match task:
		"press":
			if participants().size()==1: s.stop=true
		"bar": s.bar="carried"; s.holder=id; s.token=c.member_tokens.get(id,"")
		"pin":
			if not s.pin_spent: w.preparation.reserve.state().goods.parts-=1; s.pin_spent=true
			s.bar="wedged"; s.holder=0; s.token=""
			s.grabbed=true; s.grab_started=float(c.model.data.total_time)
			var p=c.game.players.get(id)
			# The tool roll goes with the bar. It never depends on which
			# connected member took it off the winch two days earlier.
			var bite=8. if Handle.collected(c.model.data) else 18.
			if is_instance_valid(p): c.vitals.damage(p,minf(bite,maxf(0,p.health-1)),"",{"kind":"hatch"})
			escape.start(id)
		"release":
			s.grabbed=false; s.released=true; s.release_seconds=maxf(0,float(c.model.data.total_time)-float(s.grab_started))
			c.model.data.five_day.injury["release_seconds"]=s.release_seconds
			c.model.data.five_day.injury["severity"]="需观察的前臂咬伤" if s.release_seconds<10 else "持续拉扯的前臂咬伤"
			c.model.data.five_day.injury["assisted"]=s.get("escape",{}).get("assisted",false)
			# The medical handoff retains any material used to open the grasp.
			var spent=[Handle.TOOL] if Handle.collected(c.model.data) else []
			if s.get("escape",{}).get("tool_spent",false): spent.append("撑握垫片")
			c.model.data.five_day.injury["used"]=spent
		"latch": s.latched=true; s.bar="installed"; s.holder=0; s.token=""; s.stop=false; s["settle_seconds"]=0.0; pressers={}
func input(event: InputEvent) -> bool:
	if c.public.five_day.event!="D5-06": return false
	if event is InputEventMouseButton: return escape.input(event)
	if not event is InputEventKey: return false
	if event.physical_keycode==KEY_E and not event.pressed: lift_foot()
	if escape.input(event): return true
	if event.physical_keycode!=KEY_E or not event.pressed: return false
	if event.echo: return false
	var key=c.aim()
	if key not in edges: return false
	if pad_taken(key): return true
	planted_at=c.game.local_player.global_position
	local_edge=key; pulse=.1; c.request("five_hatch_pressure",local_edge,""); return true

func lift_foot():
	if local_edge.is_empty(): return
	local_edge=""
	c.request("five_hatch_pressure","lift","")

# Only the operator gets a first-person hand, and only while actually
# operating the fitting: paused task progress persists after releasing E.
func grip(p) -> Dictionary:
	if escape.aid_key and FieldInput.held(escape.aid_key) and not c.game.ui_block and c.game.pointer.gameplay():
		var fingers=w.wound_visuals.fingers
		if is_instance_valid(fingers) and fingers.is_visible_in_tree() and escape.local_assist():
			var grip_at=fingers.spacer if escape.aid_key==MOUSE_BUTTON_LEFT else fingers.shoulder
			if grip_at.is_visible_in_tree(): return {"part":grip_at,"age":minf(.14,maxf(0.,float(c.public.total_time)-escape.help_since))}
	var job=w.local_hold
	if w.hold_event!="D5-06" or job not in ["bar","pin","latch"] or not Input.is_physical_key_pressed(KEY_E): return {}
	var f=c.public.five_day
	if f.done.has(job) or c.game.ui_block or not c.game.pointer.gameplay() or not is_instance_valid(fittings): return {}
	var hold=f.holds.get(job,{})
	if not hold.get("engaged",true) or int(hold.get("actor",0))!=p.peer_id or c.presentation_aim()!=w.physical_key(hold.station): return {}
	var grip_at=fittings.catch_handle if job=="latch" else fittings.stem
	if not grip_at.is_visible_in_tree(): return {}
	var age=minf(float(hold.progress),.14)
	if job=="latch": age+=smoothstep(.86,1.,fraction(job))*.23
	return {"part":grip_at,"age":age}

# A planted foot does not lift when the player turns to look at the
# operator. Moving off the switch still cancels, as does loss of reach.
func planted() -> bool:
	if not holding_for_crew() or c.game.ui_block or not c.game.pointer.gameplay(): return false
	var p=c.game.local_player
	return planted_at.distance_to(p.global_position)<.28 and usable(p.peer_id,local_edge)

func local_tick(delta: float):
	escape.local_tick(delta)
	if c.public.five_day.event!="D5-06": local_edge=""; return
	if local_edge.is_empty(): return
	if participants().size()>1:
		if not planted(): lift_foot(); return
	elif not Input.is_physical_key_pressed(KEY_E) or not c.game.pointer.gameplay() or c.game.ui_block or c.presentation_aim()!=local_edge:
		lift_foot(); return
	pulse-=delta
	if pulse<=0: pulse=.1; c.request("five_hatch_pressure",local_edge,"")
func refresh_crew():
	if state().is_empty(): return
	var now=participants()
	var reinforced=c.model.data.five_day.branches.get("extra_bar",false)
	if peers.any(func(id): return id not in now) or w.Rules.required_pressers(now.size(),reinforced)>w.Rules.required_pressers(peers.size(),reinforced):
		c.model.data.five_day.grace=maxf(5,c.model.data.five_day.grace)
	peers=now
	state()["active_peers"]=now.duplicate()

func tick(delta: float=0.0):
	if c.game.authority: update_load(delta)
	if c.model.data.five_day.event!="D5-06" or state().is_empty(): return
	refresh_crew()
	var pads=0
	for id in pressers.keys():
		if not live(int(id)):
			pressers.erase(id)
			continue
		pads|=1<<edges.find(pressers[id].key)
	var s=state()
	s["pressed_pads"]=pads
	if s.grabbed and not s.has("escape"):
		var patient=escape.patient_id()
		if patient>0: escape.start(patient)
	escape.tick(delta)
	if s.bar=="carried" and (not c.game.players.has(int(s.holder)) or s.token!=c.member_tokens.get(int(s.holder),"!") or c.game.players[int(s.holder)].downed):
		s.bar="stock"; s.holder=0; s.token=""
		if not s.pin_spent: c.model.data.five_day.done.erase("bar"); c.model.data.five_day.holds.erase("pin")
func update_load(delta: float):
	var s=state(); var f=c.model.data.five_day
	if s.is_empty() or f.failed or f.event not in ["D5-06","D5-07"]: return
	var dt=clampf(delta,0,.25); var pressure=clampf(float(f.pressure)/100,0,1)
	var strain=maxf(float(s.get("lock_strain",0)),.12+pressure*.8) if f.event=="D5-06" else float(s.get("lock_strain",.3))
	s["lock_strain"]=minf(1,strain)
	if s.bar not in ["wedged","installed"]: return
	var bend=float(s.get("bar_bend",.085 if s.get("latched",false) else 0))
	if f.event=="D5-06":
		s["load_seconds"]=float(s.get("load_seconds",0))+dt
		var impact=impact_weight(float(s.load_seconds),1.25)
		var target=.025+pressure*.10
		bend=maxf(bend,move_toward(bend,target,dt*(.012+impact*.035)))
	else:
		# Two diminishing post-latch knocks, then a stable residual bow.
		# No recurring repair, material consumption, or new input is introduced.
		s["settle_seconds"]=float(s.get("settle_seconds",minf(7,float(f.event_seconds))))+dt
		if float(s.settle_seconds)<=6:
			var impact=settling_impact(float(s.settle_seconds))
			bend=maxf(bend,move_toward(bend,.085,dt*.02))+impact*dt*.014
	s["bar_bend"]=minf(.14,bend)
	s.lock_strain=maxf(float(s.lock_strain),minf(1,float(s.bar_bend)*6))
static func impact_weight(seconds: float,period: float) -> float:
	return pow(maxf(0,1-fmod(seconds,period)/.22),2)
static func settling_impact(seconds: float) -> float:
	return maxf(0,1-absf(seconds-2)/.22)+.6*maxf(0,1-absf(seconds-5)/.22)
# A taken pad is not a second source of pressure. Keep the current
# player's own hold live as it crosses the server acknowledgement.
func pad_taken(key: String) -> bool:
	if key==local_edge or key not in edges: return false
	var mask=int(c.public.five_day.world.get("hatch_struggle",{}).get("pressed_pads",0))
	return (mask & (1<<edges.find(key)))!=0

func hint(key: String) -> String:
	if key=="five_final_pin" and not escape.hint().is_empty(): return escape.hint()
	if c.public.five_day.event!="D5-06" or key not in edges or pad_taken(key): return ""
	var f=c.public.five_day
	if f.world.get("hatch_struggle",{}).get("stop",false):
		return "[ 按住 E ] 踩住卸力" if f.pressure>=12 else ""
	return "[ 按住 E ] 压住踏片"
func visuals():
	if not is_instance_valid(rod): return
	var f=c.public.five_day; var s=f.world.get("hatch_struggle",{}); var active=f.event=="D5-06"
	# Hide and reset the unused hardware once. Earlier survey tasks still
	# slide their own pin. A saved brace, even after dawn, remains live.
	var unused=not active and s.is_empty()
	if unused and fittings_parked and escape.poses.is_empty(): return
	fittings_parked=unused
	if not active: last_knock=-1
	elif float(f.event_seconds)<2.0 and c.public.evidence.has("line_brake"):
		# The first three knocks are below the cover, not in the UI. Time
		# slots keep retries deterministic and avoid bursts on a late join.
		var beat=floori(float(f.event_seconds)/.56)
		if beat<3 and beat>last_knock:
			last_knock=beat
			c.game.sound.spatial("step_metal",c.ORIGIN+at+Vector3.DOWN*.6,-8 if beat==2 else -12)
	# Only the current fitting should steal the ray. Keep the edge inputs
	# alive for partners and for solo re-presses when the stop slips.
	var needs_feet=active and (participants().size()>1 or not s.get("stop",false))
	var slipping=active and not f.done.has("pin") and f.pressure>=12.
	for key in edges:
		c.targets[key].collision_layer=4 if active and (needs_feet or slipping or key==local_edge) else 0
	c.targets.five_final_bar.collision_layer=4 if active and f.done.has("press") and not f.done.has("bar") else 0
	c.targets.five_final_pin.collision_layer=4 if active and f.done.has("bar") and not f.done.has("release") else 0
	rod.visible=active or s.get("latched",false); rod.position=c.targets.five_final_bar.position; rod.rotation.z=0
	pin_visual.visible=active or s.get("latched",false)
	rod_supports.visible=pin_visual.visible
	# “latched” records the completed night action. The real morning open
	# removes the brace from the opening even on a resumed/newly joined view.
	var stowed: bool=s.get("latched",false) and dawn_braces_stowed(f)
	rod_rack.visible=active or stowed
	rod_rack.get_node("SpareSocket").visible=stowed and f.world.get("hatch_brace",{}).get("mode","") in ["installed","ready"]
	if not stowed and s.get("bar","") in ["installed","wedged"]: rod.position=at+BAR_SEAT; rod.rotation.z=PI/2
	elif s.get("bar","")=="carried" and c.game.players.has(int(s.holder)):
		var insertion=fraction("pin")
		rod.visible=insertion>0.
		if rod.visible:
			var raised=1.-smoothstep(0.,.83,insertion)
			rod.position=at+BAR_SEAT+Vector3(.02,.33,-.06)*raised
			rod.rotation.z=PI/2-.27*raised
	var seated=s.get("bar","") in ["installed","wedged"]
	var impact=impact_weight(float(s.get("load_seconds",0)),1.25) if active and seated else settling_impact(float(s.get("settle_seconds",7))) if f.event=="D5-07" and seated else 0.0
	bar_mesh.apply(float(s.get("bar_bend",.085 if s.get("latched",false) else 0))+.005*impact if seated else 0)
	var strain=float(s.get("lock_strain",.3 if s.get("latched",false) else 0))
	var inserted=s.get("pin_spent",false)
	var insertion=1.0 if inserted else fraction("pin") if active else 0.0
	if sliding_pin:
		sliding_pin.transform=sliding_pose; sliding_pin.position.x+=.075*(1-insertion)
		sliding_pin.rotation.z+=strain*.06+impact*.012 if inserted else 0
	if handle:
		handle.transform=handle_pose
		var latched=1.0 if s.get("latched",false) else fraction("latch") if active else 0.0
		handle.rotate_object_local(Vector3.RIGHT,-.55*latched)
	if old_lock:
		# The earlier inspection owns axial travel. Only twist the loose pin under load.
		old_lock.rotation.z=old_lock_pose.basis.get_euler().z+strain*.18
	for p in c.game.players.values():
		if not s.get("grabbed",false): escape.release(p)
	fittings.fit_grip(self,seated and not stowed)
	if active:
		w.underground.cover.transform=cover_pose
		var lifted=1.-(1.0 if s.get("stop",false) or seated else fraction("press"))
		w.underground.cover.rotation.z+=deg_to_rad(1.9*lifted+float(f.pressure)*.115)
		fittings.sync(self,f,s)
	else: fittings.hide()
	if f.event=="D5-07" and s.get("latched",false):
		fittings.sound_load(float(s.get("settle_seconds",7)),true)
		w.underground.cover.transform=cover_pose
		w.underground.cover.rotation.z+=impact*.01
func restore():
	waiting.clear(); wait_until=0
	if is_instance_valid(fittings): fittings.cancel_breach()
	escape.restore()
	if is_instance_valid(w) and is_instance_valid(w.underground.cover): w.underground.cover.transform=cover_pose
	if is_instance_valid(old_lock): old_lock.transform=old_lock_pose
	if is_instance_valid(pin_visual):
		pin_visual.hide(); pin_visual.queue_free()
	rod=null; rod_supports=null; rod_rack=null; pin_visual=null; sliding_pin=null; handle=null; old_lock=null; fittings=null; edges=[]; pressers={}; local_edge=""; bar_mesh=preload("res://scripts/campaign/five_day_hatch_bar_mesh.gd").new()
static func valid(s: Variant) -> bool:
	if s is Dictionary:
		for key in ["bar_bend","lock_strain","load_seconds","settle_seconds"]:
			if not s.has(key): continue
			var value=s[key]
			if not (value is int or value is float) or not is_finite(float(value)) or value<0: return false
			if key=="bar_bend" and value>.14 or key=="lock_strain" and value>1: return false
	if s is Dictionary and s.has("pressed_pads"):
		var pads=s.pressed_pads
		if not (pads is int or pads is float) or not is_finite(pads) or pads<0 or pads>7 or pads!=floor(pads): return false
	if s is Dictionary and s.has("active_peers"):
		if not s.active_peers is Array or s.active_peers.size()>8: return false
		var seen=[]
		for id in s.active_peers:
			if not (id is int or id is float) or not is_finite(float(id)) or id<=0 or id!=floor(id) or id in seen: return false
			seen.append(id)
	if s is Dictionary and s.has("escape") and not preload("res://scripts/campaign/five_day_hatch_escape.gd").valid(s.escape): return false
	if not s is Dictionary or s.get("bar") not in ["stock","carried","wedged","installed"] or not s.get("token") is String: return false
	for key in ["stop","grabbed","released","latched","pin_spent"]:
		if not s.get(key) is bool: return false
	for key in ["holder","grab_started","release_seconds"]:
		var n=s.get(key)
		if not (n is int or n is float) or not is_finite(float(n)) or n<0: return false
	if s.holder!=floor(s.holder) or s.token.length()>64 or (s.grabbed and s.released) or (s.latched and not s.released): return false
	return s.holder>0 and not s.token.is_empty() if s.bar=="carried" else s.holder==0 and s.token.is_empty()
