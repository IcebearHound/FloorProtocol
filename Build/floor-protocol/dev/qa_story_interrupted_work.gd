extends SceneTree
## Explicit small fixtures: real host rules and physical moving bodies, with
## injectable reach results. These checks do not represent a full story run.
const Rules=preload("res://scripts/campaign/five_day_rules.gd")
class FixtureGame extends RefCounted:
	var players={}
	var authority=true
	var multiplayer
class FixtureCampaign extends RefCounted:
	const ORIGIN=Vector3.ZERO
	var model=preload("res://scripts/campaign/campaign_state.gd").new()
	var game=FixtureGame.new()
	var map: Node3D
	var paused=false
	var failure=false
	func send_message(_id,_text,_kind=""): pass
class WorkSession extends "res://scripts/campaign/five_day_world.gd":
	func enabled() -> bool: return true
	func request_context(id: int,station: String) -> Dictionary:
		return {"id":id,"station":station,"online":c.game.players.keys()}
class FixtureWorld extends RefCounted:
	const Rules=preload("res://scripts/campaign/five_day_rules.gd")
	var c
	var inputs={}
	var contexts={1:true,2:true}
	var identities={}
	func request_context(id: int,station: String) -> Dictionary:
		return {"id":id,"station":station,"online":c.game.players.keys(),"token":identities.get(id,"")} if contexts.get(id,false) and c.game.players.has(id) else {}
	func set_door(_key: String,_open: bool): pass
class RecoveryClaimFixture extends "res://scripts/campaign/five_day_recovery.gd":
	# Test only claim ownership. Real threat/closed-door/material guards remain
	# covered by the main-scene recovery runs, not this injectable fixture.
	func guard(_task: String) -> String: return ""
var campaign=FixtureCampaign.new()
var world=FixtureWorld.new()
var scene: Node3D
var checks=0
var failures=[]
func _initialize(): call_deferred("run")
func check(ok: bool,title: String):
	checks+=1; print("PASS " if ok else "FAIL ",title)
	if not ok: failures.append(title)
func prepare(event: String,task: String):
	Rules.enter(campaign.model,event)
	var f=campaign.model.data.five_day
	if not f.has("world"): f["world"]={}
	if event=="D4-02": f.world["preparation"]={"board_kits":10,"boarding":{}}
	# Intact boards only need a look. To transfer a repair the corresponding
	# window must actually be broken, not merely listed in the task catalog.
	if event=="D4-04" and task.begins_with("patch_"):
		f.world["night"]={"broken":false}
		f.world["window"]={"broken":false}
		check(Rules.find_task(campaign.model.data,task).mode=="interact",task+" intact board needs no hold")
		if task=="patch_back": f.world.night.broken=true
		else:
			f.branches.erase("glass_repaired")
			f.world.window.broken=true
	var job=Rules.find_task(campaign.model.data,task)
	for need in job.needs:
		if str(need).begins_with("@"): f.branches[str(need).trim_prefix("@") ]="reject"
		else: f.done[need]=true
	campaign.model.data.total_time=10.0; world.inputs={}; world.contexts={1:true,2:true}
	return job
func claimant(job: Dictionary,id: int) -> Dictionary:
	return {"id":id,"station":str(job.station),"online":campaign.game.players.keys()}
