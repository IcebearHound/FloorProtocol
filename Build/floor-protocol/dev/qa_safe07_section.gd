extends RefCounted
## Bound-floor extension of qa_safe07_facility. Use the actual imported
## geometry, the same simulated peer, and the host's interaction methods.
const L=preload("res://scripts/campaign/safe07_levels.gd")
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
	s.shafts=[Car.parked(),Car.parked()]
	for key in ["office","medical","ward","pump","dense","archive","power"]:
		var region=g.world.get_node("Floor07/Areas/"+key)
		q.check(is_equal_approx(region.global_position.y,L.datum(L.department(key))),"department height "+key)
	for port in g.world.layout.portals:
		q.check(port.pos.distance_to(L.seated(port.pos))<.02 and port.pos.is_equal_approx(g.world.doors[port.key].root.global_position),"walk-in sill "+port.key)
	for r in L.RETURNS+[L.STRAIGHTS[0]]: survey(r)
	wall_case()
	bed_check()
	pressure_check()
	miniature()
	evening_edition()
	correspondence()
	await continuations()
	await wickets()
	switchboard()
	await staff_walk()
	for i in d.cars.size(): await freight(i)
	await records()
	g.state=snapshot
	p.station_latched=latched
	p.safe_until=safe; p.focus_blocked=busy; p.velocity=Vector3.ZERO
	p.hold_progress=0.; p.hold_key=""
	q.face_at(Vector3(-3,0,8),g.world.targets.reception.position)
	g.world.imprint.previous=-INF
	g.world.imprint.present(g)

func wall_case():
	var sheet=d.chart
	var clock=s.elapsed
	var safe=p.safe_until
	var calm=s.phase_until
	var at=Vector3(1.545,0,8.59)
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
		var index=preload("res://scripts/campaign/record_index.gd").new()
		index.collect(q.c)
		q.check(index.counterpart("fact:measure:asbuilt_recall")=="fact:measure:asbuilt" and index.counterpart("fact:measure:asbuilt")=="fact:measure:asbuilt_recall","separate versions paired, not replaced")
		s.elapsed+=2.42; sheet.display(g)
		q.check(sheet.runners[3].visible==(choice=="sign") and sheet.last_mask==(9 if choice=="sign" else 1),"only the signed duplicate keeps its lamp")
	s.elapsed=clock; s.imprints={}; s.section_file={}
	p.safe_until=safe; s.phase_until=calm
	sheet.display(g)

func correspondence():
	var relay=g.world.imprint.copies
	var done=s.get("facility_done",{}).duplicate(true)
	s.facility_done={"facility_office":true}
	q.face_at(L.ground(-11.41,-32.43),g.world.targets.facility_office.position)
	relay.tick(g)
	s.elapsed+=3.6
	relay.present(g,s.imprints)
	var pass1=relay.paper.get_shader_parameter("paper_metres")
	q.check(relay.feed.visible and pass1>2. and pass1<relay.metres and not s.imprints.has("payee"),"phone feeds a partial strip, not the clerk's identity")
	q.check(is_equal_approx(relay.feed.global_position.y,L.datum(2)) and is_equal_approx(relay.ROLL[20].z,-31.918),"form travels through the existing HR door on B2")
	s.elapsed+=27.
	relay.tick(g); relay.present(g,s.imprints)
	q.check(not relay.badge.visible and not s.imprints.has("payee"),"finishing the form alone cannot issue the card")
	q.face_at(L.ground(-18.101,-33.677),L.place(relay.END))
	relay.tick(g); relay.present(g,s.imprints)
	q.check(relay.paper.get_shader_parameter("paper_metres")>=relay.metres and not relay.badge.visible and s.imprints.has("payee"),"read the name only at the other end of the paper")
	s.elapsed+=1.8
	relay.present(g,s.imprints)
	q.check(relay.badge.visible and relay.badge.scale.y>.99,"the typewriter triggers the punch clock")
	s.imprints={}; relay.present(g,s.imprints)
	s.facility_done=done
	q.check(not relay.feed.visible,"stock returns to the line printer")

