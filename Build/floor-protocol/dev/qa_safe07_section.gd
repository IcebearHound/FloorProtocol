extends RefCounted
## Bound-floor extension of qa_safe07_facility. Use the actual imported
## geometry, the same simulated peer, and the host's interaction methods.
const L=preload("res://scripts/campaign/safe07_levels.gd")
const Address=preload("res://scripts/campaign/section_relocation.gd")
const Door=preload("res://scripts/sliding_door.gd")
const Ground=preload("res://scripts/ground_items.gd")
const File=preload("res://scripts/campaign/safe07_underprint.gd")
const Car=preload("res://scripts/campaign/safe07_freight.gd")
const Passage=preload("res://scripts/campaign/safe07_walk.gd")
const Course=preload("res://scripts/campaign/safe07_watercourse.gd")
const Folds=preload("res://scripts/campaign/safe07_folds.gd")
const Seal=preload("res://scripts/campaign/double_entry.gd")
const Contact=preload("res://scripts/campaign/safe07_contact.gd")
const Staff=preload("res://scripts/campaign/safe07_sounding.gd")
const Exchange=preload("res://scripts/campaign/safe07_circuit.gd")
const Refund=preload("res://scripts/campaign/safe07_refund.gd")
const Resume=preload("res://scripts/campaign/safe07_vertical.gd")
const October=preload("res://scripts/campaign/october88_station.gd")
const Index=preload("res://scripts/campaign/record_index.gd")
var q
var g
var p
var d
var s

func inspect(probe):
	q=probe
	g=q.game; p=q.p; d=g.world.depth
	var snapshot=g.state.duplicate(true)
	s=g.state
	var safe=p.safe_until
	var latched=p.station_latched
	var busy=p.focus_blocked
	p.focus_blocked=false
	p.grounded=true
	s.night_phase="calm"
	s.mimic_active=false; s.monsters=[]; s.rules=[]
	s.elapsed=21.; s.imprints={}; s.section_file={}
	s.shafts=[Car.parked()]
	observer_projection()
	var plan=g.world.layout
	for i in 4:
		q.check(is_equal_approx(plan.floors[i].global_position.y,L.datum(i+1)),"actual slab B"+str(i+1))
	for port in plan.portals:
		q.check(is_equal_approx(port.pos.y,L.datum(port.level)) and port.pos.is_equal_approx(g.world.doors[port.key].root.global_position),"walk-in sill "+port.key)
	for well in L.WELLS:
		if well.tag!=5: survey(well)
	wall_case()
	bed_check()
	pressure_check()
	miniature()
	evening_edition()
	correspondence()
	await continuations()
	await wickets()
	switchboard()
	await records()
	await freight()
	g.state=snapshot
	p.station_latched=latched
	p.safe_until=safe; p.focus_blocked=busy; p.velocity=Vector3.ZERO
	p.hold_progress=0.; p.hold_key=""
	q.face_at(Vector3(-9,0,12.69),g.world.targets.reception.position)
	d.spans.sync(g)
	Door.set_locks(g.world,g.state)
	for key in ["door_survey","door_b4_07","door_b4_16"]:
		var door=g.world.doors[key]
		door.opened=g.state.doors.get(key,false)
		Door.tick(door,door.duration,g)
	g.ground.sync()
	g.director.update_case_target()
	g.world.imprint.previous=-INF
	g.world.imprint.present(g)

func wall_case():
	var sheet=d.chart
	var clock=s.elapsed
	var safe=p.safe_until
	var calm=s.phase_until
	var at=Vector3(5.516,0,18.21)
	q.face_at(at,sheet.FACE)
	q.check(q.free_at(at),"clear approach to the glazed section")
	d.notices.observe(g)
	s.elapsed+=.51; d.notices.observe(g)
	var prints=File.transcript(s,1)
	q.check(prints.has("measure:asbuilt") and not prints.has("measure:asbuilt_recall"),"only the three-storey original on entry")
	for choice in ["withdraw","sign","retire"]:
		s.section_file={"entered":5.,"filed":9.,"choice":choice}
		s.imprints={"notices":{"asbuilt":11.}}
		sheet.display(g)
		q.check(not sheet.runners[3].visible and sheet.last_mask==1,"no change until observed "+choice)
		d.notices.observe(g)
		s.elapsed+=.45; d.notices.observe(g)
		if not q.check(s.imprints.has("overprint"),"second exposure after returning "+choice): continue
		s.elapsed+=1.5; sheet.display(g)
		q.check(sheet.prior>.25 and sheet.prior<.5 and not File.transcript(s,1).has("measure:asbuilt_recall"),"the mechanical tellers sink with the drawing")
		var snapshot=s.duplicate(true)
		Resume.resume(snapshot)
		s.elapsed+=1.6; snapshot.elapsed=s.elapsed
		sheet.display(g)
		var contact=File.transcript(snapshot,1)
		q.check(contact.has("measure:asbuilt_recall") and sheet.runners[3].visible and is_equal_approx(sheet.prior,1.),"return photograph survives resume")
		var index=Index.new()
		index.collect(q.c)
		q.check(index.rows["fact:measure:asbuilt"].reel.title.get_slice(" · ",0)!=index.rows["fact:measure:asbuilt_recall"].reel.title.get_slice(" · ",0),"the strip distinguishes the two exposures before opening them")
		q.check(index.counterpart("fact:measure:asbuilt_recall")=="fact:measure:asbuilt" and index.counterpart("fact:measure:asbuilt")=="fact:measure:asbuilt_recall","separate versions paired, not replaced")
		s.elapsed+=2.42; sheet.display(g)
		q.check(sheet.runners[3].visible==(choice=="sign") and sheet.last_mask==(9 if choice=="sign" else 1),"only the signed duplicate keeps its lamp")
	s.elapsed=clock; s.imprints={}; s.section_file={}
	p.safe_until=safe; s.phase_until=calm
	sheet.display(g)

func observer_projection():
	var relay=g.spectator
	var home=p.position
	var seconds=p.rescue_left
	var env=p.camera.environment
	var fov=g.walking_fov
	var authority=g.authority
	g.roster[975]={"name":"观战验收","role":3,"skin":p.skin}
	g._spawn_player(975)
	var ally=g.players[975]
	var id=Passage.RETURN
	var centre=Vector2i(id,19)
	ally.position=Refund.place(19)+Refund.MARK
	s.imprints={"refund":{"at":s.elapsed-3.,"step":0}}
	Passage.enter(s,ally,id)
	p.downed=true; p.rescue_left=0.
	g.walking_fov=g.VIEW_MAX
	d.spans.sync(g)
	relay._process(0.)
	d.refund.display(g)
	q.check(relay.target_id==975 and relay.camera.current and not p.hearing.is_current() and relay.camera.fov==g.VIEW_MAX,"remote camera takes sight and sound together")
	q.check(d.spans.eye==relay.camera and p.camera.environment==env,"remote fog stays off the unattended player's camera")
	q.check(relay.camera.cull_mask==Passage.view(id) and relay.lamp.light_cull_mask==Passage.view(id) and d.spans.view==id and d.refund.room.visible and d.refund.rails[0].visible,"04 relay sees only the target's extended room")
	overlapping_contact(ally)
	var near_bay=d.spans.pieces.get(centre)
	var distant=d.spans.pieces.get(centre+Vector2i(0,6))
	q.check(near_bay and near_bay.visible and near_bay.get_child(0).get_node("Structure").collision_layer==Passage.mask(id) and distant and distant.visible and distant.get_child(0).get_node("Structure").collision_layer==0,"host keeps real support; the optical horizon adds none")
	g.authority=false
	d.spans.sync(g)
	q.check(d.spans.last.is_empty() and d.spans.pieces.has(centre) and near_bay and near_bay.get_child(0).get_node("Structure").collision_layer==0 and p.collision_mask==9 and p.position==home,"a watching client has an image, not a second physical walk")
	# The same bay changes from optical to occupied. Releasing the feed
	# must not tear down either the local support or its viewing distance.
	p.position=ally.position
	Passage.enter(s,p,id)
	d.spans.sync(g)
	var tickets=d.spans.drift
	p.downed=false; p.rescue_left=seconds
	relay._process(0.)
	q.check(d.spans.eye==p.camera and d.spans.drift==tickets and relay.camera.environment==null,"same-walk handoff keeps its moving ticket field")
	q.check(not relay.active and not relay.ribbon.visible and p.hearing.is_current() and p.camera.current and not relay.lamp.visible,"rescue returns the listener and removes the overlay immediately")
	q.check(d.spans.view==id and near_bay and d.spans.pieces.get(centre)==near_bay and near_bay.visible and near_bay.get_child(0).get_node("Structure").collision_layer==Passage.mask(id),"same-walk rescue keeps the occupied bay and reactivates its support")
	g.authority=authority; p.position=home
	s.imprints.walks.erase(p.peer_id)
	d.spans.sync(g)
	p.captured=true; relay._process(0.)
	g.players.erase(975); g.roster.erase(975)
	relay._process(0.)
	q.check(relay.target_id==0 and p.camera.current and p.hearing.is_current() and p.camera.environment==env and not relay.lamp.visible and d.spans.view<0,"last peer disappears before the next snapshot; drop the remote haze and beam")
	var cutaway=Camera3D.new(); g.add_child(cutaway); cutaway.make_current()
	p.captured=false; relay._process(0.)
	q.check(cutaway.current,"leaving an empty feed does not steal a new scripted camera")
	p.camera.make_current(); cutaway.free()
	ally.free(); s.imprints={}
	d.spans.sync(g); d.refund.display(g)
	g.walking_fov=fov

func overlapping_contact(ally):
	# The downed host is watching the only helper in a repeated bay. Move
	# the two bodies to the same plan coordinates on different walk layers.
	var home=p.position
	var prior=ally.position
	var mimic=s.mimic
	ally.position=Refund.place(1)+Vector3.BACK*3.975
	ally.target_yaw=PI*.5
	p.position=ally.position+Vector3.LEFT*.74
	d.spans.sync(g)
	var guard={"kind":"borrower","mode":"windup","target":ally.peer_id,"pos":p.position}
	s.monsters=[guard]; s.mimic=p.position; s.mimic_active=true
	var combat=g.campaign.survival
	var aid=g.campaign.vitals
	var remaining=s.remaining
	s.remaining=180.
	ally.exposure=20.
	g._tick_players(1.)
	q.check(is_equal_approx(ally.exposure,18.1),"a patrol on the ordinary floor does not stop exposure decay in the repeated bay")
	q.check(g.sound.music_selection().track!="tense" and not g.sound.ambient_threat(ally).is_finite(),"the relay hears the helper's quiet bay, not the guard and gaze next to the body")
	q.check(Passage.viewer(g)==ally and not aid.can_reach(ally,p),"the spectator feed cannot put the patient on the helper's walk")
	q.check(g.director.choose_target()==null and g.monsters.select_target(guard)==null,"no public hunt locks onto a repeated room")
	q.check(not combat.wants_attack(ally) and not combat.melee(ally) and guard.mode=="windup","no counter through the overlapping archive")
	q.check(not g.director.repel(ally) and s.mimic_active,"no cross-walk gaze dismissal")
	ally.detector=true
	g.expedition.action(ally,"scan","")
	q.check(ally.emf_until>0 and ally.emf_signal==0 and s.mimic_active and guard.mode=="windup","the detector only samples the physical walk")
	Passage.enter(s,p,Passage.RETURN)
	d.spans.sync(g)
	q.check(aid.can_reach(ally,p),"the same repeated bay permits rescue")
	s.imprints.walks.clear()
	d.spans.sync(g)
	q.check(aid.can_reach(ally,p) and g.director.can_pursue(ally) and g.monsters.select_target(guard)==ally and combat.counter_target(ally,guard),"ordinary contact resumes at the same public coordinates")
	s.mimic_active=false
	g._tick_players(1.)
	q.check(is_equal_approx(ally.exposure,18.1) and g.sound.music_selection().track=="tense" and g.sound.ambient_threat(ally)==guard.pos,"public guard stops decay and restores tension on the same relay")
	s.monsters=[]; s.mimic_active=true
	q.check(g.sound.music_selection().track=="tense" and g.sound.ambient_threat(ally)==s.mimic,"the gaze alone can drive the public mix")
	ally.position=prior; ally.target_yaw=0.; p.position=home
	s.remaining=remaining; s.mimic=mimic; s.mimic_active=false
	Passage.enter(s,ally,Passage.RETURN)
	d.spans.sync(g)