func shared_handoff():
	var job=prepare("D3-06","wrap")
	var live=WorkSession.new(); live.c=campaign
	var path="D3-06/wrap"
	var ticket="1234567890abcdef-1"
	var next="1234567890abcdef-2"
	live.transact(1,"five_hold",path+"/"+ticket,job.station)
	check(campaign.model.data.five_day.holds.has("wrap"),"first hold accepted")
	if not campaign.model.data.five_day.holds.has("wrap"): return
	var hold=campaign.model.data.five_day.holds.wrap
	Rules.hold_tick(campaign.model,.2,live.inputs)
	live.transact(2,"five_hold",path+"/"+ticket,job.station)
	check(hold.actor==1 and not live.inputs.has(2),"simultaneous claim cannot replace a working hand")
	live.local_hold="wrap"; live.hold_event="D3-06"; live.last_hold_ticket=ticket
	live.cancel_local_hold(true)
	check(live.local_hold=="wrap" and live.last_hold_ticket.is_empty(),"looking away retires the pulse but allows a new attempt on re-aim")
	live.transact(1,"five_hold",path+"/"+ticket,job.station)
	Rules.hold_tick(campaign.model,.2,live.inputs)
	check(live.inputs.is_empty() and hold.released and hold.progress==.2,"a repeated pulse cannot resume a released task")
	check(not Rules.hands_busy(campaign.model.data.five_day,1),"partial wrapping no longer locks the notebook and supplies")
	live.transact(2,"five_hold",path+"/"+ticket,job.station)
	Rules.hold_tick(campaign.model,.2,live.inputs)
	check(hold.actor==2 and not hold.released and hold.progress==.4,"a waiting teammate resumes the same work")
	check(Rules.hands_busy(campaign.model.data.five_day,2) and not Rules.hands_busy(campaign.model.data.five_day,1),"only the new operator is busy")
	campaign.paused=true; live.suspend_holds(); campaign.paused=false
	live.transact(2,"five_hold",path+"/"+ticket,job.station)
	check(hold.released and live.inputs.is_empty(),"unpausing does not reuse a pre-pause pulse")
	live.transact(2,"five_hold",path+"/"+next,job.station)
	live.transact(2,"five_hold_stop",path,ticket)
	check(not hold.released and live.inputs.has(2),"a delayed stop cannot cancel a fresh press")
	live.inputs.clear()
	hold=JSON.parse_string(JSON.stringify(hold))
	campaign.model.data.five_day.holds.wrap=hold
	Rules.hold_tick(campaign.model,.2,{})
	check(hold.released and Rules.start_hold(campaign.model,"D3-06","wrap",claimant(job,2)).ok and hold.progress==.4,"same player reclaims saved progress with a new press")
	Rules.tick(campaign.model,.1,[1])
	check(hold.released and Rules.start_hold(campaign.model,"D3-06","wrap",claimant(job,1)).ok and campaign.model.data.five_day.holds.wrap.progress==.4,"a disconnect releases only the operator")
	live.c=null
	for path_id in ["D1-03/board","D2-01/glass","D2-02/latch","D2-03/charge","D3-06/glass","D3-06/bolt"]:
		var event=path_id.get_slice("/",0); var task=path_id.get_slice("/",1)
		job=prepare(event,task)
		campaign.model.data.five_day.branches.merge(job.get("when",{}),true)
		check(Rules.start_hold(campaign.model,event,task,claimant(job,1)).ok,path_id+" first actor")
		check(Rules.hands_busy(campaign.model.data.five_day,1),path_id+" live hold owns the hand")
		Rules.hold_tick(campaign.model,.1,{})
		check(not Rules.hands_busy(campaign.model.data.five_day,1),path_id+" retained progress releases the hand")
		check(Rules.start_hold(campaign.model,event,task,claimant(job,2)).ok,path_id+" second actor can resume released work")