func evening_edition():
	var room=g.world.imprint.staff
	var seat=Vector3(15.15,.0,16.97)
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
	var at=L.ground(-18.,-51.06)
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
	q.face_at(L.ground(3.459,-54.983),g.world.targets.facility_inlet.position)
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
	var visit=Vector3(28.58,-4.2,-42.67)
	q.face_at(visit,Vector3(31.42,-3.08,-42.))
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
	q.face_at(Vector3(28.58,-4.2,-37.43),Vector3(31.42,-3.08,-37.))
	ward.tick(g); ward.present(g,s.imprints)
	q.check(s.imprints.has("bed_return") and ward.rooms[0].sheet.get_shader_parameter("weight")<.05 and ward.rooms[1].trace.get_shader_parameter("contact")>.9,"the trace crosses the dividing wall")
	q.check(ward.rooms.all(func(bay): return bay.admitted) and File.transcript(s,1).has("measure:admission"),"two matching carbon cards remain")
	s.imprints={}
	ward.present(g,s.imprints)
	q.check(ward.rooms.all(func(bay): return not bay.admitted and bay.drape.scale.x<.48),"clear both shifts at reset")

func survey(r):
	var sections=[]
	for leg in 2:
		var reversed_leg=leg==1 and r.has("jamb")
		var x=.0 if r.has("jamb") else r.first+(L.RUN+r.mid)*leg
		var z=r.span*.5*(1.-leg*2.) if r.has("jamb") else 0.
		for step in 13:
			var u=(12-step if reversed_leg else step)/12.
			var at=L.corner(r,x+u*L.RUN,-L.HALF*(leg+step/12.),z)
			sections.append(at)
	if r.has("jamb"):
		var top=L.corner(r,-.676,0.,r.span*.5)
		var low=L.corner(r,-.676,-L.RISE,-r.span*.5)
		sections.insert(13,L.corner(r,L.RUN+.889,-L.HALF,0.))
		q.check(q.walkable(top) and q.walkable(low) and not g.clear_line(top+Vector3.UP,low+Vector3.UP),"no straight shortcut "+str(r.tag))
	else:
		sections.insert(13,L.corner(r,r.first+L.RUN+r.mid*.5,-L.HALF,0.))
	var misses=[]
	for at in sections:
		var sample=at+Vector3.UP*.073
		if not q.on_floor(at) or not q.free_at(sample) or not L.seated(at).is_equal_approx(at): misses.append(at)
		if not L.private_floor(at) and not q.walkable(sample): misses.append(at)
	q.check(misses.is_empty(),"actual landings, pitches and headroom "+str(r.tag)+" / "+str(misses))

func clip(tag: String,point: Vector3,front: Vector3,corner: Vector2):
	var key="measure:print:"+tag
	var floor_at=L.seated(point+front*1.08)
	q.check(q.on_floor(floor_at) and q.free_at(floor_at+Vector3.UP*.05),"readable standing place "+tag)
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
		var index=preload("res://scripts/campaign/record_index.gd").new()
		index.collect(q.c)
		var observation="fact:measure:"+tag
		q.check(index.counterpart("fact:"+key)==observation and index.counterpart(observation)=="fact:"+key,"desk can pair the sheet with the observation "+tag)
	p.focus_blocked=was_blocked

func floor_in_section(at: Vector3,id: int):
	var ray=PhysicsRayQueryParameters3D.create(at+Vector3.UP*.22,at-Vector3.UP*.16,Passage.mask(id))
	var hit=g.get_world_3d().direct_space_state.intersect_ray(ray)
	q.check(not hit.is_empty() and absf(hit.position.y-at.y)<.036 and hit.normal.y>.65,"real support on extended section "+str([id,at]))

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
		var top=bed[i]+Vector3(lift[i].x,lift[i].y,0.)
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
	var flights=2 if id==Passage.MAIN else 1
	var steps={}
	var risers={}
	var continuous=true
	for j in range(across>>1,points.size(),across):
		var at=points[j]
		if j>=across and (at.y>points[j-across].y+.001 or at.distance_to(points[j-across])>.19 or path[j].y<=path[j-across].y): continuous=false
		for n in flights:
			var origin=Vector3(1.7,.0,-16.27) if id==Passage.MAIN else Vector3(-14.5,.0,-22.)
			if n==1: origin=Vector3(5.18,-2.1,-18.79)
			if absf(at.z-origin.z)>.002: continue
			var x=(at.x-origin.x)*(1. if n==0 else -1.)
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