func correspondence():
	var relay=g.world.imprint.copies
	var done=s.get("facility_done",{}).duplicate(true)
	s.facility_done={"facility_office":true}
	q.face_at(Vector3(27.19,0,-14.411),g.world.targets.facility_office.position)
	relay.tick(g)
	s.elapsed+=3.6
	relay.present(g,s.imprints)
	var pass1=relay.paper.get_shader_parameter("paper_metres")
	q.check(relay.feed.visible and pass1>2. and pass1<relay.metres and not s.imprints.has("payee"),"phone feeds a partial strip, not the clerk's identity")
	s.imprints["notices"]={"monthly":s.elapsed}
	var directory=Index.new()
	directory.collect(q.c)
	q.check(directory.counterpart("fact:measure:print:monthly").is_empty() and not directory.rows["fact:measure:personnel"].entry.text.contains("赵建新"),"the phone directory alone does not identify the signatory")
	var start=relay.feed.to_global(relay.ROLL.front())
	var page=relay.feed.to_global(relay.END)
	q.check(start.distance_to(g.world.layout.mount("tractor"))<.42 and page.distance_to(g.world.layout.floors[0].get_node("Details/office_platen").global_position)<.18,"the continuous strip bridges the B1 tractor and typewriter")
	s.elapsed+=27.
	relay.tick(g); relay.present(g,s.imprints)
	q.check(not relay.badge.visible and not s.imprints.has("payee"),"finishing the form alone cannot issue the card")
	q.face_at(Vector3(24.9,0,-11.82),page)
	relay.tick(g); relay.present(g,s.imprints)
	q.check(relay.paper.get_shader_parameter("paper_metres")>=relay.metres and not relay.badge.visible and s.imprints.has("payee"),"read the name only at the other end of the paper")
	var dossier=Index.new()
	dossier.collect(q.c)
	q.check(dossier.counterpart("fact:measure:print:monthly")=="fact:measure:personnel" and dossier.counterpart("fact:measure:personnel")=="fact:measure:print:monthly","the full personnel file identifies the signatures on the inspection sheet")
	s.elapsed+=1.8
	relay.present(g,s.imprints)
	q.check(relay.badge.visible and relay.badge.scale.y>.99,"the typewriter triggers the punch clock")
	s.imprints={}; relay.present(g,s.imprints)
	s.facility_done=done
	q.check(not relay.feed.visible,"stock returns to the line printer")

func evening_edition():
	var room=g.world.imprint.staff
	var seat=Vector3(20.038,.0,-4.71)
	q.face_at(seat,room.CRT)
	room.tick(g)
	if not q.check(s.imprints.has("edition"),"see the reader on the actual tube"): return
	s.elapsed+=3.6
	room.tick(g); room.present(g,s.imprints)
	q.check(not s.imprints.has("headline") and room.cushion.scale.y<.7,"wait for the same paper in the room")
	q.face_at(seat,room.PAGE)
	room.tick(g)
	s.elapsed+=4.
	room.tick(g); room.present(g,s.imprints)
	q.check(s.imprints.has("headline") and not room.voucher.visible and room.paper.global_position.distance_to(room.PAGE)<.13,"a reader can study the diagram without a timeout")
	q.face_at(seat,room.CRT)
	room.tick(g); s.elapsed+=.7; room.tick(g)
	s.elapsed+=1.54; room.present(g,s.imprints)
	q.check(room.voucher.visible and is_equal_approx(room.cushion.scale.y,1.) and File.transcript(s,1).has("measure:meal"),"one stamped meal, one uncollected")
	s.imprints={}; room.present(g,s.imprints)
	q.check(not room.voucher.visible and room.paper.position.is_equal_approx(room.FOLDED),"turn over the lounge")

func miniature():
	var vault=g.world.imprint.filing
	var at=Vector3(-37.526,0,-12.334)
	var third=vault.cases[2]
	q.face_at(at,third.blind.global_position-Vector3.UP*.2)
	vault.tick(g)
	if not q.check(s.imprints.get("call_slip",{}).get("index",-1)==2,"read through the front of the correct carriage"): return
	s.elapsed+=3.7
	vault.tick(g); vault.present(g,s.imprints)
	q.check(vault.model.visible and third.blind.scale.y<.075 and vault.cases.all(func(unit):return unit.ink==3),"miniature room inside a bank of number fours")
	q.check(vault.model.global_position.distance_to(third.body.to_global(vault.WINDOW))<.01,"recessed room follows cupboard space")
	s.elapsed+=4.
	vault.tick(g)
	q.check(not s.imprints.call_slip.has("sealed"),"do not close the shutter on a witness")
	q.face_at(at,at+Vector3.RIGHT+Vector3.UP*1.64)
	vault.tick(g); s.elapsed+=.7
	vault.tick(g); s.elapsed+=.95
	vault.present(g,s.imprints)
	q.check(not vault.model.visible and third.ink==15 and vault.cases[0].ink==0,"file the witness, not the other five boxes")
	s.imprints={}; vault.present(g,s.imprints)
	q.check(third.ink==2 and is_equal_approx(third.blind.scale.y,1.),"restore the actual numbers at shift change")

func pressure_check():
	var pumps=g.world.imprint.pressure
	var left=s.get("facility_done",{}).duplicate(true)
	s.facility_done={}
	q.face_at(Vector3(22.49,-8.4,-10.),g.world.targets.facility_inlet.position)
	pumps.tick(g)
	q.check(not s.imprints.has("inversion"),"no rain before the check valve closes")
	s.facility_done.facility_inlet=true
	pumps.tick(g)
	s.elapsed+=5.79
	pumps.present(g,s.imprints)
	q.check(pumps.patch.visible and pumps.roof.get_shader_parameter("tide")>.99 and pumps.fall.get_shader_parameter("flow")>.99,"floor rises into the wrong ceiling reflection")
	s.facility_done.facility_outlet=true
	pumps.tick(g)
	s.elapsed+=2.16
	pumps.present(g,s.imprints)
	q.check(pumps.fall.get_shader_parameter("flow")<.01 and pumps.ground.get_shader_parameter("tide")>.31,"vent cuts spray before the floor dries")
	s.elapsed+=3.
	pumps.present(g,s.imprints)
	q.check(not pumps.patch.visible and s.imprints.has("discharge"),"vent removes the whole pool")
	s.imprints={}; s.facility_done=left

func bed_check():
	var ward=g.world.imprint.clinical
	var visit=Vector3(28.5,-4.2,-14.251)
	q.face_at(visit,ward.BEDS[0]+Vector3.UP*1.094)
	ward.tick(g)
	if not q.check(s.imprints.get("first_bed",-1)==0,"ward first seen through the actual doorway"): return
	s.elapsed+=3.1
	ward.present(g,s.imprints)
	q.check(ward.rooms.all(func(bay): return bay.drape.scale.x>3.2),"both isolation curtains drawn")
	s.elapsed+=5.3
	ward.tick(g); ward.present(g,s.imprints)
	q.check(s.imprints.has("bed_seen") and ward.rooms[0].sheet.get_shader_parameter("weight")>.95 and not ward.rooms[1].admitted,"wake one sheet only")
	s.elapsed+=20.
	ward.tick(g)
	q.check(not s.imprints.has("bed_shift"),"time alone cannot move the occupant")
	q.face_at(visit,visit+Vector3.LEFT*2.+Vector3.UP*1.6)
	ward.tick(g)
	s.elapsed+=.81
	ward.tick(g)
	s.elapsed+=2.
	q.face_at(Vector3(28.5,-4.2,-8.251),ward.BEDS[1]+Vector3.UP*1.094)
	ward.tick(g); ward.present(g,s.imprints)
	q.check(s.imprints.has("bed_return") and ward.rooms[0].sheet.get_shader_parameter("weight")<.05 and ward.rooms[1].trace.get_shader_parameter("contact")>.9,"the trace crosses the dividing wall")
	q.check(ward.rooms.all(func(bay): return bay.admitted) and File.transcript(s,1).has("measure:admission"),"two matching carbon cards remain")
	s.imprints={}
	ward.present(g,s.imprints)
	q.check(ward.rooms.all(func(bay): return not bay.admitted and bay.drape.scale.x<.48),"clear both shifts at reset")

func rail_turn(well: Dictionary,height: float,label: String):
	# Follow the rail ends rather than the middle of the landing. At 54 cm
	# the 27 cm capsule clears the 20 cm returns, not the old 46 cm hook.
	for mid in [true,false]:
		var v=L.MID if mid else L.EDGE
		var y=height-L.HALF if mid else height
		var rim=L.corner(well,0.,y,v)
		var turn=L.corner(well,0.,y,v+(-.54 if mid else .54))
		var side=Vector3.RIGHT*1.484
		var where=label+(" half" if mid else " storey")
		q.check(q.sweep(turn-side,turn+side) and q.sweep(turn+side,turn-side),"clear rail ends both ways "+where)
		# A capsule pressed into the centre must meet the same front face,
		# not drop into a pocket between the two guards.
		q.check(not q.sweep(turn,turn.move_toward(rim,.13)),"flush divider "+where)

func survey(well: Dictionary):
	# Each pitch ends on the *same* apron as the next one, even where A
	# and W occupy an identical footprint two storeys in succession.
	for deck in range(well.first,well.last):
		var height=L.datum(deck)
		var label="%s B%d → B%d"%[L.LETTERS[well.tag],deck,deck+1]
		rail_turn(well,height,label)
		var top=L.corner(well,1.484,height,7.498)
		var toe=L.corner(well,-1.484,height-L.RISE,7.498)
		var misses=[]
		for leg in 2:
			for i in range(L.TREADS+1):
				var u=i/float(L.TREADS)
				var x=1.484 if leg==0 else -1.484
				var z=L.EDGE-u*L.RUN if leg==0 else L.MID+u*L.RUN
				var at=L.corner(well,x,height-L.HALF*(leg+u),z)
				var sample=at+Vector3.UP*.075
				if not q.on_floor(at) or not q.free_at(sample) or not L.seated(at).is_equal_approx(at): misses.append(at)
				elif well.tag!=5 and (not q.walkable(sample) or L.point(L.cell(at)).distance_to(at)>.42): misses.append(at)
		var turn=L.corner(well,0.,height-L.HALF,1.48)
		for at in [top,toe,turn]:
			if not q.on_floor(at) or not q.free_at(at+Vector3.UP*.063): misses.append(at)
		q.check(misses.is_empty(),"landings, actual pitches and headroom "+label+" / "+str(misses))
		q.check(not g.clear_line(top+Vector3.UP,toe+Vector3.UP),"no vertical shortcut "+label)
		var across=Vector3.RIGHT*1.484
		q.check(not p.test_move(Transform3D(Basis.IDENTITY,turn-across+Vector3.UP*.05),across*2.),"round the divider "+label)

