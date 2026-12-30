extends "res://dev/lost_views.gd"
## Quick deterministic checks + optional offscreen render of all three moving sets.
const Lost=preload("res://scripts/campaign/lost_steps.gd")
const Party=preload("res://scripts/campaign/lost_party.gd")
var checks=0
var failures=0

class Hold extends RefCounted:
	var left=0.
	func pin(_p): pass
	func cancel(_id): pass

class Neighbour extends CharacterBody3D:
	var local=false
	var camera: Camera3D
	var lost=false
	var traversing=false
	var collider=CollisionShape3D.new()
	var campaign_pose_history=PackedVector3Array()
	func _init():
		collision_layer=2
		collision_mask=9
		var shape=CapsuleShape3D.new()
		shape.radius=.27; shape.height=1.72
		collider.position.y=.88
		collider.shape=shape
		add_child(collider)
	var name_tag="甲乙丙丁戊己"
	var peer_id: int
	var flashlight=false
	var crouching=false
	var yaw=0.
	var pitch=0.
	var downed=false
	var captured=false
	var hidden=false
	var impact=Hold.new()
	func effective_flashlight() -> bool: return flashlight

class Corner extends RefCounted:
	var authority=true
	var players={}
	var local_player
	var wall=false
	var rays=0
	func clear_line(_eye,_at) -> bool:
		rays+=1
		return not wall

class Rescue extends Party:
	func able(_c,p) -> bool: return not (p.downed or p.traversing or p.lost)

class Chapter extends RefCounted:
	var game=Corner.new()
	var model=preload("res://scripts/campaign/campaign_state.gd").new()
	var public={}
	var vitals=Hold.new()
	var active=true
	var paused=false
	var failure=false
	func sync_state(_reliable): pass

class ContactWorld extends RefCounted:
	const Rules=preload("res://scripts/campaign/five_day_rules.gd")
	var c=Chapter.new()
	var air={"stalker":{"runner":null}}
	var inputs={}
	var writes=0
	func clear_hold_attempt(): pass
	func commit(): writes+=1

class Transition extends RefCounted:
	var background_paused=false
	var previous_disable_3d=false
	var game

func check(ok: bool,label: String):
	checks+=1
	if not ok:
		failures+=1
		push_error("LOST_FAIL "+label)

func drive(row: Dictionary,axis: Vector2,frames: int,pitch: float=0.):
	for i in frames:
		Path.advance(row,axis,Vector2(0.,pitch),true,STEP)

