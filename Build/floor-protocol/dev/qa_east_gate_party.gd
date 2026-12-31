extends SceneTree
## Production World.transact/tick with tiny original gate, wedge, capsules and
## the physical latch. Unrelated story/render/audio adapters are inert.
const State=preload("res://scripts/campaign/campaign_state.gd")
const Rules=preload("res://scripts/campaign/five_day_rules.gd")
class Idle extends RefCounted:
	const BINDINGS={}
	const ACTION=""
	var peek:
		get: return self
	var breach:
		get: return self
	var ride:
		get: return self
	var aisle:
		get: return self
	var lost:
		get: return self
	var journey:
		get: return self
	var lift:
		get: return self
	var repair:
		get: return self
	var watch:
		get: return self
	var cinema:
		get: return self
	func tick(_dt=null,_extra=null): pass
	func tick_doors(_dt): pass
	func local_tick(_dt,_extra=null): pass
	func inputs(_dt,_held): pass
	func guard(_event=null,_task=null,_who=null): return ""
	func count(): return 0
	func finish(): pass
	func clear(): pass
	func close_peek(): pass
	func gameplay(): return false
	var recovery:
		get: return self
	var loss:
		get: return self
	func claim_work(_event,_task,_who): pass
	func prepare_hold(_event,_task,_who): pass
	func context(_id,_who): return _who
	func automatic(_event,_task): return false
class Preparation extends Idle:
	const Plan=preload("res://scripts/campaign/house_priority.gd")
	var robot:
		get: return self
	func show_cradle(_owned): pass
	var sleep=preload("res://scripts/campaign/five_day_sleep.gd").new()
class Delivery extends "res://scripts/campaign/five_day_delivery.gd":
	# Hunt.restore reads the courier's ACTOR even on days with no orders.
	func tick(_dt: float): pass
class Night extends "res://scripts/campaign/five_day_night.gd":
	func tick(_dt): pass
	func inputs(_dt,_held): pass
class Bag extends RefCounted:
	func amount(_key,_p): return 1
class Player extends CharacterBody3D:
	var downed=false
	var hidden=false
	var traversing=false
	var inventory=Bag.new()
	var equipment
	var pitch=0.
	var yaw=0.
	var revive_target=0
	var crouching=false
	var captured=false
	var focus_blocked=false
	var game
class Game extends RefCounted:
	var local_player
	var players={}
	var authority=true
	var pointer=Idle.new()
	var ui_block=false
class Residence extends RefCounted:
	func inside_home(_c,p): return p.y>3.3
class Context extends RefCounted:
	var model=State.new()
	var public={}
	var game=Game.new()
	var targets={}
	var ORIGIN=Vector3.ZERO
	var Reach=preload("res://scripts/interaction_reach.gd")
	var Layout=preload("res://scripts/campaign/neighborhood_layout.gd")
	var residential_space=Residence.new()
	var life_view=Idle.new()
	var signatures=preload("res://scripts/campaign/signature_work.gd").new()
	var compound_gates=preload("res://scripts/campaign/compound_gates.gd").new()
	var rides={"vehicles":{}}
	var member_tokens={}
	var map: Node3D
	var map_kind="home"
	var loading_trace_ticks=0
	var paused=false
	var failure=false
	var messages=[]
	func remember_members(): pass
	func door_pivot(key): return targets.get(key)
	func send_message(_id,text,_kind=""): messages.append(text)
class TinyWorld extends "res://scripts/campaign/five_day_world.gd":
	func setup(_chapter): pass
	func move_actors(_dt): pass
	func update_visuals(_dt): camp.visuals()
	func update_cargo(_dt): pass
	func initialize_event(): pass
	func apply_world_effect(_event,_task,_who): pass
	func dialogue(_event,_task): return ""
	func commit(): c.public=c.model.public_view()
	func spawn_actor(_key,_index,_at,_phase): pass
var checks=0
var failures=[]
var c=Context.new()
var w=TinyWorld.new()
func _initialize():
	create_timer(25).timeout.connect(func(): print("EAST_GATE watchdog"); quit(2))
	call_deferred("run")
func check(ok,label):
	checks+=1; print("PASS " if ok else "FAIL ",label)
	if not ok: failures.append(label)
func view(): c.public=c.model.public_view()
func step(dt):
	c.model.data.total_time+=dt; w.tick(dt)