# The PUBLIC floor at a printed wall can be a different room or absent.
# Probe the capsule and the floor with the actor's real walk mask.
func supported(at: Vector3) -> bool:
	var id=Passage.lane(s,p)
	if id<0: return q.on_floor(at) and q.free_at(at+Vector3.UP*.075)
	var mask=Passage.mask(id)
	if p.collision_mask!=mask: return false
	var ray=PhysicsRayQueryParameters3D.create(at+Vector3.UP*.22,at-Vector3.UP*.16,mask)
	var hit=g.get_world_3d().direct_space_state.intersect_ray(ray)
	var prior=q.collision.collision_mask
	q.collision.collision_mask=mask
	var clear=q.free_at(at+Vector3.UP*.075)
	q.collision.collision_mask=prior
	return clear and not hit.is_empty() and absf(hit.position.y-at.y)<.036 and hit.normal.y>.65

func foot(at: Vector3) -> Vector3:
	var id=Passage.lane(s,p)
	if id<0: return L.seated(at)
	at.y=Passage.level(id,at)
	return at

func clip(tag: String,point: Vector3,front: Vector3,corner: Vector2):
	var key="measure:print:"+tag
	var floor_at=foot(point-Vector3.UP*1.64+front.normalized()*1.08)
	q.check(supported(floor_at),"readable standing place "+tag)
	s.elapsed+=.68
	var was_blocked=p.focus_blocked
	p.focus_blocked=false
	q.face_at(floor_at,floor_at+Vector3.UP*1.64+front)
	d.notices.observe(g); s.elapsed+=.5; d.notices.observe(g)
	q.check(not File.transcript(s,1).has(key),"no text or plate by mere proximity "+tag)
	q.face_at(floor_at,point)
	d.notices.observe(g); s.elapsed+=.19
	p.focus_blocked=true
	d.notices.observe(g); s.elapsed+=.5
	p.focus_blocked=false
	d.notices.observe(g)
	q.check(not File.transcript(s,1).has(key),"reading must be uninterrupted "+tag)
	s.elapsed+=.42; d.notices.observe(g)
	var copy=s.duplicate(true)
	Resume.resume(copy)
	var page=File.transcript(copy,1).get(key,{})
	if q.check(page.get("cutting","")==tag and d.reading(s,p).size()==3,"filed only the witnessed rule, retained after resume "+tag):
		var leaf=preload("res://scripts/campaign/record_media.gd").cutting(tag)
		q.check(leaf is AtlasTexture and leaf.region==Rect2(corner,Vector2.ONE*(1246 if tag=="ring" else 621)) and leaf.atlas.get_size()==Vector2(1254,1254),"same crop as the physical print "+tag)
		var index=Index.new()
		index.collect(q.c)
		var observation="fact:measure:"+tag
		q.check(index.counterpart("fact:"+key)==observation and index.counterpart(observation)=="fact:"+key,"desk can pair the sheet with the observation "+tag)
	p.focus_blocked=was_blocked

func floor_in_section(at: Vector3,id: int):
	q.check(Passage.lane(s,p)==id and supported(at),"actual support and clearance on extension "+str([id,at]))

func check_surge(sheet,data: Array):
	var bed=data[Mesh.ARRAY_VERTEX]
	var lift=data[Mesh.ARRAY_TEX_UV2]
	var profile=data[Mesh.ARRAY_COLOR]
	var cols=Course.COLUMNS
	var mid=cols>>1
	var joined=true
	var prior=Vector3.ZERO
	for start in range(0,bed.size(),cols):
		var i=start+mid
		var top=bed[i]+Vector3(0.,lift[i].y,lift[i].x)
		if start and (top.distance_to(prior)<.001 or top.y>prior.y+.001): joined=false
		if profile[i].a<.99 or profile[start].a>.001 or profile[start+cols-1].a>.001: joined=false
		prior=top
	var material=sheet.material_override
	var pool=material.get_shader_parameter("channel_m")
	var rise=material.get_shader_parameter("bore_m")
	q.check(joined and bed[0].distance_to(bed[cols-1])>2.,"flood spans the rails, banks stay grounded and the deep lip unfolds")
	q.check(pool>Course.RISE and pool+rise>3.5*Course.RISE and sheet.extra_cull_margin>=pool+rise,"deep channel and rolling head have vertical clearance")

func check_runoff(flow,id: int):
	var here=d.spans.pieces[Vector2i(id,0)]
	var below=d.spans.pieces[Vector2i(id,1)]
	var sheet=here.get_node("Runoff")
	q.check(d.spans.drift==null and sheet.is_visible_in_tree() and sheet.layers==Passage.view(id) and sheet.material_override==flow.skin,"only the connected flood on the active stair, no airborne spray")
	var data=sheet.mesh.surface_get_arrays(0)
	var points=data[Mesh.ARRAY_VERTEX]
	var path=data[Mesh.ARRAY_TEX_UV]
	var across=Course.COLUMNS
	var seam=true
	for j in across:
		var end=points.size()-across+j
		if (here.position+points[end]).distance_to(below.position+points[j])>.001 or absf(path[end].y-flow.length_m)>.001: seam=false
	q.check(seam,"both banks meet the next landing in position and in flow phase")
	# Sample the actual centreline, not a line on the capsule ramp.
	var flights=2
	var steps={}
	var risers={}
	var continuous=true
	for j in range(across>>1,points.size(),across):
		var at=points[j]
		if j>=across and (at.y>points[j-across].y+.001 or at.distance_to(points[j-across])>.19 or path[j].y<=path[j-across].y): continuous=false
		for n in flights:
			var origin=L.corner(L.WELLS[id],1.484 if n==0 else -1.484,-L.HALF*n,L.EDGE if n==0 else L.MID)
			if absf(at.x-origin.x)>.002: continue
			var x=(at.z-origin.z)*(-1. if n==0 else 1.)
			var h=(origin.y-at.y)/.175
			var step=floori(h)
			if step>=0 and step<12 and absf(h-step-.5)<.002 and absf(x-(step+.5)*.29)<.04: steps[Vector2i(n,step)]=true
			var lip=roundi(h)
			if lip>0 and lip<12 and absf(h-lip)<.03 and absf(x-lip*.29-.018)<.002: risers[Vector2i(n,lip)]=true
	q.check(continuous and steps.size()==12*flights and risers.size()==11*flights,"water touches every tread and riser and follows the apron")
	check_surge(sheet,data)
	var front=flow.skin.get_shader_parameter("front_m")
	var before=flow.skin.get_shader_parameter("advance_m")
	s.elapsed+=.21
	d.folds.display(g,d)
	q.check(flow.skin.get_shader_parameter("front_m")<front,"first flood front travels uphill")
	q.check(flow.skin.get_shader_parameter("advance_m")>before and flow.skin.get_shader_parameter("volume")>.99,"sample offset moves crests toward smaller, higher stations")

func split_risers():
	# A shared save can contain two trapped players and a bystander.
	var prior={"imprints":{"water":{"leg":1,"high":0,"empty":2,"stage":1,"at":2.,"count":1,"stilled":4.}}}
	var owners={"first":{"walk":1},"second":{"walk":1},"outside":{"walk":-1}}
	Address.split_water(prior,owners)
	owners.first.riser.stage=0
	q.check(owners.second.riser.stage==1 and not owners.outside.has("riser") and not prior.imprints.has("water"),"old trapped players retain separate strokes; a bystander still owes a descent")
	g.roster[975]={"name":"双梯验收","role":3,"skin":p.skin}
	g._spawn_player(975)
	var ally=g.players[975]
	s.imprints={}
	p.position=L.seated(L.corner(L.WELLS[Passage.MAIN],1.484,0.,4.91))
	ally.position=L.seated(L.corner(L.WELLS[Passage.WEST],1.484,-L.RISE,4.91))
	p.velocity=Vector3.FORWARD; ally.velocity=p.velocity
	d.folds.tick(g)
	q.check(Passage.lane(s,p)==Passage.MAIN and Passage.lane(s,ally)==Passage.WEST,"simultaneous A / W descents on different storeys")
	Passage.leave(s,975)
	q.check(Passage.water(s.imprints,975).is_empty() and Passage.lane(s,p)==Passage.MAIN,"a recycled peer ID has no first descent")
	g.players.erase(975); g.roster.erase(975); ally.free()
	s.imprints={}