func handoff(module,event: String,task: String,method: String):
	var job=prepare(event,task); var f=campaign.model.data.five_day
	check(Rules.start_hold(campaign.model,event,task,claimant(job,1)).ok,event+"/"+task+" initial actor claims fixture work")
	if not f.holds.has(task): return
	var hold=f.holds[task]; hold.progress=.45
	var stock=campaign.model.data.supplies.duplicate(true)
	var live={"event":event,"task":task,"station":job.station,"held":true,"at":10.0}
	world.inputs[1]=live.duplicate()
	module.call(method,event,task,claimant(job,2))
	check(int(hold.actor)==1,event+"/"+task+" active reachable work cannot be stolen")
	world.inputs[1].held=false
	world.contexts[2]=false; module.call(method,event,task,claimant(job,2))
	check(int(hold.actor)==1,event+"/"+task+" an unreachable replacement cannot claim work")
	world.contexts[2]=true; module.call(method,event,task,claimant(job,2))
	check(int(hold.actor)==2 and is_equal_approx(float(hold.progress),.45),event+"/"+task+" released online work transfers with progress retained")
	check(not world.inputs.has(1),event+"/"+task+" previous input no longer drives the transferred work")
	hold.actor=1; world.inputs[1]=live.duplicate(); world.inputs[1].at=9.6
	module.call(method,event,task,claimant(job,2))
	check(int(hold.actor)==2,event+"/"+task+" stale heartbeat permits takeover")
	hold.actor=1; world.inputs[1]=live.duplicate(); world.contexts[1]=false
	module.call(method,event,task,claimant(job,2))
	check(int(hold.actor)==2,event+"/"+task+" incapacitated or absent reach releases online ownership")
	check(campaign.model.data.supplies==stock,event+"/"+task+" partial work handoff spends no materials")
	if task.begins_with("board_"):
		check(int(f.world.preparation.board_kits)==10,event+"/"+task+" unfinished handoff preserves board kits")
		var current=f.world.preparation
		var bank=Rules.Work.circuit(task)
		var affected=[task] if bank.is_empty() else bank
		# Simultaneous strokes and a delayed duplicate packet must consume
		# precisely one set at each real frame, never one per player.
		for id in affected:
			if id!=task: f.holds[id]={"actor":1,"progress":.4}
		module.boarding.effect(task)
		for id in affected: module.boarding.effect(id)
		check(int(current.board_kits)==10-affected.size() and current.boarding.size()==affected.size() and affected.all(func(id):return current.boarding.get(id.trim_prefix("board_"),false) and f.done.has(id) and not f.holds.has(id)),event+"/"+task+" releases its exact frames once, retiring competing holds")

func clinic_relay(clinic):
	world.identities={1:"a".repeat(64),2:"b".repeat(64)}
	for task in ["surface","supplies","record"]:
		var job=prepare("D3-02",task); var f=campaign.model.data.five_day
		f.world.clinic={}
		var guest=world.request_context(2,job.station); var host=world.request_context(1,job.station)
		guest.merge({"event":"D3-02","task":task,"held":true,"at":10.0})
		clinic.prepare_hold("D3-02",task,guest)
		check(Rules.start_hold(campaign.model,"D3-02",task,guest).ok,task+" guest reaches the nurse first")
		world.inputs[2]=guest
		Rules.hold_tick(campaign.model,.2,world.inputs)
		clinic.prepare_hold("D3-02",task,host)
		check(not Rules.start_hold(campaign.model,"D3-02",task,host).ok and not clinic.guard("D3-02","kit",host).is_empty(),task+" a second arrival cannot replace a live grip or take the case out of the demonstration")
		if task=="surface":
			# Pre-intercom saves in the first stroke use this hold as proof
			# that the original sequence has already reached the nurse.
			f.done.erase("visit_line")
		Rules.tick(campaign.model,.1,[1])
		check(f.holds.get(task,{}).get("released",false) and not Rules.hands_busy(f,2),task+" offline work releases the hand without dropping the sample")
		if not f.holds.has(task): continue
		f.holds=JSON.parse_string(JSON.stringify(f.holds))
		if task=="surface": check(Rules.prior_lesson(f),"an interrupted legacy visit does not restart the upstairs errand")
		check(clinic.guard("D3-02","kit",host).is_empty(),task+" optional case pickup is free after a release")
		clinic.prepare_hold("D3-02",task,host)
		check(Rules.start_hold(campaign.model,"D3-02",task,host).ok and f.holds[task].actor==1 and not f.holds[task].released and f.holds[task].progress==.2 and not world.inputs.has(2),task+" the next resident resumes precisely the saved progress")
		check(Rules.hands_busy(f,1) and not Rules.hands_busy(f,2),task+" only the new operator is busy")
		Rules.hold_tick(campaign.model,.1,{})
		check(not Rules.hands_busy(f,1) and f.holds[task].progress==.2,task+" looking away releases both hands without discarding the lesson")
	world.identities.clear()