func request(id): w.transact(id,"five_hold","D3-04/close","compound_gate")
func add_player(id,at):
	var p=Player.new(); root.add_child(p); p.position=at; p.collision_layer=2; p.collision_mask=1
	var shape=CollisionShape3D.new(); shape.shape=CapsuleShape3D.new(); shape.shape.height=1.8; shape.shape.radius=.25; shape.position.y=.9; p.add_child(shape)
	c.game.players[id]=p; c.member_tokens[id]=str(id).repeat(64); return p
func reset_gate():
	var f=c.model.data.five_day; f.holds={}; w.inputs={}; c.compound_gates.state(w.camp.KEY).opening=1; view(); w.camp.visuals()

# Read the same snapshots on both sides of the cut. This scene lives beside
# CampRetreat because its first appearance predates the gate's physical props.
func check_duty_car(unit,index: int):
	var cars=preload("res://scripts/campaign/road_models.gd")
	var path=cars.path_for(cars.DUTY[index])
	if path.is_empty(): check(not unit.distant,"public model when game-only car is absent")
	else:
		check(unit.model.scene_file_path==path and unit.model.has_node("Driver") and unit.wheels.size()==4 and
			unit.distant.visibility_range_begin==32. and unit.distant.visibility_range_end==110.,"fitted duty model, driver, wheels and original LOD")

func check_patrol():
	var fleet=w.camp.patrol
	var f={"event":"D3-03","event_seconds":17.,"world":{"pizza":{"packed":false,"reel_at":17.}}}
	var peer={"map":c.map,"public":{"five_day":f}}
	fleet.sync(peer)
	check(fleet.get_child_count()==0,"no patrol during the meal")
	f.world.pizza.packed=true; fleet.sync(peer)
	var first=fleet.street
	var second=fleet.aid
	check_duty_car(first,0); check_duty_car(second,1)
	check(first.position.x>150. and second.position.z< -200.,"approach from the two continuations of the street")
	f.event_seconds=17.+4.54; fleet.sync(peer)
	var passing=first.transform
	check(first.circuit.x>.99 and first.circuit.y==0. and first.metres< -10.,"red sweep before reaching the glass")
	f.event_seconds=17.+5.48; fleet.sync(peer)
	check(first.circuit.y>.99 and first.circuit.x==0. and first.position.x<passing.origin.x and first.speed<12. and first.circuit.w>3.,"blue sweep, braking and still rolling")
	var horn=first.siren
	check(horn.get_parent()==first and horn.max_distance>horn.unit_size and horn.max_distance<100. and
		horn.attenuation_model==AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE and horn.stream.loop_mode==AudioStreamWAV.LOOP_FORWARD,
		"looped siren follows the roof with a finite spatial range")
	check(horn.volume_db<= -30. and horn.max_db<= -30.,"spoken order protects the near field as well")
	f.event_seconds=17.+9.; fleet.sync(peer)
	check(first.position.is_equal_approx(fleet.STREET) and first.speed==0. and first.collision_layer==1 and not horn.playing and
		second.position.z< -90.,"cruiser settles and falls silent while the responder is still up the avenue")
	f.event_seconds=17.+4.54; fleet.sync(peer)
	check(first.transform.is_equal_approx(passing),"rewinding a checkpoint restores the same heading and position")
	var crowd=preload("res://scripts/campaign/east_arrivals.gd").new()
	crowd.install(c)
	var paths=crowd.GROUPS.map(func(row): return row[5])
	for row in crowd.REAR: paths.append(row[0])
	var clearance=INF
	for mark in paths:
		var path=crowd.route(mark,true).path
		for point in path.get_baked_points():
			if point.x<first.bay.x-3.2: continue
			var side=point.z-first.bay.z
			clearance=minf(clearance,absf(side)-(fleet.STREET_BEND if side<0. else 0.))
	crowd.free()
	check(clearance>1.60 and clearance<INF,"both waves clear the swept lane, including the long run-in and the front bumper")
	f.event_seconds=17.+15.; fleet.sync(peer,.6)
	check(second.position.z<second.bay.z and second.speed>0. and second.siren.volume_db> -30.,"second approach continues beyond the call")
	f.event_seconds=17.+20.64; fleet.sync(peer)
	var kerb=second.transform
	f.event="D3-04"; f.event_seconds=0.; f.world.camp={}; fleet.sync(peer)
	var beam=second.beam
	var wrist=c.targets.five_camp_survivor.global_position-Vector3.UP*.48
	var ray=wrist-beam.global_position
	check(first==fleet.street and second==fleet.aid and second.transform==kerb and beam.visible and ray.length()<beam.spot_range and
		ray.angle_to(-beam.global_basis.z)<deg_to_rad(beam.spot_angle),"same parked pair through the cut; beam covers the kerb")
	f.world.camp.rescued=true; fleet.sync(peer)
	check(not beam.visible and second.circuit.w>0.,"lifting the woman extinguishes only the search beam")
	f.world.camp.locked=true; fleet.sync(peer)
	check(first.circuit==Vector4.ZERO and second.circuit==Vector4.ZERO,"lock leaves two unlit cars")
	f.event="D3-05"; f.event_seconds=4.; fleet.sync(peer)
	check(first==fleet.street and first.position.x<first.bay.x and second.transform==kerb,"staggered departure after the latch closes")
	f.event_seconds=7.; fleet.sync(peer,1.)
	check(second.position.z>second.bay.z and second.siren.volume_db> -18. and not first.siren.playing,"only the departing responder calls")
	fleet.priority(true,.05); fleet.priority(false,.22)
	check(fleet.duck==1.,"a gap in a line does not pump the siren")
	fleet.silence()
	check(not second.siren.playing and not first.engine.playing,"pause silences both lanes")
	f.event_seconds=31.; fleet.sync(peer)
	check(first.position.x< -250. and second.position.z>240.,"both routes continue well beyond the last camera")
	f.event_seconds=33.; fleet.sync(peer)
	check(fleet.get_child_count()==0,"evening cars released only after clearing the district")
	f.event="D4-01"; f.event_seconds=0.; f.elapsed=700.; f.world.camp.patrol_at=700.; fleet.sync(peer)
	var relief=fleet.watch
	check(relief.position.z>210. and not relief.siren,"silent daylight patrol enters from the south")
	check_duty_car(relief,2)
	f.event="D4-02"; f.elapsed=709.; f.event_seconds=0.; fleet.sync(peer)
	check(fleet.watch==relief and relief.metres< -30.,"fast transition does not teleport the watch car")
	f.elapsed=725.; fleet.sync(peer)
	check(relief.position.is_equal_approx(fleet.WATCH) and relief.circuit==Vector4.ZERO,"daylight car waits at the bay for clearance")
	f.world.camp.daylight_route=true; fleet.sync(peer)
	check(relief.circuit.z>0. and relief.circuit.x==0. and relief.circuit.y==0.,"the pedestrian route has steady running lights")
	f.event="D4-03"; f.world.camp.patrol_at=725.; f.event_seconds=6.; f.elapsed=731.; fleet.sync(peer)
	check(fleet.watch==relief and relief.position.z<0. and relief.collision_layer==0,"watch drives north after the route closes")
	f.event_seconds=34.; f.elapsed=759.; fleet.sync(peer)
	check(fleet.get_child_count()==0,"watch clears without leaving a collision behind")