func continuations():
	split_risers()
	for run in [Vector2i(Passage.MAIN,1),Vector2i(Passage.WEST,1),Vector2i(Passage.MAIN,2),Vector2i(Passage.WEST,2)]:
		var id=run.x
		var well=L.WELLS[id]
		var at=L.seated(L.corner(well,1.484,0.,4.91))+Vector3.UP*.06
		var shift=Vector3.UP*L.datum(run.y)
		var way=Vector3.FORWARD
		s.imprints={"until":s.elapsed+30.}; s.elapsed+=5.
		q.face_at(at+shift,at+shift+way+Vector3.UP*1.64)
		p.grounded=true; p.velocity=-way
		d.folds.tick(g)
		q.check(Passage.water(s.imprints,p.peer_id).is_empty(),"ascent does not spend the first descent")
		var initial=p.position_revision
		var look=p.yaw
		p.velocity=way
		d.folds.tick(g); d.spans.sync(g)
		if not q.check(Passage.lane(s,p)==id and d.isolated(g),"first descent during another cue: %s from B%d"%[L.LETTERS[id],run.y]): return
		var w=Passage.water(s.imprints,p.peer_id)
		var revision=initial+int(run.y==2)
		s.elapsed+=.52; d.folds.tick(g)
		q.check(w.upper==run.y and p.position.is_equal_approx(at) and p.velocity==way and is_equal_approx(p.yaw,look),"enter on the matching tread with the same gait")
		q.check(p.position_revision==revision and s.imprints.has("seams")==(run.y==2),"only the stacked entrance changes datum")
		for n in [1,4,31,-1,-14,0]:
			var landing=L.corner(well,0.,-L.RISE*n,7.527)
			q.face_at(landing,landing+way)
			d.folds.tick(g); d.spans.sync(g)
			await q.physics_frame
			floor_in_section(landing,id)
			if n==0: rail_turn(well,landing.y,"cycle "+L.LETTERS[id])
			d.folds.tick(g)
			q.check(p.position==landing and p.position_revision==revision and d.isolated(g),"additional landing in either direction "+str(n))
		q.check(w.has("folded") and w.count==6,"one count per distinct landing")
		q.face_at(at,at+way)
		d.spans.sync(g)
		var invalid=3-w.high-w.empty
		s.elapsed+=173.
		p.velocity=Vector3.ZERO; d.folds.tick(g)
		q.check(d.isolated(g) and w.stage==0,"no timeout or lap count clears the landing")
		var flow=d.folds.flows[id]
		var bank=d.folds.manifold.banks[id]
		d.folds.display(g,d)
		check_runoff(flow,id)
		q.check(bank.valves[w.high].fish[0].visible and not bank.valves[w.empty].gauge.visible,"two distinct cues at eye height")
		clip("valve",bank.sheet.transform*Vector3(0,2.229,.064),bank.sheet.basis.z,Vector2(3,3))
		turn_cock(id,invalid)
		q.check(w.has("recoil") and w.stage==0,"misreading springs back")
		turn_cock(id,w.high)
		turn_cock(id,invalid)
		q.check(w.stage==0 and not w.has("stilled") and d.isolated(g),"a wrong second handwheel restarts the flood")
		turn_cock(id,w.high)
		d.folds.display(g,d)
		var held=flow.skin.get_shader_parameter("advance_m")
		s.elapsed+=.52
		d.folds.display(g,d)
		q.check(is_equal_approx(held,flow.skin.get_shader_parameter("advance_m")) and flow.skin.get_shader_parameter("turbulence")<.01,"valve stops uphill travel on the steps")
		q.check(flow.skin.get_shader_parameter("bore_m")==.0 and flow.skin.get_shader_parameter("channel_m")>Course.RISE,"shutoff flattens the wave without draining the stair")
		var disk=s.duplicate(true)
		Resume.resume(disk)
		q.check(not disk.imprints.has("risers") and not disk.imprints.has("walks") and not disk.imprints.has("seams"),"never restore peer IDs from the world snapshot")
		resume_walk(disk,id)
		var stroke=w.touch
		w=Passage.water(s.imprints,p.peer_id)
		q.check(w.stage==1 and w.stilled==stroke and w.upper==run.y and not w.has("restored"),"private first stroke and return floor survive resume")
		turn_cock(id,w.empty)
		var original=p.position+shift
		s.elapsed+=.69
		d.folds.display(g,d)
		q.check(flow.skin.get_shader_parameter("advance_m")<held and flow.skin.get_shader_parameter("volume")<.8,"restored stair drains downhill")
		s.elapsed+=.81
		d.spans.release(g); d.spans.sync(g)
		q.check(w.has("restored") and not d.caught(s,p) and p.position.is_equal_approx(original) and supported(original),"manual release on the original public landing")
		var solved=JSON.parse_string(JSON.stringify(q.c.facility_story.player_record(p)))
		q.check(preload("res://scripts/campaign/facility_record.gd").valid_riser(solved.riser,-1),"completed valve is readable after JSON storage")
		Passage.leave(s,p.peer_id)
		Passage.restore_water(s,p.peer_id,solved)
		for stair in [Passage.MAIN,Passage.WEST]:
			for floor_no in [1,2]:
				var start=at+Vector3(L.WELLS[stair].x-well.x,L.datum(floor_no),0.)
				s.elapsed+=5.; q.face_at(start,start+way)
				p.velocity=way; d.folds.tick(g)
				q.check(p.position==start and Passage.lane(s,p)<0 and p.collision_mask==9,"one solution clears both wells on both floors")
		d.folds.display(g,d)
		q.check(not flow.surveyed.visible and flow.skin.get_shader_parameter("volume")==.0 and bank.valves.all(func(v):return v.gauge.visible and not v.fish[0].visible),"water recedes and the empty glass refills")
	for i in [2,3]:
		s.imprints={}; s.elapsed+=6.
		var at=L.corner(L.WELLS[i],1.484 if i==2 else -1.484,-6.3,2.172)
		q.face_at(at,at+(at-Folds.SILL).normalized()+Vector3.UP*1.64)
		d.folds.tick(g)
		q.check(not s.imprints.has("ahead"),"no borrowed face until the witness looks through C / D")
		q.face_at(at,Folds.SILL)
		d.folds.tick(g)
		q.check(s.imprints.get("other",-1)==5-i and s.imprints.get("owner","")==p.avatar.appearance and s.imprints.get("ascending")== (i==2),"the other staircase leads the witness")
		s.elapsed+=1.57; d.folds.display(g,d)
		if DisplayServer.get_name()!="headless":
			var twin=d.folds.twin
			q.check(is_instance_valid(twin) and twin.visible and twin.appearance==p.avatar.appearance and Folds.leg(twin.position)==5-i and twin.basis.z.dot(twin.position.direction_to(at))>.8,"the opposite landing faces this witness")
	s.elapsed+=6.
	var eyes=g.world.layout.mount("eyes")
	q.face_at(eyes,eyes+Vector3(0,1.52,1.442))
	p.velocity=Vector3.RIGHT; d.records.tick(g)
	q.check(s.imprints.has("train"),"travelling admission windows")
	s.elapsed+=1.57; d.records.display(g)
	var x=d.records.offices[2].global_position.x
	s.elapsed+=3.43; d.records.display(g)
	q.check(d.records.cars.visible and d.records.roll.scale.y<.04 and d.records.offices[2].global_position.x<x-3.,"chairs move, clerestory holds still")
	s.elapsed+=8.; p.velocity=Vector3.ZERO
	s.imprints={}; d.records.display(g)

# Exercise the actual owner-row and world-snapshot restore paths. A new
# peer never inherits another reader's steps, but the same token can resume.
func resume_walk(disk: Dictionary,id: int):
	var story=q.c.facility_story
	var current=p.position
	var owner=story.player_record(p)
	var saved=q.c.model.data.get("facility_players")
	q.c.model.data["facility_players"]={"qa_section":owner}
	g.state=disk; s=disk
	var restored=story.restore_member(p.peer_id,"qa_section")
	if saved==null: q.c.model.data.erase("facility_players")
	else: q.c.model.data.facility_players=saved
	d.spans.sync(g)
	q.check(restored and owner.get("walk",-1)==id and Passage.lane(s,p)==id and d.caught(s,p) and p.position.distance_to(current)<.01,"same owner resumes on actual walk "+str(id))

func turn_cock(id: int,index: int):
	var tap=d.folds.manifold
	var key=tap.banks[id].valves[index].key
	var target=g.world.targets[key]
	var at=foot(target.position+target.front*1.012)
	q.face_at(at,target.position)
	p.station_latched=false; p.hold_progress=0.
	s.elapsed+=.87
	q.check(supported(at) and g._near(p,key) and p.aim_target()==key,"handwheel ray "+key)
	d.hold(g,p,key,tap.HOLD-.11)
	q.check(not p.station_latched,"do not turn partially "+key)
	d.hold(g,p,key,.14)
	q.check(p.station_latched,"handwheel stroke "+key)
	p.station_latched=false

func return_dossier():
	var point=p.position
	var lane=Passage.lane(s,p)
	var expected=L.public_pin(point) if L.private_floor(point) else Car.safe_landing(point)
	if lane==Passage.RETURN: expected=Vector3(-19.519,0.,.518)
	elif lane in [Passage.PRINT,Passage.STAFF]: expected=Vector3(-27.,-8.4,-17.5)
	elif lane in [Passage.MAIN,Passage.WEST]: expected=L.corner(L.WELLS[lane],0.,-L.HALF,1.531)+Passage.offset(Passage.water(s.imprints,p.peer_id))
	var shift=s.duplicate(true)
	shift.case_carrier=p.peer_id; shift.case_ground=false
	g.state=shift
	g.director.drop_case(p)
	q.check(not shift.case_carrier and shift.case_ground and shift.case_pos.is_equal_approx(expected) and not L.private_floor(expected),"a disconnected carrier leaves one bag at a permanent reader")
	q.check(q.on_floor(expected) and q.free_at(expected+Vector3.UP*.052) and g.world.targets.dossier.position.is_equal_approx(expected+Vector3.UP*.48),"recovery stop, aim and floor "+str(expected))
	var orphan={"case_carrier":376,"case_pos":point,"case_ground":false}
	var data=q.c.model.data
	var old=data.get("facility_peers")
	var people=data.get("facility_players")
	data["facility_peers"]={"376":"missing"}
	data["facility_players"]={"missing":g.campaign.facility_story.player_record(p)}
	g.campaign.facility_story.remap_peers(orphan,{1:1})
	if old==null: data.erase("facility_peers")
	else: data.facility_peers=old
	if people==null: data.erase("facility_players")
	else: data.facility_players=people
	q.check(orphan.case_ground and not orphan.case_carrier and orphan.case_pos.is_equal_approx(expected),"offline handover after peer remap")
	g.state=s
	g.director.update_case_target()

func leave_effects() -> Dictionary:
	return_dossier()
	var at=p.position
	s["ground_serial"]=int(s.get("ground_serial",0))+3
	s["ground"]={
		"1":{"item":"powerbank","region":"facility","at":[at.x,at.y,at.z],"owner":"a".repeat(64),"charge":1,"yaw":.89},
		"2":{"item":"tapes","region":"facility","at":[at.x,at.y,at.z+.47],"tape":"tape_0","yaw":1.9},
		"3":{"item":"battery","region":"facility","at":[-3.,.014,8.]}}
	var lane=Passage.lane(s,p)
	if lane>=0:
		for id in ["1","2"]: s.ground[id]["walk"]=lane
	g.ground.sync()
	var prop=g.ground.visuals["1"]
	return {"serial":s.ground_serial,"model":prop,"offset":prop.global_position-at}

func returned(stub: Dictionary,tag: String):
	var rows=s.ground
	var one=Ground.position(rows["1"])
	var two=Ground.position(rows["2"])
	q.check(s.imprints[tag].get("returned",0)==2 and s.ground_serial==stub.serial+1 and rows.size()==3 and Ground.valid(s),"one transfer, no duplicate stock "+tag)
	q.check(rows["1"].charge==1 and rows["1"].owner=="a".repeat(64) and rows["1"].yaw==.89 and rows["2"].tape=="tape_0" and rows["3"].at==[-3.,.014,8.],"unchanged charge, owner, evidence and other rooms")
	for at in [one,two]:
		var survived=at.distance_to(L.LIP)<3. and L.unlisted(at)
		if tag=="refund": survived=Refund.phase(at)>0. and Refund.phase(at)<1.
		if tag=="ring": survived=at.distance_to(L.public_pin(Exchange.centre(1)))<4. and not L.private_floor(at)
		if tag=="negative": survived=Contact.in_lane(at)
		q.check(survived and q.on_floor(at) and q.free_at(at+Vector3.UP*.035),"belongings within reach "+str(at))
	q.check(not rows["1"].has("walk") and not rows["2"].has("walk"),"old walk ownership has cleared "+tag)
	g.ground.sync()
	q.check(one.distance_to(two)>.58 and g.ground.visuals["1"]==stub.model and stub.model.global_position.distance_to(one+stub.offset)<.001,"client model follows the same ledger key")
	var disk=s.duplicate(true)
	Resume.resume(disk)
	g.state=disk
	if tag=="refund": d.refund.tick(g)
	elif tag=="ring": d.exchange.circuit.tick(g)
	elif tag=="negative": d.tick(g)
	else: d.sounding.tick(g)
	q.check(disk.ground_serial==stub.serial+1 and disk.ground==rows,"resume does not send stock twice")
	g.state=s