func geometry():
	for k in [Path.STAIR,Path.ROAD,Path.LADDER]:
		for sign_y in [-1.,1.]:
			var long=Path.begin(7,1,k,"test",sign_y<0.)
			var seconds=maxi(300,ceili(51.*Path.PERIOD[k]/Path.SPEED[k]))
			drive(long,Vector2(0,sign_y),60*seconds,-sign_y)
			check(long.out<0. and absf(long.at)>Path.PERIOD[k]*50,"no forward or backward timeout %d %s"%[k,sign_y])
			check(is_equal_approx(absf(long.at),Path.SPEED[k]*seconds),"metres over at least five minutes")
			Path.guide(long,16,1.1)
			Path.guide(long,0,.01)
			Path.guide(long,9,.77)
			check(long.out<0. and long.light<.5,"broken light")
			Path.guide(long,12,.98)
			check(long.out<0.,"one steady beam")
			Path.guide(long,12,.72)
			Path.finish(long,"back")
			check(long.ending=="beam","single resolution")
	var stairs=Path.begin(8,2,Path.STAIR,"D1-05",true)
	drive(stairs,Vector2.UP,180)
	check(stairs.seen,"second flight")
	drive(stairs,Vector2.DOWN,84)
	check(stairs.answer>0. and stairs.out<0.,"count treads, not landing")
	drive(stairs,Vector2.DOWN,48)
	check(stairs.ending=="alone","down seven real treads")
	check(absf(Path.treads(-.001))<.01 and absf(Path.treads(Path.FLIGHT)-8.)<.01,"step continuity")
	var road=Path.begin(8,3,Path.ROAD,"D3-03",true)
	var stride=STEP*Path.SPEED[Path.ROAD]
	drive(road,Vector2.UP,roundi(Path.STOP/stride))
	drive(road,Vector2.RIGHT,63)
	drive(road,Vector2.ZERO,121)
	check(Path.shelter(road.at) and road.side>=Path.CANOPY and not road.seen and road.answer==0. and road.out<0.,"first stop does not call a bus")
	drive(road,Vector2.UP,140)
	check(Path.shelter(road.at) and road.at>Path.STOP+Path.BAY-stride,"the far windbreak stops a full stride")
	drive(road,Vector2.LEFT,38)
	drive(road,Vector2.UP,roundi((STATION-road.at)/stride))
	drive(road,Vector2.RIGHT,58)
	drive(road,Vector2.ZERO,60)
	check(road.seen and road.answer>.2 and road.out<0.,"wait inside second shelter")
	drive(road,Vector2.RIGHT,1)
	check(road.answer==0.,"pushing into panel is not waiting")
	drive(road,Vector2.ZERO,99)
	var by_stop=road.at
	drive(road,Vector2.UP,142)
	check(by_stop==road.at,"bus cannot be reset by straying into traffic")
	check(road.ending=="alone","night bus")
	for up in [true,false]:
		var rail=Path.begin(12,4,Path.LADDER,"test",up)
		var sign_y=-1. if up else 1.
		drive(rail,Vector2(0,sign_y),250,sign_y)
		check(rail.seen and rail.answer==0.,"must stop even while looking back")
		drive(rail,Vector2.ZERO,90,-sign_y)
		check(rail.out<0.,"look behind, not ahead")
		drive(rail,Vector2.ZERO,42,sign_y)
		Path.advance(rail,Vector2.ZERO,Vector2(0,sign_y),false,STEP)
		check(rail.answer==0.,"stale controls")
		drive(rail,Vector2.ZERO,72,sign_y)
		check(rail.ending=="alone","opposite ladder ends")

func rescue():
	var game=Corner.new()
	var c={"game":game,"model":{"data":{"five_day":{"event":"D1-05","failed":false}}}}
	var street=Node3D.new()
	root.add_child(street)
	for id in [1,7,9]:
		var p=Neighbour.new()
		p.peer_id=id
		street.add_child(p)
		game.players[id]=p
	var group=Rescue.new()
	var lost=Lost.new()
	group.paths[7]=lost
	lost.traveller=game.players[7]
	lost.row=Path.begin(7,1,Path.STAIR,"D1-05",true)
	var first=game.players[9]
	var second=game.players[1]
	game.local_player=second
	first.position=Vector3(0.,0.,3.)
	second.position=Vector3(.35,0.,3.)
	first.flashlight=true
	check(group.lights(c).get(7,0)==0,"allow time to see the shadow")
	lost.row.t=2.
	Path.guide(lost.row,group.lights(c).get(7,0),1.)
	check(lost.row.helper==9,"first light on the traveller")
	second.flashlight=true
	game.rays=0
	Path.guide(lost.row,group.lights(c).get(7,0),.3)
	check(lost.row.helper==9 and lost.row.light>.75 and game.rays==1,"overlap preserves the steady beam without a second ray")
	check(group.guide(c)[2].begins_with("队友正在接应"),"other helpers see the rescue in progress")
	first.yaw=PI
	Path.guide(lost.row,group.lights(c).get(7,0),.4)
	check(lost.row.helper==1 and lost.row.light<.25 and lost.row.out<0.,"turning away requires a fresh hold")
	first.yaw=0.
	game.players.erase(1)
	Path.guide(lost.row,group.lights(c).get(7,0),.1)
	check(lost.row.helper==9 and lost.row.light<.07,"a new helper cannot inherit a disconnected peer's progress")
	game.wall=true
	Path.guide(lost.row,group.lights(c).get(7,0),STEP)
	check(lost.row.helper==0 and lost.row.light==0.,"a wall breaks the retained beam")
	game.wall=false
	first.downed=true
	check(group.lights(c).get(7,0)==0,"a downed neighbour cannot help")
	first.downed=false
	first.position.z=7.2
	check(group.lights(c).get(7,0)==0,"the beam still has a range limit")
	lost.idle=31.99
	lost.accept(7,1,Vector2.ZERO,Vector2(.15,0.),true)
	lost.advance(STEP,group.lights(c).get(7,0))
	check(lost.idle==0. and lost.row.out<0.,"looking for a clue is not idle")
	first.position.z=3.
	lost.idle=31.99
	for i in 101: lost.advance(STEP,group.lights(c).get(7,0))
	check(lost.row.ending=="beam","an uninterrupted rescue can finish at the idle boundary")
	game.rays=0
	check(group.lights(c).get(7,0)==0 and game.rays==0,"no casts on the way home")
	lost.row=Path.begin(7,2,Path.STAIR,"D1-05",true)
	lost.idle=31.99
	lost.accept(7,2,Vector2.ZERO,lost.aim,true)
	lost.advance(STEP,group.lights(c).get(7,0))
	check(lost.row.ending=="back","packets with no movement do not prolong an unattended detour")
	street.free()