func check_lattice():
	var gate=c.compound_gates
	var row=gate.gates[w.camp.KEY]
	for opening in [0.,.375,1.]:
		gate.pose(row,opening)
		for leaf in row.leaves:
			var span=lerpf(leaf.span,.65,opening)
			var stride=leaf.sign*span/gate.CELLS
			var posts=leaf.node.get_node("Uprights").multimesh
			var bars=leaf.node.get_node("Crossbars").multimesh
			check(posts.instance_count==gate.CELLS+1 and bars.instance_count==4*gate.CELLS,"two streams retain every upright and brace")
			check(is_equal_approx(leaf.head.position.x,leaf.anchor+leaf.sign*span) and is_equal_approx(leaf.collider.shape.size.x,span+.23),"moving drive and blocking width agree")
			# The two moving housings used to occupy the same centre at 0%.
			var motor=leaf.head.get_node("GateDrive")
			var hull=leaf.head.transform*motor.transform*motor.mesh.get_aabb()
			var nose=hull.end.x if leaf.sign>0 else hull.position.x
			check(hull.size.x>.228 and absf(nose-leaf.head.position.x)<.003,"rubber stop, not the motor centre, reaches the moving edge")
			# The dummy renderer has no instance transform readback.
			if DisplayServer.get_name()=="headless": continue
			var joined=true
			for i in gate.CELLS:
				var left=posts.get_instance_transform(i).origin
				var right=posts.get_instance_transform(i+1).origin
				if not is_equal_approx(right.x-left.x,stride): joined=false
				for j in 4:
					var bar=bars.get_instance_transform(4*i+j)
					var at=(left+right)*.5+Vector3.BACK*(-.16 if j<2 else .16)
					if not bar.origin.is_equal_approx(at) or not is_equal_approx(bar.basis.y.x,stride) or (bar.basis.y.y>0)!=(j%2==1): joined=false
			check(joined,"both crossed pairs still meet each pair of uprights")
	gate.pose(row,gate.state(w.camp.KEY).opening)

