extends RefCounted
## A bounded union of occupied neighbourhoods. Only remote, unoccupied
## pieces move. The client builds its own sightline; the host also keeps
## collision ahead of every accepted movement sample.
const Seam=preload("res://scripts/campaign/safe07_seam.gd")
const W=preload("res://scripts/campaign/safe07_walk.gd")
const Span=preload("res://scripts/campaign/safe07_extension.gd")
const Display=preload("res://scripts/campaign/section_display.gd")
const Layers=preload("res://scripts/render_layers.gd")
var root: Node3D
var inks={}
var pieces={}
var last={}
var occupied=false
var view=-1
var watching=0
var horizon=Vector2i(-1,0)
var beams=[]
var seen={}
var deposits=-2
var drift: MultiMeshInstance3D
var eye: Camera3D
var prior: Environment
var mist: Environment
var span_feed=-1.

func fit(map: Node3D,depth):
	root=Node3D.new()
	root.name="ContinuousSections"
	map.add_child(root)
	for id in 2:
		var bit=W.view(id)
		Span.mark(depth.risers[id],bit)
		Span.mark(depth.folds.manifold.banks[id].sheet,bit)
	for desk in depth.refund.counters: Span.mark(desk.rig,W.view(W.RETURN))
	for rail in depth.refund.rails: Span.mark(rail,W.view(W.RETURN))
	Span.mark(depth.contact.stations,W.view(W.PRINT))
	for item in depth.contact.shared: Span.mark(item,W.view(W.PRINT))
	# Two travelling pools of reflected light, not a full-screen overlay.
	for side in 2:
		var light=OmniLight3D.new()
		light.omni_range=4.78
		light.omni_attenuation=1.22
		light.hide()
		root.add_child(light)
		beams.append(light)

static func central(key: Vector2i) -> bool:
	return key.x==W.PRINT and key.y>=0 and key.y<W.BLOCKS
# An identical extrusion is reusable, a different number or control is
# not. Keep all five films numbered and both endless stairs phase-locked.
static func pattern(key: Vector2i) -> Vector2i:
	var k=0
	match key.x:
		W.MAIN,W.WEST: k=int(key.y==0)
		W.RETURN: k=posmod(-key.y,3)
		W.PRINT: k=posmod(key.y,W.BLOCKS)+(0 if central(key) else W.BLOCKS)
	return Vector2i(key.x,k)

func arrange(game,centres: Dictionary):
	span_feed=-1.
	var needed={}
	for key in centres:
		var reach=centres[key]
		for i in range(key.y-reach,key.y+reach+1):
			needed[Vector2i(key.x,i)]=true
	# An observer may see farther than the host's two collision bays,
	# or have no physical bays at all on a client. Keep the old union
	# of real supports intact; extra spans are scenery only.
	if horizon.x>=0:
		var radius=Span.RADII[horizon.x]
		for i in range(horizon.y-radius,horizon.y+radius+1):
			var key=Vector2i(horizon.x,i)
			if not needed.has(key): needed[key]=false
	var spare={}
	var models={}
	for key in pieces.keys():
		var type=pattern(key)
		if needed.has(key):
			models[type]=pieces[key]
		else:
			if not spare.has(type): spare[type]=[]
			spare[type].append(pieces[key])
			pieces.erase(key)
	for key in needed:
		if pieces.has(key): continue
		var id=key.x
		var type=pattern(key)
		var part: Node3D
		if spare.has(type) and not spare[type].is_empty():
			part=spare[type].pop_back()
		elif models.has(type):
			part=models[type].duplicate(0)
			root.add_child(part)
		else:
			if not inks.has(id): inks[id]=Span.driver(id)
			part=Span.make(root,game.world.layout.floors[3],id,inks[id],type.y)
			part.set_meta("finishes",Display.collect_finishes(part.get_child(0)))
			if id in [W.MAIN,W.WEST]: game.world.depth.folds.flows[id].extend(part)
		part.position=Span.stride(id)*key.y
		part.reset_physics_interpolation()
		# Duplicated bays share finishes but have their own light nodes.
		part.set_meta("lamps",part.find_children("*","OmniLight3D",true,false))
		models[type]=part
		pieces[key]=part
	for pool in spare.values():
		for old in pool: old.free()
	for key in pieces:
		var part=pieces[key]
		part.visible=key.x==view
		# This may also be a reused visual bay becoming real support.
		var body=part.get_child(0).get_node("Structure")
		var layer=W.mask(key.x) if needed[key] else 0
		if body.collision_layer!=layer: body.collision_layer=layer