func continuations():
	for point in [Vector2(4.28,-18.79),Vector2(-8.78,-22.)]:
		var id=0 if point.x>0 else 1
		var at=L.ground(point.x,point.y)+Vector3.UP*.06
		var way=Vector3.LEFT if not id else Vector3.RIGHT
		s.imprints={}; s.elapsed+=5.
		q.face_at(at,at+way+Vector3.UP*1.64)
		p.grounded=true; p.velocity=-way
		d.folds.tick(g)
		q.check(not s.imprints.has("extra"),"ascent does not repeat a landing")
		var initial=p.position_revision
		var look=p.yaw
		p.velocity=way
		d.folds.tick(g)
		d.spans.sync(g)
		s.elapsed+=.52
		d.folds.tick(g)
		q.check(p.position==at and p.velocity==way and p.yaw==look and p.position_revision==initial and not s.imprints.has("seams"),"continuous stair entry, no correction")
		var west=Vector3(.81,-4.2,-17.53) if not id else Vector3(-4.93,-4.2,-22.)
		for n in [0,4,-4,0]:
			var landing=west+(Vector3.DOWN*L.RISE if not id else Vector3(L.SHAFT_SPAN,-L.HALF,0))*n
			q.face_at(landing,landing+way)
			d.folds.tick(g); d.spans.sync(g)
			await q.physics_frame
			floor_in_section(landing,id)
			q.check(p.position==landing and p.position_revision==initial and d.isolated(g),"additional landing in either direction "+str(n))
		q.check(s.imprints.has("folded") and s.imprints.water.count==4,"one count per landing")
		q.face_at(at,at+way)
		d.spans.sync(g)
		var w=s.imprints.water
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
		d.folds.display(g,d)
		var held=flow.skin.get_shader_parameter("advance_m")
		s.elapsed+=.52
		d.folds.display(g,d)
		q.check(is_equal_approx(held,flow.skin.get_shader_parameter("advance_m")) and flow.skin.get_shader_parameter("turbulence")<.01,"valve stops uphill travel on the steps")
		q.check(flow.skin.get_shader_parameter("bore_m")==.0 and flow.skin.get_shader_parameter("channel_m")>Course.RISE,"shutoff flattens the wave without draining the stair")
		var disk=s.duplicate(true)
		Resume.resume(disk)
		q.check(disk.imprints.water.stilled==w.touch and not w.has("restored"),"the valve closing time survives resume")
		q.check(disk.imprints.water.stage==1 and not disk.imprints.has("seams"),"physical valve, not operator, persists")
		turn_cock(id,w.empty)
		s.elapsed+=.69
		d.folds.display(g,d)
		q.check(flow.skin.get_shader_parameter("advance_m")<held and flow.skin.get_shader_parameter("volume")<.8,"restored stair drains downhill")
		s.elapsed+=.81
		d.spans.release(g); d.spans.sync(g)
		q.check(w.has("restored") and not d.caught(s,p),"manual release on the two working branches")
		s.elapsed+=5.; q.face_at(at,at+way)
		p.velocity=way; d.folds.tick(g); s.elapsed+=.38; d.folds.tick(g)
		q.check(p.position==at,"clear in both directions only after release")
		d.folds.display(g,d)
		q.check(not flow.surveyed.visible and flow.skin.get_shader_parameter("volume")==.0 and bank.valves.all(func(v):return v.gauge.visible and not v.fish[0].visible),"water recedes and the empty glass refills")
	s.imprints={}
	q.face_at(Vector3(-1.27,-6.3,-43.98),Folds.SILL)
	d.folds.tick(g)
	q.check(s.imprints.get("other",-1)==3 and s.imprints.get("owner","")==p.avatar.appearance,"the other staircase leads the witness")
	s.elapsed+=6.
	q.face_at(L.ground(-13.,-63.),Vector3(-13.,-6.75,-64.4))
	p.velocity=Vector3.RIGHT; d.records.tick(g)
	q.check(s.imprints.has("train"),"travelling admission windows")
	s.elapsed+=5.; d.records.display(g)
	q.check(d.records.cars.position.x< -5. and not d.records.curtains[0].visible,"chairs move, clerestory holds still")
	s.elapsed+=4.; p.velocity=Vector3.ZERO

func turn_cock(id: int,index: int):
	var tap=d.folds.manifold
	var key=tap.banks[id].valves[index].key
	var target=g.world.targets[key]
	var at=L.seated(target.position+target.front*1.012)
	q.face_at(at,target.position)
	p.station_latched=false; p.hold_progress=0.
	s.elapsed+=.87
	q.check(g._near(p,key) and p.aim_target()==key,"handwheel ray "+key)
	d.hold(g,p,key,tap.HOLD-.11)
	q.check(not p.station_latched,"do not turn partially "+key)
	d.hold(g,p,key,.14)
	q.check(p.station_latched,"handwheel stroke "+key)
	p.station_latched=false

