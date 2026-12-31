extends RefCounted
const FieldInput=preload("res://scripts/field_mouse.gd")
## The host records physical observation, independent checks and passenger
## custody. Ride time advances only while the current roster remains aboard.
const BINDINGS={"underground_window":"five_evac_steps","underground_bridge":"five_evac_bridge","station_receiver":"five_evac_receiver","station_phone":"five_evac_phone","station_terminal":"five_evac_terminal","train_door":"five_evac_train","station_medic":"five_evac_medic","train_interior":"five_evac_inside"}
const Space=preload("res://scripts/campaign/campaign_space.gd")
const Library=preload("res://scripts/asset_library.gd")
const Release=preload("res://scripts/campaign/platform_release.gd")
const Checks=preload("res://scripts/campaign/five_day_evacuation_checks.gd")
const Stranger=preload("res://scripts/campaign/last_passenger.gd")
var stranger
const Call=preload("res://scripts/campaign/yellow_line_call.gd")
const Departure=preload("res://scripts/campaign/five_day_train_departure.gd")
var lane
var transfer
var journey=preload("res://scripts/campaign/night_transfer.gd").new()
var route=preload("res://scripts/campaign/five_day_evacuation_route.gd").new()
var observation=preload("res://scripts/campaign/five_day_evacuation_observation.gd").new()
var receiver=preload("res://scripts/campaign/five_day_station_receiver.gd").new()
var _world: WeakRef
var w:
	get: return _world.get_ref() if _world else null
var c
var props: Node3D
var counter: Node3D
const Station=preload("res://scripts/campaign/huaiyin_station.gd")
var signs={}
var staff=[]
var observed={}
var train_copy: MeshInstance3D
var train_source: MeshInstance3D
var train_layers={}
var door_records=[]
var interior: AABB
var entry: Vector3
var bridge: Vector3
var bar: StaticBody3D
var threshold: MeshInstance3D
var train_frame: Node3D
var windows
var keepsake
var transit_masks={}
var train_parts=[]
var last_offset=0.0
var transit_pulse=0.0
var train_original_visible=true
var journey_lights=[]
var sound_boarded=false
var sound_departed=false
var sound_arrived=false
var pa_speaker: Node3D
var record_key=""
var station_solids=[]
var waiting_signature=""
var ride=preload("res://scripts/campaign/five_day_train_ride.gd").new()
var platform_link: NavigationLink3D
var train_doors=[]
var door_open=0.0
var doors_initialized=false
var visuals_initialized=false
var visuals_active=false
func active(view: Dictionary) -> bool: return view.get("five_day",{}).get("event","") in ["E-01","E-02"] and view.get("stage","")=="home"
func state() -> Dictionary: return c.model.data.five_day.world.get("evacuation",{})
func setup(world):
	for job in setup_steps(world): job.call()

func setup_steps(world) -> Array:
	var steps=Vector3(-9,-10,-30) if Space.active(world.c) else Vector3(-2.15,-9.305532,-35)
	return [register_counter.bind(world,steps),build_checkpoint,fit_counter,fit_waiting_area,
		fit_desk.bind(-1.2),fit_desk.bind(1.2),fit_phone,fit_attendant.bind(0),fit_attendant.bind(1),
		receiver.setup.bind(self),build_train,connect_platform,fit_lane.bind(steps),fit_transfer,
		journey.setup.bind(self),observation.setup.bind(self)]

func register_counter(world,steps: Vector3):
	visuals_initialized=false; visuals_active=false
	_world=weakref(world); c=w.c; observed={}; signs={}; staff=[]; train_layers={}; door_records=[]
	props=Node3D.new(); props.name="DawnEvacuation"; w.root.add_child(props)
	bridge=Vector3(-18,-10,-45) if Space.active(c) else Vector3(-15,-9.305532,-55.5)
	for row in [["five_evac_steps","铁门观察位",steps],["five_evac_bridge","浅水桥 · 全员传递物资",bridge]]:
		w.anchor(row[0],row[1],row[2]+Vector3(0,1.1,0),row[2])
	# Register personnel, phones, inspection cameras and the queue to the
	# same service window. Its local +Z is always the passenger side.
	counter=Node3D.new(); counter.name="TransferDesk"; props.add_child(counter)
	if Space.active(c):
		counter.position=Space.point(c,"B10",Vector3(20,-10.05139,-73.48))
	else:
		counter.position=Station.COUNTER
		counter.rotation.y=PI
	# Keep the staff's face, hands and desk stand in one hit box each.
	# The phone and CRT get their own, disjoint boxes above the sill.
	for row in [
		["five_evac_receiver","接应员",Vector3(-.47,1.39,0),Vector3(-.38,0,2.43),Vector3(.89,.86,.4)],
		["five_evac_phone","社区电话",Vector3(-1.2,.96,-.17),Vector3(-1.2,0,1.42),Vector3(.54,.34,.45)],
		["five_evac_terminal","列车终端",Vector3(1.2,1.05,-.13),Vector3(1.2,0,1.42),Vector3(.52,.44,.34)],
		["five_evac_medic","护士",Vector3(.47,1.39,0),Vector3(.39,0,1.92),Vector3(.89,.86,.4)]]:
		w.anchor(row[0],row[1],counter.transform*row[2],counter.transform*row[3])
		c.targets[row[0]].get_child(0).shape.size=row[4]
	station_solids=[]

func fit_counter():
	preload("res://scripts/campaign/line_fittings.gd").transfer(counter)
	if not Space.active(c):
		station_solids.append(Station.service_window(counter))

func fit_waiting_area():
	if not Space.active(c):
		station_solids.append_array(Station.waiting_area(props))

func fit_desk(x: float):
	var desk=Library.new().instantiate("office/desk2_weathered"); counter.add_child(desk); var bounds=Library.new().bounds(desk)
	desk.scale=Vector3(1.4,.78,.65)/bounds.size; desk.position=Vector3(x,0,-.35)-Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)*desk.scale
	if Space.active(c):
		for mesh in desk.find_children("*","MeshInstance3D",true,false): station_solids.append(collision_for(mesh))