func contact_chain():
	var w=ContactWorld.new()
	var c=w.c
	c.model.data={"evidence":{},"day":5,"clock":0.,"five_day":{"event":"E-01","failed":false}}
	var group=Rescue.new()
	var street=Node3D.new()
	root.add_child(street)
	for id in [7,1,9,12]:
		var body=Neighbour.new()
		body.peer_id=id
		body.local=id==1
		street.add_child(body)
		c.game.players[id]=body
	var first=c.game.players[7]
	var me=c.game.players[1]
	var third=c.game.players[9]
	var helper=c.game.players[12]
	c.game.local_player=me
	helper.position=Vector3(0,0,3)
	third.position.x=1.02
	me.position=Vector3(.65,0,.52)
	check(Party.contact(c.game,me,first,Vector3(-.65,.88,.52),0.),"a real short stride can clip a shoulder between packets")
	check(not Party.contact(c.game,me,first,Vector3(-2.,.88,.52),0.),"do not bridge a relocation")
	me.position=Vector3(.56,0,0)
	group.start(w,first,Path.LADDER,false)
	check(group.paths.size()==1 and first.visible and not me.lost,"standing close is not touching")
	me.position=Vector3(.5,2.,0)
	group.tick(w,STEP)
	check(not me.lost,"no contact across floors")
	me.position.y=.21
	c.game.wall=true
	group.tick(w,STEP)
	check(not me.lost,"a wall stops contact")
	c.game.wall=false
	me.traversing=true
	group.tick(w,STEP)
	check(not me.lost,"do not seize an occupied real ladder")
	me.traversing=false
	var original=group.paths[7]
	original.row.at=-6.
	original.row.seen=true
	group.tick(w,STEP)
	check(me.lost and not first.visible and not third.lost,"contact on a step hides only the other traveller")
	group.tick(w,STEP)
	check(third.lost and group.paths.size()==3 and not third.visible and helper.visible,"a second touch propagates without a room-wide trigger")
	if not group.mine or not group.paths.has(9):
		group.reset(); street.free(); return
	var own=group.mine
	var copy=group.snapshot().duplicate(true)
	check(copy.size()==3 and copy[1].touched and not copy[1].up and not copy[1].seen and copy[1].at==0. and copy[7].at== -6.,"direction shared, distance and clues private")
	check(group.guide(c).is_empty() and not group.watching(c),"no witness cue from inside a detour")
	group.accept(1,copy[7].serial,Vector2.UP,Vector2.ZERO,true)
	check(own.axis.is_zero_approx() and original.axis.is_zero_approx(),"another traveller's serial cannot steer either path")
	for i in 180:
		group.accept(1,copy[1].serial,Vector2.DOWN,Vector2(0,-.6),true)
		group.tick(w,STEP)
	check(own.row.seen and original.row.at== -6. and group.paths[9].row.at==0.,"each set of rungs moves independently")
	for i in 175:
		group.accept(1,copy[1].serial,Vector2.ZERO,Vector2(0,1.15),true)
		group.tick(w,STEP)
	check(not me.lost and first.lost and third.lost and first.visible and third.visible and not group.mine,"only the solver returns and the witnesses reappear")
	check(w.writes==1 and c.model.has_fact("five_borrowed_rung") and not c.model.data.has("inbreath"),"one shared discovery, no saved detour")
	helper.flashlight=true
	var lights=group.lights(c)
	check(lights.size()==1 and lights.get(7)==12,"one outside beam selects one of two nearby bodies")
	me.position.z=1.6
	group.tick(w,STEP)
	me.position.z=0.
	group.tick(w,STEP)
	check(me.lost and group.mine and group.mine.row.serial!=copy[1].serial,"a new touch after separating is a fresh entry")
	c.game.players.erase(7)
	group.tick(w,STEP)
	check(me.lost and third.lost and not first.lost and first.visible,"losing the original peer does not collapse the chain")
	for path in group.paths.values():
		Path.finish(path.row,"alone")
		path.row.out=Path.RETURN
	group.tick(w,STEP)
	check(w.writes==1 and group.paths.is_empty() and not me.lost and not third.lost and third.visible,"simultaneous exits clean up without a second save")
	# Replay the original three-person packet on a client. Removing a
	# neighbour must not rebuild our camera or reset the local look angle.
	c.game.authority=false
	c.game.players[7]=first
	c.public={"five_day":{"event":"E-01"},"inbreath":{"lost":copy}}
	group.receive(w)
	check(group.mine and me.lost and not first.visible and not third.visible and helper.visible,"a late snapshot hides peers on both sides of the local entry")
	var local_path=group.mine
	group.turn(Vector2(.22,0.))
	copy.erase(7)
	group.receive(w)
	check(group.mine and group.mine==local_path and is_equal_approx(group.mine.aim.x,-.22) and first.visible and not third.visible,"a peer leaving restores only that body, not the local view")
	copy.erase(1)
	group.receive(w)
	check(not group.mine and not me.lost and third.lost and third.visible,"local return leaves a visible stranger still waiting for help")
	group.reset()
	check(not third.lost and group.paths.is_empty(),"no live encounter after teardown")
	street.free()

