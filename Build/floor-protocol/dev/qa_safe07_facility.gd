extends "res://dev/qa_five_day_continuous.gd"
## Run in the loaded campaign building. The authority clock can be stepped;
## collision, the input ray, AStar, all door hardware and field displays are live.
const Levels=preload("res://scripts/campaign/safe07_levels.gd")
const Passage=preload("res://scripts/campaign/safe07_walk.gd")
const SectionTest=preload("res://dev/qa_safe07_section.gd")
const Air=preload("res://scripts/campaign/safe07_airlock.gd")
const Census=preload("res://scripts/campaign/safe07_census.gd")
const Underprint=preload("res://scripts/campaign/safe07_underprint.gd")
const Address=preload("res://scripts/campaign/section_relocation.gd")
const Drawing=preload("res://scripts/campaign/safe07_facility_drawing.gd")
const Hardware=preload("res://scripts/sliding_door.gd")
const Manifold=preload("res://scripts/campaign/safe07_relief.gd")
const Span=preload("res://scripts/campaign/safe07_extension.gd")
const Exchange=preload("res://scripts/campaign/safe07_circuit.gd")
const PHYSICAL_ONLY=["身份待核验室","电话交换室","废弃风道","F1","F2","F2 井道","F2 底坑","07-乙"]
var origin: Vector2i
var collision=PhysicsShapeQueryParameters3D.new()

func run():
	root.unfocusable=true
	game=create_game(); game.name="FloorProtocol"; root.add_child(game)
	await process_frame; await process_frame
	c=game.campaign
	game.pointer=ReviewPointer.new(); game.pointer.game=game; game.pointer.focused=true
	c.model.save_path="user://safe07-architecture.json"
	game.reconnect_token="qa-safe07-facility".sha256_text(); game.display_name="设施验收"
	c.model.begin_five_day(26141001); c.model.transition("facility")
	c.model.save_game()
	await game.campaign_loading.begin(true)
	# The B3 patrol spawns within reach of the pump-room doors. Freeze it
	# before the first live tick, not after waiting for physics to settle.
	game.director.automatic=false; game.monsters.automatic=false
	for i in 4: await physics_frame
	p=game.local_player
	if not check(is_instance_valid(p) and game.world.targets.has("supply_campaign") and game.nav_ready,"active campaign facility"): quit(2); return
	game.set_physics_process(false); p.set_physics_process(false)
	game.ui_block=false; p.focus_blocked=false
	collision.shape=p.collider.shape
	collision.collision_mask=9; collision.exclude=[p.get_rid()]
	var layout=game.world.layout
	origin=Levels.cell(layout.SPAWN)
	check(not game.nav.is_point_solid(origin) and Levels.point(origin).is_equal_approx(layout.SPAWN),"spawn registered on B1")
	survey_maps(layout)
	check_panels()
	glazing(layout)
	check_spawns(layout)
	closed_doors()
	await pressure_cycle()
	# No graph re-bake, no removing walls or contacts. Keep the pressure
	# chambers parked and sealed; the route tests crossed those on authority.
	for d in game.world.doors.values():
		if not d.locked and not Air.RAIL.has(d.key):
			d.opened=true; game.state.doors[d.key]=true
	face_at(layout.SPAWN,game.world.targets.reception.position)
	await create_timer(.92).timeout
	await physics_frame
	doorways(layout)
	gaps(layout)
	await targets_in_service()
	await lower_circuit()
	await machinery()
	impressions()
	face_at(layout.SPAWN,game.world.targets.reception.position)
	await SectionTest.new().inspect(self)
	if DisplayServer.get_name()!="headless": await sightlines()
	print("SAFE07 FACILITY ",checks," checks, ",failures.size()," failures ",failures)
	game.queue_free()
	for i in 8: await process_frame
	quit(0 if failures.is_empty() else 1)

func check_panels():
	for key in ["facility_office","facility_cold"]:
		var rack=game.world.targets[key].area.get_parent()
		check(rack.has_node("Housing/Millwork") and rack.get_node("Label").billboard==0 and rack.get_node("Lamp").visible and rack.get_node("ProgressFront").visible,"mounted live panel "+key)
	for key in ["facility_dense","facility_hub"]:
		var unit=game.world.targets[key].area.get_node("Terminal")
		unit.sync(game)
		check(unit==game.world.terminals[key] and unit.get_node("Glass").is_visible_in_tree() and unit.status.text=="断电" and unit.face.get_shader_parameter("fill")==0.,"service panel shows its own power interlock "+key)
		check(unit.plate==preload("res://scripts/campaign/terminal_display.gd").Plate.LOCK and not unit.keycap.visible,"interlock replaces the key "+key)
	for key in game.facilities.JOBS:
		check(game.world.targets[key].position.distance_to(game.facilities.JOBS[key].pos)<.01,"mount agrees with guidance "+key)

func glazing(layout):
	# A pane is transparent to the observer, solid to a body and an action
	# ray. Probe its normal, not the plane of the old floorplan.
	for level in layout.floors:
		var count=0
		for group in level.get_node("Bodies").get_children():
			if group.get_meta("fabric")!="glass": continue
			for pane in group.get_children():
				var face=pane.global_basis.z
				var center=pane.global_position
				var ray=PhysicsRayQueryParameters3D.create(center+face*.25,center-face*.25,1)
				var hit=game.get_world_3d().direct_space_state.intersect_ray(ray)
				check(hit.get("collider")==group and not pane.disabled,"solid pane "+str(pane.get_path()))
				count+=1
		check(count==[22,9,4,6][layout.floors.find(level)],"complete wall and counter glazing "+str(level.name))
	var queue=Vector3(-9,0,12.5)
	var clerk=game.world.reception_npc.global_position
	var desk=game.world.targets.reception.position
	face_at(queue,desk)
	check(walkable(queue) and p.aim_target()=="reception" and game.reception.reachable(p),"serve the queue through the document slot")
	check(not game.clear_line(queue+Vector3.UP*1.62,clerk+Vector3.UP*1.5) and game.clear_line(queue+Vector3.UP*1.19,clerk+Vector3.UP*1.19),"glass above, transfer slot below")
	check(not free_at(Vector3(-9,0,11)) and game.nav.is_point_solid(Levels.cell(Vector3(-9,0,11))),"no route through the desk")
	for x in [-10.2,-9.,-7.8]:
		check(not sweep(Vector3(x,0,12.5),Vector3(x,0,9.5)),"service counter stops the capsule "+str(x))
	face_at(Vector3(-8,0,9.4),desk)
	check(free_at(p.position) and not game.reception.reachable(p),"the clerk's own side cannot sign in")
	for x in [-6.,-2.,2.,6.]:
		var west=Vector3(x-.61,0,6.5)
		check(not sweep(west,west+Vector3.RIGHT*1.22),"no lateral crossing of pressure glass "+str(x))
	check(not Air.reachable(game,Vector3(-1.46,0,9.4),Air.A),"no reaching a reader from the adjacent booth")
	for bed in game.world.imprint.clinical.BEDS:
		var watch=Vector3(28.5,-4.2,bed.z)
		face_at(watch,bed+Vector3.UP*1.2)
		check(walkable(watch) and game.world.imprint.clinical.sees(game,p,bed) and not game.clear_line(p.camera.global_position,bed+Vector3.UP*1.2),"two glazed reveals give a view but no reach "+str(bed))
		check(not sweep(watch,watch+Vector3.RIGHT*6.),"ward glass is not a shortcut "+str(bed))