func fit_phone():
	var extension=preload("res://scripts/campaign/five_day_assets.gd").instantiate("evac_callback_phone")
	counter.add_child(extension)
	extension.position=Vector3(-1.18,.783,-.29)
	label("terminal_screen","",Vector3(1.2,1.062,-.122))
	signs.terminal_screen.billboard=BaseMaterial3D.BILLBOARD_DISABLED
	signs.terminal_screen.outline_size=0

func fit_attendant(i: int):
	var actor=load("res://scripts/staff_avatar.gd").new(); counter.add_child(actor); actor.build(false,i,"cast/psx/Character_24_Female_Doctor" if i==1 else "cast/psx/Character_17_Police"); actor.position=Vector3(-.39+i*.78,0,-.51); staff.append(actor)

func connect_platform():
	# The baked station still contains the old closed end cap. Join the two
	# real standing-floor polygons through the opened passage, rather than
	# letting its path detour onto the rail-edge lip. A link only supplies
	# guidance; players still traverse every metre with normal collisions.
	platform_link=NavigationLink3D.new(); platform_link.name="OriginalStandingPlatformPassage"
	props.add_child(platform_link); platform_link.bidirectional=true; platform_link.enabled=false
	platform_link.start_position=Vector3(23,-10.0,-74)
	platform_link.end_position=Vector3(entry.x,-10.0,-74)
	platform_link.set_navigation_map(c.map.get_node("Navigation").neighborhood_map)
	route.setup(self)

func fit_lane(steps: Vector3):
	lane=preload("res://scripts/campaign/maintenance_lane.gd").new()
	lane.build(self,steps)

func fit_transfer():
	transfer=preload("res://scripts/campaign/transfer_station.gd").new()
	transfer.build(self,counter.position)

func build_checkpoint():
	# Fill light for the staff. TransferStation lights only the active bay.
	var rig=counter
	var metal=StandardMaterial3D.new(); metal.albedo_color=Color("2b4242"); metal.roughness=.64
	var tube=StandardMaterial3D.new(); tube.albedo_color=Color("fff2c3")
	tube.emission_enabled=true; tube.emission=Color("fff2c3"); tube.emission_energy_multiplier=1.6
	fitting(rig,Vector3(0,2.21,-.32),Vector3(4.05,.43,.16),metal)
	for side in [-1,1]:
		fitting(rig,Vector3(side*1.86,1.02,-.6),Vector3(.055,2.04,.055),metal)
		fitting(rig,Vector3(side*1.86,2.08,-.485),Vector3(.055,.08,.30),metal)
		fitting(rig,Vector3(side*.99,1.99,-.287),Vector3(1.8,.035,.071),tube)
		var light=OmniLight3D.new()
		rig.add_child(light); light.position=Vector3(side*.95,1.83,.24)
		light.light_color=Color("ffefcd") if side<0 else Color("d3efed")
		light.light_energy=.51; light.light_specular=.126; light.omni_range=3.6; light.shadow_enabled=false

func fitting(parent: Node3D,at: Vector3,dimensions: Vector3,material: Material):
	var part=MeshInstance3D.new(); part.mesh=BoxMesh.new()
	part.mesh.size=dimensions; part.material_override=material
	parent.add_child(part); part.position=at

func leaf_position(leaf: Dictionary,opening: float) -> Vector3:
	return leaf.closed+Vector3(leaf.side*.74*opening if leaf.boarding else 0.0,0,0)