func prediction():
	for kind in [Path.STAIR,Path.ROAD,Path.LADDER]:
		for hz in [30,60,120]:
			var lost=Lost.new()
			lost.row=Path.begin(7,1,kind,"test",false)
			lost.axis=Vector2.DOWN if kind==Path.LADDER else Vector2.UP
			var speed=-lost.axis.y*Path.SPEED[kind]
			var dt=1./hz
			var error=0.
			var unchanged=true
			for packet in 10:
				lost.row.t=packet*.1
				lost.row.at=lost.row.t*speed
				var snapshot=lost.row.duplicate()
				for frame in int(hz/10.):
					lost.predict(dt)
					var expected=lost.row.at+(frame+1)*dt*speed
					error=maxf(error,absf(lost.projection.at-expected))
				unchanged=unchanged and lost.row==snapshot
			check(unchanged and error<.0001,"steady 10 Hz samples at %d Hz, kind %d"%[hz,kind])
			for i in hz: lost.predict(dt)
			check(absf(lost.projection.at-lost.row.at)<=absf(speed)*Path.MAX_LEAD+.0001,"a missing snapshot cannot produce unbounded movement")
			Path.finish(lost.row,"back")
			for i in hz: lost.predict(dt)
			check(absf(lost.projection.at-lost.row.at)<.001,"return reconciles the last sample even when its time is unchanged")
			lost.clear()
			check(lost.projection.is_empty() and lost.forecast.is_empty(),"no previous stride on rejoin")
	var stop=Lost.new()
	stop.row=Path.begin(7,2,Path.ROAD,"test",true)
	stop.row.at=Path.BLOCK+Path.STOP
	stop.row.side=3.
	stop.row.answer=Path.BOARD
	stop.axis=Vector2.LEFT
	stop.predict(.1)
	check(stop.projection.side==3. and stop.row.answer==Path.BOARD,"a confirmed bus holds the camera inside the shelter")
	var corner=Lost.new()
	corner.row=Path.begin(7,3,Path.ROAD,"test",true)
	corner.row.at=Path.STOP-Path.BAY-.14
	corner.row.side=Path.LANE
	corner.predict(0.)
	corner.row.t=.1
	corner.row.at+=.2
	corner.row.side+=.1
	corner.predict(STEP)
	check(corner.projection.side<=Path.LANE,"correction does not cut through the windbreak")
	for i in 12: corner.predict(STEP)
	check(corner.projection.side>Path.LANE and Path.shelter(corner.projection.at),"step into the bay once clear of the glass")