func freight():
	if not q.check(d.cars.size()==1,"one F1 car, not independent two-stop shuttles"): return
	var machine=d.cars[0]
	if not s.has("shafts"): d.tick(g)
	var base=Car.BASE
	p.velocity=Vector3.ZERO; p.grounded=true
	# Summon the empty car from B2. The same exterior contact must be
	# reachable at all three stops, including the one with no parked car.
	for i in 3: cover(Car.CALL+str(i+1))
	cover(Car.CALL+"2")
	p.station_latched=false; p.hold_progress=0.
	d.hold(g,p,Car.CALL+"2",Car.HOLD+.01)
	if not q.check(s.shafts[0].calls==[1] and p.station_latched,"F1 hall call B2"): return
	p.station_latched=false
	machine.tick(g); s.elapsed+=.71; machine.tick(g)
	var empty=s.shafts[0]
	q.check(empty.depart>=0. and empty.riders.is_empty(),"a caller is not a passenger")
	s.elapsed+=Car.arrival(empty)+Car.OPEN+.11
	machine.tick(g)
	await q.physics_frame
	q.check(s.shafts[0].dock==1 and machine.cabin.position.y< -4.1,"empty car arrives on B2")
	var point=g.world.layout.mount("monthly")+Vector3.DOWN*L.RISE
	q.face_at(L.seated(point+Vector3.BACK*1.19),point)
	d.notices.observe(g); s.elapsed+=.45; d.notices.observe(g)
	q.check(File.transcript(s,1).get("measure:print:monthly",{}).get("cutting")=="monthly","the monthly inspection follows the actual cabin")
	for goal in [2,0,1,0]:
		var car=s.shafts[0]
		var side=car.dock
		var key=Car.STOP+str(goal+1)
		s.elapsed+=3.9
		cover(key)
		p.station_latched=false; p.hold_progress=0.
		d.hold(g,p,key,Car.HOLD-.05)
		q.check(car.calls.is_empty(),"no short tap on selector "+key)
		d.hold(g,p,key,.06)
		if not q.check(car.calls==[goal] and p.station_latched,"selector on this moving deck "+key): return
		p.station_latched=false
		var sill=base+Vector3(0,L.datum(side+1)+.016,2.272)
		q.face_at(sill,base)
		machine.tick(g); s.elapsed+=1.01; machine.tick(g)
		q.check(car.ready<0. and car.depart<0. and car.calls==[goal],"obstructed sill delays departure without losing the destination")
		var at=base+Vector3(.31,L.datum(side+1)+.016,-.37)
		q.face_at(at,at+Vector3.UP*1.64+Vector3.FORWARD)
		machine.tick(g); s.elapsed+=.73; machine.tick(g)
		if not q.check(Car.aboard(s,p.peer_id) and car.goal==goal,"clear sill admits rider"): return
		if side==2:
			s.elapsed=car.depart+.72; machine.tick(g)
			q.check(machine.indicated==3 and car.has("below") and is_equal_approx(machine.cabin.position.y,L.datum(3)),"first trip back from B3 flashes B4 without travelling below B3")
		s.elapsed=car.depart+lerpf(Car.CLOSE,Car.arrival(car),.5)
		machine.tick(g); Car.ride(p)
		var height=lerpf(L.datum(side+1),L.datum(goal+1),.5)
		q.check(absf(p.position.y-height)<.035 and absf(p.position.y-machine.cabin.position.y)<.035 and absf(p.position.x-at.x)<.01 and absf(p.position.z-at.z)<.01,"manifest follows car between B%d and B%d"%[side+1,goal+1])
		return_dossier()
		var record=q.c.facility_story.player_record(p)
		var disk=s.duplicate(true)
		Resume.resume(disk)
		var stop=Address.retained(record,p.position)
		q.check(not disk.has("shafts") and not L.in_freight(stop) and q.on_floor(stop) and q.free_at(stop+Vector3.UP*.061),"resume off the moving shaft")
		s.elapsed=car.depart+Car.arrival(car)+Car.OPEN+.03
		machine.tick(g); machine.display(g)
		await q.physics_frame; await q.physics_frame
		q.check(not Car.aboard(s,p.peer_id) and s.shafts[0].dock==goal and q.on_floor(p.position) and machine.indicated==goal,"unload onto actual B%d deck"%(goal+1))
		var from=base+Vector3(0,L.datum(goal+1)+.055,1.3)
		q.check(not p.test_move(Transform3D(Basis.IDENTITY,from),Vector3.BACK*2.74),"both gates clear on arrival B"+str(goal+1))

func at_window(i: int,face: bool=true):
	var at=Refund.place(i)+Refund.MARK
	q.face_at(at,at+Vector3.UP*1.56+(Vector3.FORWARD if face else Vector3.BACK))
	p.grounded=true
	p.velocity=Vector3.ZERO
	d.refund.tick(g)
	s.elapsed+=Refund.SETTLE+.1
	d.refund.tick(g)

func wickets():
	var before=s.duplicate(true)
	s.imprints={}
	var mouth=Refund.place(1)+Vector3.BACK*3.975
	q.face_at(mouth,mouth+Vector3.LEFT+Vector3.UP*1.64)
	d.refund.tick(g)
	q.check(supported(mouth) and not d.caught(s,p),"archive remains accessible before the west turn")
	var pose=Refund.place(0)+Vector3.BACK*3.975
	q.face_at(pose,pose+Vector3.LEFT+Vector3.UP*1.64)
	p.velocity=Vector3.LEFT*2.2
	d.refund.tick(g); d.spans.sync(g)
	if not q.check(d.caught(s,p) and p.position==pose,"pass 04 travelling west, no translation"): return
	var revision=p.position_revision
	for i in [13,20,34,35,67,-1,-36,17]:
		var stage=Refund.place(i)+Vector3.BACK*3.975
		q.face_at(stage,stage+Vector3.RIGHT)
		p.velocity=Vector3.RIGHT
		s.elapsed+=4.
		d.refund.tick(g); d.spans.sync(g)
		await q.physics_frame
		floor_in_section(stage,Passage.RETURN)
		q.check(d.caught(s,p) and p.position==stage and p.position_revision==revision and not s.imprints.has("seams"),"signed window, no correction "+str(i))
	clip("refund",Refund.place(16)+Vector3(1.696,1.692,5.839),Vector3.FORWARD,Vector2(630,3))
	at_window(16,false)
	q.check(s.imprints.refund.step==0,"yellow box alone does not stamp")
	at_window(16)
	q.check(s.imprints.refund.step==1,"03 dispatch")
	at_window(15)
	q.check(s.imprints.refund.step==0 and d.caught(s,p),"out of order returns a blank strip")
	at_window(16)
	at_window(17)
	s.elapsed+=180.; d.refund.tick(g)
	q.check(d.caught(s,p) and not s.imprints.refund.has("released"),"three minutes at the second die cannot supply the missing cancellation")
	var saved=s.duplicate(true)
	Resume.resume(saved)
	q.check(saved.imprints.refund.step==2 and not saved.imprints.has("seams"),"counterfoils survive without the person or a stale position packet")
	resume_walk(saved,Passage.RETURN)
	var stub=leave_effects()
	at_window(18)
	s.elapsed+=Refund.CUT+.04
	d.refund.tick(g); d.spans.release(g); d.spans.sync(g)
	q.check(p.position.is_equal_approx(Refund.place(18)+Refund.MARK) and d.caught(s,p),"no seal through an occupied window")
	at_window(0)
	d.spans.release(g); d.spans.sync(g)
	await q.physics_frame; await q.physics_frame
	q.check(not d.caught(s,p) and Passage.lane(s,p)<0 and q.free_at(p.position) and p.position.is_equal_approx(Refund.place(0)+Refund.MARK),"release into the physical 04 bay, not the employee side")
	q.check(g.clear_line(pose+Vector3.UP,mouth+Vector3.UP) and not g.clear_line(pose+Vector3.UP,pose+Vector3(-4,1,0)),"the eastern corridor reappears with the west end wall")
	returned(stub,"refund")
	await fourth()
	g.state=before; s=before
	g.ground.sync()
	q.face_at(mouth,mouth+Vector3.LEFT+Vector3.UP*1.64)
	d.refund.tick(g)

func fourth():
	var machine=d.refund.feed
	var key=File.FOURTH
	var entry=s.imprints.refund
	s.facility_done={}; s.section_file={}
	p.station_latched=false; p.hold_progress=.0
	machine.hold(g,p,key,2.)
	q.check(machine.field.collision_layer==0 and not File.witness(s,File.SECOND),"a stamp alone cannot collect a receipt")
	s.elapsed=entry.released+machine.READY+.2
	d.refund.tick(g)
	await q.physics_frame; await q.physics_frame
	# The terminal has no map cell. Sweep the reachable floor from the
	# last stamp to the punch, not a straight ray through the glazing.
	var destination=Refund.place(0)+Vector3.BACK*2.58
	for i in 24:
		var spot=p.position.lerp(destination,i/23.)
		q.check(q.on_floor(spot) and q.free_at(spot+Vector3.UP*.064),"04 approach "+str(i))
	cover(key)
	machine.hold(g,p,key,machine.HOLD*.62)
	q.check(not entry.has("claimed") and not File.transcript(s,1).has("measure:stub"),"no receipt from a partial pull")
	q.face_at(destination,destination+Vector3.LEFT+Vector3.UP*1.64)
	machine.hold(g,p,key,machine.HOLD)
	q.check(p.hold_progress==.0 and not entry.has("claimed"),"letting the paper go resets the grip")
	cover(key)
	machine.hold(g,p,key,machine.HOLD+.02)
	if not q.check(entry.has("claimed") and machine.field.collision_layer==0,"take the physical slip once"): return
	var first=entry.claimed
	s.elapsed+=.57
	p.station_latched=false
	machine.hold(g,p,key,2.)
	d.refund.display(g)
	q.check(entry.claimed==first and machine.duplicate.visible and not machine.original.visible,"only the carbon behind the glass remains")
	var save=s.duplicate(true)
	Resume.resume(save)
	q.check(File.witness(save,File.SECOND) and not File.witness(save,File.THIRD) and save.facility_done.is_empty(),"standalone time proof saved, no forged repair")
	for job in File.THIRD:
		var branch=save.duplicate(true)
		branch.facility_done[job]=true
		q.check(File.signed(branch),"slip and depth agree: "+job)
	var file=File.transcript(save,1).get("measure:stub",{})
	var lead=str(file.get("text","")).get_slice("\n",0)
	q.check(lead.begins_with("23:17") and lead.contains("签收") and lead.contains("23:29") and lead.contains("到场"),"the two times can be read together on the first line")
	var media=preload("res://scripts/campaign/record_media.gd")
	q.check(file.get("cutting","")=="stub" and file.text.contains("23:17") and file.text.contains("23:29") and media.cutting(file.cutting).get_size()==Vector2(1536,1024),"the phone holds the original two timestamps")

func contact(flight: int,dist: float,up: bool):
	var place=L.LIP+L.INTERVAL*flight+Vector3.FORWARD*dist
	place.y=Passage.level(Passage.STAFF,place)
	q.face_at(place,place+Vector3.UP*1.64+(Vector3.BACK if up else Vector3.FORWARD))
	s.elapsed+=.16
	d.sounding.tick(g)