func release(game):
	var s=game.state
	var book=s.get("imprints",{})
	var walks=book.get("walks",{})
	for peer in walks.keys():
		var id=walks[peer]
		var p=game.players.get(peer)
		var row=W.record(book,id,peer)
		if not p or p.captured or p.dev_flying or p.dev_noclip or row.is_empty():
			walks.erase(peer)
			for table in ["reels","aisle","readers"]:
				row.get(table,{}).erase(peer)
			continue
		p.safe_until=maxf(p.safe_until,s.elapsed+2.4)
		if not row.has(W.CLOSED[id]) or not W.common(id,p.position): continue
		if not p.local and not W.common(id,p.last_safe): continue
		if id==W.RETURN and s.elapsed-book.refund.released<Span.Refund.CUT: continue
		if id==W.STAFF and s.elapsed-book.sounding.restored<Span.Staff.CUT: continue
		# Settle the return light on the original machine. A walker can
		# leave immediately; don't hold movement for an animation.
		var age=s.elapsed-row[W.CLOSED[id]]
		if age<1.32 and p.velocity.length_squared()<.12: continue
		if id in [W.MAIN,W.WEST] and W.offset(row)!=Vector3.ZERO:
			Seam.relocate(game,p,p.position+W.offset(row))
		walks.erase(peer)
	if walks.is_empty(): book.erase("walks")

func sync(game):
	var active=game.state.get("imprints",{}).has("walks") and not game.subway.active() and not game.campaign.active
	if not active and not occupied:
		if deposits!=game.ground.rendered: witnesses(game)
		return
	occupied=active
	var centres={}
	var s=game.state
	for p in game.players.values():
		var id=W.lane(s,p) if active else -1
		if id<0:
			if p.collision_mask & W.BITS: p.collision_mask=9
			if p.collision_layer & W.ACTORS: p.collision_layer=2
			continue
		if p.collision_mask!=W.mask(id):
			p.collision_mask=W.mask(id)
			p.collision_layer=W.peers(p)
		if not game.authority and not p.local: continue
		var centre=Span.index(id,p.position)
		var key=Vector2i(id,centre)
		centres[key]=maxi(centres.get(key,0),Span.RADII[id] if p.local else 2)
	project(game,centres)

# A cycle, disconnect or rescue can arrive after the last fixed tick.
# Refresh only the presentation, retaining every physical centre.
func observe(game):
	if occupied and watching!=game.spectator.target_id: project(game,last)

func project(game,centres: Dictionary):
	var person=W.viewer(game)
	var lane=W.lane(game.state,person) if occupied and is_instance_valid(person) else -1
	watching=person.peer_id if is_instance_valid(person) and not person.local else 0
	var next=Vector2i(lane,Span.index(lane,person.position)) if watching and lane>=0 else Vector2i(-1,0)
	var lens=game.spectator.camera if watching else person.camera if lane>=0 else null
	if view!=lane or (lane>=0 and eye!=lens): atmosphere(game,lane,lens)
	if last!=centres or view!=lane or horizon!=next:
		last=centres; view=lane; horizon=next
		arrange(game,centres)
		for light in beams: light.visible=view>=0
	witnesses(game)