func closed_doors():
	for key in game.world.doors:
		var d=game.world.doors[key]
		check(not d.opened and not game.state.doors[key] and d.amount==0.,"initial closed command and stroke "+key)
		check(not through(d),"shut and blocking "+key)
		check(rays(d,false),"closed leaf and meeting seal "+key)
		for side in [-1.,1.]:
			var at=d.root.to_global(Vector3(0,0,side*.90))
			face_at(at,game.world.targets[key].position)
			check(free_at(at) and on_floor(at) and aimed(key),"live handle "+key+" side "+str(side))
			if d.locked:
				game._action(p.peer_id,"door",key)
				check(not d.opened and not game.state.doors[key],"sealed handle rejects a real command "+key)
			elif key in ["door_b2_47","door_b2_51","door_b2_53","door_b1_42","door_b2_29"]:
				game._action(p.peer_id,"door",key)
				check(d.opened and game.state.doors[key],"open from either face "+key+" "+str(side))
				Hardware.tick(d,d.duration,game)
				if d.mechanism in ["swing","fold"]:
					for leaf in d.leaves:
						var panel=d.root.to_local(leaf.get_node("Contact").global_position)
						check(panel.z*side<-.01,"leaf moves away from the caller "+key+" "+str(side))
				face_at(d.root.to_global(Vector3(0,0,-side*.90)),game.world.targets[key].position)
				game._action(p.peer_id,"door",key)
				check(not d.opened and not game.state.doors[key],"close from opposite face "+key+" "+str(side))
				Hardware.tick(d,d.duration,game)
				check(d.amount==0.,"settled before the next push "+key)

func doorways(layout):
	for portal in layout.portals:
		var d=game.world.doors[portal.key]
		if d.locked or Air.RAIL.has(d.key):
			check(not d.opened and not through(d),"public route leaves seal intact "+d.key)
		else:
			check(rays(d,true) and through(d),"clear swept opening "+d.key)
		if portal.level<=3: check(approach(d.key),"routed handle "+d.key)
		if portal.negative.title in PHYSICAL_ONLY or portal.positive.title in PHYSICAL_ONLY or portal.level==4: continue
		# A path around the block does not prove a usable edge at this jamb.
		var here=Levels.cell(portal.pos)
		var step=Vector2i(portal.normal)
		var tangent=Vector2i(step.y,-step.x)
		var forward=false
		var backward=false
		for j in range(-ceili(d.opening_width),ceili(d.opening_width)+1):
			var cell=here+tangent*j
			if Levels.point(cell).distance_to(portal.pos)>d.opening_width*.5: continue
			if game.nav.is_point_solid(cell): continue
			if game.nav.get_id_path(cell-step,cell+step).size()==3: forward=true
			if game.nav.get_id_path(cell+step,cell-step).size()==3: backward=true
		check(forward and backward,"two-way graph at the actual jamb "+d.key)

# Each channel is tested on its own relay clock. One physics tick per
# 1/60 s of leaf travel, even when the renderer has not drawn a new frame.
func stroke(seconds: float):
	for frame in ceili(seconds*60.): game.world._physics_process(1./60.)
	await physics_frame

func pressure_cycle():
	var saved=game.state.duplicate(true)
	var safety=p.safe_until
	var s=game.state
	s.monsters=[]; s.night_phase="calm"; s.rules=[]
	s.imprints={}
	game.world.set_physics_process(false)
	check(Air.PAIRS.size()==6,"two admission lanes and four clinical locks")
	for channel in Air.PAIRS:
		var pair=Air.PAIRS[channel]
		await cross_lock(channel,pair[0])
		await cross_lock(channel,pair[1])
		s=game.state
		# A guest saved between leaves with no surviving timer can always
		# call either face without starting a new admission cycle.
		for key in pair:
			var d=game.world.doors[key]
			var other=game.world.doors[Air.other(key)]
			var inward=d.root.global_position.direction_to(other.root.global_position)
			face_at(d.root.global_position+inward*1.12,game.world.targets[key].position)
			check(aimed(key) and Air.inside(p.position,key),"inside reader "+key)
			game._action(p.peer_id,"door",key)
			check(d.opened and not other.opened and s.get(channel,{}).get("phase")==Air.LEAVE,"recover from inside "+key)
			await stroke(.81)
			p.position=d.root.global_position-inward*1.2
			s.elapsed+=5.5; Air.tick(game)
			await stroke(.81); Air.tick(game)
			check(not s.has(channel) and d.amount==0.,"recovered lock parks "+key)
		var old={"elapsed":17.,"doors":{pair[0]:true,pair[1]:true}}
		Air.resume(old)
		check(not old.doors[pair[0]] and old.doors[pair[1]] and old[channel].entry==pair[1],"conflicting snapshot preserves only one leaf bank "+channel)
	for outer in [Air.A,Air.D]:
		for choice in Underprint.CHOICES: await return_weighing(choice,outer)
	parallel_weighing()
	game.state=saved; p.safe_until=safety
	Hardware.set_locks(game.world,saved)
	game.world.imprint.previous=-INF
	game.world.imprint.present(game)
	game.world.set_physics_process(true)

func cross_lock(channel: String,key: String):
	var s=game.state
	var audio=game.world.imprint
	var entry=game.world.doors[key]
	var exit_gate=game.world.doors[Air.other(key)]
	var a=entry.root.global_position
	var b=exit_gate.root.global_position
	var inward=a.direction_to(b)
	var center=a.lerp(b,.5)
	face_at(a-inward*1.18,game.world.targets[key].position)
	check(aimed(key) and walkable(p.position),"arrive at active pressure lane "+key)
	game._action(p.peer_id,"door",key)
	if not check(entry.opened and s.has(channel) and not Air.request(game,exit_gate.key,b+inward),"exclusive request "+key): return
	await stroke(.81)
	check(rays(entry,true) and sweep(p.position,center),"walk to the middle "+key)
	if entry.mechanism=="fold": check((entry.slab.global_position-a).dot(inward)>0.,"fold into chamber "+key)
	check(not exit_gate.opened and exit_gate.amount==0. and rays(exit_gate,false),"opposite side closed "+exit_gate.key)
	p.position=a
	s.elapsed+=6.; Air.tick(game)
	check(entry.opened and entry.amount==1. and not Air.trips(game,a+Vector3.UP*Levels.RISE,key),"safety beam belongs to this deck "+key)
	p.position=center; Air.tick(game)
	check(not entry.opened and not exit_gate.opened and s[channel].phase==Air.SEAL,"entry starts closing "+key)
	await stroke(.22)
	p.position=a+inward*.31
	Air.tick(game)
	check(entry.opened and not exit_gate.opened and entry.amount<1.,"backstep interrupts moving door "+key)
	await stroke(.81)
	p.position=center; Air.tick(game)
	await stroke(.81); Air.tick(game)
	audio.Cues.tick(game)
	var duration=s[channel].get("hold",Air.SEALED)
	check(duration==(audio.Cues.PATTERN if key==Air.A else Air.SEALED),"only the inbound crossing leaves wet prints "+key)
	s.elapsed+=duration*.81
	Air.tick(game); audio.present(game)
	if key==Air.A:
		check(audio.tracks[0].visible and audio.tracks[7].visible and not audio.tracks[9].visible,"wet steps climb the inner glass in sequence")
	# Restore the actual leaf poses and continue on the decoded clock, not
	# the still-live pre-save dictionary. Report relay and contact separately.
	var deadline=s[channel].until
	game.state=bytes_to_var(var_to_bytes(s))
	s=game.state
	c.facility_story._restore_door_poses()
	var restored=s.get(channel,{})
	check(restored.get("phase")==Air.BALANCE and restored.get("entry")==key and restored.get("until")==deadline,"sealed interval survives reload "+key)
	check(entry.amount==0. and exit_gate.amount==0. and rays(entry,false) and rays(exit_gate,false),"both seals after reload "+key)
	s.elapsed+=duration*.30; Air.tick(game)
	await stroke(.81)
	check(exit_gate.opened and rays(exit_gate,true) and sweep(center,b+inward*1.2),"opposite passage clear "+exit_gate.key)
	if exit_gate.mechanism=="fold": check((exit_gate.slab.global_position-b).dot(inward)>0.,"fold out of chamber "+exit_gate.key)
	check(not entry.opened and entry.amount==0. and rays(entry,false),"entry stays sealed during release "+key)
	p.position=b; s.elapsed+=2.; Air.tick(game)
	check(exit_gate.opened and not entry.opened,"exit beam holds open "+key)
	p.position=b+inward*1.2; Air.tick(game)
	await stroke(.81); Air.tick(game)
	check(not s.has(channel) and not exit_gate.opened and exit_gate.amount==0.,"empty lock parks "+key)
	check(rays(exit_gate,false),"parked exit seal "+exit_gate.key)