func build_train():
	train_frame=Node3D.new(); train_frame.name="MovingNativeTrain"; props.add_child(train_frame); train_parts=[]; last_offset=0.0; transit_masks={}
	train_source=c.map.get_node("Underground/B10/subway_car")
	train_original_visible=train_source.visible; journey_lights=[]; sound_boarded=false; sound_departed=false; sound_arrived=false
	var b=Library.new().bounds(train_source,c.map.get_node("Underground/B10").global_transform); b.position-=c.ORIGIN
	# Use the train's actual northern doorway; no train scale or new carriage.
	var best=INF; var selected=AABB()
	for node in c.map.get_node("Underground/B10").get_children():
		if not node is MeshInstance3D or not str(node.name).begins_with("Door"): continue
		var db=node.global_transform*node.mesh.get_aabb(); db.position-=c.ORIGIN
		if not b.grow(.2).has_point(db.get_center()): continue
		door_records.append({"node":node,"visible":node.visible,"layers":{}})
		for body in node.find_children("*","PhysicsBody3D",true,false): door_records[-1].layers[body]=body.collision_layer
		var distance=absf(db.get_center().z-b.end.z)*8+absf(db.get_center().x-b.get_center().x)
		if distance<best: best=distance; selected=db
	# B10's central opening is centred on the carriage, not on the
	# nearest 870 mm leaf. Keep the shell, threshold, paired doors,
	# route and signal on that same datum. The compact stop is offset.
	var compact=Space.active(c)
	var axis=selected.get_center().x if compact and best!=INF else b.get_center().x
	entry=Vector3(axis,-10.00145,b.end.z+.10)
	if not compact: w.false_platform.architecture.fit_doors(axis)
	interior=AABB(Vector3(b.position.x+.8,entry.y-.18,b.position.z+.4),Vector3(b.size.x-1.6,2.4,b.size.z-.8))
	train_copy=train_source.duplicate(); train_frame.add_child(train_copy); train_copy.global_transform=train_source.global_transform
	for record in w.false_platform.train:
		if record.node==train_source or str(record.node.name).begins_with("Door"): continue
		var copy=record.node.duplicate(); train_frame.add_child(copy); copy.global_transform=record.node.global_transform
		train_parts.append({"source":record.node,"visible":record.visible,"layers":record.layers})
	for body in train_source.find_children("*","PhysicsBody3D",true,false): train_layers[body]=body.collision_layer
	# The source shell remains unchanged; only this event's duplicate opens.
	var cut=AABB(c.ORIGIN+Vector3(entry.x-.68,entry.y-.05,b.end.z-.40),Vector3(1.36,2.7 if compact else 2.52,.9))
	preload("res://scripts/campaign/vent_geometry_cut.gd").cut(self,train_copy,cut,false,true)
	train_doors=[]; doors_initialized=false
	for record in door_records:
		var copy=record.node.duplicate(); train_frame.add_child(copy); copy.global_transform=record.node.global_transform
		var bounds=record.node.global_transform*record.node.mesh.get_aabb()
		var boarding=bounds.intersects(cut)
		var bodies=copy.find_children("*","PhysicsBody3D",true,false)
		for body in bodies: body.collision_layer=0 if boarding else 1
		train_doors.append({"node":copy,"closed":copy.position,"boarding":boarding,"side":0.,"bodies":bodies})
	# The open leaves retract into their own pockets.
	var pair=train_doors.filter(func(leaf): return leaf.boarding)
	pair.sort_custom(func(a,b): return (a.node.global_transform*a.node.mesh.get_aabb()).get_center().x<(b.node.global_transform*b.node.mesh.get_aabb()).get_center().x)
	for i in pair.size():
		var leaf=pair[i]
		var bounds: AABB=leaf.node.global_transform*leaf.node.mesh.get_aabb()
		leaf.side=-1. if i==0 else 1.
		leaf.node.global_position.x+=c.ORIGIN.x+entry.x+leaf.side*bounds.size.x*.5-bounds.get_center().x
		leaf.closed=leaf.node.position
	# Bridge only the measured rail gap at the open doorway. The existing
	# platform and carriage floor have different heights; players must have
	# continuous physical support instead of falling onto the track below.
	threshold=MeshInstance3D.new(); threshold.name="BoardingThreshold"; props.add_child(threshold)
	# The native carriage floor is entry.y-.03, 45 mm above the platform.
	# Meet that floor at the inner end of the slab; leaving a lower shelf
	# directly against the cut shell traps its rounded floor contact on exit.
	threshold.position=Vector3(entry.x,entry.y-.09,entry.z+.05)
	var slab=BoxMesh.new(); slab.size=Vector3(1.36 if compact else 1.56,.12,1.0); slab.material=train_source.get_active_material(0); threshold.mesh=slab
	collision_for(threshold)
	if not compact: threshold.mesh=Station.Screens.tread(slab.size)
	# Approach the real label from the public side of the closed glass.
	var approach=entry+Vector3(0,-.04,.65 if compact else 1.96)
	w.anchor("five_evac_train","07 号候车位",entry+Vector3(0,1.25,.20),approach)
	# A carriage-sized interaction contains the camera, so ordinary selection
	# rays starting inside it never hit its surface. Keep passenger custody in
	# the interior AABB and put the usable confirmation on the rear notice.
	var manifest_at=Vector3(entry.x,entry.y+1.2,interior.position.z+.25)
	w.anchor("five_evac_inside","全员登车 / 乘车抵达",manifest_at,Vector3(entry.x,entry.y,interior.get_center().z))
	c.targets.five_evac_inside.get_child(0).shape.size=Vector3(.7,.5,.18)
	signs.five_evac_inside=preload("res://scripts/campaign/line_fittings.gd").baggage(train_frame,entry+Vector3(0,2.127,-.94))
	# Berth 07 stays on the platform between trains.
	c.targets.five_evac_inside.reparent(train_frame,true)
	c.targets.five_evac_inside.set_meta("approach",train_frame.to_local(c.ORIGIN+Vector3(entry.x,entry.y,interior.get_center().z)))
	if c.targets.five_evac_train.get_parent()!=props: c.targets.five_evac_train.reparent(props,true)
	c.targets.five_evac_train.set_meta("approach",props.to_local(c.ORIGIN+approach))
	bar=StaticBody3D.new(); train_frame.add_child(bar); bar.position=entry+Vector3(0,1.2,0); bar.collision_layer=1
	var shape=CollisionShape3D.new(); bar.add_child(shape); shape.shape=BoxShape3D.new(); shape.shape.size=Vector3(1.36 if compact else 1.74,2.4,.12)
	pa_speaker=Node3D.new(); pa_speaker.name="CarriagePASpeaker"; train_frame.add_child(pa_speaker)
	var speaker=w.Assets.instantiate("wired_speaker"); pa_speaker.add_child(speaker)
	var speaker_bounds=Library.new().bounds(speaker)
	speaker.position-=speaker_bounds.get_center()
	pa_speaker.scale=Vector3.ONE*(.23/maxf(speaker_bounds.size.y,.001))
	# B10 has its own recessed lamps on the bore walls. Only the compact
	# layout still needs the free-standing row.
	if compact: compact_lights(b)
	ride.setup(self)
	var center=Vector3(b.get_center().x,entry.y,b.get_center().z)
	preload("res://scripts/campaign/line_fittings.gd").carriage(train_frame,center,0.)
	windows=preload("res://scripts/campaign/rain_carriage.gd").new()
	windows.install(self,center)
	keepsake=preload("res://scripts/campaign/carriage_keepsake.gd").new()
	keepsake.install(train_frame,center)

func compact_lights(b: AABB):
	var housing_material=StandardMaterial3D.new(); housing_material.albedo_color=Color("363b40")
	var glow_material=StandardMaterial3D.new(); glow_material.albedo_color=Color("e9dcc0"); glow_material.emission_enabled=true; glow_material.emission=Color("f4dfb0"); glow_material.emission_energy_multiplier=2.0
	for i in ceili((b.size.x+Departure.DISTANCE+8)/4):
		var fixture=Node3D.new(); props.add_child(fixture); fixture.position=Vector3(b.position.x-4+i*4,entry.y+1.5,b.position.z-.45); fixture.visible=false; journey_lights.append(fixture)
		var housing=MeshInstance3D.new(); fixture.add_child(housing); housing.mesh=BoxMesh.new(); housing.mesh.size=Vector3(.48,.24,.10); housing.material_override=housing_material
		var lens=MeshInstance3D.new(); fixture.add_child(lens); lens.mesh=BoxMesh.new(); lens.mesh.size=Vector3(.40,.16,.025); lens.position.z=.07; lens.material_override=glow_material
		var light=OmniLight3D.new(); fixture.add_child(light); light.position.z=.15; light.light_energy=.7; light.omni_range=3.2; light.light_color=Color("f4dfb0")