func witnesses(game):
	# Keep each rig and its animation. An overlapping public corridor
	# must not show visitors or loose objects from a different section.
	var desired={}
	if occupied:
		for p in game.players.values():
			var id=W.lane(game.state,p)
			if id>=0 and (not p.local or watching): desired[p.avatar]=id
	# A party can be completely outside a puzzle before it is solved.
	# Never reveal its loose objects against an overlapping public floor.
	deposits=game.ground.rendered
	for key in game.ground.visuals:
		var id=game.state.get("ground",{}).get(key,{}).get("walk",-1)
		if id>=0: desired[game.ground.visuals[key]]=id
	for rig in seen.keys():
		var prior_mask=seen[rig]
		if desired.has(rig) and prior_mask.id==desired[rig] and prior_mask.view==view: continue
		for item in prior_mask.meshes:
			if is_instance_valid(item): Layers.set_mask(item,prior_mask.meshes[item])
		seen.erase(rig)
	for rig in desired:
		if seen.has(rig): continue
		var mask=W.view(view) if desired[rig]==view else 0
		var meshes=rig.find_children("*","GeometryInstance3D",true,false)
		if rig is GeometryInstance3D: meshes.append(rig)
		var original={}
		for item in meshes:
			original[item]=item.layers
			Layers.set_mask(item,mask)
		seen[rig]={"id":desired[rig],"view":view,"meshes":original}

func atmosphere(game,id: int,lens: Camera3D):
	if is_instance_valid(eye) and eye.environment==mist: eye.environment=prior
	eye=lens if id>=0 else null
	if eye:
		prior=game.local_player.camera.environment
		# A same-walk handoff changes the lens, not the loaded room.
		if view==id:
			eye.environment=mist if mist else prior
			return
		eye.environment=prior
	mist=null
	if drift:
		drift.free()
		drift=null
	if id<0: return
	var env=prior if prior else eye.get_world_3d().environment
	if env:
		# The isolated camera sees a bank of density before the furthest
		# live span. CCTV and other visitors keep the original exposure.
		mist=env.duplicate()
		mist.fog_enabled=true
		mist.fog_light_color=Color("252437") if id in [W.MAIN,W.WEST,W.PRINT] else Color("371f26")
		mist.fog_light_energy=.47
		mist.fog_density=.094
		mist.fog_sky_affect=1.
		eye.environment=mist
	if id!=W.RETURN: return
	# Torn, carbon-backed number slips. One shared casting, not a
	# particle emitter that starts over when its bay gets recycled.
	var stamp=preload("res://scripts/campaign/residential_mesh.gd").new()
	stamp.box(Vector3.ZERO,Vector3(.087,.002,.158),Color("ffedc8"))
	for side in [-1,1]:
		stamp.box(Vector3(0,.001*side,-.052),Vector3(.078,.001,.024),Color("d33015"))
		for j in 5:
			stamp.box(Vector3(-.007,.001*side,.015*j-.021),Vector3(.051,.001,.004),Color("473f46"))
	drift=MultiMeshInstance3D.new()
	drift.layers=W.view(id)
	drift.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var particles=MultiMesh.new()
	particles.transform_format=MultiMesh.TRANSFORM_3D
	particles.mesh=stamp.bake()
	particles.instance_count=36
	drift.multimesh=particles
	root.add_child(drift)

func ticket_drift(at: Vector3,row: Dictionary,now: float):
	if not drift: return
	var mm=drift.multimesh
	var t=now-row.at
	var fall=now-row.get("released",INF)
	if fall>1.1:
		drift.hide()
		return
	drift.show()
	var collapse=1.-smoothstep(.17,1.02,fall)
	for i in mm.instance_count:
		# The vent above each third window blows the printed copies
		# back along the ceiling against the travelling light.
		var seed=i*.618034
		var angle=TAU*seed
		var x=Span.Refund.START.x+seed*4.6-t*(2.41+.34*cos(angle))
		var dx=fposmod(x-at.x+12.,24.)-12.
		var twist=t*2.94+angle
		var pos=Vector3(at.x+dx,Span.Refund.START.y+2.33+.36*sin(twist),Span.Refund.START.z+3.45+.91*cos(twist))
		var basis=Basis(Vector3.UP,twist)*Basis(Vector3.RIGHT,angle+t*4.)
		var scale=collapse*smoothstep(1.1,2.36,absf(dx))*(1.-smoothstep(9.5,11.9,absf(dx)))
		pos.y-=2.4*(1.-collapse)
		mm.set_instance_transform(i,Transform3D(basis.scaled(Vector3.ONE*maxf(.001,scale)),pos))