func switchboard():
	var before=s.duplicate(true)
	var safe=p.safe_until
	s.imprints={}; s.section_file={}; s.facility_done={}
	var board=d.exchange
	var circuit=board.circuit
	var public_room=Exchange.centre(0)
	var cellar=Exchange.centre(1)
	var extra=Exchange.centre(2)
	for i in 24:
		var sill=public_room+Vector3.FORWARD*(7.64-.132*i)
		q.check(g.world.layout.contains(Vector2(sill.x,sill.z),3) and q.on_floor(sill) and q.free_at(sill+Vector3.UP*.065),"B3 telephone doorway through to 01 "+str(i))
	for section in 3:
		for edge in 4:
			var window=Exchange.face(section,edge)
			for i in range(-10,11):
				var at=window*Vector3(.5*i,0,1.42)
				q.check(q.on_floor(at) and q.free_at(at+Vector3.UP*.049) and g.world.layout.at(at).id=="switchroom","continuous elbow "+str([section,edge,i]))
	q.face_at(public_room+Vector3.FORWARD*4.56,public_room+Vector3(0,1.64,-3.6))
	p.velocity=Vector3.BACK*1.87
	circuit.tick(g)
	if not q.check(d.caught(s,p) and s.imprints.has("ring") and p.position.is_equal_approx(cellar+Vector3.FORWARD*4.56),"the door behind window 01 is now a bank of cabinets"): return
	var record=s.imprints.ring
	var first=Exchange.face(1,0)
	clip("ring",first*Vector3(1.611,1.644,.157),first.basis.z,Vector2(4,4))
	# Pass both seams in both directions. The hidden turn is after 04;
	# the other overlap duplicates 01. Neither seam consumes a number.
	for i in 8:
		var back=i%2==1
		var offset=Vector3(-1.57,0,4.56) if back else Vector3(4.56,0,-1.57)
		var section=2 if back else 1
		var velocity=Vector3.LEFT if back else Vector3.FORWARD
		var expected=Vector3.BACK if back else Vector3.RIGHT
		var start=Exchange.centre(section)+offset
		q.face_at(start,start+velocity+Vector3.UP*1.64)
		p.velocity=velocity
		s.elapsed+=7.3
		circuit.tick(g)
		q.check(Exchange.room_index(p.position)==3-section and p.velocity.distance_to(expected)<.01 and d.caught(s,p) and q.on_floor(p.position),"fifth corner preserves along-wall velocity "+str(i))
		var pose=s.imprints.seams[p.peer_id]
		q.check(pose.rev==p.position_revision and is_equal_approx(pose.turn,Exchange.ELBOW*(1 if back else -1)),"quarter turn is in the host correction")
		p.position=cellar+Vector3(1.54,0,-4.56)
		circuit.tick(g)
		q.check(p.position.distance_to(extra+Vector3(1.54,0,-4.56))<.01 and d.caught(s,p),"same 01 marker on both sides of the overlap")
		p.position=extra+Vector3(-1.53,0,-4.56)
		circuit.tick(g)
		q.check(p.position.distance_to(cellar+Vector3(-1.53,0,-4.56))<.01 and d.caught(s,p),"reverse walk never leaves the office")
	q.check(record.lines=="____" and not File.witness(s,File.THIRD),"elapsed time, blind turns and old handovers are not a call")
	key_call(0)
	q.check(record.sent=="" and not record.has("reply"),"keyed code without reading the indicators rejected")
	p.velocity=Vector3.ZERO
	var correct=Exchange.code(s)
	for i in [3,1,2,0]:
		var bay=Exchange.face(1,i)
		var from=bay*Vector3(-.874,0,1.61)
		q.face_at(from,bay*board.INDICATOR)
		s.elapsed+=.64
		circuit.tick(g); board.display(g)
		s.elapsed+=Exchange.OBSERVE+.05
		circuit.tick(g)
		q.check(record.lines[i]==correct[i] and board.panels[1][i].lenses[int(correct[i])].visible,"legible by sight in any order 0"+str(i+1))
	if not q.check(record.lines==correct,"four different extensions"): return
	for i in 4: key_call(1-int(correct[i]))
	q.check(record.sent=="" and record.has("wrong") and not record.has("reply") and d.isolated(g),"bad reply resets the keys and keeps the number")
	s.elapsed+=1.8
	for i in 2: key_call(int(correct[i]))
	var copy=s.duplicate(true)
	Resume.resume(copy)
	q.check(copy.imprints.ring.sent==correct.left(2) and not copy.imprints.has("seams"),"only the completed pair survives disk load")
	g.state=copy; s=copy
	record=s.imprints.ring
	var gear=leave_effects()
	for i in [2,3]: key_call(int(correct[i]))
	if not q.check(record.has("reply") and d.caught(s,p),"only a complete manual reply throws the transfer"): return
	s.elapsed+=1.65
	circuit.tick(g); board.display(g)
	q.check(board.headset.position.y>1.80 and not File.transcript(s,1).has("measure:patchlog"),"headset rises before the voucher prints")
	s.elapsed+=.513
	circuit.tick(g)
	s.elapsed+=1.35
	g.world.display.choose(p.camera.global_position)
	board.display(g)
	q.check(not d.caught(s,p) and Exchange.room_index(p.position)==0 and board.call_slip.visible and q.free_at(p.position+Vector3.UP*.04),"fifth desk gives way to the first and only exit")
	returned(gear,"ring")
	q.check(record.has("closed") and File.witness(s,File.THIRD) and not File.witness(s,File.SECOND) and s.facility_done.is_empty(),"measured height without a forged inspection or receipt")
	s.imprints["refund"]={"released":2.,"claimed":3.}
	var pair=Index.new()
	pair.collect(q.c)
	q.check(pair.rows["fact:measure:patchlog"].entry.text.begins_with("23:17") and pair.rows["fact:measure:stub"].entry.text.begins_with("23:17"),"time is the shared first detail, not just the heading of one original")
	q.check(pair.counterpart("fact:measure:stub")=="fact:measure:patchlog" and pair.counterpart("fact:measure:patchlog")=="fact:measure:stub","pair both 23:17 originals")
	for edge in 4:
		p.position=Exchange.face(0,edge)*Vector3(0,0,1.41)
		circuit.tick(g)
		q.check(not d.caught(s,p) and Exchange.room_index(p.position)==0,"once a square, always a square")
	s=before; g.state=s; g.ground.sync()
	p.safe_until=safe; p.station_latched=false; p.velocity=Vector3.ZERO
	board.display(g)

func key_call(bit: int):
	var key=Exchange.KEYS[bit]
	cover(key)
	s.elapsed+=1.04
	p.station_latched=false; p.hold_progress=.0
	var row=s.imprints.ring
	var before=row.sent
	d.hold(g,p,key,.127)
	q.check(row.sent==before,"no accidental edge press "+key)
	d.hold(g,p,key,Exchange.HOLD[bit])
	var after=row.sent
	d.hold(g,p,key,1.)
	q.check(row.sent==after and p.station_latched,"one detent per physical release "+key)

func staff_walk():
	var before=s.duplicate(true)
	s.imprints={}
	p.velocity=Vector3.ZERO; p.grounded=true
	for j in range(13):
		var at=L.LIP+Vector3(0,-L.HALF,-L.RUN)*j/12.
		q.check(absf(L.seated(at).y-at.y)<.008 and supported(at),"surveyed sounding flight step %d"%j)
	contact(0,4.53,false)
	if not q.check(d.caught(s,p) and absf(Staff.phase(p.position)-4.53/L.SHAFT_SPAN)<.01,"enter on the apron without a shift"): return
	var revision=p.position_revision
	for i in [9,5,15,16,31,-1,-18,8]:
		contact(i,4.615,false)
		d.spans.sync(g)
		await q.physics_frame
		var rest=L.LIP+i*L.INTERVAL+Vector3(0.,-L.HALF,-4.615)
		floor_in_section(rest,Passage.STAFF)
		if i in [15,9,-18]:
			for j in range(13):
				floor_in_section(L.LIP+i*L.INTERVAL+Vector3(0,-L.HALF,-L.RUN)*j/12.,Passage.STAFF)
		q.check(d.caught(s,p) and p.position.distance_to(rest)<.01 and p.position_revision==revision,"both directions keep the actual pitch "+str(i))
	s.elapsed+=310.
	d.sounding.tick(g)
	q.check(d.caught(s,p) and s.imprints.sounding.deepest>6,"no timeout or fixed lap count")
	var paper=L.LIP+L.INTERVAL*8+Vector3(1.37,1.657-L.HALF,-4.852)
	clip("sounding",paper,Vector3.LEFT,Vector2(3,630))
	contact(6,4.78,true)
	for j in range(1,13): contact(7,.29*j,j!=8)
	q.check(d.caught(s,p) and s.imprints.sounding.readers[p.peer_id].steps==0,"looking away breaks a partial circuit")
	for j in range(1,6): contact(8,.29*j,true)
	var saved=s.duplicate(true)
	Resume.resume(saved)
	q.check(saved.imprints.sounding.readers.is_empty() and saved.imprints.sounding.deepest>6,"no inherited gait on resume")
	resume_walk(saved,Passage.STAFF)
	q.check(s.imprints.sounding.readers[p.peer_id].steps==5,"only the same token regains five contacts")
	revision=p.position_revision
	contact(8,.29*6,true)
	contact(8,.29*4,true)
	for j in range(7,13): contact(8,.29*j,true)
	q.check(d.caught(s,p) and not s.imprints.sounding.has("restored"),"climbing back after resume cannot finish a broken descent")
	contact(8,4.89,true)
	for j in range(1,12): contact(9,.29*j,true)
	q.check(d.caught(s,p) and s.imprints.sounding.readers[p.peer_id].steps==11,"eleven contacts are not twelve")
	var stub=leave_effects()
	contact(9,L.RUN,true)
	s.elapsed+=Staff.CUT+.07
	d.sounding.tick(g); d.spans.release(g); d.spans.sync(g)
	q.check(s.imprints.sounding.has("restored") and floori(Staff.phase(p.position))==9 and p.position_revision==revision,"twelve lights close the circuit without moving anyone")
	contact(0,3.94,false)
	s.elapsed+=1.5
	d.spans.release(g); d.spans.sync(g)
	await q.physics_frame; await q.physics_frame
	q.check(not d.caught(s,p) and Passage.lane(s,p)<0 and q.on_floor(p.position) and Staff.phase(p.position)<1. and not g.clear_line(p.position+Vector3.UP,p.position+Vector3(0,1,-3)),"solid back wall and uphill return after twelve contacts")
	returned(stub,"sounding")
	g.state=before; s=before
	g.ground.sync()
	q.face_at(L.LIP+Vector3.BACK*1.2,L.LIP)
	d.sounding.tick(g)

func cover(key: String,gap:=1.203):
	var item=g.world.targets[key]
	var spot=foot(item.position+item.front*gap)
	q.face_at(spot,item.position)
	var aimed=p.aim_target()==key and g._near(p,key,Contact.REACH)
	q.check(aimed and supported(spot),"contact face, reach and clear floor "+key)

func press_contact(key: String):
	cover(key)
	p.station_latched=false; p.hold_progress=0.
	s.elapsed+=.67
	d.contact.hold(g,p,key,Contact.HOLD+.04)
	p.station_latched=false

func projections():
	var t=Contact.THRESHOLD
	p.focus_blocked=false
	# The upstream master is optional. Prove it can darken the gallery
	# before entry, then examine a separate arrival with the lamps on.
	var arrival=s.duplicate(true)
	press_contact(Contact.MASTER)
	q.check(s.imprints.get("negative",{}).get("source")==Contact.MASTER and Passage.lane(s,p)<0,"master works in the B4 service room without trapping the operator")
	s=arrival; g.state=s
	var first=t+Vector3(2.4,0,3.)
	q.face_at(first,first+Vector3.RIGHT+Vector3.UP*1.64)
	d.contact.tick(g); d.spans.sync(g)
	if not q.check(d.caught(s,p) and s.imprints.has("negative"),"gallery demands a manual check"): return
	await q.physics_frame
	for key in d.contact.targets:
		if key!=Contact.MASTER: cover(key)
	q.check(not g._near(p,Contact.MASTER),"no remote master through the gallery wall")
	var revision=p.position_revision
	for u in [.132,-.132,-10.132,4.868,5.132,16.132,1.5]:
		var at=t+Vector3(Contact.WIDTH*u,0,3.)
		q.face_at(at,at+Vector3.RIGHT)
		s.elapsed+=2.713
		d.contact.tick(g); d.spans.sync(g)
		await q.physics_frame
		floor_in_section(at,Passage.PRINT)
		q.check(d.caught(s,p) and p.position==at and p.position_revision==revision and not s.imprints.has("seams"),"continuous glass aisle "+str(u))
	clip("negative",g.world.layout.mount("leaflet_1"),Vector3.FORWARD,Vector2(630,630))
	var id=s.imprints.negative.index
	var correct=Contact.RELEASE+str(id)
	press_contact(correct)
	q.check(d.caught(s,p),"cannot clear a film with the lamps on")
	press_contact(Contact.SHUNT+"1")
	if not q.check(s.imprints.negative.has("dark"),"break circuit in front of actual switch"): return
	press_contact(correct)
	q.check(not s.imprints.negative.has("press") and d.caught(s,p),"wait for development")
	s.elapsed+=Contact.DEVELOP+.11
	d.contact.display(g)
	var doubled=d.contact.panes.filter(func(row):return row.film.get_shader_parameter("residual")>.9)
	q.check(d.contact.panes.all(func(row):return row.sheet.visible) and doubled.size()==1 and doubled[0].key==correct,"develop five films, one duplicate")
	press_contact(Contact.RELEASE+str((id+1)%Contact.ROWS))
	q.check(d.caught(s,p) and s.imprints.negative.index==id,"reject a clean exposed negative, no re-roll")
	var bay=d.contact.panes[id]
	q.face_at(bay.bay+Vector3.BACK*2.2,bay.surface)
	d.contact.tick(g)
	press_contact(correct)
	q.check(d.caught(s,p) and s.imprints.negative.get("sample",-1)==id and not s.imprints.negative.has("offsets"),"a lucky central press is not a parallax observation")
	var saved=s.duplicate(true)
	Resume.resume(saved)
	q.check(saved.imprints.negative.has("dark") and not saved.imprints.negative.has("aisle"),"readable after a change of operator")
	resume_walk(saved,Passage.PRINT)
	s.elapsed+=195.; d.contact.tick(g)
	q.check(d.caught(s,p) and s.imprints.negative.index==id,"no timed release in the dark")
	var off_axis=bay.bay+Vector3(1.08,0,2.2)
	q.face_at(off_axis,off_axis+Vector3.BACK)
	d.contact.tick(g)
	q.check(not s.imprints.negative.has("offsets"),"stepping aside with the window behind you is not enough")
	q.face_at(off_axis,bay.surface)
	d.contact.tick(g); d.contact.display(g)
	q.check(supported(off_axis) and s.imprints.negative.get("offsets",0)==(1<<id) and bay.film.get_shader_parameter("lateral")>.05,"a sideways look displaces the live hand, not the duplicate")
	var stub=leave_effects()
	press_contact(correct)
	s.elapsed+=4.
	d.tick(g); d.contact.display(g)
	q.check(not d.caught(s,p) and Passage.lane(s,p)<0 and d.contact.panes.all(func(row):return not row.sheet.visible),"clear the travelling print before the desk")
	returned(stub,"negative")
	var exit_point=t+Vector3(Contact.ROWS*Contact.WIDTH-.4,0,3.)
	q.face_at(exit_point,exit_point+Vector3.RIGHT)
	d.contact.tick(g)
	q.check(p.position.is_equal_approx(exit_point) and supported(exit_point) and not d.caught(s,p),"last stile no longer repeats")