func collision_for(mesh: MeshInstance3D):
	var body=StaticBody3D.new(); mesh.add_child(body); var shape=CollisionShape3D.new(); body.add_child(shape); shape.shape=mesh.mesh.create_trimesh_shape()
	return body
func label(key: String,value: String,at: Vector3):
	var n=Label3D.new(); counter.add_child(n); n.font=load("res://assets/fonts/NotoSansCJKsc-Regular.otf"); n.font_size=22; n.pixel_size=.0035; n.billboard=BaseMaterial3D.BILLBOARD_DISABLED; n.position=at; n.text=value; signs[key]=n
func initialize():
	if not active(c.model.data): return
	var f=c.model.data.five_day
	if f.event=="E-01": f.done.erase("sign") # Old saves: only the grille watch unlocks the bridge.
	if state().is_empty():
		f.world.evacuation={"observations":{},"batch":str(f.codes.batch),"section":str(f.codes.section),"answer":str(f.codes.answer),"car":"HY-07-"+str(f.codes.batch),"destination":"SAFE-07","manifest":{},"medical":{},"boarded":false,"ride_seconds":0.0,"departed":false,"arrived":false,"observed_train":false,"municipal_goal":0.0,"metro_goal":0.0}
	# The reception team closes the municipal isolation grille at dawn;
	# the player still watches its actual leaf settle before opening metro.
	if f.event=="E-01" and not f.done.has("observe"): state().municipal_goal=0.0
	# Additive save migration; existing observations and passenger custody survive.
	if not state().has("sources"): state()["sources"]=Checks.create(c)
	if not state().has("route"): state()["route"]=route.create()
	route.adopt_toolbox()
	if not state().has("waiting"): state()["waiting"]=[]
	receiver.initialize()
	state()["live"]={}
	for id in c.game.players:
		var token=c.member_tokens.get(id,"")
		if not token.is_empty(): state().live[str(id)]=token
	# The desk powers the route on a verified callback, before this same
	# snapshot registers the train crew. Also handles saves between checks.
	if f.event=="E-02" and f.done.has("answer") and not f.done.has("terminal") and c.game.authority:
		if w.Rules.settle_station_signal(c.model): effect("E-02","terminal",0)
	journey.initialize(state(),f)
func identity(view: Dictionary,id: int) -> String:
	if c.member_tokens.has(id): return c.member_tokens[id]
	if is_instance_valid(c.game.local_player) and c.game.local_player.peer_id==id: return c.game.reconnect_token.sha256_text()
	return view.get("five_day",{}).get("world",{}).get("evacuation",{}).get("live",{}).get(str(id),"")
func route_waypoints(key: String,from: Vector3) -> Array:
	if c.public.get("five_day",{}).get("event","")!="E-02" or key not in ["five_evac_train","five_evac_inside"] or Space.active(c): return []
	var point=from-c.ORIGIN
	if point.y> -9 or point.x<11 or point.x>entry.x+2: return []
	# Leave the queue by the centre aisle. Avoid both the service window
	# and the structural column at the boarding end.
	var stops=[]
	if point.x<entry.x-.65:
		if absf(point.z-Station.AISLE)>.55:
			stops.append(c.ORIGIN+Vector3(point.x,Station.FLOOR+.025,Station.AISLE))
		stops.append(c.ORIGIN+Vector3(entry.x,Station.FLOOR+.025,Station.AISLE))
	return stops
func input(event: InputEvent) -> bool:
	if not active(c.public): return false
	var code=FieldInput.pressed(event)
	if code==KEY_NONE: return false
	if code==KEY_E and ride.active(c.public) and c.public.five_day.world.evacuation.ride_seconds<Departure.DURATION:
		var choice=ride.action(c.game.local_player,c.public.five_day.world.evacuation)
		if choice!=ride.Aisle.NONE: ride.aisle.interact(choice)
		return true
	if transfer.input(code): return true
	if c.aim()=="pipe" and code in [KEY_E,MOUSE_BUTTON_LEFT]:
		var copy=c.public.five_day.event=="E-01" and not c.public.five_day.done.has("radio")
		if code==(KEY_E if copy else MOUSE_BUTTON_LEFT):
			var missing=w.refuge_radio.recovery(c.public,c.game.local_player.peer_id)
			if not missing.is_empty(): c.message(missing.title); return true
			record_key="pipe"; c.open_panel("five_evac_record"); return true
	if route.input(code): return true
	if code==KEY_E and c.aim()=="five_hatch" and w.underground.hatch_open(c.public.five_day):
		if c.access.shafts.has(w.underground.SHAFT): return true
		if c.game.authority: c.access.request(1,w.underground.DESCENT)
		else: c._access_request.rpc_id(1,w.underground.DESCENT)
		return true
	return false
func travel(s: Dictionary) -> float:
	if not s.get("boarded",false) and s.has("junction"): return journey.Line.displacement(s.junction)
	return Departure.displacement(float(s.get("ride_seconds",0)))
func restore_passenger(id: int):
	if not c.game.authority or not state().get("boarded",false) or state().get("arrived",false): return
	var p=c.game.players.get(id)
	if not is_instance_valid(p): return
	var s=state()
	var token=c.member_tokens.get(id,"")
	if token.is_empty(): return
	if not s.manifest.has(token):
		s.manifest[token]=true
		if not s.has("walkers"): s.walkers={}
		s.walkers[token]=ride.aisle.standing(ride.aisle.center+Vector3(0.,0.,.54),p.yaw)
		# sync_state() follows immediately: a late rider needs their own
		# unclaimed siding before that first snapshot, not on the next tick.
		if s.has("junction"):
			s.junction.film={}
			journey.Line.register(s.junction,[token])
			if s.ride_seconds>=35.: journey.Line.first_stops(s.junction,s.manifest)
	ride.prepare()
	var index=int(s.seats.get(token,-1))
	if index<0 or index>=ride.seats.size(): return
	c.rehouse_player(id,ride.location(s,token,index))