func display(game):
	if view<0 or not inks.has(view): return
	var supply=game.world.display
	if supply.feed!=span_feed:
		span_feed=supply.feed
		for part in pieces.values():
			Display.set_finishes(part.get_meta("finishes"),span_feed)
			for lamp in part.get_meta("lamps"):
				lamp.light_energy=lamp.get_meta("nominal")*lerpf(.13,1.,span_feed)
		if mist:
			mist.ambient_light_energy=supply.air.ambient_light_energy
			mist.reflected_light_source=supply.air.reflected_light_source
			mist.volumetric_fog_ambient_inject=supply.air.volumetric_fog_ambient_inject
			mist.background_energy_multiplier=supply.air.background_energy_multiplier
			mist.fog_light_energy=lerpf(.11,.47,span_feed)
	var s=game.state
	var now=s.elapsed
	var person=W.viewer(game)
	if not is_instance_valid(person): return
	var row=W.record(s.get("imprints",{}),view,person.peer_id)
	if not row.has("at"): return
	var t=now-row.at
	var age=now-row.get(W.CLOSED[view],INF)
	var at=person.position
	ticket_drift(at,row,now)
	var origin=Span.origin(view)
	var axis=Span.AXES[view]
	var here=axis.dot(at-origin)
	var on_stairs=view in [W.MAIN,W.WEST]
	var travel=(minf(now,row.get("stilled",INF))-row.at if on_stairs else t)*6.42
	var returning=age>=.0
	var wave=absf(here)+9.-age*12. if returning else -10.
	var ink=inks[view]
	ink.set_shader_parameter("inward",returning)
	ink.set_shader_parameter("travel",fposmod(age*6.42 if returning else travel,32.))
	ink.set_shader_parameter("return_wave",wave)
	var color=Color(Span.INKS[view])
	var dark=view==W.PRINT and row.has("dark") and not returning
	for i in 2:
		var light=beams[i]
		var ahead=fposmod(travel+(here if on_stairs else -absf(here))+16.,32.)-16.
		if returning:
			ahead=wave-absf(here) if age<1.75 else 16.-fposmod(age*6.42+absf(here)+16.,32.)
		var d=ahead+float(i)*3.26*(1. if returning else -1.)
		var delta=-d if (on_stairs and not returning) or here<0. else d
		var pos=at+axis*delta/axis.length_squared()
		if on_stairs:
			var well=Span.L.WELLS[view]
			var arc=-pos.y*PI/Span.L.HALF
			pos.x=well.x+1.484*clampf(1.92*sin(arc),-1.,1.)
			pos.z=well.z+4.54+2.429*cos(arc)
		else:
			pos.y=W.level(view,pos)
			if view==W.PRINT: pos.z=W.INLET.z+2.58
			if view==W.RETURN: pos.z=W.QUEUE.z+2.54
		light.position=pos+Vector3.UP*(.48 if i else 1.96)
		light.light_cull_mask=W.view(view)
		Layers.set_mask(light,W.view(view))
		light.light_color=Color("ffac59") if returning else color
		light.light_energy=(.24 if dark else 2.72 if i==0 else 1.37)*(1.-smoothstep(8.,14.,absf(d)))*lerpf(.32,1.,span_feed)
	if view==W.PRINT:
		var develop=now-row.get("dark",INF)
		var blackout=smoothstep(.132,.284,develop)-smoothstep(1.1,2.533,age)
		for key in pieces:
			if key.x!=view: continue
			var part=pieces[key]
			for lamp in part.get_meta("lamps"):
				lamp.light_energy=lamp.get_meta("nominal")*lerpf(.13,1.,span_feed)*(1.-.981*blackout)
			if central(key): continue
			var lift=part.get_node("Cassette")
			var distance=absf(float(key.y)-2.)*W.GLASS
			var phase=fposmod(travel-distance,32.)
			lift.position.y=2.85*(smoothstep(.0,5.7,phase)-smoothstep(15.,21.,phase))