func return_dossier():
	var point=p.position
	var expected=L.public_pin(point) if L.private_floor(point) else Car.safe_landing(point)
	var shift=s.duplicate(true)
	shift.case_carrier=p.peer_id; shift.case_ground=false
	g.state=shift
	g.director.drop_case(p)
	q.check(not shift.case_carrier and shift.case_ground and shift.case_pos.is_equal_approx(expected) and not L.private_floor(expected),"a disconnected carrier leaves one bag at a permanent reader")
	q.check(q.on_floor(expected) and q.free_at(expected+Vector3.UP*.052) and g.world.targets.dossier.position.is_equal_approx(expected+Vector3.UP*.48),"recovery stop, aim and floor "+str(expected))
	var orphan={"case_carrier":376,"case_pos":point,"case_ground":false}
	g.campaign.facility_story.remap_peers(orphan,{1:1})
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
		var survived=at.x<Refund.END.x and at.x>Refund.START.x if tag=="refund" else at.x>L.LIP.x and L.unlisted(at)
		if tag=="ring": survived=Exchange.room_index(at)==0
		q.check(survived and q.on_floor(at) and q.free_at(at+Vector3.UP*.035),"belongings within reach "+str(at))
	g.ground.sync()
	q.check(one.distance_to(two)>.58 and g.ground.visuals["1"]==stub.model and stub.model.global_position.distance_to(one+stub.offset)<.001,"client model follows the same ledger key")
	var disk=s.duplicate(true)
	Resume.resume(disk)
	g.state=disk
	if tag=="refund": d.refund.tick(g)
	elif tag=="ring": d.exchange.circuit.tick(g)
	else: d.sounding.tick(g)
	q.check(disk.ground_serial==stub.serial+1 and disk.ground==rows,"resume does not send stock twice")
	g.state=s

func freight(index: int):
	var machine=d.cars[index]
	var stop=machine.base
	for side in 2:
		var at=stop-Vector3.UP*(side*L.RISE-.016)
		q.face_at(at,at+Vector3.UP*1.64+Vector3.FORWARD)
		p.grounded=true
		s.elapsed+=2.
		machine.tick(g)
		s.elapsed+=.61
		machine.tick(g)
		if not q.check(Car.aboard(s,p.peer_id),"light curtain released car "+str(index)): return
		s.elapsed+=Car.CLOSE+Car.TRAVEL*.5
		Car.ride(p); machine.display(g)
		q.check(absf(p.position.y-stop.y+L.HALF)<.035 and absf(p.position.y-machine.cabin.position.y)<.035,"occupant follows cabin")
		return_dossier()
		var disk=s.duplicate(true)
		Resume.resume(disk)
		q.check(not disk.has("shafts") and L.in_car(Vector2(Car.safe_landing(p.position).x,Car.safe_landing(p.position).z))<0,"resume outside moving shaft")
		s.elapsed+=Car.TRAVEL*.5+Car.OPEN+.03
		machine.tick(g); machine.display(g)
		await q.physics_frame; await q.physics_frame
		q.check(not Car.aboard(s,p.peer_id) and s.shafts[index].dock!=side and q.on_floor(p.position),"unload onto real deck")
		q.face_at(p.position+Vector3.FORWARD*(1.35 if side==0 else -1.35),stop)
		s.elapsed+=1.3; machine.tick(g)
		q.check(not s.shafts[index].unload and s.shafts[index].ready<0.,"blocked sill cannot depart")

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
	var mouth=Refund.START
	q.check(q.on_floor(mouth+Vector3.RIGHT*.11) and q.free_at(mouth+Vector3.UP*.055),"transfer return replaces the end wall")
	var pose=Refund.place(3)
	q.face_at(pose,pose+Vector3(1,1.64,0))
	p.velocity=Vector3.RIGHT*2.2
	d.refund.tick(g)
	if not q.check(d.caught(s,p) and p.position==pose,"third window stays behind us"): return
	var revision=p.position_revision
	for i in [13,20,34,35,67,-1,-36,17]:
		var stage=Refund.place(i)
		q.face_at(stage,stage+Vector3.RIGHT)
		p.velocity=Vector3.RIGHT
		s.elapsed+=4.
		d.refund.tick(g); d.spans.sync(g)
		await q.physics_frame
		floor_in_section(stage,Passage.RETURN)
		q.check(d.caught(s,p) and p.position==stage and p.position_revision==revision and not s.imprints.has("seams"),"signed window, no correction "+str(i))
	clip("refund",Refund.place(17)+Vector3(.934,1.837,1.501),Vector3.FORWARD,Vector2(630,3))
	at_window(17,false)
	q.check(s.imprints.refund.step==0,"yellow box alone does not stamp")
	at_window(17)
	q.check(s.imprints.refund.step==1,"03 dispatch")
	at_window(15)
	q.check(s.imprints.refund.step==0 and d.caught(s,p),"out of order returns a blank strip")
	at_window(17)
	at_window(16)
	var saved=s.duplicate(true)
	Resume.resume(saved)
	q.check(saved.imprints.refund.step==2 and not saved.imprints.has("seams"),"counterfoils survive without the person or a stale position packet")
	s=saved; g.state=s
	Passage.enter(s,p,Passage.RETURN)
	var stub=leave_effects()
	at_window(15)
	s.elapsed+=Refund.CUT+.04
	d.refund.tick(g); d.spans.release(g); d.spans.sync(g)
	q.check(p.position.is_equal_approx(Refund.place(15)+Refund.MARK) and d.caught(s,p),"no seal through an occupied window")
	at_window(3)
	d.spans.release(g); d.spans.sync(g)
	await q.physics_frame; await q.physics_frame
	q.check(not d.caught(s,p) and not d.refund.bulkhead.disabled and q.free_at(p.position) and p.position.is_equal_approx(Refund.place(3)+Refund.MARK),"the fourth office closes the eastern end")
	q.check(g.clear_line(p.position+Vector3.UP,mouth+Vector3.UP) and not g.clear_line(p.position+Vector3.UP,Refund.END+Vector3(2,1,0)),"only the original transfer corridor is open")
	returned(stub,"refund")
	await fourth()
	g.state=before; s=before
	g.ground.sync()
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
	var destination=Refund.END+Vector3.LEFT*1.32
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
	var media=preload("res://scripts/campaign/record_media.gd")
	q.check(file.get("cutting","")=="stub" and file.text.contains("23:17") and file.text.contains("23:29") and media.cutting(file.cutting).get_size()==Vector2(1536,1024),"the phone holds the original two timestamps")