func return_weighing(choice: String,outer: String):
	var s=game.state
	var start=s.elapsed+10.
	var signed=choice=="sign"
	var retired=choice=="retire"
	var sight=game.world.imprint
	var channel=Air.RAIL[outer]
	var inner=Air.other(outer)
	var meter=game.world.checkpoint.census[outer]
	var adjacent=game.world.checkpoint.census[Air.D if outer==Air.A else Air.A]
	var tag=channel+" "+choice
	s.elapsed=start
	s.section_file={"entered":9.,"filed":18.,"choice":choice}
	# A return through B must win even if the wet tracks never played.
	s.imprints={} if outer==Air.A else {"tracks":6.,"reverse":false}
	p.position=game.world.layout.mount("pad_in" if outer==Air.A else "pad_out")
	s[channel]={"entry":inner,"phase":Air.SEAL,"until":start}
	Air.tick(game); sight.Cues.tick(game)
	if not check(s[channel].get("hold",0.)==Census.HOLD and s.imprints.get("weighed")==1 and s.imprints.get("rollcall_gate")==outer,"return weigh-in "+tag): return
	s.elapsed=start+.971
	sight.present(game)
	check(meter.last[0].y==(2 if signed else 1) and meter.last[1].y==(2 if choice=="withdraw" else 1),"leading wheel "+tag)
	check(meter.prints[0].visible!=retired and not meter.prints[1].visible and not Underprint.transcript(s,1).has("measure:rollcall"),"no early journal entry "+tag)
	var resumed=bytes_to_var(var_to_bytes(s))
	Air.resume(resumed)
	check(resumed[channel].until==start+Census.HOLD and Census.stroke(resumed,0,outer)==meter.last[0] and Census.gate(resumed.imprints)==outer,"snapshot keeps the reading "+tag)
	s.elapsed=start+1.62
	sight.Cues.tick(game); sight.present(game)
	check(meter.prints[1].visible!=retired and meter.last[1].y==(1 if retired else 2) and s[channel].until==start+Census.HOLD,"palm and second reading, no extra hold "+tag)
	check(adjacent.last[0].y==0 and adjacent.last[1].y==0 and not adjacent.prints[0].visible and not adjacent.prints[1].visible,"other lane has no echo "+tag)
	s.elapsed=start+Census.HOLD+.01
	Air.tick(game); sight.Cues.tick(game); sight.present(game)
	await stroke(.73)
	check(game.world.doors[outer].opened and not game.world.doors[inner].opened and not meter.prints[0].visible and not s.imprints.has("emptylock"),"outbound release "+tag)
	p.position=game.world.doors[outer].root.global_position+Vector3.BACK*1.4
	s.elapsed+=1.4
	Air.tick(game); sight.Cues.tick(game)
	await stroke(.73); Air.tick(game)
	s.elapsed+=.34; sight.present(game)
	var n=1 if signed else 0
	check(not s.has(channel) and meter.last[0].y==n and meter.last[1].y==n and meter.prints[1].visible==signed,"empty chamber reading "+tag)
	var report=Underprint.transcript(s,1).get("measure:rollcall",{})
	check(report.get("source")==Air.LABEL[outer]+" · 回程复秤" and report.get("text","").ends_with("01。" if signed else "归零。" if retired else "00。"),"empty chamber journal "+tag)

func parallel_weighing():
	# Two parties finish sealing on the same host tick. Count each room
	# separately and persist one reading even after the other party retries.
	var s={"imprints":{},"section_file":{"choice":"sign"},"elapsed":10.,"rules":[],"monsters":[],"night_phase":"calm","phase_until":0.}
	var sim={"state":s,"players":{}}
	var cues=game.world.imprint.Cues
	for outer in [Air.A,Air.D]:
		var at=game.world.layout.mount("pad_in" if outer==Air.A else "pad_out")
		sim.players[outer]={"peer_id":sim.players.size()+1,"position":at,"hidden":false,"captured":false,"downed":false,"monitor":false,"traversing":false,"death_until":0.,"safe_until":0.}
		s[Air.RAIL[outer]]={"entry":outer,"phase":Air.BALANCE,"until":s.elapsed+Air.SEALED}
	cues.tick(sim)
	check(not s.imprints.has("rollcall") and s.imprints.has("tracks"),"arrivals keep wet tracks and never spend the return")
	s.imprints={}
	for outer in [Air.A,Air.D]:
		s[Air.RAIL[outer]]={"entry":Air.other(outer),"phase":Air.BALANCE,"until":s.elapsed+Air.SEALED}
	cues.tick(sim)
	var first=Census.gate(s.imprints)
	var other=Air.A if first==Air.D else Air.D
	check(s.imprints.get("weighed")==1 and s[Air.RAIL[first]].get("hold")==Census.HOLD and not s[Air.RAIL[other]].has("hold"),"one return for two simultaneous chambers")
	s.elapsed+=Census.HOLD+.1
	sim.players[other].position=game.world.layout.SPAWN
	cues.tick(sim)
	check(not s.imprints.has("emptylock"),"only the weighed chamber can finish the journal")
	sim.players[other].position=game.world.layout.mount("pad_in" if other==Air.A else "pad_out")
	s[Air.RAIL[other]].until=s.elapsed+Air.SEALED
	cues.tick(sim)
	check(s.imprints.get("rollcall")==10. and Census.gate(s.imprints)==first and not s[Air.RAIL[other]].has("hold"),"no second roll call in the other lane")