func aboard(p) -> bool:
	return not p.downed and not p.hidden and (not p.traversing or state().get("boarded",false)) and interior.has_point(p.global_position-c.ORIGIN-Vector3(travel(state()),0,0))
func case_aboard(cargo: Dictionary) -> bool:
	# Ground coordinates are 5 cm below the centre of the physical case.
	return cargo.get("mode","")=="ground" and interior.has_point(Vector3(cargo.position[0],cargo.position[1],cargo.position[2])+Vector3.UP*.05)
func all_aboard() -> bool:
	if c.game.players.is_empty(): return false
	if not state().get("boarded",false) and not journey.roster_ready(state()): return false
	for p in c.game.players.values():
		if not aboard(p): return false
	var injured=c.model.data.five_day.injury.get("token","")
	if not injured.is_empty() and injured not in c.member_tokens.values(): return false
	return true
func route_position(pos: Vector3) -> bool:
	if not active(c.model.data) or state().get("boarded",false): return false
	var at=pos-c.ORIGIN
	if route.Passage.active(c.model.data.five_day) and route.passage.in_gallery(at,route.half_width): return true
	return preload("res://scripts/campaign/huaiyin_metro_layout.gd").contains(c.map,pos) or AABB(Vector3(-22,-11,-57),Vector3(27,4,32)).has_point(at)
func restore_position(pos: Vector3,fallback: Vector3) -> Vector3:
	if route.Passage.active(c.model.data.five_day): route.passage.sync(route,true)
	if not Space.active(c): pos=c.ORIGIN+Station.clear_window(pos-c.ORIGIN)
	var local=pos-c.ORIGIN
	# Prefer the actual standing platform over its lower rail-edge lip. A
	# capsule can fit on that lip yet cannot step diagonally back onto the
	# platform; certify the nearby upper floor with the controller's support
	# probe before using it as a recovery landing.
	if local.x>11 and local.x<72 and local.z> -79 and local.z< -70 and local.y< -10.20 and local.y> -10.55:
		for radius in [0.0,.35,.7]:
			for angle in 8:
				var landing=c.ORIGIN+Vector3(local.x+cos(angle*PI/4)*radius,-10.05139,local.z+sin(angle*PI/4)*radius)
				if clear_landing(landing) and is_instance_valid(c.game.local_player) and c.game.local_player.motion_guard.supported(c.game.local_player,landing): return landing
	for radius in [0.0,.35,.7]:
		for angle in 8:
			var next=pos+Vector3(cos(angle*PI/4),0,sin(angle*PI/4))*radius
			if clear_landing(next): return next
	# A saved foot pose on the sloped platform edge may be slightly below the
	# standing floor. Project only onto a nearby real, unobstructed floor;
	# do not send a station checkpoint back to the upstairs bedroom.
	var space=c.game.get_world_3d().direct_space_state
	for radius in [0.0,.35,.7]:
		for angle in 8:
			var next=pos+Vector3(cos(angle*PI/4),0,sin(angle*PI/4))*radius
			var ray=PhysicsRayQueryParameters3D.create(next+Vector3.UP*.6,next-Vector3.UP*.5,9)
			var hit=space.intersect_ray(ray)
			if hit.is_empty() or hit.normal.y<=.65: continue
			var landing=hit.position+Vector3.UP*.025
			if absf(landing.y-pos.y)>.5: continue
			if clear_landing(landing): return landing
	return fallback
func clear_landing(at: Vector3) -> bool:
	if not route_position(at) or not c.residential_space.supported(c,at): return false
	# Match the player's full standing collider rather than the deliberately
	# smaller motion-validation probe, which can fit against a rail edge the
	# real capsule cannot leave after loading.
	var query=c.residential_space.query(at)
	query.shape.radius=.27; query.shape.height=1.72
	query.transform.origin=at+Vector3.UP*.88; query.margin=.005
	if not c.game.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty(): return false
	var player=c.game.local_player
	if is_instance_valid(player):
		var pose=player.global_transform; pose.origin=at
		var hit=KinematicCollision3D.new()
		if player.test_move(pose,Vector3.ZERO,hit,.001,true,8):
			for i in hit.get_collision_count():
				if hit.get_normal(i).y<.65: return false
	return true
func panel(key: String) -> bool:
	if not active(c.public) or key!="five_evac_record": return false
	key=record_key
	var s=c.public.five_day.world.get("evacuation",{})
	if key=="pipe" and not c.actions.gathering and not s.get("sources",{}).is_empty():
		w.refuge_radio.mount("dawn")
		var deck=w.refuge_radio.deck
		for task in w.tasks_for(key):
			if task.id=="radio" and task.mode=="interact":
				deck.button(KEY_E,"E","抄下通行信息",c.request.bind("five_act",c.public.five_day.event+"/"+task.id,task.station),task.title)
		return true
	if not c.actions.gathering:
		if key=="five_evac_phone": preload("res://scripts/campaign/station_handset.gd").new().open(self,key)
		else: preload("res://scripts/campaign/platform_face.gd").new().open(self,key)
	return true
func all_near(at: Vector3,radius: float) -> bool:
	for p in c.game.players.values():
		if p.downed or p.hidden or p.traversing or (p.global_position-c.ORIGIN).distance_to(at)>radius: return false
	return not c.game.players.is_empty()

# Same two distances as the live roll call and the station request. A client
# can explain the wait; only the host checks against the connected identities.
func medical_wait(f: Dictionary,tokens: Array) -> String:
	if f.injury.get("token","") not in tokens: return "等伤者重连"
	var pending=journey.guard("medical",f.world.evacuation)
	if not pending.is_empty(): return pending
	if not f.items.get("medical_record",false) or not f.injury.get("treated",false): return "先包扎伤口，填好伤情卡"
	var target=c.targets.five_evac_medic
	var at=w.approach("station_medic")
	for p in c.game.players.values():
		var who=p.name_tag.left(8)
		if p.downed: return "先扶起"+who
		if p.hidden or p.traversing or p.global_position.distance_to(at)>5. or p.global_position.distance_to(target.global_position)>=5.:
			return "等%s到护士身边"%who
	return ""