func witness_motion():
	var sound=Quiet.new()
	var c={"game":{"authority":false,"sound":sound}}
	var shadow=Lost.Witness.new()
	root.add_child(shadow)
	shadow.fit()
	var row=Path.begin(7,1,Path.LADDER,"test",true)
	row.t=2.
	row.at=Path.SHAFT-.08
	shadow.play(c,row,STEP)
	check(sound.audible==0,"joining in the middle of a climb is silent")
	row.t+=.1
	row.at+=.16
	shadow.play(c,row,.025)
	check(shadow.at<Path.SHAFT and sound.audible==0,"witness interpolates before the red knot")
	for i in 6: shadow.play(c,row,.025)
	check(is_equal_approx(shadow.at,row.at) and sound.audible==1,"one step at the knot and no invented steps")
	shadow.hide()
	row.t+=.2
	row.at-=.32
	shadow.play(c,row,STEP)
	check(shadow.at==row.at and sound.audible==1,"no catch-up sound on returning to earshot")
	shadow.free()

func crossing(stage,stage_kind: int,section: int,near_at: float,next: int,far_at: float,expected: Vector3,recycled: int):
	var positions={}
	stage.place_bays(stage_kind,section,near_at,0.)
	var before=stage.set_root.transform
	for part in stage.cells: positions[part.node]=part.node.transform
	stage.place_bays(stage_kind,next,far_at,0.)
	var moved=0
	for part in stage.cells:
		if positions[part.node]!=part.node.transform: moved+=1
	var travel=stage.set_root.position-before.origin
	check(moved==recycled and travel.distance_to(expected)<.0001,"only the covered bay moves; no jump at the seam")
	check(stage.set_root.basis.z.distance_to(before.basis.z)<.003,"continuous heading across both hands")
	stage.place_bays(stage_kind,section,near_at,0.)
	var restored=true
	for part in stage.cells:
		if positions[part.node]!=part.node.transform: restored=false
	check(restored and stage.set_root.transform==before,"backtracking restores the same bays")

func seams(stage,kind: int):
	var period=Path.PERIOD[kind]
	if kind==Path.ROAD:
		# The set recycles on the straight, never as the second station
		# comes into view. Test both alternating turns, including a reverse.
		var mid=period*.5
		crossing(stage,kind,0,mid-.01,0,mid+.01,Vector3.FORWARD*.02,1)
		crossing(stage,kind,0,period-.01,1,.01,Vector3.RIGHT*.02,0)
		crossing(stage,kind,1,mid-.01,1,mid+.01,Vector3.RIGHT*.02,1)
		crossing(stage,kind,-1,period-.01,0,.01,Vector3.FORWARD*.02,0)
	else:
		var expected=Vector3.UP*.02 if kind==Path.LADDER else Vector3(0.,.01*Path.RISE/Path.GOING,-.02)
		crossing(stage,kind,0,period-.01,1,.01,expected,1)
	for section in [-1,-84,83,0]:
		stage.place_bays(kind,section,0.,0.)
		var occupied={}
		var centred=false
		for part in stage.cells:
			var relative=part.node.global_position-stage.set_root.global_position
			occupied[relative]=true
			if relative.length()<.001: centred=part.lamps[0].visible
		check(occupied.size()==stage.cells.size() and centred,"one lit bay at the camera after a long walk %d"%section)

func coverage(stage):
	var previous=root.disable_3d
	var loading=Transition.new()
	stage.loading=loading
	root.disable_3d=true
	stage.rest_street(true)
	stage.restore_street()
	check(root.disable_3d and stage.covered_street==null,"respect a viewport disabled before entry")
	root.disable_3d=false
	stage.rest_street(false)
	check(not root.disable_3d,"keep the street during the crossfade")
	stage.rest_street(true)
	check(root.disable_3d and stage.covered_street==root and not stage.room.disable_3d,"private room has the only live view")
	loading.background_paused=true
	loading.previous_disable_3d=root.disable_3d
	stage.display(false)
	check(root.disable_3d and not loading.previous_disable_3d,"handoff gives the loader the real original flag")
	root.disable_3d=loading.previous_disable_3d
	loading.background_paused=false
	stage.display(true)
	stage.rest_street(true)
	stage.free()
	check(not root.disable_3d,"teardown while covered restores the street")
	root.disable_3d=previous