# Open lintels have no Area3D. Cover each unenclosed cross-aisle, not just
# one shortest route that might happen to use a completely different aisle.
func gaps(layout):
	var openings=[
		[[[-19.5,-8.5],[30,-16]],[[-18,.5],[-12,.5],[-12,-17.5],[12,16.5],[12,-17.5],[18,-17.5]]],
		[[[-24,-7],[-24,-16],[0,-16],[40.5,-1]],[[-18,-17.5],[-12,-17.5],[-18,-5.5],[18,-17.5],[12,-2.5]]],
		[[[-30,-16],[-30,-4],[1.5,-16],[1.5,-4],[30,-16],[30,-4]],[[-18,-17.5],[-12,-17.5],[-18,-2.5],[-12,-2.5],[12,-17.5],[18,-17.5],[12,-2.5],[18,-2.5]]]
	]
	for i in openings.size():
		for axis in 2:
			var direction=Vector3.BACK if axis==0 else Vector3.RIGHT
			for xy in openings[i][axis]:
				var at=Vector3(xy[0],Levels.datum(i+1),xy[1])
				var before=at-direction*.68
				var after=at+direction*.68
				var distinct=layout.at(before).id!=layout.at(after).id
				check(distinct and walkable(at) and on_floor(at) and sweep(before,after),"open lintel B%d "%(i+1)+str(at))
	for at in layout.routes:
		check(on_floor(at) and walkable(at),"routed patrol point "+str(at))
	# Do not allow nearest-cell snapping to invent a graph in a sealed
	# space. Verify at least one real floor sample in every public room.
	for zone in layout.zones:
		var found=false
		var routes=zone.level<4 and zone.title not in PHYSICAL_ONLY
		var bounds=zone.bounds.grow(-.18)
		for x in range(ceili(bounds.position.x*2.),floori(bounds.end.x*2.)+1):
			if found: break
			for z in range(ceili(bounds.position.y*2.),floori(bounds.end.y*2.)+1):
				var pos=Vector3(x*.5,Levels.datum(zone.level),z*.5)
				var cell=Levels.cell(pos)
				if game.nav.is_point_solid(cell): continue
				if not routes:
					found=true; break
				if not Levels.point(cell).is_equal_approx(pos) or not on_floor(pos) or not free_at(pos): continue
				if game.nav.get_id_path(origin,cell).is_empty(): continue
				found=true; break
		check(found==routes,"public graph membership B%d "%zone.level+zone.title)

func check_spawns(layout):
	for pos in layout.MONSTER_SPAWNS+[layout.RELEASE,layout.GATE,layout.SPAWN]:
		check(walkable(pos) and on_floor(pos),"clear spawn "+str(pos))
	check(on_floor(layout.CUSTODY) and free_at(layout.CUSTODY) and game.nav.is_point_solid(Levels.cell(layout.CUSTODY)),"custody is safe but off the public graph")
	for i in 8:
		var at=layout.SPAWN+Vector3((i%4-1.5)*.65,0,floorf(i/4.)*1.1)
		check(walkable(at) and on_floor(at),"clear teammate "+str(i))
	for key in Address.PINS:
		var pos=Address.PINS[key]
		check(free_at(pos) and on_floor(pos) and Address.retained({"section_revision":Address.V},pos)==pos,"department recovery pin "+key)
	for row in [[Vector3(-14,0,-14),"archive"],[Vector3(24,0,-38),"ward"],[Vector3(7,0,-53),"pump"],[Vector3(23,0,-59),"exchange"],[Vector3(-32,-12.6,-29),"receipt"]]:
		check(Address.retained({},row[0])==Address.PINS[row[1]],"migrate "+row[1])
	for key in [Air.A,"door_b2_44","door_power","door_b4_03"]:
		var frame=game.world.doors[key].root
		for side in [-1.,1.]:
			var saved=game.state.section_file
			game.state.section_file={"opened":0.}
			p.position=frame.to_global(Vector3(0,0,side*.06))
			Address.restore(game,p,{"section_revision":Address.V})
			check(frame.to_local(p.position).z*side>.5 and free_at(p.position) and on_floor(p.position),"restore on the original side "+key+str(side))
			game.state.section_file=saved

func targets_in_service():
	# Give the movable dossier a real location. The freight selector, cord
	# room, extended stairs, paper feed and B4 machines are exercised with
	# their live visibility/hold conditions by SectionTest.inspect below.
	var s=game.state
	var before=s.duplicate(true)
	s.case_ground=true; s.case_pos=Vector3(-4.,0.,14.)
	game.director.update_case_target()
	await physics_frame
	for key in game.world.targets:
		if game.world.doors.has(key): continue # physical and routed handles above
		if key in [Underprint.PALM,Underprint.FOURTH] or key in Underprint.KEYS or key in Underprint.October.COPIES: continue
		if key in Exchange.KEYS or key.begins_with(Manifold.TAP) or key.begins_with("haul_stop_") or key.begins_with("proof_"): continue
		check(approach(key),"route, floor, unobstructed hand and player ray "+key)
	game.state=before
	game.director.update_case_target()
	await physics_frame

func lower_circuit():
	var state=game.state
	var file=state.section_file
	var doors=game.world.doors
	var stage=["door_survey","door_b4_07","door_b4_16"]
	state.section_file={"opened":state.elapsed}
	Hardware.set_locks(game.world,state)
	await create_timer(.84).timeout
	check(through(doors.door_survey) and not through(doors.door_b4_07) and not through(doors.door_b4_16),"survey entrance opens independently of receipt")
	# Nothing on B4 can use the public graph. Sweep the actual return loop
	# from the foot of 07-乙, including both sides of every inspection bay.
	lower_walk([[-27,-20.3],[-27,-17.5],[-39,-17.5],[-39,-4],[-9,-4]])
	lower_walk([[-36,-17.5],[-36,-20.8]])
	lower_walk([[-27,-17.5],[-3,-17.5],[-3,-22.541]])
	lower_walk([[-21,-17.5],[-21,-20.9],[-23.15,-20.9],[-23.15,-24.3],[-22,-24.3]])
	face_at(p.position,game.world.targets.proof_light_main.position)
	check(aimed("proof_light_main"),"master breaker from a real aisle")
	lower_walk([[-12,-17.5],[-12,-21.9],[-15.4,-21.9],[-15.4,-25.6],[-13.5,-25.6]])
	check(game.clear_line(p.camera.global_position,game.world.layout.mount("drying")),"darkroom drying rail visible from inside the room")
	lower_walk([[-12,-17.5],[-12,-14.1],[-34,-14.1]])
	for x in [-33.6,-28.8,-24.,-19.2,-14.4,-9.]:
		lower_walk([[x,-14.1],[x,-11.6]])
		check(not sweep(p.position,Vector3(x,p.position.y,-4.)),"no bypass through counter "+str(x))
	state.section_file.merge({"choice":"withdraw","filed":state.elapsed})
	Hardware.set_locks(game.world,state)
	# Operate both gates from the room that actually precedes them.
	lower_walk([[-9,-4],[-7.22,-4]])
	for key in ["door_b4_16","door_b4_07"]:
		var gate=doors[key]
		face_at(p.position,game.world.targets[key].position)
		check(not gate.locked and aimed(key),"available after filing "+key)
		game._action(p.peer_id,"door",key)
		await create_timer(.84).timeout
		if key=="door_b4_16": lower_walk([[-7.22,-4],[-3,-4],[-3,-14.78]])
	for key in stage: check(through(doors[key]) and rays(doors[key],true),"post-filing aperture "+key)
	lower_walk([[-3,-14.78],[-3,-17.5],[-27,-17.5],[-27,-20.3]])
	state.section_file=file
	for key in stage:
		doors[key].opened=false; state.doors[key]=false
	Hardware.set_locks(game.world,state)
	await create_timer(.84).timeout
	for key in stage: check(doors[key].locked and not through(doors[key]),"return to fresh shift "+key)