func face_ticket(p,point):
	var dir=(point-p.global_position-Vector3.UP*1.64).normalized()
	p.pitch=asin(dir.y); p.yaw=atan2(-dir.x,-dir.z)

func sign_out(f,state,p1,p2):
	var extra=w.camp.second_handle
	f.event="D3-05"; f.holds={}; state.locked=true; state.rescued=true
	f.world.actors.camp_survivor={"phase":"escaping"}
	view(); extra.update(c)
	check(not extra.available(c.public) and extra.hook.collision_layer==0,"an arm offered at the kerb is not proof the woman reached safety")
	state.rescued=false; f.world.actors.camp_survivor.phase="left"
	view(); check(not extra.available(c.public),"a deserted kerb after the cut promises no equipment")
	state.rescued=true
	view(); extra.update(c)
	check(extra.hook.visible and extra.hook.collision_layer==4,"only the woman who reached safety could leave something on the handle")
	var out=extra.hook.global_position
	p1.position=out+Vector3(1.,-1.,0.)
	p2.position=out+Vector3(-.2,-1.,1.17)
	face_ticket(p1,out); face_ticket(p2,out)
	await physics_frame; await physics_frame
	w.transact(1,extra.ACTION,"take",extra.KEY)
	check(not extra.collected(c.public),"a hand on the street side cannot reach round the winch")
	p2.yaw+=PI
	w.transact(2,extra.ACTION,"take",extra.KEY)
	check(not extra.collected(c.public),"the correct range with the wrong gaze is refused")
	face_ticket(p2,out)
	p2.downed=true
	w.transact(2,extra.ACTION,"take",extra.KEY)
	p2.downed=false
	w.transact(2,extra.ACTION,"take","compound_gate")
	check(not extra.collected(c.public),"a downed collector and a request for the wheel cannot claim a gift")
	var saved=f.duplicate(true)
	f.event="D4-02"; view()
	check(extra.available(c.public),"the morning supply run offers a second chance")
	w.transact(2,extra.ACTION,"take",extra.KEY)
	check(extra.collected(c.public) and not extra.available(c.public),"second peer takes the only cuff for the crew")
	var before=c.public.evidence.duplicate(true)
	w.transact(2,extra.ACTION,"take",extra.KEY)
	check(c.public.evidence==before and not extra.available(c.model.data),"a stale pickup cannot create a second record")
	check(saved.world.camp==f.world.camp,"rescue and winding history remain intact")