func guest_reveal(stage,kind: int,c):
	c.game.authority=false
	var row=Path.begin(7,3,kind,"test",true)
	row.t=10.
	row.seen=true
	match kind:
		Path.STAIR:
			row.at=2.*Path.FLIGHT+.1
			row.peak=Path.treads(row.at)
		Path.ROAD:
			row.at=Path.BLOCK+Path.STOP
			row.side=3.
			row.answer=.55
		Path.LADDER: row.at=6.4
	stage.play(c,row,row,Vector2.ZERO,STEP)
	if kind==Path.ROAD:
		stage.play(c,row,row,Vector2.ZERO,.1)
		var window=stage.set_root.to_local(stage.bus.global_position).z
		var wheels=stage.avenue.hubs
		check(wheels.size()==4 and stage.headlights.size()==2 and stage.avenue.riders.size()==8,"night bus axles, both lights and all eight passengers")
		if wheels.is_empty(): return
		var spin=wheels[0].rotation.x
		Path.guide(row,9,Path.HELP)
		stage.play(c,row,row,Vector2.ZERO,STEP)
		check(not is_equal_approx(wheels[0].rotation.x,spin) and wheels.all(func(hub): return is_equal_approx(hub.rotation.x,wheels[0].rotation.x)),"all hubs follow the same arrival clock through a rescue")
		check(stage.set_root.to_local(stage.bus.global_position).z>window and row.answer==.55 and row.ending=="beam","rescue during arrival never reverses the bus or boards it")
		return
	var before=stage.shadow.position.z if kind==Path.STAIR else -stage.face.position.y
	drive(row,Vector2.UP if kind==Path.STAIR else Vector2.ZERO,6,-1.15)
	var snapshot=row.duplicate()
	stage.play(c,row,row,Vector2.ZERO,STEP)
	var between=stage.shadow.position.z if kind==Path.STAIR else -stage.face.position.y
	for i in 6: stage.play(c,row,row,Vector2.ZERO,STEP)
	var after=stage.shadow.position.z if kind==Path.STAIR else -stage.face.position.y
	check(before<between and between<after and row==snapshot,"guest sees continuous movement between host poses, kind %d"%kind)

func render(kind: int,shots: Array,folder: String):
	var c={"game":{"authority":true,"head_bob":true,"sound":Quiet.new()}}
	var stage=Passage.new()
	root.add_child(stage)
	stage.install(kind,72.)
	seams(stage,kind)
	var row=Path.begin(1,1,kind,"test",true)
	for shot in shots:
		check(await photograph(stage,c,row,shot,folder)==OK,"write "+shot[0])
		if kind!=Path.ROAD: continue
		if shot[0] in ["arrival","bend","return"]:
			var index=0 if shot[0]=="arrival" else 1
			var bay=stage.cells.filter(func(cell): return cell.index==index)
			check(bay.size()==1,"shelter stays assembled through the bend")
			if bay.size()!=1: continue
			var changed=index==1
			var ad=bay[0].warning if changed else bay[0].ordinary
			check(bay[0].advert.material_override==ad and bay[0].guest.visible==changed,"umbrella already waiting before the signal changes")
			check(stage.avenue.lit==row.seen and not stage.bus.visible,"only a solved wait can summon a bus")
		if row.out>=0.:
			var relative=stage.set_root.global_basis.inverse()*(stage.bus.global_position-stage.eye.global_position)
			check(stage.bus.visible and relative.x< -2. and absf(relative.z)<1.,"bus stops beside the traveller, not the origin")
	guest_reveal(stage,kind,c)
	if kind==Path.STAIR: coverage(stage)
	else: stage.queue_free()
	await process_frame