func lower_walk(route: Array):
	var previous=Vector3(route[0][0],Levels.datum(4),route[0][1])
	for point_xy in route:
		var at=Vector3(point_xy[0],previous.y,point_xy[1])
		var valid=free_at(at) and on_floor(at) and game.world.layout.at(at).level==4
		if previous!=at:
			valid=valid and sweep(previous,at)
			var n=ceili(previous.distance_to(at)/.45)
			for i in range(1,n):
				if not on_floor(previous.lerp(at,float(i)/n)): valid=false; break
		check(valid,"B4 continuous aisle "+str(previous)+" -> "+str(at))
		previous=at
	face_at(previous,previous+Vector3.FORWARD+Vector3.UP*1.64)

func machinery():
	var drive=game.world.imprint.pressure.drives
	var s=game.state
	var before=s.duplicate(true)
	s.power_done=true
	s.wing_relays.relay_pump=false
	s.wing_relays.relay_ward=false
	var idle=drive.impeller.basis
	var needle=drive.gauges[0].basis
	var fans=drive.rotors.map(func(fan): return fan.basis)
	check(fans.size()==6,"six physical extractor drives")
	await create_timer(.36).timeout
	for i in fans.size():
		check(fans[i].is_equal_approx(drive.rotors[i].basis)==(i>=4),"separate base and emergency extraction "+str(i))
	check(idle.is_equal_approx(drive.impeller.basis) and needle.is_equal_approx(drive.gauges[0].basis),"pump isolated on base power")
	s.wing_relays.relay_ward=true
	await create_timer(.39).timeout
	check(not fans[4].is_equal_approx(drive.rotors[4].basis) and not fans[5].is_equal_approx(drive.rotors[5].basis) and idle.is_equal_approx(drive.impeller.basis),"ward relay starts emergency extractors only")
	s.wing_relays.relay_pump=true
	await create_timer(.42).timeout
	check(not idle.is_equal_approx(drive.impeller.basis) and not needle.is_equal_approx(drive.gauges[0].basis),"bypass drives sight glass and gauge together")
	game.state=before

func impressions():
	var trace=game.world.imprint
	var saved=game.state.duplicate(true)
	var s=game.state
	var safety=p.safe_until
	s.night_phase="calm"; s.monsters=[]; s.rules=[]
	s.elapsed=6.; s.imprints={}
	s.double_entry.echo_at=5.37
	trace.present(game)
	check(trace.blind.visible and not game.world.reception_npc.visible and trace.carbon.visible,"second carbon under closed shutter")
	face_at(Vector3(0,0,.5),trace.Cues.OCTAGON+Vector3.UP*1.415)
	trace.tick(game)
	if check(s.imprints.has("well"),"gallery triggered from the south aisle"):
		s.elapsed+=1.75
		trace.tick(game); trace.present(game)
		check(trace.blades.size()==7 and trace.blades.all(func(blade):return blade.visible and blade.scale.y>1.4),"all glazed faces close except the staff cut")
		s.elapsed+=4.25
		trace.tick(game); trace.present(game)
		check(not s.imprints.has("turned") and trace.blades.all(func(blade):return not blade.visible) and cos(trace.chair.rotation.y-trace.rest_angle)>.99999,"chair cannot move while observed")
		face_at(p.position,Vector3(0.,1.57,2.))
		s.elapsed+=.2
		trace.tick(game); trace.present(game)
		check(s.imprints.has("turned") and cos(trace.chair.rotation.y-trace.rest_angle)<-.99,"watch chair turns only out of view")
	s.reception_done=true
	face_at(Vector3(-21,0,1.5),trace.Cues.WINDOW+Vector3.UP*1.55)
	s.elapsed+=1.
	trace.tick(game)
	s.elapsed+=2.6
	trace.present(game)
	check(trace.copy.visible and trace.screen.scale.y<.04 and is_instance_valid(trace.applicant),"second staffed window at a different address")
	check(not sweep(p.position,p.position+Vector3.FORWARD*3.6),"archive view cannot become a shortcut")
	face_at(p.position,trace.Cues.CABINET+Vector3.UP*1.55)
	s.elapsed+=2.
	trace.tick(game)
	s.elapsed+=2.36
	trace.present(game)
	for i in trace.drawers.size():
		var drawer=trace.drawers[i]
		check((drawer.position-trace.drawer_homes[i]).dot(drawer.basis.z)>.38,"cabinet travels on real slide "+str(i))
	game.state=saved; p.safe_until=safety
	trace.present(game)
	check(trace.blades.all(func(blade):return not blade.visible) and not trace.copy.visible and not trace.carbon.visible and cos(trace.chair.rotation.y-trace.rest_angle)>.99999,"shift reset parks all effects")

func survey_maps(layout):
	var monitor=game.monitoring
	check(monitor.AREAS.size()==8 and monitor.region(Address.PINS.lower)<0 and monitor.region(Levels.EXCHANGE+Levels.CORD)<0,"eight public cameras, no B4 or extra exchange")
	for level in range(1,4):
		var drawing=Drawing.survey(game.world,level)
		var rooms=layout.zones.filter(func(room): return room.level==level and room.title!="07-乙")
		check(drawing.rooms==rooms and drawing.number==level,"indexed public rooms only B"+str(level))
		check(drawing.glass.size()==[44,18,8][level-1] and not drawing.fittings.is_empty(),"glazing and surveyed furniture B"+str(level))
		var ends=0
		var car_gap=true
		var blind=Levels.region(Levels.WELLS[5])
		var hidden=true
		for group in layout.floors[level-1].get_node("Bodies").get_children():
			if group.get_meta("fabric") not in ["wall","blank","pocket"]: continue
			for body in group.get_children():
				var xy=Vector2(body.global_position.x,body.global_position.z)
				if level==3 and blind.grow(.08).has_point(xy) and xy.y<blind.end.y-.01: continue
				ends+=2
		for i in range(0,drawing.shell.size(),2):
			var a=drawing.shell[i]; var b=drawing.shell[i+1]
			if level==1 and Geometry2D.segment_intersects_segment(a,b,Vector2(0.,19.),Vector2(0.,21.))!=null:
				car_gap=false
			if level==3 and blind.grow(-.1).has_point(a.lerp(b,.5)): hidden=false
		check(car_gap and drawing.shell.size()==ends+(2 if level==3 else 0),"survey follows physical shell B"+str(level))
		if level==3:
			check(hidden and drawing.shell[-2].is_equal_approx(Vector2(-30,-19)) and drawing.shell[-1].is_equal_approx(Vector2(-24,-19)),"07-乙 remains a blank wall on the official print")
			check(drawing.fittings.any(func(row):return row[2]=="machine") and drawing.extent.end.x<Levels.EXCHANGE.x+Levels.CORD.x-Levels.EXTERIOR,"water plant in bounds, only one exchange printed")
		for ch in monitor.AREAS.size():
			if monitor.DECKS[ch]!=level: continue
			var bounds=monitor.AREAS[ch].grow(2.)
			var ink=PackedVector2Array()
			for lines in [drawing.shell,drawing.glass,drawing.partitions]: drawing.clip(lines,bounds,ink)
			var contained=true
			for at in ink:
				if not bounds.grow(.001).has_point(at): contained=false
			var anchor=monitor.ANCHORS[ch]
			check(contained and ink.size()>20 and monitor.region(anchor)==ch and Levels.number(anchor)==level and bounds.has_point(Vector2(anchor.x,anchor.z)),"live monitor crop "+str(ch+1))