func contact(flight: int,dist: float,up: bool):
	var x=L.LIP.x-flight*L.SHAFT_SPAN-dist
	var place=Vector3(x,0,L.LIP.z)
	place.y=Passage.level(Passage.STAFF,place)
	q.face_at(place,place+Vector3.UP*1.64+(Vector3.RIGHT if up else Vector3.LEFT))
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
		var sill=public_room+Vector3.BACK*(10.15-.20*i)
		q.check(g.world.layout.contains(Vector2(sill.x,sill.z)) and q.on_floor(sill) and q.free_at(sill+Vector3.UP*.065),"cut in wall 214, floor to first telephone "+str(i))
	for section in 3:
		for edge in 4:
			var window=Exchange.face(section,edge)
			for i in range(-10,11):
				var at=window*Vector3(.5*i,0,1.42)
				q.check(q.on_floor(at) and q.free_at(at+Vector3.UP*.049) and g.world.layout.contains(Vector2(at.x,at.z)),"continuous elbow "+str([section,edge,i]))
	q.face_at(public_room+Vector3.BACK*5.14,public_room+Vector3(0,1.64,3.6))
	p.velocity=Vector3.FORWARD*1.87
	circuit.tick(g)
	if not q.check(d.caught(s,p) and s.imprints.has("ring") and p.position.is_equal_approx(cellar+Vector3.BACK*5.14),"the door behind window 01 is now a bank of cabinets"): return
	var record=s.imprints.ring
	var first=Exchange.face(1,0)
	clip("ring",first*Vector3(1.611,1.644,.157),first.basis.z,Vector2(4,4))
	# Pass both seams in both directions. The hidden turn is after 04;
	# the other overlap duplicates 01. Neither seam consumes a number.
	for i in 8:
		var back=i%2==1
		var offset=Vector3(1.57,0,-5.13) if back else Vector3(-5.13,0,1.57)
		var section=2 if back else 1
		var velocity=Vector3.RIGHT if back else Vector3.BACK
		var expected=Vector3.FORWARD if back else Vector3.LEFT
		var start=Exchange.centre(section)+offset
		q.face_at(start,start+velocity+Vector3.UP*1.64)
		p.velocity=velocity
		s.elapsed+=7.3
		circuit.tick(g)
		q.check(Exchange.room_index(p.position)==3-section and p.velocity.distance_to(expected)<.01 and d.caught(s,p) and q.on_floor(p.position),"fifth corner preserves along-wall velocity "+str(i))
		var pose=s.imprints.seams[p.peer_id]
		q.check(pose.rev==p.position_revision and is_equal_approx(pose.turn,Exchange.ELBOW*(1 if back else -1)),"quarter turn is in the host correction")
		p.position=cellar+Vector3(-1.54,0,5.02)
		circuit.tick(g)
		q.check(p.position.distance_to(extra+Vector3(-1.54,0,5.02))<.01 and d.caught(s,p),"same 01 marker on both sides of the overlap")
		p.position=extra+Vector3(1.53,0,5.02)
		circuit.tick(g)
		q.check(p.position.distance_to(cellar+Vector3(1.53,0,5.02))<.01 and d.caught(s,p),"reverse walk never leaves the office")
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
	board.display(g)
	q.check(not d.caught(s,p) and Exchange.room_index(p.position)==0 and board.call_slip.visible and q.free_at(p.position+Vector3.UP*.04),"fifth desk gives way to the first and only exit")
	returned(gear,"ring")
	q.check(record.has("closed") and File.witness(s,File.THIRD) and not File.witness(s,File.SECOND) and s.facility_done.is_empty(),"measured height without a forged inspection or receipt")
	s.imprints["refund"]={"released":2.,"claimed":3.}
	var pair=preload("res://scripts/campaign/record_index.gd").new()
	pair.collect(q.c)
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
	for i in [0,7,15]:
		for j in range(13):
			var at=L.LIP+i*L.INTERVAL+Vector3(-L.RUN,-L.HALF,0)*j/12.
			q.check(absf(L.height(at.x,at.z)-at.y)<.008 and q.free_at(at+Vector3.UP*.075) and q.on_floor(at),"survey flight %d step %d"%[i,j])
	contact(0,4.53,false)
	if not q.check(d.caught(s,p) and absf(Staff.phase(p.position)-4.53/L.SHAFT_SPAN)<.01,"enter on the apron without a shift"): return
	var revision=p.position_revision
	for i in [9,5,15,16,31,-1,-18,8]:
		contact(i,4.615,false)
		d.spans.sync(g)
		await q.physics_frame
		var rest=L.LIP+i*L.INTERVAL+Vector3(-4.615,-L.HALF,0.)
		floor_in_section(rest,Passage.STAFF)
		q.check(d.caught(s,p) and p.position.distance_to(rest)<.01 and p.position_revision==revision,"both directions keep the actual pitch "+str(i))
	s.elapsed+=310.
	d.sounding.tick(g)
	q.check(d.caught(s,p) and s.imprints.sounding.deepest>6,"no timeout or fixed lap count")
	var paper=L.LIP+L.INTERVAL*8+Vector3(-4.35,-.443,1.352)
	q.face_at(L.seated(paper+Vector3.FORWARD*1.08),paper)
	d.notices.observe(g); s.elapsed+=1.; d.notices.observe(g)
	q.check(not File.transcript(s,1).has("measure:print:sounding"),"no recording behind the sealed west wall")
	s.section_file["opened"]=s.elapsed
	clip("sounding",paper,Vector3.FORWARD,Vector2(3,630))
	contact(6,4.78,true)
	for j in range(1,13): contact(7,.29*j,j!=8)
	q.check(d.caught(s,p) and s.imprints.sounding.readers[p.peer_id].steps==0,"looking away breaks a partial circuit")
	for j in range(1,6): contact(8,.29*j,true)
	var saved=s.duplicate(true)
	Resume.resume(saved)
	q.check(saved.imprints.sounding.readers.is_empty() and saved.imprints.sounding.deepest>6,"no inherited gait on resume")
	s=saved; g.state=s
	Passage.enter(s,p,Passage.STAFF)
	for j in range(6,13): contact(8,.29*j,true)
	q.check(d.caught(s,p),"resumed on a slope; no shortcut")
	contact(8,4.89,true)
	for j in 12: contact(9,.29*j,true)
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
	q.check(not d.caught(s,p) and q.on_floor(p.position) and Staff.phase(p.position)<1. and not d.sounding.gate.disabled,"closed wall, open uphill route after twelve contacts")
	returned(stub,"sounding")
	g.state=before; s=before
	g.ground.sync()
	d.sounding.tick(g)