func backstreet():
	var original=root.get_camera_3d()
	var hidden=root.disable_3d
	var party=Party.new()
	var lead=Neighbour.new()
	lead.camera=Camera3D.new()
	lead.add_child(lead.camera)
	root.add_child(lead)
	var chapter={"game":{"local_player":lead,"campaign_loading":null},"public":{"five_day":{"event":"D3-03","done":{}},"evidence":{}}}
	var original_view=root.get_camera_3d()
	party.prepare_street(chapter)
	var spare=party.waiting
	check(spare.preparing and not spare.visible and not spare.window.is_visible_in_tree() and spare.room.render_target_update_mode==SubViewport.UPDATE_DISABLED,"staging never shows a partial street")
	for i in 4:
		await process_frame
		party.prepare_street(chapter)
	check(spare.preparing and party.paths.is_empty() and party.samples.is_empty() and not party.mine,"preparation cannot trigger the detour")
	check(root.get_camera_3d()==original_view and root.disable_3d==hidden,"preparation left the main viewport alone")
	chapter.public.five_day.done.gather=true
	party.prepare_street(chapter)
	await process_frame
	check(not is_instance_valid(spare) and party.waiting==null,"changing routes retires unfinished scenery")
	chapter.public.five_day.done.clear()
	party.prepare_street(chapter)
	var host=preload("res://scripts/campaign/borrowed_air.gd").new()
	var idle=Lost.new()
	idle.row=Path.begin(1,1,Path.ROAD,"D3-03",true)
	idle.advance(Lost.IDLE_LIMIT+STEP,0)
	check(idle.row.ending=="back" and not host.lost.record(null,idle.row),"an expired street creates no discovery")
	chapter.public.inbreath=host.snapshot("D3-03")
	party.prepare_street(chapter)
	check(party.waiting==null and root.disable_3d==hidden,"timeout retires the waiting guest street")
	party.reset()
	party.prepare_street(chapter)
	check(party.waiting==null and not host.snapshot("D3-04").has("road_skipped"),"rejoin after timeout does not restage the street")
	host.reset()
	chapter.public.inbreath=host.snapshot("D3-03")
	await process_frame
	party.prepare_street(chapter)
	spare=party.waiting
	spare.finish_street(79.)
	check(not spare.preparing and spare.eye.fov==79. and spare.cells.size()==4 and spare.avenue.riders.size()==8 and is_instance_valid(spare.caption),"late entry finishes the very same frame at current FOV")
	party.reset()
	lead.queue_free()
	await process_frame
	check(not is_instance_valid(spare) and root.get_camera_3d()==original and root.disable_3d==hidden,"reset leaves no borrowed view")

func run():
	geometry()
	rescue()
	contact_chain()
	prediction()
	var folder=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if DisplayServer.get_name()!="headless" and not folder.is_empty():
		witness_motion()
		await backstreet()
		await render(Path.STAIR,[
			["first",1.,0.,.31,0.,0.,-1.],["stairs",7.61,0.,.31,0.,0.,-1.],
			# Same sightline on successive flights: the instep must trade
			# places with the heel, while 107 and the doormat stay put.
			["shoes_up",1.83,-.49,-.76,.15,0.,-1.],
			["shoes_down",Path.FLIGHT+1.83,-.49,-.76,.15,0.,-1.],
			["door_107",Path.FLIGHT+2.54,-1.25,-.26,-.17,0.,-1.],
			["rain_window",Path.FLIGHT+2.46,PI*.5,-.18,.3,0.,-1.],
			["seven_marks",2.*Path.FLIGHT+1.68,PI,-.18,0.,0.,-1.],
			["late",13.1,0.,.31,0.,0.,-1.],["back",12.1,PI,-.4,0.,.62,-1.]],folder)
		await render(Path.ROAD,ROAD_SHOTS,folder)
		await render(Path.LADDER,[
			["ladder",.81,0.,.58,0.,0.,-1.],["grip",5.1,0.,0.,0.,0.,-1.],
			["below",6.4,0.,-1.21,0.,0.,-1.],["above",-6.4,0.,1.21,0.,0.,-1.]],folder)
	print("LOST_END checks=%d failures=%d"%[checks,failures])
	quit(1 if failures else 0)