func free_at(place: Vector3) -> bool:
	collision.transform=Transform3D(Basis.IDENTITY,place+p.collider.position)
	return game.get_world_3d().direct_space_state.intersect_shape(collision,1).is_empty()

func walkable(place: Vector3) -> bool:
	if not free_at(place) or Levels.private_floor(place): return false
	var cell=game.reachable_cell(place)
	if game.nav.is_point_solid(cell) or Levels.point(cell).distance_to(place)>.94: return false
	return not game.nav.get_id_path(origin,cell).is_empty()

func on_floor(place: Vector3) -> bool:
	var probe=PhysicsRayQueryParameters3D.create(place+Vector3.UP*.24,place-Vector3.UP*.12,1)
	var hit=game.get_world_3d().direct_space_state.intersect_ray(probe)
	return not hit.is_empty() and absf(hit.position.y-place.y)<.035

func sweep(a: Vector3,b: Vector3) -> bool:
	return not p.test_move(Transform3D(Basis.IDENTITY,a+Vector3.UP*.015),b-a)

func through(d) -> bool:
	var a=d.root.to_global(Vector3(0,0,-.69))
	var b=d.root.to_global(Vector3(0,0,.69))
	return on_floor(a) and on_floor(b) and free_at(a) and free_at(b) and sweep(a,b) and sweep(b,a)

func rays(d,opened: bool) -> bool:
	var edge=d.opening_width*.4
	if d.mechanism=="fold": edge=minf(edge,d.opening_width*.5-.222)
	var samples=[-edge,-edge*.45,0.,edge*.45,edge]
	if d.mechanism=="fold": samples.append_array([-d.opening_width*.25,d.opening_width*.25])
	for u in samples:
		var a=d.root.to_global(Vector3(u,1.25,-.56))
		var b=d.root.to_global(Vector3(u,1.25,.56))
		if game.clear_line(a,b)!=opened or game.clear_line(b,a)!=opened or (not opened and game.clear_line(a,b,8)):
			print("DOOR_CONTACT ",d.key," local_x=",u," expected_open=",opened," stroke=",d.amount)
			return false
	return true

func face_at(place: Vector3,target: Vector3):
	preload("res://scripts/section_probe.gd").face(p,place,target)

func aimed(key: String) -> bool:
	# Distinguish a real first hit from soft-focus assistance. Acceptance
	# also requires the client prompt and the authority's distance/LOS.
	var eye=p.camera.global_position
	var query=PhysicsRayQueryParameters3D.create(eye,eye-p.camera.global_basis.z*game.Reach.RANGE,Passage.aim_mask(p))
	query.collide_with_areas=true
	query.exclude=[p.get_rid()]
	var hit=game.get_world_3d().direct_space_state.intersect_ray(query)
	return hit.get("collider")==game.world.targets[key].area and game._near(p,key) and p.aim_target()==key

func approach(key: String) -> bool:
	var target=game.world.targets[key].position
	var center=Levels.cell(Levels.seated(target))
	var candidates=[]
	for dx in range(-5,6):
		for dz in range(-5,6):
			var cell=center+Vector2i(dx,dz)
			if game.nav.is_point_solid(cell): continue
			var at=Levels.point(cell)
			var gap=Vector2(at.x-target.x,at.z-target.z).length()
			if gap<.75 or gap>game.Reach.RANGE or not game.within_reach(at,key): continue
			candidates.append({"pos":at,"cell":cell,"rank":absf(gap-1.55)})
	candidates.sort_custom(func(a,b): return a.rank<b.rank)
	for candidate in candidates:
		var at=candidate.pos
		if not free_at(at) or not on_floor(at): continue
		face_at(at,target)
		if not aimed(key): continue
		if not game.nav.get_id_path(origin,candidate.cell).is_empty(): return true
	return false