func guard(event: String,task: String,id: int) -> String:
	if event not in ["E-01","E-02"]: return ""
	var f=c.model.data.five_day; var s=state(); var token=c.member_tokens.get(id,"")
	if s.is_empty(): return "正式撤离现场尚未准备。"
	if task=="radio":
		var missing=w.refuge_radio.recovery(c.model.data,id)
		if not missing.is_empty(): return missing.title+"。"
	if task=="observe":
		if float(s.observations.get(token,{}).get("clear",0))<3: return "按 Tab 打开手机，在双闸监控里看清两边闸后有没有人。"
		if float(w.underground.state().gates.municipal)>=.01 or float(w.underground.state().gates.metro)>=.01: return "等铁门和栅栏都落到底，再看路上有没有人。"
	if task=="open" and (not w.underground.state().metro_power or not w.underground.state().metro_latched): return "先合上闸门右侧的断路器，转动手轮锁好闸门。"
	if task=="open" and s.route.cargo.mode!="held": return "先"+route.pickup_title(s.route.cargo)+"。"
	if task=="steps" and float(s.observations.get(token,{}).get(task,0))<3: return "请停下来，看清现场目标。"
	if task=="steps" and not s.route.get("gate_secured",false): return "等最后一个人过去、身后的铁门锁上，再停下听脚步。"
	if task=="bridge":
		var reason=route.guard()
		if not reason.is_empty(): return reason
	if task in ["batch","route","answer","terminal","train"]:
		var reason=Checks.mismatch(task,s,f,c.member_tokens.values())
		if not reason.is_empty(): return reason
	if task=="medical": return medical_wait(f,c.member_tokens.values())
	if task in ["train","board","arrive"]:
		var why=journey.guard(task,s)
		if why!="": return why
	if task=="train":
		var rider=c.game.players.get(id)
		if not f.done.has("medical") or not is_instance_valid(rider) or not aboard(rider): return "在 07 号门等车。"
	if task=="answer" and Call.phase(f,c.model.data.total_time)!="reply": return "挂断来电，用登记号码回拨社区。"
	if task in ["board","arrive"]:
		if not Checks.boarding_cleared(f): return "交完伤情卡，到 07 号门等车。"
		if ride.seats.size()!=ride.PLACES: return "请等车内座位准备好。"
		if not all_aboard(): return "等全队和伤者进入车厢后再出发。"
		if task=="board" and not route.boarding_ready(): return "把工具箱带进车厢，关门后会自动收好。"
		if task=="arrive" and (not s.boarded or float(s.ride_seconds)<35): return "列车还在转运途中。"
	return ""
func effect(event: String,task: String,id: int):
	if event not in ["E-01","E-02"]: return
	var s=state(); var f=c.model.data.five_day
	match task:
		"observe": w.underground.state().gates.municipal=0.0
		"open": s.metro_goal=1.0; c.model.data.flags.five_bath_locked=false
		"train": s.observed_train=true
		"bridge": s.route.support=""
		"medical": s.medical=f.world.get("medical_care",{}).get("record",f.injury).duplicate(true)
		"board":
			s.boarded=true; s.departed=true
			for peer in c.game.players: s.manifest[c.member_tokens.get(peer,"")]=true
			ride.board(s); route.stow()
		"arrive": s.arrived=true; journey.clear(); release_passengers()
	if task in ["batch","route","answer","terminal","train"]:
		var source={"batch":"five_evac_receiver","route":"five_evac_entrance","answer":"five_evac_phone","terminal":"five_evac_terminal","train":"five_evac_train"}[task]
		var title={"batch":"接应员证件","route":"入口段号","answer":"社区回电","terminal":"站内终端","train":"车身铭牌"}[task]
		w.Rules.evidence(c.model,"evac_"+task,title,Checks.content(source,s,f))
func release_passengers(notify:=true):
	if not is_instance_valid(c) or not is_instance_valid(c.game):
		transit_masks={}; return
	for p in c.game.players.values(): ride.release(p)
	for id in transit_masks:
		var p=c.game.players.get(id)
		if not is_instance_valid(p): continue
		p.traversing=false; p.collision_mask=transit_masks[id]; p.velocity=Vector3.ZERO; p.campaign_pose_history.clear()
		if notify and c.game.authority and id!=1 and c.game.multiplayer.has_multiplayer_peer() and id in c.game.multiplayer.get_peers(): c._evacuation_release.rpc_id(id)
	transit_masks={}
func tick(delta: float):
	if not active(c.model.data): return
	initialize(); var s=state(); var f=c.model.data.five_day; var dt=clampf(delta,0,.25)
	receiver.tick(dt)
	route.tick(dt)
	for key in ["municipal","metro"]: w.underground.state().gates[key]=move_toward(float(w.underground.state().gates[key]),float(s.get(key+"_goal",0)),dt*.35)
	# Gate controls remain independent. Inspecting one cannot close the other.
	for id in c.game.players:
		var p=c.game.players[id]; var token=c.member_tokens.get(id,"")
		if token.is_empty(): continue
		if not s.observations.has(token): s.observations[token]={}
		var row=s.observations[token]
		if f.event=="E-01":
			if is_instance_valid(lane): lane.scan(p,token,row,f,s,dt)
			if f.done.has("radio") and not f.done.has("observe") and observation.observing(id) and float(w.underground.state().gates.municipal)<.01 and float(w.underground.state().gates.metro)<.01:
				row["clear"]=minf(3.,float(row.get("clear",0))+dt)
	if f.event=="E-02" and not s.boarded: journey.tick(s,dt)
	if f.event=="E-02" and s.boarded and not s.arrived:
		ride.prepare()
		var present={}
		for peer in c.game.players:
			if peer==1 or c.ready_peers.has(peer): present[c.member_tokens.get(peer,"")]=true
		s.waiting=s.manifest.keys().filter(func(token): return not present.has(token))
		if not s.waiting.is_empty():
			ride.aisle.controls.clear()
			var signature="|".join(s.waiting)
			if signature!=waiting_signature:
				waiting_signature=signature
				for peer in c.game.players: c.send_message(int(peer),"转运暂停：等待已登记队员用原身份重连。伤情、座位与物资均保留，不会将伤势转给替代队员。")
			if s.ride_seconds>=35: journey.tick(s,dt)
			return
		waiting_signature=""
		if s.ride_seconds>=35:
			journey.tick(s,dt)
			return
		if not all_aboard(): return
		ride.aisle.tick(self,s,dt)
		ride.Visit.tick(ride,s,dt)
		var limit=Departure.CLOSE_SECONDS if s.card_return.has("visit") else Departure.DURATION
		s.ride_seconds=minf(limit,float(s.ride_seconds)+dt)
		Departure.announce(c.model,s)
		if float(s.ride_seconds)>=5: s.card_return.returned=true
		transit_pulse-=dt
		for peer in c.game.players:
			var p=c.game.players[peer]
			if not transit_masks.has(peer): transit_masks[peer]=ride.poses.get(peer,{}).get("mask",p.collision_mask if p.collision_mask>0 else 9)
			var index=int(s.seats.get(c.member_tokens.get(peer,""),-1))
			if index<0 or index>=ride.seats.size(): return
			var token: String=c.member_tokens[peer]
			p.traversing=true; p.collision_mask=0; p.velocity=Vector3.ZERO
			p.position=ride.location(s,token,index); p.target_pos=p.position; p.last_safe=p.position
			if peer!=1 and c.game.multiplayer.has_multiplayer_peer() and transit_pulse<=0 and not s.get("walkers",{}).has(token): c._evacuation_pose.rpc_id(peer,p.position)
		Stranger.tick(self,s,dt)
		if transit_pulse<=0: transit_pulse=.1
		if s.ride_seconds>=35: journey.tick(s,dt)
