extends RefCounted
## A bounded union of occupied neighbourhoods. Only remote, unoccupied
## pieces move. The client builds its own sightline; the host also keeps
## collision ahead of every accepted movement sample.
const Water=preload("res://scripts/campaign/safe07_water.gd")
const W=preload("res://scripts/campaign/safe07_walk.gd")
const Span=preload("res://scripts/campaign/safe07_extension.gd")
const Layers=preload("res://scripts/render_layers.gd")
var root: Node3D
var inks={}
var pieces={}
var last={}
var occupied=false
var view=-1
var beams=[]
var seen={}
var drift: MultiMeshInstance3D
var eye: Camera3D
var prior: Environment
var mist: Environment

func fit(map: Node3D,depth):
	root=Node3D.new()
	root.name="ContinuousSections"
	map.add_child(root)
	for id in 2:
		var bit=W.view(id)
		Span.mark(depth.risers[id],bit)
		Span.mark(depth.datums[id],bit)
		Span.mark(depth.folds.drains[id].thread,bit)
		Span.mark(depth.folds.manifold.banks[id].sheet,bit)
	for desk in depth.refund.counters: Span.mark(desk.rig,W.view(W.RETURN))
	for rail in depth.refund.rails: Span.mark(rail,W.view(W.RETURN))
	Span.mark(depth.contact.stations,W.view(W.PRINT))
	for i in W.BLOCKS: Span.mark(depth.records.frames[i],W.view(W.PRINT))
	for cabinet in depth.records.shafts: Span.mark(cabinet,W.view(W.PRINT))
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

func arrange(game,centres: Dictionary):
	var needed={}
	for key in centres:
		var reach=centres[key]
		for i in range(key.y-reach,key.y+reach+1):
			needed[Vector2i(key.x,i)]=true
	var spare={}
	var models={}
	for key in pieces.keys():
		var type=Vector2i(key.x,int(central(key)))
		if needed.has(key):
			models[type]=pieces[key]
		else:
			if not spare.has(type): spare[type]=[]
			spare[type].append(pieces[key])
			pieces.erase(key)
	for key in needed:
		if pieces.has(key): continue
		var id=key.x
		var type=Vector2i(id,int(central(key)))
		var part: Node3D
		if spare.has(type) and not spare[type].is_empty():
			part=spare[type].pop_back()
		elif models.has(type):
			part=models[type].duplicate(0)
			root.add_child(part)
		else:
			if not inks.has(id): inks[id]=Span.driver(id)
			part=Span.make(root,game.world.checkpoint.stock,id,inks[id],central(key))
		part.position=Span.stride(id)*key.y
		part.reset_physics_interpolation()
		if central(key) and key.y in [1,3] and not part.has_node("Structure/Breaker"):
			var block=CollisionShape3D.new()
			block.name="Breaker"
			block.shape=BoxShape3D.new()
			block.shape.size=Vector3(.474,1.726,.826)
			block.position=W.INLET+Vector3(-1.436,1.374,.482+W.GLASS*.5)
			part.get_node("Structure").add_child(block)
		if part.has_node("Structure/Breaker"): part.get_node("Structure/Breaker").disabled=key.y not in [1,3]
		models[type]=part
		pieces[key]=part
	for pool in spare.values():
		for old in pool: old.free()
	for key in pieces:
		var part=pieces[key]
		part.visible=key.x==view

func release(game):
	var s=game.state
	var book=s.get("imprints",{})
	var walks=book.get("walks",{})
	for peer in walks.keys():
		var id=walks[peer]
		var p=game.players.get(peer)
		if not p or p.captured or p.dev_flying or p.dev_noclip or not book.has(W.BOOKS[id]):
			walks.erase(peer)
			for table in ["landings","reels","aisle","readers"]:
				book.get(W.BOOKS[id],{}).get(table,{}).erase(peer)
			continue
		p.safe_until=maxf(p.safe_until,s.elapsed+2.4)
		if not W.finished(s,id) or not W.common(id,p.position): continue
		if not p.local and not W.common(id,p.last_safe): continue
		if id==W.RETURN and s.elapsed-book.refund.released<Span.Refund.CUT: continue
		if id==W.STAFF and s.elapsed-book.sounding.restored<Span.Staff.CUT: continue
		# Settle the return light on the original machine. A walker can
		# leave immediately; don't hold movement for an animation.
		var age=s.elapsed-book[W.BOOKS[id]][W.CLOSED[id]]
		if age<1.32 and p.velocity.length_squared()<.12: continue
		walks.erase(peer)
	if walks.is_empty(): book.erase("walks")