# Eye and focus are in surveyed world metres. Loop cameras below instead
# travel with their authored span, including the matching deck and fog.
func camera_sites() -> Dictionary:
	return {
		"admission":[Vector3(0,1.63,19),Vector3(-2,1.5,10)],
		"counter":[Vector3(-7.73,1.58,12.77),Vector3(-9.265,1.505,10.5)],
		"pressure":[Vector3(-4.4,1.67,9.55),Vector3(-3.2,1.47,4)],
		"threshold":[Vector3(-11,1.62,15.4),Vector3(-3.3,1.4,10.6)],
		"shaft":[Vector3(-4.685,1.58,1.319),Vector3(-0.554,1.367,-4.63)],
		"other_side":[Vector3(-21.49,1.63,1.32),Vector3(-20.6,1.54,-1.63)],
		"rotunda":[Vector3(-10.248,1.627,0.721),Vector3(-2.22,1.467,-3.18)],
		"sorting":[Vector3(-19.01,1.64,3.2),Vector3(-25.2,1.398,-1)],
		"freight":[Vector3(-32.985,1.633,-17.435),Vector3(-32.952,1.384,-22.349)],
		"selector":[Vector3(-33.668,1.665,-21.516),Vector3(-32.687,1.39,-24.029)],
		"roller":[Vector3(-19.35,1.581,2.691),Vector3(-21.099,1.194,4.089)],
		"map_west":[Vector3(-10.265,1.641,18.349),Vector3(-11.778,1.638,18.365)],
		"security":[Vector3(-6.586,1.646,-20.841),Vector3(-5.978,1.5,-26.215)],
		"gate":[Vector3(10.14,1.612,-9.029),Vector3(10.651,1.677,-13.663)],
		"exit_lane":[Vector3(1.91,1.64,14.518),Vector3(4.112,1.687,10.764)],
		"loading":[Vector3(-28.389,1.547,1.503),Vector3(-27.055,1.412,-0.74)],
		"manifest":[Vector3(-27.812,1.58,0.675),Vector3(-27,1.303,-0.81)],
		"hub":[Vector3(0.35,1.59,0.42),Vector3(0,1.43,-1.2)],
		"dense":[Vector3(-34.5,1.5,-9.5),Vector3(-34.12,1.43,-8.73)],
		"timeclock":[Vector3(23.442,1.528,-11.266),Vector3(24.938,1.417,-9.047)],
		"office":[Vector3(27.19,1.58,-14.411),Vector3(27.21,1.454,-15.697)],
		"office_switchboard":[Vector3(26.971,1.568,-10.729),Vector3(24.895,1.186,-13.648)],
		"personnel":[Vector3(27.616,1.623,-11.819),Vector3(22.366,1.333,-12.211)],
		"form":[Vector3(24.22,1.55,-11.51),Vector3(24.81,1.1,-13.34)],
		"tea_service":[Vector3(23.85,1.578,-4.869),Vector3(20.39,1.243,-7.283)],
		"tv_reader":[Vector3(22.367,1.475,-3.661),Vector3(21.844,1.326,-1.847)],
		"evening":[Vector3(21.72,1.46,-3.45),Vector3(20.45,1.12,-7.392)],
		"aisle":[Vector3(-36.735,1.61,-9.165),Vector3(-36.931,1.392,-13.27)],
		"miniature":[Vector3(-36.837,1.549,-12.003),Vector3(-38.52,1.45,-12.32)],
		"inventory":[Vector3(25.763,1.487,-2.96),Vector3(26.391,1.221,-1.677)],
		"deposit":[Vector3(15.4,1.63,16.51),Vector3(14.69,1.08,14.24)],
		"lift":[Vector3(-2.93,1.62,12.83),Vector3(2.771,1.387,19.74)],
		"transfer":[Vector3(-8.333,-2.531,-2.26),Vector3(8.672,-2.946,-2.799)],
		"ward":[Vector3(28.306,-2.563,-5.326),Vector3(28.914,-2.843,-15.21)],
		"bed":[Vector3(34.554,-2.616,-11.864),Vector3(37.574,-2.864,-14.239)],
		"medical":[Vector3(-7.202,-2.6,5.477),Vector3(-10.266,-2.862,2.448)],
		"observation":[Vector3(-0.158,-2.546,-13.354),Vector3(-6.6,-2.802,-10.826)],
		"nurse":[Vector3(20.575,-2.623,-8.938),Vector3(26.885,-2.71,-12.441)],
		"fold":[Vector3(28.081,-2.62,-12.394),Vector3(31.97,-2.7,-11.876)],
		"decon":[Vector3(-34.086,-2.601,-9.818),Vector3(-38.922,-2.99,-8.02)],
		"chiller":[Vector3(-21.704,-2.635,-9.823),Vector3(-19.669,-2.936,-14.093)],
		"vacant":[Vector3(28.153,-2.602,-14.046),Vector3(37.511,-2.785,-14.246)],
		"curtain":[Vector3(28.153,-2.602,-14.046),Vector3(37.511,-2.785,-14.246)],
		"occupied":[Vector3(34.554,-2.616,-11.864),Vector3(37.574,-2.864,-14.239)],
		"cross_landing":[Vector3(-1.86,-4.629,-25.912),Vector3(2.323,-4.792,-25.248)],
		"unit_lift":[Vector3(32.7,-2.585,-16.65),Vector3(33.2,-2.721,-20.81)],
		"blowers":[Vector3(31.448,-2.61,3.717),Vector3(32.015,-2.702,9.542)],
		"vacuum":[Vector3(29.769,-2.88,7.786),Vector3(29.056,-2.962,8.477)],
		"emergency":[Vector3(32.051,-2.543,6.262),Vector3(33.115,-2.835,8.621)],
		"map_ward":[Vector3(-3.19,-2.559,-17.776),Vector3(-3.193,-2.56,-16.237)],
		"gurney":[Vector3(19.46,-2.57,-2.81),Vector3(27,-2.9,-2.4)],
		"water":[Vector3(23.338,-6.733,-14.286),Vector3(20.59,-7.036,-9.672)],
		"pump":[Vector3(37.325,-6.769,-6.647),Vector3(39.42,-7.055,-10.399)],
		"machine":[Vector3(23.215,-6.754,-13.918),Vector3(20.868,-7,-11.693)],
		"discharge":[Vector3(36.992,-6.726,-11.576),Vector3(39.617,-6.999,-13.224)],
		"rain":[Vector3(22.888,-6.719,-12.738),Vector3(20.381,-6.596,-11.956)],
		"pool":[Vector3(23.71,-6.76,-8.82),Vector3(23.04,-5.05,-9.79)],
		"carriage":[Vector3(6.668,-6.779,-2.601),Vector3(6.229,-6.507,7.271)],
		"dryer":[Vector3(22.589,-6.758,0.935),Vector3(21.135,-6.727,10.236)],
		"switch":[Vector3(-26.15,-6.754,-13.927),Vector3(-20.662,-6.896,-11.814)],
		"standby":[Vector3(-39.479,-6.741,5.559),Vector3(-35.849,-6.948,2.372)],
		"sockets":[Vector3(-26.995,-6.754,-7.09),Vector3(-21,-6.928,-7.494)],
		"fuses":[Vector3(-36.838,-6.77,-14.155),Vector3(-34.879,-7.046,-9.472)],
		"repair":[Vector3(30.431,-6.796,1.895),Vector3(32.697,-7.104,8.352)],
		"relay":[Vector3(23.107,-6.826,8.614),Vector3(24.123,-6.986,10.542)],
		"head":[Vector3(21.072,-6.798,3.916),Vector3(19.053,-6.687,2.772)],
		"intercom":[Vector3(0.02,-6.865,3.549),Vector3(-1.187,-7.088,3.998)],
		"plot":[Vector3(-5.122,-6.762,-18.15),Vector3(-2.26,-6.48,-16.31)],
		"inspection":[Vector3(-30.372,-6.762,-16.846),Vector3(-23.918,-7.038,-18.111)],
		"depth_mark":[Vector3(-27.705,-6.726,-16.71),Vector3(-28.281,-6.673,-18.847)],
		"phone_entry":[Vector3(-5.484,-6.78,-14.868),Vector3(-9.063,-6.966,-13.543)],
		"phone_one":[Vector3(54.418,-6.761,-14.655),Vector3(54,-6.923,-13.325)],
		"phone_five":[Vector3(118.579,-6.845,-9.844),Vector3(117.372,-7.096,-9.959)],
		"phone_voucher":[Vector3(-6.267,-6.876,-14.693),Vector3(-6.165,-7.172,-13.514)],
		"darkroom":[Vector3(-11.923,-10.979,-20.956),Vector3(-14.108,-11.313,-25.246)],
		"drying":[Vector3(-14.5,-11.067,-25.532),Vector3(-13.392,-10.858,-26.352)],
		"breaker":[Vector3(-21.836,-10.974,-24.29),Vector3(-23.431,-11.111,-24.32)],
		"stubs":[Vector3(-35.025,-10.961,-2.969),Vector3(-27.393,-11.027,-6.57)],
		"print":[Vector3(-16.894,-11.004,-4.14),Vector3(-14.154,-11.213,-6.63)],
		"knife":[Vector3(-26.024,-10.988,-4.546),Vector3(-28.325,-11.208,-1.132)],
		"carbon":[Vector3(-9.21,-11.008,-3.451),Vector3(-8.859,-11.032,-7.156)],
		"gauge":[Vector3(-34.033,-10.974,-20.227),Vector3(-36.316,-12.409,-26.818)],
		"corridor":[Vector3(-25.537,-10.929,-17.419),Vector3(-38.388,-11.04,-18.628)],
		"zero":[Vector3(-27.434,-10.902,-16.743),Vector3(-28.704,-10.894,-18.874)],
		"going_down":[Vector3(40.41,1.64,-20.72),Vector3(40.413,0.53,-24.17)],
		"return_terminal":[Vector3(-39.165,1.53,1.619),Vector3(-39,1.289,-0.761)],
		"return_slip":[Vector3(-39.22,1.53,0.777),Vector3(-39,1.254,-0.622)],
		"return_double":[Vector3(-39.22,1.53,0.777),Vector3(-39,1.254,-0.622)]
	}