func partial_bank(module):
	prepare("D4-02","board_north")
	var f=campaign.model.data.five_day
	var s=f.world.preparation
	s.boarding={"east":true}
	f.done.board_east=true
	s.board_kits=1
	check(not module.guard("board_north").is_empty(),"one kit cannot latch two frames")
	module.effect("board_north")
	check(s.boarding.size()==1 and s.board_kits==1,"short stock cannot partially trip a circuit")
	s.board_kits=9
	check(Rules.find_task(campaign.model.data,"board_north").title.contains("2 扇"),"an older independent screen is not counted again")
	module.effect("board_entry_side")
	check(s.board_kits==7 and s.boarding.size()==3 and f.done.has("board_north") and not f.done.has("board_west_front"),"a legacy placement survives settlement of the remaining pair")
	check(module.guard("windows")!="","the manual pane, bathroom and lock catches must still be fitted")

func body(size: Vector3,layer: int) -> CharacterBody3D:
	var node=CharacterBody3D.new(); node.collision_layer=layer; node.collision_mask=11; scene.add_child(node)
	var shape=CollisionShape3D.new(); shape.shape=BoxShape3D.new(); shape.shape.size=size; shape.position.y=size.y/2; node.add_child(shape)
	return node
func run():
	create_timer(90,true,false,true).timeout.connect(func(): print("INTERRUPTED_STORY_WORK watchdog"); quit(2))
	scene=Node3D.new(); root.add_child(scene); campaign.map=scene; world.c=campaign
	campaign.model.begin_five_day(26141007)
	var primary=Node3D.new(); scene.add_child(primary)
	var partner=body(Vector3(.64,1.8,.64),2)
	campaign.game.players={1:primary,2:partner}
	campaign.game.multiplayer=root.multiplayer
	shared_handoff()
	campaign.model.begin_five_day(26141007)
	var clinic=preload("res://scripts/campaign/five_day_clinic.gd").new(); clinic.w=world; clinic.c=campaign
	var group=preload("res://scripts/campaign/five_day_group.gd").new(); group.w=world; group.c=campaign
	var preparation=preload("res://scripts/campaign/five_day_preparation.gd").new(); preparation.w=world; preparation.c=campaign
	preparation.boarding.w=world; preparation.boarding.c=campaign
	var recovery=RecoveryClaimFixture.new(); recovery.w=world; recovery.c=campaign
	for task in ["surface","supplies","record"]: handoff(clinic,"D3-02",task,"prepare_hold")
	clinic_relay(clinic)
	handoff(group,"D4-01","slit","claim_work")
	handoff(preparation,"D4-02","alarm","claim_work")
	for task in ["west_front","south","west","east","north","entry_side","north_room","release"]: handoff(preparation,"D4-02","board_"+task,"claim_work")
	partial_bank(preparation.boarding)
	for task in ["patch_back","patch_side","sweep_lower","sweep_0","sweep_1","sweep_2"]: handoff(recovery,"D4-04",task,"claim_work")
	var floor=StaticBody3D.new(); scene.add_child(floor); floor.collision_layer=1
	var floor_shape=CollisionShape3D.new(); floor_shape.shape=BoxShape3D.new(); floor_shape.shape.size=Vector3(220,.2,220); floor_shape.position=Vector3(-65,-.1,-10); floor.add_child(floor_shape)
	clinic.props=scene; clinic.cart=clinic.body("FixtureOriginalTrolleyCollider",Vector3(.7,.85,.7)); clinic.chair=clinic.body("FixtureOriginalChairCollider",Vector3(.72,1.2,1.15))
	var job=prepare("D3-02","trolley"); var f=campaign.model.data.five_day
	clinic.cart.position=clinic.CART_START; clinic.chair.position=clinic.CHAIR_START
	f.world.clinic={"cart":[clinic.cart.position.x,clinic.cart.position.y,clinic.cart.position.z],"cart_leg":0,"cart_owner":0,"chair_leg":0,"chair_owner":0}
	primary.position=clinic.cart.position+Vector3(0,0,-1.2); partner.position=clinic.cart.position+Vector3(0,0,.9)
	Rules.start_hold(campaign.model,"D3-02","trolley",claimant(job,1))
	var who=claimant(job,1); who.task="trolley"; who.held=true
	await physics_frame; var before=clinic.cart.position
	for i in 160:
		clinic.inputs(.1,{1:who}); Rules.hold_tick(campaign.model,.1,{1:who}); await physics_frame
	check(clinic.cart.position.distance_to(before)<.6 and int(f.world.clinic.cart_leg)==0,"layer-2 teammate collider fixture blocks trolley with original collision mask 11")
	var partial=float(f.holds.trolley.progress)
	check(partial<float(job.seconds)*.1,"blocked trolley bar follows physical distance despite sixteen seconds of held input")
	var pose=clinic.cart.position
	clinic.inputs(.1,{})
	check(not f.holds.has("trolley") and int(f.world.clinic.cart_owner)==0 and clinic.cart.position==pose,"releasing trolley stops and releases custody without moving it")
	partner.position=clinic.cart.position+Vector3(.2,0,-1.2)
	world.identities[2]="b".repeat(64)
	who=world.request_context(2,job.station); who.task="trolley"; who.held=true
	clinic.prepare_hold("D3-02","trolley",who)
	check(Rules.start_hold(campaign.model,"D3-02","trolley",who).ok,"replacement operator claims the released trolley")
	for i in 12:
		clinic.inputs(.1,{2:who}); Rules.hold_tick(campaign.model,.1,{2:who}); await physics_frame
	check(clinic.cart.position.z>pose.z+.5 and float(f.holds.get("trolley",{}).get("progress",-1))>partial,"replacement operator resumes same physical trolley route after obstruction clears")
	pose=clinic.cart.position
	world.identities[2]="c".repeat(64)
	who=world.request_context(2,job.station); who.task="trolley"; who.held=true
	world.inputs[2]={"task":"trolley"}
	var pending={2:who}
	clinic.inputs(.1,pending)
	check(pending.is_empty() and not world.inputs.has(2) and not f.holds.has("trolley") and f.world.clinic.cart_owner==0 and clinic.cart.position==pose,"a reused peer number cannot keep pushing with the previous operator's pulse")
	world.identities.clear()
	var fuel=preload("res://scripts/campaign/five_day_fuel.gd").new(); fuel.w=world; fuel.c=campaign
	fuel.cart=body(Vector3(.7,.8,.7),1); fuel.gate=AnimatableBody3D.new(); scene.add_child(fuel.gate)
	job=prepare("D2-03","cart"); f=campaign.model.data.five_day
	fuel.cart.position=fuel.CART_END+Vector3(0,0,.0000713)
	f.world.fuel={"cart":[fuel.cart.position.x,fuel.cart.position.y,fuel.cart.position.z],"cart_owner":0,"gate":0.0}
	primary.position=fuel.cart.position+Vector3(0,0,1.2); partner.position=Vector3.ZERO
	Rules.start_hold(campaign.model,"D2-03","cart",claimant(job,1)); who=claimant(job,1); who.task="cart"; who.held=true
	await physics_frame; fuel.inputs(1.0/60.0,{1:who}); Rules.hold_tick(campaign.model,1.0/60.0,{1:who})
	check(fuel.cart_arrived(f.world.fuel) and float(f.holds.cart.progress)>=float(job.seconds),"a sub-millimetre gap at the cradle still completes the physical travel")
	fuel.cart.position=fuel.CART_END+Vector3(0,0,.5); primary.position=fuel.cart.position+Vector3(0,0,1.2)
	fuel.inputs(1.0/60.0,{1:who}); Rules.hold_tick(campaign.model,1.0/60.0,{1:who})
	check(not fuel.cart_arrived(f.world.fuel) and float(f.holds.cart.progress)<float(job.seconds),"unfinished physical fuel route cannot complete from elapsed time")
	# Only the player layer blocks the descending grid. A real second body
	# stands underneath while the operator holds the lever on its public side.
	job=prepare("D2-03","isolate"); f=campaign.model.data.five_day
	f.world.fuel={"cart":[fuel.cart.position.x,fuel.cart.position.y,fuel.cart.position.z],"cart_owner":0,"gate":0.0}
	fuel.gate_query.shape=BoxShape3D.new(); fuel.gate_query.shape.size=Vector3(3.3,2.2,.12)
	fuel.gate_query.collision_mask=2
	primary.position=fuel.GATE_AT+Vector3(1.4,0,1.4); partner.position=fuel.GATE_AT
	check(Rules.start_hold(campaign.model,"D2-03","isolate",claimant(job,1)).ok,"operator claims lever")
	who=claimant(job,1); who.task="isolate"; who.held=true
	await physics_frame
	for i in 45:
		fuel.inputs(.1,{1:who}); Rules.hold_tick(campaign.model,.1,{1:who})
	var height=float(f.world.fuel.gate)
	check(height>0 and height<.3 and f.world.fuel.obstructed,"grid stops above a teammate after more than a full cycle of input")
	check(is_equal_approx(float(f.holds.isolate.progress),height*float(job.seconds)),"bar stays at the real clearance while blocked")
	partner.position=fuel.Shift.BAY-Vector3.UP*fuel.Shift.BAY.y
	await physics_frame
	for i in 12:
		fuel.inputs(.1,{1:who}); Rules.hold_tick(campaign.model,.1,{1:who})
	check(f.world.fuel.obstructed and float(f.world.fuel.gate)==height,"teammate clear of the grid but still inside the lane stops the motor")
	var exit=fuel.Shift.lane_turns(partner.position,fuel.Shift.APPROACH,.88)
	check(not exit.is_empty() and exit.front().z<fuel.Shift.BAY.z and exit.back().x<fuel.Shift.GATE.x-fuel.Shift.RAIL,"a closed front leaves the north exit and guides around the outer rail")
	var around=fuel.Shift.trolley_turns(fuel.Shift.REGISTER+Vector3.RIGHT*1.55,fuel.Shift.WALK_UP,fuel.Shift.DOCK)
	check(not around.is_empty() and around.front().z<fuel.Shift.DOCK.z,"the alternate paper route stays on the public side of the parked cart")
	fuel.inputs(.1,{})
	check(not f.holds.has("isolate") and float(f.world.fuel.gate)==height,"releasing the lever keeps the actual gate height")
	check(f.world.fuel.inside==2 and "北侧" in Rules.task_instruction(campaign.model.data,job,2),"releasing the lever leaves the exit instruction with the resident inside")
	partner.position=fuel.GATE_AT+Vector3(1.4,0,1.4); primary.position=Vector3.ZERO
	await physics_frame
	check(Rules.start_hold(campaign.model,"D2-03","isolate",claimant(job,2)).ok,"former obstruction can take over at the lever")
	who=claimant(job,2); who.task="isolate"; who.held=true
	fuel.inputs(.1,{2:who}); Rules.hold_tick(campaign.model,.1,{2:who})
	check(not f.world.fuel.obstructed and is_equal_approx(float(f.world.fuel.gate),height+.1/3.),"gate resumes from retained height once clear")
	# Same physical interlock, this time on the clerk's remote. There is
	# no resident hold to resume or special collision exception for the cab.
	f.holds.clear()
	f.world.fuel.gate=.25
	f.world.fuel.claim_at=float(campaign.model.data.total_time)-1.
	partner.position=fuel.Shift.BAY-Vector3.UP*fuel.Shift.BAY.y
	await physics_frame
	fuel.inputs(.1,{})
	check(f.world.fuel.obstructed and is_equal_approx(f.world.fuel.gate,.25),"automatic stroke also pauses beside the cab")
	partner.position=Vector3(fuel.Shift.BAY.x,0,fuel.Shift.REAR-.66)
	await physics_frame
	fuel.inputs(.1,{})
	check(not f.world.fuel.obstructed and is_equal_approx(f.world.fuel.gate,.25+.1/3.),"the motor resumes on its own once the north exit is clear")
	print("INTERRUPTED_STORY_WORK ",checks," checks ",failures.size()," failures; injectable reach and physical collider fixtures only")
	scene.queue_free(); await process_frame; await process_frame
	quit(0 if failures.is_empty() else 1)