func trace_route(points: Array,label: String):
	# No navigation cells are public on B4. Sweep the real capsule along
	# each straight segment, sampling its support every half metre.
	var misses=[]
	for i in range(1,points.size()):
		var a=points[i-1]
		var b=points[i]
		if p.test_move(Transform3D(Basis.IDENTITY,a+Vector3.UP*.061),b-a): misses.append([a,b])
		var n=ceili(a.distance_to(b)*2.)
		for j in range(n+1):
			var at=a.lerp(b,j/float(n))
			if not supported(at): misses.append(at)
	q.check(misses.is_empty(),label+" "+str(misses))

func return_route(choice: String):
	var exit_keys=["door_b4_16","door_b4_07"]
	Door.set_locks(g.world,s)
	for key in exit_keys:
		var door=g.world.doors[key]
		var aim=g.world.targets[key].position
		var side=Vector3.LEFT if key==exit_keys[0] else Vector3.BACK
		q.face_at(L.seated(aim)+side*1.36,aim)
		q.check(not door.locked and p.aim_target()==key and g._near(p,key),"accessible return handle "+key+" "+choice)
		s.elapsed+=1.4
		g.request_action("door",key)
		Door.tick(door,door.duration,g)
		q.check(s.doors[key] and door.amount==1.,"operate unlocked return "+key)
	await q.physics_frame
	trace_route([Vector3(-9,-12.6,-4),Vector3(-3,-12.6,-4),Vector3(-3,-12.6,-17.5),Vector3(-27,-12.6,-17.5),Vector3(-27,-12.6,-20.45)],"walk back to original stair "+choice)
	q.face_at(Vector3(-27,-12.6,-20.45),File.END)
	for key in exit_keys:
		var door=g.world.doors[key]
		door.opened=false
		Door.tick(door,door.duration,g)

func original_exhibits():
	var before=s.duplicate(true)
	s.imprints["notices"]={"monthly":s.elapsed}
	for i in File.October.TAGS.size():
		var key=File.October.TAGS[i]
		cover(key)
		q.check(L.number(p.position)==i+1,"original old-case exhibit B"+str(i+1))
		p.station_latched=false; p.hold_progress=.0
		d.hold(g,p,key,File.October.HOLD[i]+.04)
		if i<2:
			var interrupted=s.duplicate(true)
			Resume.resume(interrupted)
			q.check(File.October.reel(interrupted,i).is_empty() and File.October.reel(s,i).has("armed"),"no half-stroke on disk "+key)
			p.station_latched=false
			d.hold(g,p,key,File.October.SECOND+.02)
		s.elapsed+=File.October.RUNOUT[i]+.05
		File.October.tick(g)
		q.check(File.transcript(s,1).has("measure:"+key) and not File.transcript(s,1).has("measure:relief"),"original works before B4 without exposing the memorandum "+key)
		if key=="oct_cancel":
			var archive=Index.new()
			archive.collect(q.c)
			var clock_card=archive.rows["fact:measure:oct_cancel"].entry.text
			q.check(archive.counterpart("fact:measure:print:monthly")=="fact:measure:oct_cancel" and clock_card.begins_with("23:17") and clock_card.contains("23:31"),"the cancelled card gives the inspection dates meaning")
	p.station_latched=false; p.hold_progress=.0
	s=before; g.state=s

func records():
	s.power_done=true; s.reception_done=true; s.orders[Seal.LOCK].done=true
	s.facility_done={}
	var legacy=s.duplicate(true)
	legacy.erase("section_file"); legacy.erase("section_revision")
	Resume.resume(legacy)
	q.check(not Seal.sealed(s) and Seal.sealed(legacy),"new chain only on fresh admissions")
	for a in File.SECOND:
		for b in File.THIRD:
			var alternate=s.duplicate(true)
			alternate.facility_done[b]=true
			q.check(not Seal.sealed(alternate),"depth alone does not authenticate a caller")
			alternate.facility_done[a]=true
			q.check(Seal.sealed(alternate),"independent evidence "+a+" / "+b)
	original_exhibits()
	var paper=L.LIP+Vector3(1.37,1.657-L.HALF,-4.852)
	q.face_at(L.seated(paper+Vector3.LEFT*1.08),paper)
	d.sounding.tick(g)
	d.notices.observe(g); s.elapsed+=1.; d.notices.observe(g)
	q.check(not d.caught(s,p) and not File.transcript(s,1).has("measure:print:sounding"),"no recording or invisible trap behind the sealed west wall")
	var west=File.END+Vector3.BACK*1.51
	q.face_at(west,File.END+Vector3.UP*1.6)
	File.tick(g)
	q.check(not s.section_file.has("knock"),"panel silent without witnesses")
	for job in ["facility_office","facility_dense"]:
		s.facility_done[job]=true
		File.evidence(g,job)
	File.tick(g)
	s.elapsed+=2.
	File.tick(g)
	q.check(s.section_file.has("knock") and not s.section_file.has("opened") and not g.clear_line(west+Vector3.UP,west+Vector3(0,1,-3)),"a watched wall is still solid")
	# A second observer can face the wall during the whole opening stroke.
	var bystander=preload("res://scripts/player.gd").new()
	bystander.peer_id=975
	bystander.position=west+Vector3.RIGHT*.72
	bystander.target_yaw=.0
	g.players[bystander.peer_id]=bystander
	var practice=g.practice
	g.practice=true
	bystander.target_yaw=PI
	File.tick(g)
	q.check(not s.section_file.has("opened"),"a bystander who never read the plate cannot open it")
	bystander.target_yaw=.0
	File.tick(g)
	var copy=s.duplicate(true)
	Resume.resume(copy)
	q.check(not copy.section_file.has("knock") and not copy.section_file.has("readers") and copy.section_file.has("matched"),"save keeps proof, not witness gaze")
	q.face_at(west,west+Vector3(0,1.6,2))
	File.tick(g)
	g.players.erase(bystander.peer_id); bystander.free(); g.practice=practice
	s.elapsed+=2.; d.records.display(g)
	Door.set_locks(g.world,s)
	var gate=g.world.doors.door_survey
	Door.tick(gate,gate.duration,g)
	await q.physics_frame; await q.physics_frame
	if not q.check(s.section_file.has("opened") and g.clear_line(west+Vector3.UP,west+Vector3(0,1,-3)),"back to wall opens the actual passage"): return
	q.check(not gate.locked and gate.opened and s.doors.door_survey,"real 07-乙 gate unlocks and opens")
	survey(L.WELLS[5])
	var inside=Vector3(-27.,-12.6,-17.5)
	q.face_at(inside,inside+Vector3.UP*1.6+Vector3.BACK)
	var time=s.remaining
	File.tick(g); File.tick(g)
	q.check(s.section_file.has("entered") and is_equal_approx(s.remaining,time+64.) and g.monitoring.region(inside)==-1,"hidden floor is off-grid, allowance once")
	await staff_walk()
	trace_route([Vector3(-27,-12.6,-20.45),inside,Vector3(-39,-12.6,-17.5),Vector3(-39,-12.6,-4),Vector3(-34,-12.6,-4)],"07-乙 to gallery via west entrance")
	await projections()
	trace_route([Vector3(-13.14,-12.6,-4),Vector3(-9,-12.6,-4)],"05 to signing desk")
	q.check(g.world.doors.door_b4_16.locked and g.world.doors.door_b4_07.locked,"return corridor has no premature bypass")
	p.station_latched=false
	q.check(File.last_call(g,p) and File.last_call(g,p),"late bell cannot turn the same press into a departure")
	p.station_latched=false
	q.check(not File.last_call(g,p),"release and press again can leave without choosing")
	at_pad()
	File.tick(g)
	File.hold(g,p,File.PALM,File.COMPARE+.1)
	q.check(s.section_file.has("compared") and not s.section_file.has("choice"),"compare without signing")
	s.elapsed+=.82; d.records.display(g)
	var panes=d.records.glass
	q.check(is_equal_approx(panes.stamps[0].position.x,panes.stamps[1].position.x) and panes.names[0].text==File.October.resident(s) and panes.names[0].text==panes.names[1].text,"two impressions line up on the actual glass")
	paired_signatures()
	var campaign=g.campaign.public
	g.campaign.public=campaign.duplicate(true)
	for key in File.KEYS:
		cover(key,1.41)
		p.station_latched=false
		File.tick(g)
		q.check(p.aim_target()==key and g._near(p,key,File.REACH),"real glass service slot "+key)
		if key==File.KEYS[2]: case_history(key)
		var before=s.duplicate(true)
		p.hold_progress=0.
		File.hold(g,p,key,File.HOLD-.16)
		q.check(not s.section_file.has("choice"),"no partial receipt")
		File.hold(g,p,key,.18)
		if not q.check(s.section_file.has("offer") and not s.section_file.has("choice") and s.remaining==before.remaining,"preview has no effect "+key): continue
		var disk=s.duplicate(false)
		File.reset_transient(disk)
		q.check(not disk.section_file.has("offer") and s.section_file.has("offer"),"no stale consent on disk "+key)
		File.hold(g,p,key,2.)
		q.check(s.section_file.has("offer") and not s.section_file.has("choice"),"one hold cannot confirm "+key)
		p.station_latched=false
		File.hold(g,p,key,File.HOLD+.1)
		q.check(not s.section_file.has("offer") and not s.section_file.has("choice"),"return unused preview "+key)
		p.station_latched=false
		File.hold(g,p,key,File.HOLD+.1)
		s.elapsed+=File.SETTLE+.1
		at_pad()
		p.station_latched=false
		File.hold(g,p,File.PALM,File.CONFIRM+.1)
		var choice=["withdraw","sign","retire"][File.KEYS.find(key)]
		var other=File.KEYS[1 if choice=="withdraw" else 0]
		cover(other,1.41)
		p.station_latched=false
		File.hold(g,p,other,File.HOLD+.1)
		var saved=s.duplicate(true)
		Resume.resume(saved)
		q.check(saved.section_file.get("choice","")==choice and is_equal_approx(s.remaining,before.remaining+(120. if choice=="sign" else .0)),"mutually exclusive, persistent return "+key)
		s.elapsed+=8.; d.records.display(g)
		var expect=.118 if choice=="retire" else 1.407
		q.check(d.records.shutters.all(func(blind):return is_equal_approx(blind.scale.y,expect)) and g.clear_line(west+Vector3.UP,west+Vector3(0,1,-3)),"five shutters respond without blocking the stairs "+choice)
		q.check(panes.names.all(func(label):return label.visible==(choice!="withdraw")) and panes.stamps.all(func(mark):return mark.visible==(choice=="sign")),"glass distinguishes names from the double palm "+choice)
		await return_route(choice)
		q.check(d.records.release.receipt.visible==(choice=="retire"),"withdraw/sign cannot move the shear "+key)
		if choice=="retire":
			var census=preload("res://scripts/campaign/safe07_census.gd")
			saved.imprints["headcount"]={"n":1,"was":0,"change":saved.elapsed-.5}
			saved.imprints["rollcall"]=saved.elapsed
			saved.elapsed+=1.62
			q.check(census.stroke(saved,0).y==1 and census.stroke(saved,1).y==1,"no extra passenger on either wheel")
		g.state=before; s=before
		Door.set_locks(g.world,s)
	g.campaign.public=campaign