func extra_sites() -> Dictionary:
	return {
		"backflow":[Passage.MAIN,Vector3(-1.063,-.547,4.027),Vector3(0,-.419,.15)],
		"drain_film":[Passage.MAIN,Vector3(.75,-1.38,1.695),Vector3(.246,-2.054,1.756)],
		"valve_air":[Passage.MAIN,Vector3(0,-.48,1.784),Vector3(.1,-.837,.445)],
		"a_bend":[Passage.MAIN,Vector3(-1.02,-.665,4.153),Vector3(.79,-2.014,1.997)],
		"a_uphill":[Passage.MAIN,Vector3(-1.008,-.584,5.388),Vector3(.397,-2.547,8.812)],
		"west_break":[Passage.WEST,Vector3(-1.618,-2.982,6.511),Vector3(-1.413,-3.107,4.68)],
		"west_surge":[Passage.WEST,Vector3(-1.618,-2.982,6.511),Vector3(-1.413,-3.107,4.68)],
		"west_rise":[Passage.WEST,Vector3(1.384,.893,6.442),Vector3(1.512,-1.08,4.68)],
		"west_held":[Passage.WEST,Vector3(1.384,.893,6.442),Vector3(1.512,-1.08,4.68)],
		"west_drain":[Passage.WEST,Vector3(1.384,.893,6.442),Vector3(1.512,-1.08,4.68)],
		"staff":[Passage.STAFF,Vector3(.142,.674,-1.483),Vector3(-.442,-1.663,-6.422)],
		"depth":[Passage.STAFF,Vector3(.79,-.435,-4.993),Vector3(-1.402,-.722,-4.914)],
		"return_run":[Passage.RETURN,Vector3(3.96,1.638,4.34),Vector3(-4.053,1.57,.34)],
		"return_counter":[Passage.RETURN,Vector3(.828,1.61,2.328),Vector3(0,1.57,.222)],
		"shadow":[Passage.PRINT,Vector3(.05,1.62,2.794),Vector3(0,1.7,.18)],
		"extra_shadow":[Passage.PRINT,Vector3(-1.721,1.62,2.794),Vector3(0,1.7,.18)]
	}

func exhibit(key: String,lane: int):
	var s=game.state
	var t=s.elapsed
	var book={}
	s.imprints=book
	s.section_file={}
	match key:
		"shaft": book.well=t-1.57
		"other_side": book.copy=t-4.
		"pressure":
			book.tracks=t-2.62; book.reverse=false
		"timeclock","office_switchboard","form","personnel":
			book.payroll=t-10.; book.payee=t-1.6
		"evening","tv_reader": book.edition=t-4.658
		"miniature": book.call_slip={"index":2,"at":t-6.8,"seen":t-2.1}
		"rain","pool": book.inversion=t-5.682
		"curtain","occupied":
			book.first_bed=0; book.drape=t-(3.48 if key=="curtain" else 8.7)
		"cross_landing":
			book.ahead=t-1.46; book.other=3; book.owner=p.avatar.appearance; book.ascending=true
		"carriage": book.train=t-4.48; book.clerk=p.avatar.appearance
		"return_counter","return_run": book.refund={"at":t-6.31,"step":1,"count":4}
		"return_terminal","return_slip","return_double":
			book.refund={"step":3,"released":t-3.4}
			if key=="return_double": book.refund.claimed=t-.55
		"staff","depth":
			var reader={"landings":10,"last":6,"arm":7,"steps":4,"farthest":1.16,"arrived":t-2.}
			book.sounding={"at":t-29.,"deepest":reader.landings,"readers":{p.peer_id:reader}}
		"shadow","extra_shadow": book.negative={"at":t-6.8,"index":2,"dark":t-4.5}
		"carbon": s.section_file={"entered":t-5.,"at_desk":t-2.5}
	if key.begins_with("phone_"):
		var sample=Exchange.code(s)
		book.ring={"at":t-8.,"lines":sample,"sent":sample,"turns":1,"strike":t-1.5,"reply":t-1.5}
		if key=="phone_voucher": book.ring.closed=t-1.75
	if lane in [Passage.MAIN,Passage.WEST]:
		var age={"west_break":.46,"west_surge":.97,"a_bend":5.32}.get(key,7.)
		var w=Manifold.open(book,p.peer_id,4,lane,1,t-age)
		if key in ["west_held","west_drain"]:
			w.stage=1
			w.touch=t-2.
			w.stilled=w.touch
		if key=="west_drain":
			w.stage=2
			w.restored=t-.693
	if lane>=0: Passage.enter(s,p,lane)

func sightlines():
	var out=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if out.is_empty(): return
	if not check(DirAccess.make_dir_recursive_absolute(out)==OK,"photo directory"): return
	var eye=Camera3D.new(); root.add_child(eye)
	eye.fov=70; eye.near=.04
	game.hud.canvas.hide(); c.ui.hide()
	var plates=camera_sites()
	var extras=extra_sites()
	for key in extras:
		var shot=extras[key]
		var lane=shot[0]
		var anchor=Span.anchor(lane)
		if lane==Passage.STAFF: anchor+=Levels.INTERVAL*7.
		if lane==Passage.PRINT: anchor+=Vector3.RIGHT*Passage.GLASS*2.
		plates[key]=[anchor+shot[1],anchor+shot[2]]
	var trace=game.world.imprint
	var saved=game.state.duplicate(true)
	var observer=p.position
	game.state.elapsed=72.
	eye.make_current()
	for key in plates:
		var lane=extras[key][0] if extras.has(key) else -1
		var lens=plates[key]
		eye.position=lens[0]
		eye.look_at(lens[1])
		p.position=lens[0]-Vector3.UP*1.617
		exhibit(key,lane)
		game.world.depth.spans.sync(game)
		eye.cull_mask=Passage.view(lane) if lane>=0 else 1
		eye.environment=p.camera.environment
		game.world.display.choose(eye.position)
		trace.previous=-INF
		trace.present(game)
		for i in 5: await process_frame
		await record_view(eye,out,key)
	game.state=saved
	p.position=observer
	game.world.depth.spans.sync(game)
	trace.previous=-INF
	trace.present(game)
	eye.cull_mask=1; eye.environment=p.camera.environment
	eye.global_transform=p.camera.global_transform
	await chart_views(eye,out)
	eye.free()
	p.camera.make_current()

func chart_views(eye: Camera3D,out: String):
	var plan=preload("res://scripts/campaign/evacuation_plan.gd").new()
	plan.setup(game); root.add_child(plan)
	plan.size=Vector2(866,726)
	plan.set_anchors_and_offsets_preset(Control.PRESET_CENTER,Control.PRESET_MODE_KEEP_SIZE)
	for i in 4:
		plan.show_deck(i)
		await process_frame
		check(plan.plates.size()==3 and not plan.printed(Address.PINS.lower) and not plan.printed(Levels.EXCHANGE+Levels.CORD),"operator diagram hides private sections "+str(i))
		await record_view(eye,out,["diagram","diagram_b1","diagram_b2","diagram_b3"][i])
	plan.frame_region(Rect2(-31,-20,31,15))
	await process_frame
	await record_view(eye,out,"diagram2")
	plan.free()
	var radar=preload("res://scripts/radar_panel.gd").new()
	var feed=preload("res://scripts/surveillance.gd").new()
	var channel=p.channel
	for panel in [radar,feed]:
		panel.game=game
		root.add_child(panel)
		panel.size=Vector2(760,480)
		panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER,Control.PRESET_MODE_KEEP_SIZE)
		for ch in game.monitoring.DECKS.size():
			p.channel=ch
			feed.channel=ch
			panel.queue_redraw()
			await process_frame
			await record_view(eye,out,("radar_%02d" if panel==radar else "monitor_%02d")%(ch+1))
		panel.hide()
	p.channel=channel
	radar.free(); feed.free()

func record_view(eye: Camera3D,out: String,key: String):
	await RenderingServer.frame_post_draw
	var pixels=root.get_texture().get_image()
	check(eye.current and pixels and not pixels.is_empty() and pixels.save_webp(out.path_join(key+".webp"),true,.95)==OK,"photo "+key)