func sync(game):
	var active=game.state.get("imprints",{}).has("walks") and not game.subway.active() and not game.campaign.active
	if not active and not occupied: return
	occupied=active
	var centres={}
	var local=-1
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
		if p.local: local=id
		if not game.authority and not p.local: continue
		var centre=Span.index(id,p.position)
		var key=Vector2i(id,centre)
		centres[key]=maxi(centres.get(key,0),Span.RADII[id] if p.local else 2)
	if last!=centres or view!=local:
		if view!=local: atmosphere(game,local)
		last=centres; view=local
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
			if not p.local and id>=0: desired[p.avatar]=id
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

func atmosphere(game,id: int):
	if is_instance_valid(eye) and eye.environment==mist: eye.environment=prior
	if drift:
		drift.free()
		drift=null
	if id<0: return
	eye=game.local_player.camera
	prior=eye.environment
	var env=prior if prior else eye.get_world_3d().environment
	if env:
		# The isolated camera sees a bank of density before the furthest
		# live span. CCTV and other visitors keep the original exposure.
		mist=env.duplicate()
		mist.fog_enabled=true
		mist.fog_light_color=Color("183947") if id in [W.MAIN,W.WEST,W.PRINT] else Color("462421")
		mist.fog_light_energy=.52
		mist.fog_density=.081
		mist.fog_sky_affect=1.
		eye.environment=mist
	if id not in [W.RETURN,W.MAIN,W.WEST]: return
	var mesh: Mesh
	if id==W.RETURN:
		# Torn, carbon-backed number slips. One shared casting, not a
		# particle emitter that starts over when its bay gets recycled.
		var stamp=preload("res://scripts/campaign/residential_mesh.gd").new()
		stamp.box(Vector3.ZERO,Vector3(.087,.002,.158),Color("ffedc8"))
		for side in [-1,1]:
			stamp.box(Vector3(0,.001*side,-.052),Vector3(.078,.001,.024),Color("d33015"))
			for j in 5:
				stamp.box(Vector3(-.007,.001*side,.015*j-.021),Vector3(.051,.001,.004),Color("473f46"))
		mesh=stamp.bake()
	else:
		var drop=Water.drop()
		drop.material=Water.lens()
		mesh=drop
	drift=MultiMeshInstance3D.new()
	drift.layers=W.view(id)
	drift.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var particles=MultiMesh.new()
	particles.transform_format=MultiMesh.TRANSFORM_3D
	particles.mesh=mesh
	particles.instance_count=36 if id==W.RETURN else 112
	drift.multimesh=particles
	root.add_child(drift)

func current(at: Vector3,row: Dictionary,now: float):
	if not drift: return
	var mm=drift.multimesh
	var t=now-row.at
	var stop=now-row.get("stilled",INF)
	var fall=now-row.get("restored",row.get("released",INF))
	if fall>1.1:
		drift.hide()
		return
	drift.show()
	if view!=W.RETURN:
		spray(mm,at,t-maxf(.0,stop),stop>=.0,maxf(.0,fall))
		return
	var collapse=1.-smoothstep(.17,1.02,fall)
	for i in mm.instance_count:
		# The vent above each third window blows the printed copies
		# back along the ceiling against the travelling light.
		var seed=i*.618034
		var angle=TAU*seed
		var x=Span.Refund.START.x+seed*4.6-t*(2.41+.34*cos(angle))
		var dx=fposmod(x-at.x+12.,24.)-12.
		var twist=t*2.94+angle
		var pos=Vector3(at.x+dx,Span.Refund.START.y+2.33+.36*sin(twist),Span.Refund.START.z+.86*cos(twist))
		var basis=Basis(Vector3.UP,twist)*Basis(Vector3.RIGHT,angle+t*4.)
		var scale=collapse*smoothstep(1.1,2.36,absf(dx))*(1.-smoothstep(9.5,11.9,absf(dx)))
		pos.y-=2.4*(1.-collapse)
		mm.set_instance_transform(i,Transform3D(basis.scaled(Vector3.ONE*maxf(.001,scale)),pos))