func visuals(delta: float=0):
	if not is_instance_valid(props): return
	var visible=active(c.public); var s=c.public.get("five_day",{}).get("world",{}).get("evacuation",{})
	# Apply the inactive state once, including every collision volume. A
	# dormant train must not dirty its whole hierarchy on every display frame.
	if visuals_initialized and not visible and not visuals_active: return
	visuals_initialized=true; visuals_active=visible
	props.visible=visible
	if is_instance_valid(platform_link): platform_link.enabled=visible
	route.visuals()
	if visible and is_instance_valid(lane): lane.sync(c.public.five_day,s)
	# A teammate may pack the set as soon as the shared slip is copied.
	# Keep the evidence, but do not leave a working receiver on an empty shelf.
	if c.modal_key=="five_evac_record" and record_key=="pipe" and c.panel.visible and not w.refuge_radio.powered(c.public):
		c.close_panel()
	observation.visuals()
	receiver.visuals()
	var station=w.false_platform.architecture
	# Once everybody is aboard, lower the tread into the platform pocket
	# during the last part of the closing bell. It must clear the train
	# before any horizontal travel. The compact stop has a fixed slab.
	var selecting=visible and journey.choosing(c.public.five_day)
	var retract=0.
	if is_instance_valid(station) and visible:
		retract=smoothstep(Departure.CLOSE_SECONDS-.32,Departure.CLOSE_SECONDS,float(s.get("ride_seconds",0.)))
		if not s.get("boarded",false) and s.has("junction"):
			# Withdraw into the same pocket between services. The tread
			# is fully seated before the passenger barrier can unlock.
			if travel(s)!=0.: retract=1.
			elif selecting: retract=1.-smoothstep(.01,.62,journey.Line.aperture(s.junction))
		var at=entry+Vector3(0,-.09-.085*smoothstep(0.,.22,retract),.05+.86*retract)
		if threshold.position!=at: threshold.position=at
	threshold.visible=visible and retract<1.
	# Resolve the final collision policy before notifying the physics server.
	# Broad train solids include the boarding leaves and entry bar; writing
	# their intermediate layer first would toggle them again every frame.
	var layers={}; var solid_layer=1 if visible else 0
	for body in threshold.get_children():
		if body is PhysicsBody3D: layers[body]=solid_layer if retract==0. else 0
	for body in station_solids: layers[body]=solid_layer
	var offset=travel(s)
	if train_frame.position.x!=offset:
		train_frame.position.x=offset
		# The declined train moves too, before the seated clock starts.
		if is_instance_valid(windows): windows.glass.set_shader_parameter("metres",offset)
	for key in BINDINGS.values(): layers[c.targets[key]]=4 if visible else 0
	# Both fixed handles sit in empty air when the shutter is raised.
	# Restore their ordinary layers outside evacuation (the day-five return).
	var controls=not visible or not route.gate_action(c.public.five_day).is_empty()
	for key in route.METRO_CONTROLS: layers[c.targets[key]]=4 if controls else 0
	if visible:
		var f=c.public.five_day
		if f.event!="E-01" or not s.route.gate_secured or f.done.has("steps"): layers[c.targets.five_evac_steps]=0
	for body in train_frame.find_children("*","PhysicsBody3D",true,false): layers[body]=solid_layer
	var opening=1.0 if Checks.boarding_cleared(c.public.five_day) and not s.get("boarded",false) else 0.0
	if selecting: opening=journey.Line.aperture(s.junction)
	if not visible or offset!=0.: door_open=0.; doors_initialized=false
	elif selecting or not doors_initialized: door_open=opening; doors_initialized=true
	elif not c.paused: door_open=move_toward(door_open,opening,maxf(0,delta)*1.25)
	if visible: keepsake.sync(float(s.get("ride_seconds",0.)),door_open)
	for leaf in train_doors:
		var door_position=leaf_position(leaf,door_open)
		if leaf.node.position!=door_position: leaf.node.position=door_position
		for body in leaf.bodies: layers[body]=1 if visible and not leaf.boarding else 0
	train_copy.visible=visible
	for light in journey_lights: light.visible=visible and s.get("boarded",false)
	if visible:
		train_source.hide()
		for body in train_layers: layers[body]=0
		for record in door_records:
			record.node.hide()
			for body in record.layers: layers[body]=0
		for record in train_parts:
			record.source.hide()
			for body in record.layers: layers[body]=0
	# Keep a real stop in the gap between trains, even at the compact stop.
	var relative=entry.x-offset if not s.get("boarded",false) else entry.x
	if bar.position.x!=relative: bar.position.x=relative
	layers[bar]=1 if visible and (door_open<.99 or s.get("boarded",false)) else 0
	for body in layers:
		if body.collision_layer!=layers[body]: body.collision_layer=layers[body]
	if visible and s.get("boarded",false) and not sound_boarded:
		sound_boarded=true; c.game.sound.spatial("metro_chime",train_frame.to_global(entry),-17)
	if visible and s.get("boarded",false) and float(s.get("ride_seconds",0))>Departure.CLOSE_SECONDS and not sound_departed:
		sound_departed=true; c.game.sound.spatial("metro_depart",train_frame.to_global(entry),-20)
	if visible:
		signs.five_evac_inside.visible=not s.get("boarded",false) and door_open>.05
		c.targets.five_evac_inside.set_meta("title","列车转运 · SAFE-07" if s.get("boarded",false) else "车内点名 / 全员登车")
	if visible and is_instance_valid(transfer): transfer.sync(c.public.five_day,s)
	if is_instance_valid(station):
		station.screens.sync(station.deck,door_open,transfer.train_arrow if visible else null,s.get("destination",""),offset)
		if visible and not c.paused: station.adverts.watch(c,delta)
	ride.visuals()
	if visible and ride.active(c.public):
		if not is_instance_valid(stranger):
			stranger=Stranger.new()
			stranger.mount(self)
		stranger.sync(self,s)
		if is_instance_valid(windows) and not windows.is_processing(): windows.begin()
	else:
		if is_instance_valid(stranger): stranger.hide()
		if is_instance_valid(windows): windows.stop()
	journey.visuals(s,delta)