func cover(key: String):
	var item=g.world.targets[key]
	var spot=L.seated(item.position)+item.front*1.203
	q.face_at(spot,item.position)
	var aimed=p.aim_target()==key and g._near(p,key,Contact.REACH)
	q.check(aimed and q.on_floor(spot) and q.free_at(spot+Vector3.UP*.05),"contact face, reach and clear floor "+key)

func press_contact(key: String):
	cover(key)
	p.station_latched=false; p.hold_progress=0.
	s.elapsed+=.67
	d.contact.hold(g,p,key,Contact.HOLD+.04)
	p.station_latched=false

func projections():
	var t=Contact.THRESHOLD
	p.focus_blocked=false
	q.face_at(t+Vector3.BACK*1.818,t+Vector3(0,1.45,5.139))
	d.contact.tick(g)
	if not q.check(d.caught(s,p) and s.imprints.has("negative"),"gallery demands a manual check"): return
	for key in d.contact.targets: cover(key)
	var revision=p.position_revision
	for z in [.132,-.132,-10.132,4.868,5.132,16.132,1.5]:
		var at=t+Vector3.BACK*Contact.WIDTH*z
		q.face_at(at,at+Vector3.BACK)
		s.elapsed+=2.713
		d.contact.tick(g); d.spans.sync(g)
		await q.physics_frame
		floor_in_section(at,Passage.PRINT)
		q.check(d.caught(s,p) and p.position==at and p.position_revision==revision and not s.imprints.has("seams"),"continuous glass aisle "+str(z))
	clip("negative",t+Vector3.BACK*Contact.WIDTH*1.5+Vector3(-1.468,1.667,-.651),Vector3.RIGHT,Vector2(630,630))
	var id=s.imprints.negative.index
	var correct=Contact.RELEASE+str(id)
	press_contact(correct)
	q.check(d.caught(s,p),"cannot clear a film with the lamps on")
	press_contact(Contact.SHUNT+"1")
	if not q.check(s.imprints.negative.has("dark"),"break circuit in front of actual switch"): return
	s.elapsed+=Contact.DEVELOP+.11
	d.contact.display(g)
	q.check(d.contact.panes.all(func(row):return row.sheet.visible) and d.contact.panes[id].film.get_shader_parameter("residual")>.9,"develop five films, one duplicate")
	press_contact(Contact.RELEASE+str((id+1)%Contact.ROWS))
	q.check(d.caught(s,p) and s.imprints.negative.index==id,"reject a clean exposed negative, no re-roll")
	var saved=s.duplicate(true)
	Resume.resume(saved)
	s=saved; g.state=s
	q.check(s.imprints.negative.has("dark") and not s.imprints.negative.has("aisle"),"readable after a change of operator")
	Passage.enter(s,p,Passage.PRINT)
	press_contact(correct)
	s.elapsed+=4.
	d.spans.release(g); d.spans.sync(g)
	d.contact.display(g)
	q.check(not d.caught(s,p) and d.contact.panes.all(func(row):return not row.sheet.visible),"clear the travelling print before the desk")
	var exit_point=t+Vector3.BACK*(Contact.ROWS*Contact.WIDTH-.4)
	p.position=exit_point
	d.contact.tick(g)
	q.check(p.position.is_equal_approx(exit_point) and q.free_at(exit_point+Vector3.UP*.05),"last stile no longer repeats")