func case_history(key: String):
	var required=["line_brake","line_receipt","morning_bowl","morning_log"]
	var evidence={}
	for contact in required: evidence[contact]={}
	g.campaign.public["evidence"]=evidence
	if not s.imprints.has("notices"): s.imprints["notices"]={}
	for tag in File.October.TAGS: s.imprints.notices.erase(tag)
	p.station_latched=false
	File.hold(g,p,key,File.HOLD+.1)
	q.check(not s.section_file.has("choice") and not File.solved(s),"no cut with only today's records")
	p.station_latched=false
	# Both the intake and maintenance route can reconstruct the whole
	# case from back copies in the one chamber they have in common.
	for i in 3:
		var tag=File.October.TAGS[i]
		var copy=File.October.COPIES[i]
		cover(copy,1.14)
		var machine=d.records.machines[i*2+1]
		q.check(p.aim_target()==copy and g._near(p,copy,File.October.REACH),"copy reachable and aimed "+tag)
		d.notices.observe(g); s.elapsed+=1.5; d.notices.observe(g)
		q.check(not s.imprints.notices.has(tag),"looking alone cannot file "+tag)
		p.hold_key=copy; p.station_latched=false; p.hold_progress=.0
		d.hold(g,p,copy,.91*File.October.HOLD[i])
		d.records.display(g)
		q.check(not s.imprints.notices.has(tag),"no credit for a partial stroke "+tag)
		d.hold(g,p,copy,.11*File.October.HOLD[i])
		d.records.display(g)
		if i<2:
			d.hold(g,p,copy,1.)
			q.check(File.October.reel(s,i).has("armed") and not s.imprints.notices.has(tag),"requires a fresh second stroke "+tag)
			if i==0:
				q.check(machine.last_count==8 and machine.contacts[8].emission_energy_multiplier==.0,"eighth and ninth separated")
			else:
				q.check(is_equal_approx(machine.slips[1].position.x,machine.slips[0].position.x) and is_equal_approx(machine.minute_hand.rotation.z,-TAU*17./60.),"both clocks show 23:17 and the punches coincide")
			p.station_latched=false
			d.hold(g,p,copy,File.October.SECOND+.02)
		else:
			q.check(machine.last_count==6 and machine.counter.text.contains("23:17"),"six lamps wind twelve minutes")
		q.check(not s.imprints.notices.has(tag),"wait for runout "+tag)
		if i==1:
			s.elapsed+=.52; d.records.display(g)
			q.check(machine.slips[1].position.x-machine.slips[0].position.x>.26 and machine.slips.all(func(leaf):return leaf.visible and leaf.material_override.albedo_texture==October.CARD),"both cards carry a fresh cancellation")
			s.elapsed+=.82; d.records.display(g)
			q.check(not machine.slips[0].visible and not machine.slips[1].visible and not machine.returned.visible,"both S-07 cards disappear together")
		s.elapsed+=File.October.RUNOUT[i]+.1
		File.October.tick(g)
		d.records.display(g)
		if i==0: q.check(machine.last_count==9,"ninth call")
		if i==1: q.check(machine.returned.visible and not machine.slips[1].visible,"one replacement emerges after cancellation")
		q.check(File.transcript(s,1).has("measure:"+tag),"proof filed in B4 "+tag)
		var stamp=s.imprints.notices.get(tag,-1.)
		p.station_latched=false
		d.hold(g,p,copy,File.October.HOLD[i]+.1)
		if i<2:
			p.station_latched=false
			d.hold(g,p,copy,File.October.SECOND+.1)
		s.elapsed+=File.October.RUNOUT[i]+.1
		File.October.tick(g)
		q.check(s.imprints.notices.get(tag,-2.)==stamp and File.October.reel(s,i).is_empty(),"replay never changes the first receipt "+tag)
		p.station_latched=false; p.hold_key=""
	var saved=s.duplicate(true)
	Resume.resume(saved)
	q.check(File.solved(saved) and File.transcript(saved,1).has("measure:relief"),"three imprints survive a change of operator")
	var pump=saved.duplicate(true)
	pump.facility_done={"facility_cold":true,"facility_outlet":true}
	q.check(File.solved(pump) and File.lock_reason(pump)=="","maintenance witnesses also qualify")
	cover(key,1.41)
	for missing in required:
		File.contacts(g)
		evidence.erase(missing)
		File.hold(g,p,key,File.HOLD+.1)
		q.check(not s.section_file.has("choice") and not File.lock_reason(s).is_empty() and p.hold_progress==0.,"host rechecks even a lit lamp "+missing)
		p.station_latched=false
		evidence[missing]={}
	File.contacts(g)
	q.check(File.lock_reason(s)=="","bowl mark fits the lock")
	evidence.erase("morning_bowl"); evidence["morning_stub"]={}
	File.contacts(g)
	q.check(File.lock_reason(s)=="","returned meal chit fits the same lock")

func at_pad():
	cover(File.PALM,1.41)
	q.check(p.aim_target()==File.PALM and g._near(p,File.PALM,File.REACH),"real left-hand thumbwheel")

func phone_trial():
	var key=File.KEYS[0]
	cover(key,1.41)
	p.hold_key=key; p.hold_progress=0.; p.station_latched=false
	p.task_target=key; p.task_hold=true
	var receipt=s.wristbands.duplicate(true)
	var avatar=preload("res://scripts/campaign/phone_avatar.gd")
	var photo=avatar.OwnPhoto.new()
	photo.game=g
	g.add_child(photo)
	File.hold(g,p,key,File.HOLD*.67)
	photo._process(0.)
	q.check(photo.self_modulate.a>0. and photo.self_modulate.a<1.,"self portrait drains with the lever")
	File.hold(g,p,key,File.HOLD*.34)
	photo._process(0.)
	q.check(is_zero_approx(photo.self_modulate.a) and s.section_file.has("offer"),"wristband holder sees an empty portrait")
	p.task_hold=false; p.station_latched=false
	p.task_target=""; p.hold_key=""
	File.tick(g)
	photo._process(0.)
	q.check(not s.section_file.has("offer") and s.wristbands==receipt and is_equal_approx(photo.self_modulate.a,1.),"release restores the same image without changing the admission")
	photo.free()

# Exercise both accepted body poses in the same physics world. There is
# no simulated packet, magic peer ID or travel exception in the desk code.
func paired_signatures():
	var original=s.duplicate(true)
	var practice=g.practice
	g.practice=true
	var guest=preload("res://scripts/player.gd").new()
	guest.game=g; guest.peer_id=974
	g.add_child(guest); guest.set_physics_process(false); guest.set_process(false)
	guest.collision_mask=9
	g.players[guest.peer_id]=guest
	s.replacement={"name":"试印员","serial":"S-562"}
	s.wristbands={str(p.peer_id):{"serial":"S-341"},str(guest.peer_id):s.replacement}
	var key=File.KEYS[1]
	var mark=g.world.targets[key].position
	guest.position=L.seated(mark+Vector3.BACK*1.28)
	var offset=mark-(guest.position+Vector3.UP*1.64)
	guest.yaw=atan2(-offset.x,-offset.z); guest.pitch=atan2(offset.y,Vector2(offset.x,offset.z).length())
	guest.last_packet=Time.get_ticks_msec()/1000.
	guest.task_hold=true; guest.task_target=key; guest.hold_key=key
	d.records.glass.present(g,s.section_file,s.elapsed)
	var together=d.records.glass.impression==0
	s.wristbands[str(p.peer_id)]=s.replacement; s.wristbands.erase(str(guest.peer_id))
	d.records.glass.present(g,s.section_file,s.elapsed)
	q.check(together and d.records.glass.impression==1,"the same pane offers help to one viewer and begs the other")
	guest.task_hold=false
	phone_trial()
	s.wristbands[str(p.peer_id)]={"serial":"S-341"}; s.wristbands[str(guest.peer_id)]=s.replacement
	guest.task_hold=true
	guest.last_packet=Time.get_ticks_msec()/1000.
	q.face_at(L.seated(mark+Vector3.BACK*1.4),mark)
	p.station_latched=false
	File.hold(g,p,key,File.HOLD+.1)
	q.check(not s.section_file.has("offer"),"a witness cannot override the resident")
	at_pad()
	File.hold(g,guest,key,File.HOLD+.1)
	s.elapsed+=1.
	if q.check(s.section_file.get("offer",{}).get("pair",false),"resident controls lever"):
		p.station_latched=false; p.task_hold=true; p.task_target=File.PALM; p.hold_key=File.PALM
		File.hold(g,p,File.PALM,.78)
		q.check(p.hold_progress>.7 and not s.section_file.has("choice"),"counterpressure is partial, not a signature")
		guest.task_hold=false
		File.tick(g)
		q.check(not s.section_file.has("offer") and not s.section_file.has("choice") and p.hold_progress==.0,"releasing lever vetoes a partial countersignature")
		p.task_hold=false; p.hold_key=""; p.task_target=""
		guest.task_hold=true; guest.station_latched=false
		File.hold(g,guest,key,File.HOLD+.1)
		q.check(s.section_file.has("offer"),"renewed live proposal before incapacity")
		guest.downed=true
		File.tick(g)
		q.check(not s.section_file.has("offer") and not File.paired(g,p) and File.owner(g)==0,"incapacity drops proposal, not a vote")
		guest.downed=false; guest.station_latched=false
		File.hold(g,guest,key,File.HOLD+.1)
		q.check(s.section_file.has("offer"),"renewed live proposal before disconnect")
		g.players.erase(guest.peer_id)
		File.tick(g)
		q.check(not s.section_file.has("offer") and File.owner(g)==0,"disconnect cannot leave a dead handle")
		g.players[guest.peer_id]=guest; guest.station_latched=false
		File.hold(g,guest,key,File.HOLD+.1)
		s.elapsed+=1.
		p.station_latched=false
		File.hold(g,p,File.PALM,File.CONFIRM+.1)
		q.check(s.section_file.get("choice")=="sign" and is_equal_approx(s.remaining,original.remaining+120.),"two separate active controls commit exactly once")
	g.players.erase(guest.peer_id); guest.free()
	g.practice=practice
	s=original; g.state=s
	p.station_latched=false; p.hold_progress=.0