func restore():
	journey.clear()
	visuals_initialized=false; visuals_active=false
	route.passage.close()
	route.clear_hands()
	if is_instance_valid(lane) and is_instance_valid(lane.gate_mark): lane.gate_mark.show()
	if is_instance_valid(stranger): stranger.queue_free()
	stranger=null
	if is_instance_valid(windows): windows.stop()
	windows=null; keepsake=null
	lane=null; transfer=null
	receiver.restore()
	ride.restore()
	# On unload the transport may already be closed. The next location
	# owns its own baseline, even when the old peer ids were retained.
	release_passengers(false)
	observation.close(true)
	observation.sessions.clear()
	if is_instance_valid(train_source): train_source.visible=train_original_visible
	for record in train_parts:
		if is_instance_valid(record.source): record.source.visible=record.visible
		for body in record.layers:
			if is_instance_valid(body): body.collision_layer=record.layers[body]
	for body in train_layers:
		if is_instance_valid(body): body.collision_layer=train_layers[body]
	for record in door_records:
		if is_instance_valid(record.node): record.node.visible=record.visible
		for body in record.layers:
			if is_instance_valid(body): body.collision_layer=record.layers[body]
	props=null; counter=null; train_copy=null; train_source=null; pa_speaker=null; signs={}; staff=[]; train_layers={}; door_records=[]; train_parts=[]; train_doors=[]; doors_initialized=false; journey_lights=[]; station_solids=[]; platform_link=null
static func valid(s: Variant) -> bool:
	if not s is Dictionary: return false
	if s.has("knock_at"):
		var at=s.knock_at
		if not (at is int or at is float) or not is_finite(at) or at<0.: return false
	if s.has("pa_announced") and (not s.pa_announced is bool or s.pa_announced and (not s.get("boarded",false) or float(s.get("ride_seconds",0))<Departure.PA_AT)): return false
	if s.has("receiver") and not preload("res://scripts/campaign/five_day_station_receiver.gd").valid(s.receiver): return false
	if not preload("res://scripts/campaign/five_day_train_ride.gd").valid(s): return false
	if s.has("live"):
		if not s.live is Dictionary or s.live.size()>128: return false
		for id in s.live:
			if not id is String or not id.is_valid_int() or int(id)<=0 or not s.live[id] is String or s.live[id].is_empty() or s.live[id].length()>64: return false
	if s.has("waiting"):
		if not s.waiting is Array or s.waiting.size()>128: return false
		for token in s.waiting:
			if not token is String or not s.get("manifest",{}).has(token): return false
	if s.has("sources") and not Checks.valid(s.sources): return false
	if not Call.valid(s) or not Stranger.valid(s): return false
	if s.has("route") and not preload("res://scripts/campaign/five_day_evacuation_route.gd").valid(s.route): return false
	for key in ["batch","section","answer","car","destination"]:
		if not s.get(key) is String or s[key].is_empty(): return false
	if s.destination!="SAFE-07": return false
	for key in ["observations","manifest","medical"]:
		if not s.get(key) is Dictionary or s[key].size()>128: return false
	for key in ["boarded","departed","arrived","observed_train"]:
		if not s.get(key) is bool: return false
	var seconds=s.get("ride_seconds")
	if not (seconds is int or seconds is float) or not is_finite(float(seconds)) or seconds<0 or seconds>35: return false
	for token in s.observations:
		if not token is String or token.is_empty() or token.length()>64 or not s.observations[token] is Dictionary: return false
		if not s.observations[token].keys().all(func(key): return key in ["clear","steps","sign","train"]): return false
		for value in s.observations[token].values():
			if not (value is int or value is float) or not is_finite(float(value)) or value<0 or value>3: return false
	for token in s.manifest:
		if not token is String or token.is_empty() or token.length()>64 or not s.manifest[token] is bool or not s.manifest[token]: return false
	for key in ["metro_goal","municipal_goal"]:
		if s.has(key) and s[key] not in [0,1,0.0,1.0]: return false
	if s.car!="HY-07-"+s.batch or s.boarded!=s.departed: return false
	if s.boarded and (s.manifest.is_empty() or s.medical.is_empty() or not s.observed_train): return false
	if not s.boarded and (seconds!=0 or not s.manifest.is_empty()): return false
	return (not s.arrived or (s.boarded and seconds>=35)) and preload("res://scripts/campaign/night_junction.gd").valid(s)