func records():
	s.power_done=true; s.reception_done=true; s.orders[Seal.LOCK].done=true
	s.facility_done={}
	var legacy=s.duplicate(true)
	legacy.erase("section_file")
	q.check(not Seal.sealed(s) and Seal.sealed(legacy),"new chain only on fresh admissions")
	for a in File.SECOND:
		for b in File.THIRD:
			var alternate=s.duplicate(true)
			alternate.facility_done[b]=true
			q.check(not Seal.sealed(alternate),"depth alone does not authenticate a caller")
			alternate.facility_done[a]=true
			q.check(Seal.sealed(alternate),"independent evidence "+a+" / "+b)
	var west=L.ground(-19.81,-60.)
	q.face_at(west,File.END+Vector3.UP*1.6)
	File.tick(g)
	q.check(not s.section_file.has("knock"),"panel silent without witnesses")
	for job in ["facility_office","facility_dense"]:
		s.facility_done[job]=true
		File.evidence(g,job)
	File.tick(g)
	s.elapsed+=2.
	File.tick(g)
	q.check(s.section_file.has("knock") and not s.section_file.has("opened") and not g.clear_line(west+Vector3.UP,west+Vector3(-3,1,0)),"a watched wall is still solid")
	# A second observer can face the wall during the whole opening stroke.
	var bystander=preload("res://scripts/player.gd").new()
	bystander.peer_id=975
	bystander.position=west+Vector3.BACK*.72
	bystander.target_yaw=PI*.5
	g.players[bystander.peer_id]=bystander
	var practice=g.practice
	g.practice=true
	q.face_at(west,west+Vector3(2,1.6,0))
	File.tick(g)
	g.players.erase(bystander.peer_id); bystander.free(); g.practice=practice
	s.elapsed+=2.; d.records.display(g)
	await q.physics_frame; await q.physics_frame
	if not q.check(s.section_file.has("opened") and g.clear_line(west+Vector3.UP,west+Vector3(-3,1,0)),"back to wall opens the actual passage"): return
	survey(L.STRAIGHTS[1])
	var inside=L.ground(-33.89,-54.)
	q.face_at(inside,inside+Vector3.UP*1.6+Vector3.BACK)
	var time=s.remaining
	File.tick(g); File.tick(g)
	q.check(s.section_file.has("entered") and is_equal_approx(s.remaining,time+64.) and g.monitoring.region(inside)==-1,"hidden floor is off-grid, allowance once")
	await projections()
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
		var mark=g.world.targets[key].position
		q.face_at(L.ground(mark.x,mark.z-1.41),mark)
		p.station_latched=false
		File.tick(g)
		q.check(p.aim_target()==key and g._near(p,key,File.REACH),"real glass service slot "+key)
		if key==File.KEYS[2]: case_history(key,mark)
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
		var next=g.world.targets[other].position
		q.face_at(L.ground(next.x,next.z-1.41),next)
		p.station_latched=false
		File.hold(g,p,other,File.HOLD+.1)
		var saved=s.duplicate(true)
		Resume.resume(saved)
		q.check(saved.section_file.get("choice","")==choice and is_equal_approx(s.remaining,before.remaining+(120. if choice=="sign" else .0)),"mutually exclusive, persistent return "+key)
		s.elapsed+=8.; d.records.display(g)
		var side=0 if choice=="retire" else 1
		q.check(d.records.shafts.all(func(bay):return bay.get_child(side).visible) and g.clear_line(west+Vector3.UP,west+Vector3(-3,1,0)),"return windows leave egress open "+choice)
		q.check(d.records.release.receipt.visible==(choice=="retire"),"withdraw/sign cannot move the shear "+key)
		if choice=="retire":
			var census=preload("res://scripts/campaign/safe07_census.gd")
			saved.imprints["headcount"]={"n":1,"was":0,"change":saved.elapsed-.5}
			saved.imprints["rollcall"]=saved.elapsed
			saved.elapsed+=1.62
			q.check(census.stroke(saved,0).y==1 and census.stroke(saved,1).y==1,"no extra passenger on either wheel")
		g.state=before; s=before
	g.campaign.public=campaign