func run():
	w.c=c; w.root=Node3D.new(); root.add_child(w.root); c.map=Node3D.new(); w.root.add_child(c.map)
	c.model.begin_five_day(81432); Rules.enter(c.model,"D3-04"); c.model.data.five_day.world={"actors":{},"cargo":{}}; view()
	# Replace unrelated modules; the original request, validation, Rules and
	# camp mechanism, physics and hold validation remain production code.
	for key in ["visitors","community_call","laundry","fuel","alley","seventh","hospital","clinic","pizza","group_visit","lure","intrusion","tv","siege","underground","refuge","refuge_radio","false_platform","hatch_struggle","medical_care","evacuation","repair_tool","invitation","interaction","skill_checks"]: w.set(key,Idle.new())
	w.delivery=Delivery.new()
	w.air=Idle.new()
	w.preparation=Preparation.new(); w.preparation.sleep.setup(w); w.night=Night.new(); w.night.c=c
	w.rain=w.RainWalk.new(); w.rain.install(w)
	w.reinforcement.c=c; w.reinforcement._world=weakref(w)
	c.compound_gates.c=c
	w.exchange.setup(w)
	var gate=Node3D.new(); gate.name="G-E"; gate.position=Vector3(35.2,0,0); gate.rotation.y=PI/2; c.map.add_child(gate)
	var source=MeshInstance3D.new(); source.mesh=BoxMesh.new(); source.mesh.size=Vector3(12,1.6,.52); source.position.y=.8; gate.add_child(source); c.compound_gates.build(gate)
	w.camp.setup(w); w.camp.initialize("D3-04")
	check_lattice()
	check_patrol()
	var f=c.model.data.five_day; var state=f.world.camp; f.done={"arrive":true,"track":true}; state.started=true; state.cleared=true; view()
	var p1=add_player(1,Vector3(33,0,1.7)); var p2=add_player(2,Vector3(33,0,2.5))
	await physics_frame; await physics_frame
	var curb=c.targets.five_camp_survivor.position-Vector3.UP
	p1.position=curb+Vector3.LEFT*1.68
	p2.position=curb+Vector3.LEFT*.94
	await physics_frame
	var rescue="D3-04/survivor"
	w.transact(2,"five_act",rescue,"camp_survivor")
	check(not f.done.has("survivor") and not state.rescued,"a tap cannot bypass the host-side lift")
	w.transact(1,"five_hold",rescue,"camp_survivor"); step(.1)
	check(f.holds.has("survivor") and is_zero_approx(f.holds.survivor.progress),"approaching from prompt range gives no lift yet")
	p1.position=curb+Vector3.LEFT*.94; await physics_frame
	w.transact(1,"five_hold",rescue,"camp_survivor"); step(.1)
	w.transact(2,"five_hold",rescue,"camp_survivor")
	check(int(f.holds.survivor.actor)==1 and not w.inputs.has(2) and is_equal_approx(f.holds.survivor.progress,.1),"only one pair of hands can pull")
	w.transact(1,"five_hold_stop",rescue,""); step(.05)
	check(not f.holds.has("survivor"),"letting go releases ownership and progress")
	w.transact(2,"five_hold",rescue,"camp_survivor"); step(.1)
	check(int(f.holds.survivor.actor)==2 and is_equal_approx(f.holds.survivor.progress,.1),"a teammate can offer their own hand")
	w.transact(2,"five_hold_stop",rescue,"")
	w.transact(1,"five_hold",rescue,"camp_survivor"); step(.1)
	check(int(f.holds.survivor.actor)==1 and is_equal_approx(f.holds.survivor.progress,.1),"same-frame rescue handoff starts a new lift")
	c.member_tokens[1]="a".repeat(64); step(.1)
	check(not f.holds.has("survivor") and not w.inputs.has(1),"a replacement cannot inherit the previous rescuer's hand")
	w.transact(2,"five_hold",rescue,"camp_survivor"); step(.1)
	c.game.players.erase(2); step(.1)
	check(not f.holds.has("survivor") and not w.inputs.has(2),"disconnection cannot strand the resident half raised")
	c.game.players[2]=p2
	w.transact(1,"five_hold",rescue,"camp_survivor"); step(.1)
	p1.position=Vector3(33,0,1.7); p2.position=Vector3(33,0,2.5)
	await physics_frame
	step(.1)
	check(not f.holds.has("survivor") and not f.done.has("survivor"),"out-of-reach packets give no rescue or helper")
	reset_gate()
	w.camp.visuals(); var stop_at=w.camp.wedge.global_position; var old_fields=state.keys()
	check(w.camp.wedge.scene_file_path=="res://assets/five-day/authored/door_wedge.tscn" and w.camp.wedge.has_node("TaperedWedge"),"original indexed door wedge reused at original roller")
	check(w.camp.wedge_body.collision_layer==1 and stop_at.distance_to(gate.to_global(Vector3(5.21,.025,0)))<.02,"prepositioned stop has original small collision and roller-derived placement")
	p1.position=Vector3(31,0,1.7); request(1)
	check(not w.inputs.has(1) and not f.holds.has("close"),"no remote operation from across the court")
	p1.position=Vector3(34.7,0,1.7); request(1)
	check(not w.inputs.has(1) and not f.holds.has("close"),"cannot pull through the rear of the drive")
	p1.position=Vector3(33,0,1.7)
	request(1); check(w.inputs.has(1) and int(f.holds.close.actor)==1,"normal five_hold starts primary at reachable gate")
	step(.1); var solo=1.0-float(c.compound_gates.state(w.camp.KEY).opening)
	check(is_equal_approx(solo,.1/6),"solo ordinary hold physically closes gate without partner")
	check(w.camp.wedge.global_position.distance_to(stop_at)>.6,"first ordinary close withdraws actual stop off rail")
	check(Rules.hands_busy(f,1),"a live winch operator has no free hand")
	w.transact(1,"five_hold_stop","D3-04/close",""); step(.1)
	check(not Rules.hands_busy(f,1) and is_equal_approx(f.holds.close.progress,solo*6.),"the parked winch keeps its travel, not the operator's hand")
	f.holds.close.erase("working")
	check(Rules.hands_busy(f,1),"missing work status never asserts an old hand is free")
	request(2); step(.1)
	check(Rules.hands_busy(f,2) and not Rules.hands_busy(f,1) and is_equal_approx(f.holds.close.progress,solo*12.),"next operator resumes at the parked height")
	reset_gate(); request(1); request(2)
	c.member_tokens[2]="b".repeat(64); step(.1)
	check(not w.inputs.has(2) and is_equal_approx(1.-float(c.compound_gates.state(w.camp.KEY).opening),solo),"a reused helper socket supplies no force")
	p1.focus_blocked=true; request(2); step(.1)
	check(not w.inputs.has(1) and int(f.holds.close.actor)==2 and is_equal_approx(f.holds.close.progress,solo*12.),"a covered primary cannot block the next hand or add extra force")
	p1.focus_blocked=false
	reset_gate(); request(1); request(2)
	check(w.inputs.has(2) and int(f.holds.close.actor)==1,"second normal five_hold joins without stealing primary ownership")
	step(.1); var coop=1.0-float(c.compound_gates.state(w.camp.KEY).opening)
	check(is_equal_approx(coop,solo*1.2),"two actual requests add physical force by twenty percent")
	check(is_equal_approx(float(f.holds.close.progress),coop*6.),"the same extra travel counts toward completion")
	# Only primary keeps sending. Helper's original server input expires.
	for i in 4: request(1); step(.1)
	var before=float(c.compound_gates.state(w.camp.KEY).opening); request(1); step(.1)
	check(not w.inputs.has(2) and is_equal_approx(before-float(c.compound_gates.state(w.camp.KEY).opening),solo),"helper input expiration removes bonus while primary continues")
	# Online primary releases E; an ordinary helper request claims existing
	# work after expiration, keeping progress without an extra confirmation.
	var work_before=float(f.holds.close.progress); c.model.data.total_time+=.31; request(2)
	check(int(f.holds.close.actor)==2 and is_equal_approx(float(f.holds.close.progress),work_before) and not w.inputs.has(1),"online primary releases E and helper's same E claims preserved progress")
	before=float(c.compound_gates.state(w.camp.KEY).opening); step(.1)
	check(is_equal_approx(before-float(c.compound_gates.state(w.camp.KEY).opening),solo),"online takeover continues solo physical force without expired primary bonus")
	reset_gate(); request(1); request(2); step(.1); work_before=float(f.holds.close.progress)
	p1.position=Vector3(20,0,20); await physics_frame; request(2)
	check(int(f.holds.close.actor)==2 and is_equal_approx(float(f.holds.close.progress),work_before) and not w.inputs.has(1),"online primary leaves station and same helper E takes over immediately")
	p1.position=Vector3(33,0,1.7); await physics_frame
	reset_gate(); request(1); request(2)
	request(2); p2.position=Vector3(20,0,20); await physics_frame
	before=float(c.compound_gates.state(w.camp.KEY).opening); request(1); step(.1)
	check(is_equal_approx(before-float(c.compound_gates.state(w.camp.KEY).opening),solo),"helper leaves reachable station and loses bonus before input expires")
	p2.position=Vector3(33,0,2.5); await physics_frame; request(2); p2.hidden=true
	before=float(c.compound_gates.state(w.camp.KEY).opening); request(1); step(.1)
	check(is_equal_approx(before-float(c.compound_gates.state(w.camp.KEY).opening),solo),"hidden helper cannot keep force")
	p2.hidden=false; request(2); c.game.players.erase(2)
	before=float(c.compound_gates.state(w.camp.KEY).opening); request(1); step(.1)
	check(not w.inputs.has(2) and is_equal_approx(before-float(c.compound_gates.state(w.camp.KEY).opening),solo),"helper disconnect removes bonus and solo closing remains possible")
	c.game.players[2]=p2; c.game.players.erase(1); step(.1)
	check(not f.holds.has("close"),"Rules.tick clears disconnected primary hold")
	request(2); check(w.inputs.has(2) and int(f.holds.close.actor)==2,"online survivor takes over with same normal five_hold after primary disconnect")
	c.game.players[1]=p1
	reset_gate(); p2.traversing=true; request(1); request(2)
	check(not w.inputs.has(2),"traversing helper is rejected at actual request entry")
	p2.traversing=false
	var wall=StaticBody3D.new(); root.add_child(wall); wall.position=Vector3(33.5,1.1,2.1); wall.collision_layer=1
	var wall_shape=CollisionShape3D.new(); wall.add_child(wall_shape); wall_shape.shape=BoxShape3D.new(); wall_shape.shape.size=Vector3(.12,2,.4)
	await physics_frame; await physics_frame; request(1); request(2)
	check(not w.inputs.has(2) and w.inputs.has(1),"actual blocking collider rejects helper reach while primary stays reachable")
	wall.free(); await physics_frame
	reset_gate(); var blocker=add_player(3,Vector3(35.2,0,-5.3)); await physics_frame; await physics_frame
	request(1); step(.1)
	check(is_equal_approx(float(c.compound_gates.state(w.camp.KEY).opening),1),"actual player capsule in original gate sweep pauses closure")
	check(f.holds.close.jammed and is_zero_approx(float(f.holds.close.progress)),"blocked gate cannot charge a hidden timer")
	c.game.players.erase(3); blocker.free(); await physics_frame
	var passage_at=w.camp.pedestrian.global_position+Vector3(0,.8,.6)
	check(w.camp.wedge.global_position.distance_to(passage_at)>3,"withdrawn stop stays outside independent late passage")
	state.locked=true; c.compound_gates.state(w.camp.KEY).opening=0; view(); w.camp.visuals()
	check(w.camp.wedge.global_position.distance_to(stop_at)>.6 and state.keys()==old_fields,"locked stop remains beside rail with no new mandatory camp save fields")
	f.done.close=true; f.holds={}; w.inputs={}; state.locked=false
	var handle=c.targets.five_camp_latch
	p1.position=handle.position+Vector3(-1.,-1.,0.)
	p2.position=Vector3(37.,0.,4.9)
	view(); await physics_frame
	w.transact(1,"five_hold","D3-04/lock","compound_gate"); step(.1)
	check(is_zero_approx(float(state.door_angle)),"outside teammate keeps side gate open")
	p2.position=Vector3(32.,0.,1.5)
	var other=add_player(3,w.camp.pedestrian.position+Vector3(.7,0,-.12))
	# Not in the player list: a third body crossing the swing path.
	c.game.players.erase(3); await physics_frame; await physics_frame
	w.transact(1,"five_hold","D3-04/lock","compound_gate"); step(.1)
	check(is_zero_approx(float(state.door_angle)) and f.holds.lock.get("jammed",false),"obstruction blocks actual latch")
	other.free(); await physics_frame
	w.transact(1,"five_hold","D3-04/lock","compound_gate"); step(.1)
	check(state.door_angle>0. and not f.holds.lock.get("jammed",false),"clearing the swing resumes the hinge")
	state.door_angle=PI/2; f.holds.lock.progress=1.75
	p2.position=Vector3(37.,0.,4.9); await physics_frame
	step(.1)
	check(state.door_angle<PI/2 and float(f.holds.lock.progress)<1.5 and not Rules.hands_busy(f,1),"a late return during the bolt stroke reopens the unlatched passage")
	w.transact(1,"five_hold_stop","D3-04/lock","")
	for i in 16: step(.1)
	check(is_zero_approx(float(state.door_angle)) and is_zero_approx(float(f.holds.lock.progress)),"the passage opens fully even after release")
	p2.position=Vector3(32.,0.,1.5); await physics_frame
	w.transact(1,"five_hold","D3-04/lock","compound_gate"); step(.1)
	check(state.door_angle>0. and is_equal_approx(float(f.holds.lock.progress),.1),"after the last crossing the bolt must travel again")
	await sign_out(f,state,p1,p2)
	for p in c.game.players.values(): p.free()
	w.camp.restore(); w.root.free(); c.compound_gates.gates.clear(); c.compound_gates.c=null
	print("EAST_GATE_PARTY ",checks," checks ",failures.size()," failures")
	quit(0 if failures.is_empty() else 1)