func spray(mm: MultiMesh,at: Vector3,clock: float,held: bool,fall: float):
	# These drops rise off the current flight. Only a distant, faded
	# emitter wraps when walking. Held water keeps its world position.
	var count=0
	for i in mm.instance_count:
		var seed=i*.618034
		var angle=TAU*seed
		var side=1. if i%2 else -1.
		var pace=.43+.37*absf(sin(i*17.3))
		var u=fposmod(seed*13.76+clock*pace,1.)
		var rise=3.71 if view==W.MAIN else 2.55
		var height=rise*u*(.2+.8*u)
		var above=height-4.905*fall*fall
		if above<.0: continue
		var fade=smoothstep(.0,.06,u)*(1.-smoothstep(.94,1.,u))
		var pos=Vector3.ZERO
		if view==W.MAIN:
			var r=W.L.RETURNS[0]
			pos.x=r.x+W.L.RUN*(.5+.45*sin(angle))
			pos.z=r.z+side*(.227+.039*cos(angle+u*3.9))
			var y=W.level(view,pos)+height+W.L.RISE*(i%3)
			var span=3.*W.L.RISE
			var dy=fposmod(y-at.y+span*.5,span)-span*.5
			pos.y=at.y+dy+above-height
			fade*=1.-smoothstep(4.85,span*.5,absf(dy))
		else:
			var dx=fposmod(seed*4.37-u*.106-at.x+9.,18.)-9.
			pos.x=at.x+dx
			pos.z=W.L.STRAIGHTS[0].z+side*(1.115+.04*sin(angle+u*4.))
			pos.y=W.level(view,pos)+above
			fade*=1.-smoothstep(7.5,9.,absf(dx))
		if fade<.07: continue
		var speed=.0 if held else rise*pace*(.2+1.6*u)
		if fall>.0: speed=-9.81*fall
		var width=(.004+.007*absf(sin(angle*1.83)))*fade
		mm.set_instance_transform(count,Water.streak(pos,Vector3.UP*speed,width,.004))
		count+=1
	mm.visible_instance_count=count

func display(game):
	if view<0 or not inks.has(view): return
	var s=game.state
	var row=s.get("imprints",{}).get(W.BOOKS[view],{})
	var now=s.elapsed
	if not row.has("at") or not is_instance_valid(game.local_player): return
	var t=now-row.at
	var age=now-row.get(W.CLOSED[view],INF)
	var at=game.local_player.position
	current(at,row,now)
	var origin=Span.origin(view)
	var axis=Span.AXES[view]
	var here=axis.dot(at-origin)
	var travel=t*6.42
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
		var ahead=fposmod(travel-absf(here)+16.,32.)-16.
		if returning:
			ahead=wave-absf(here) if age<1.75 else 16.-fposmod(age*6.42+absf(here)+16.,32.)
		var d=ahead+float(i)*3.26*(1. if returning else -1.)
		var delta=d*(-1. if here<0. else 1.)
		var pos=at+axis*delta/axis.length_squared()
		if view==W.MAIN:
			pos.x=Span.L.RETURNS[0].x+Span.L.RUN*.5+1.71*cos((here+delta)*PI/5.21)
			pos.z=Span.L.RETURNS[0].z+(.91 if i else -.91)
		else:
			pos.y=W.level(view,pos)
		light.position=pos+Vector3.UP*(.48 if i else 1.96)
		light.light_cull_mask=W.view(view)
		Layers.set_mask(light,W.view(view))
		light.light_color=Color("ffac59") if returning else color
		light.light_energy=(.24 if dark else 2.72 if i==0 else 1.37)*(1.-smoothstep(8.,14.,absf(d)))
	if view==W.PRINT:
		for key in pieces:
			if key.x!=view or central(key): continue
			var lift=pieces[key].get_node("Cassette")
			var distance=absf(float(key.y)-2.)*W.GLASS
			var phase=fposmod(travel-distance,32.)
			lift.position.y=2.85*(smoothstep(.0,5.7,phase)-smoothstep(15.,21.,phase))