func case_history(key: String,mark: Vector3):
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
		var point=October.RETURN+Vector3.RIGHT*October.STEP*i+October.FOCUS
		var where=L.seated(point+Vector3.BACK*1.14)
		var tag=File.October.TAGS[i]
		q.check(q.on_floor(where) and q.free_at(where+Vector3.UP*.05),"review floor "+tag)
		q.face_at(where,point)
		var copy=File.October.COPIES[i]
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
	q.face_at(L.ground(mark.x,mark.z-1.41),mark)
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
	var target=g.world.targets[File.PALM].position
	q.face_at(L.ground(target.x,target.z-1.41),target)
	q.check(p.aim_target()==File.PALM and g._near(p,File.PALM,File.REACH),"real left-hand thumbwheel")

func phone_trial():
	var key=File.KEYS[0]
	var mark=g.world.targets[key].position
	q.face_at(L.ground(mark.x,mark.z-1.41),mark)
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
	guest.position=L.ground(mark.x,mark.z-1.28)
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
	q.face_at(L.ground(mark.x,mark.z-1.4),mark)
	p.station_latched=false
	File.hold(g,p,key,File.HOLD+.1)
	q.check(not s.section_file.has("offer"),"a witness cannot override the resident")
	at_pad()
	File.hold(g,guest,key,File.HOLD+.1)
	s.elapsed+=1.
	if q.check(s.section_file.get("offer",{}).get("pair",false),"resident controls lever"):
		p.station_latched=false; p.task_hold=true; p.task_target=File.PALM; p.hold_key=File.PALM
		File.hold(g,p,File.PALM,.78)
		guest.task_hold=false
		File.tick(g)
		q.check(not s.section_file.has("offer") and not s.section_file.has("choice") and p.hold_progress==.0,"releasing lever vetoes a partial countersignature")
		p.task_hold=false; p.hold_key=""; p.task_target=""
		guest.task_hold=true; guest.station_latched=false
		File.hold(g,guest,key,File.HOLD+.1)
		guest.downed=true
		File.tick(g)
		q.check(not s.section_file.has("offer") and not File.paired(g,p) and File.owner(g)==0,"incapacity drops proposal, not a vote")
		guest.downed=false; guest.station_latched=false
		File.hold(g,guest,key,File.HOLD+.1)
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
