extends RefCounted
## Physical route history is host-owned. A dropped case keeps its contents and
## landing; crossing cannot be certified by gathering or a confirmation alone.
const Library=preload("res://scripts/asset_library.gd")
const Passage=preload("res://scripts/campaign/bridge_passage.gd")
const Hands=preload("res://scripts/campaign/five_day_evacuation_hands.gd")
const METRO_CONTROLS=["five_gate_metro_near","five_gate_metro_far"]
var _evac: WeakRef
var e:
	get: return _evac.get_ref() if _evac else null
var props: Node3D
var case: Node3D
var case_grip: Marker3D
var hand_rigs={}
var pair=preload("res://scripts/campaign/bridge_pair.gd").new(self)
var support_token=""
var support_acquire=0.0
var case_contact={}
var cargo_token=""
var cargo_acquire=0.0
var cargo_audio={}
var phantom: Node3D
var case_body: StaticBody3D
var solids=[]
var rail_surfaces=[]
var poses={}
var passage=Passage.new()
var previous_movement=false
var extra_delay=-1.0
var extra_clock=0.0
var arrival_sound=false
var water_sound: AudioStreamPlayer3D
var water_surface: ShaderMaterial
var half_width=1.4
var last_wake=Vector3(0,0,-10)
var water_echo: AudioStreamPlayer3D
var quiet_since=-1.
var echoed=false
var start: Vector3
var end: Vector3
var at: Vector3
func state() -> Dictionary: return e.state().get("route",{})
func stored_point() -> Vector3:
	# At dawn the smaller carrying mesh replaces the guided chest. Keep its feet
	# on the same floor; cargo positions are measured 5 cm below the mesh centre.
	var point: Vector3=e.w.underground.tools_line.STORED
	var bounds: AABB=case.get_meta("box_bounds")
	point.y=e.w.preparation.reserve.locker.position.y+bounds.size.y*case.scale.y*.5-.05+.005
	return point
func by_stock(cargo: Dictionary) -> bool:
	var pos=cargo.position
	return cargo.mode=="ground" and stored_point().distance_squared_to(Vector3(pos[0],pos[1],pos[2]))<.25*.25

func pickup_title(cargo: Dictionary) -> String:
	return "提起储备箱旁的 07 号工具箱" if by_stock(cargo) else "捡回放下的 07 号工具箱"

func create() -> Dictionary:
	var tools=e.w.underground.tools_line
	var stock=tools.state()
	var point=stored_point()
	var holder=""
	if stock.get("mode","")=="taken":
		for id in e.c.game.players:
			if e.c.member_tokens.get(id,"!")==stock.get("token",""):
				holder=stock.token; point=e.c.game.players[id].global_position-e.c.ORIGIN+Vector3.UP*.14
	return {"source":"well_tools","crossings":{},"support":"","cargo":{"mode":"ground" if holder.is_empty() else "held","holder":holder,"position":[point.x,point.y,point.z],"crossed":false},"gate_secured":false}
func adopt_toolbox():
	# Dawn custody replaces the stored model; it never spawns another case at
	# the bridge. Preserve already-earned crossings and drops in older saves.
	var s=state()
	ensure_gate_roster(s)
	if not s.has("source"):
		var cargo=s.cargo
		var old_default=start+Vector3.UP*.14
		var point=Vector3(cargo.position[0],cargo.position[1],cargo.position[2])
		if cargo.mode=="ground" and not cargo.crossed and point.distance_to(old_default)<.01:
			s.cargo=create().cargo
		s["source"]="well_tools"
	# Older bridge checkpoints hid the case before reaching the train.
	# Restore that same conserved case at its recorded far-bank landing.
	if s.cargo.mode=="packed" and not e.state().get("boarded",false): s.cargo.mode="ground"
	# Only relocate the old untouched bathroom spawn, never a player's drop.
	if s.cargo.mode=="ground" and not s.cargo.crossed:
		var pos=s.cargo.position
		var old_stock=e.Space.point(e.c,"A02",Vector3(-11.40,.73,-28.94))
		if Vector3(pos[0],pos[1],pos[2]).distance_to(old_stock)<.001:
			var at_stock=stored_point()
			s.cargo.position=[at_stock.x,at_stock.y,at_stock.z]
	if s.cargo.mode=="ground" and not e.Space.active(e.c):
		var drop=s.cargo.position
		var old=Vector3(drop[0],drop[1],drop[2])
		var clear=e.Station.clear_window(old)
		if clear!=old: s.cargo.position=[clear.x,clear.y,clear.z]
	if s.cargo.mode=="packed" and e.state().get("boarded",false) and not s.cargo.get("stowed",false) and not e.ride.seats.is_empty():
		# Old boarded saves packed the conserved box at its bridge landing.
		# Move that same box below a measured original train seat once.
		e.ride.prepare(); stow()
	var reserve=e.c.model.data.five_day.world.get("reserve",{})
	if reserve.has("gear"): reserve.gear.erase("well_tools")
	var tools=e.w.underground.tools_line.state()
	if not tools.is_empty():
		tools.mode="evacuated"; tools.holder=0; tools.token=""; tools.blocked=false
func setup(evac):
	clear_hands()
	cargo_audio={}
	_evac=weakref(evac); at=e.bridge; start=at+Vector3(3,0,0); end=at-Vector3(3,0,0); poses={}; solids=[]; rail_surfaces=[]; previous_movement=false; extra_delay=-1; extra_clock=0
	passage.setup(self)
	half_width=1.3 if e.Space.active(e.c) else 1.4
	props=Node3D.new(); props.name="OriginalEvacuationRoute"; e.props.add_child(props)
	# Local indexed pallet planks create a short, walkable bridge above the
	# existing shallow floor. No void, instant kill or injured-player teleport.
	var wood=ShaderMaterial.new()
	wood.shader=preload("res://shaders/service_timber.gdshader")
	wood.set_shader_parameter("bridge",props.to_global(at))
	const PLANK=Vector3(.60,.09,1.04)
	for i in 10:
		var plank=e.w.Assets.instantiate("window_board"); props.add_child(plank)
		var center=at+Vector3((i-4.5)*PLANK.x,.07,0)
		var b=Library.new().bounds(plank); plank.scale=PLANK/b.size
		plank.position=center-b.get_center()*plank.scale
		if plank is MeshInstance3D: plank.material_override=wood
		for mesh in plank.find_children("*","MeshInstance3D",true,false): mesh.material_override=wood
		var solid=StaticBody3D.new(); props.add_child(solid); solid.position=center
		var shape=CollisionShape3D.new(); solid.add_child(shape); shape.shape=BoxShape3D.new(); shape.shape.size=PLANK; solids.append(solid)
	for side in [-1,1]:
		var rail=Library.new().instantiate("urban/pipe"); props.add_child(rail); var bounds=Library.new().bounds(rail)
		rail.scale=Vector3(6,.045,.045)/bounds.size; rail.position=at+Vector3(-3,.85,side*.63)-bounds.position*rail.scale
		cache_rail(rail)
		for x in [-2.7,0,2.7]:
			var post=Library.new().instantiate("urban/pipe"); props.add_child(post); var b=Library.new().bounds(post)
			post.scale=Vector3(.045,.85,.045)/b.size; post.position=at+Vector3(x-.0225,.02,side*.63)-b.position*post.scale
	# The original floor remains the bottom of the shallow puddle.
	var water=e.w.Assets.instantiate("evac_shallow_water"); props.add_child(water); water.position=at+Vector3(0,.008,0)
	water.mesh=water.mesh.duplicate()
	water.mesh.size=Vector2(6.2,half_width*2.)
	water_surface=ShaderMaterial.new()
	water_surface.shader=preload("res://shaders/drain_swell.gdshader")
	water_surface.set_shader_parameter("stone",preload("res://assets/fieldwork/huaiyin_aggregate.png"))
	water_surface.set_shader_parameter("silt",preload("res://assets/fieldwork/rain_limewash.png"))
	water_surface.set_shader_parameter("paving",Vector2(at.x-11.485,at.z+77.7661))
	water_surface.set_shader_parameter("bank",half_width)
	water_surface.render_priority=1
	water.material_override=water_surface
	last_wake=Vector3(0,0,-10)
	case=e.w.Assets.instantiate("well_toolbox"); props.add_child(case)
	var bounds=Library.new().bounds(case); case.scale=Vector3.ONE*(.42/maxf(bounds.size.x,bounds.size.z)); case.set_meta("base",-bounds.get_center()*case.scale); case.set_meta("box_bounds",bounds)
	build_handle(bounds)
	case_body=StaticBody3D.new(); case_body.name="OriginalToolboxCollision"; case.add_child(case_body); case_body.collision_layer=0; case_body.collision_mask=2
	var box_shape=CollisionShape3D.new(); case_body.add_child(box_shape); box_shape.shape=BoxShape3D.new(); box_shape.shape.size=bounds.size; box_shape.position=bounds.get_center()
	case_body.set_meta("campaign_target","five_evac_cargo")
	e.w.anchor("five_evac_cargo","07 号工具箱",start+Vector3(0,.65,0),start)
	# Aim at the steel bow, but include the long sides, feet and 07 badge
	# in the ray volume. The area is in world metres, not asset units.
	var pick=e.c.targets.five_evac_cargo.get_child(0)
	var extent=bounds.size*case.scale
	pick.shape.size=extent+Vector3(.035,.11,.035)
	pick.position.y=-extent.y*.5-.03
	e.w.anchor("five_evac_support","浅水桥 · 扶助 / 扶栏慢行",start+Vector3(0,1.35,-.25),start)
	e.c.targets.five_evac_bridge.position=end+Vector3(0,1.1,0); e.c.targets.five_evac_bridge.set_meta("approach",end)
	e.c.targets.five_evac_support.get_child(0).shape.size=Vector3(.72,.21,.19)
	phantom=load("res://scripts/staff_avatar.gd").new(); props.add_child(phantom); phantom.build(false,4,"cast/psx/Character_Male_34")
	phantom.position=Vector3(-2.15,-9.305532,-30.25)
	water_sound=AudioStreamPlayer3D.new(); props.add_child(water_sound); water_sound.stream=load("res://assets/five-day/evac-water-step.ogg"); water_sound.bus="SFX"; water_sound.max_distance=14; water_sound.unit_size=4; water_sound.volume_db=-22
	water_echo=water_sound.duplicate()
	props.add_child(water_echo)
	water_echo.pitch_scale=.74; water_echo.volume_db=-14
	quiet_since=-1.; echoed=false
	for key in ["evac_wrong_branch_voice","evac_drip_audio"]:
		var slot=e.w.Assets.instantiate(key); props.add_child(slot); slot.position=Vector3(1.5,-8,-46) if key=="evac_wrong_branch_voice" else at
	var lamp=OmniLight3D.new(); props.add_child(lamp); lamp.position=Vector3(-2.15,-6.9,-46); lamp.omni_range=5; lamp.light_energy=.22; lamp.light_color=Color("8ea69b")
func cache_rail(rail: Node3D):
	var meshes=[]
	if rail is MeshInstance3D: meshes.append(rail)
	meshes.append_array(rail.find_children("*","MeshInstance3D",true,false))
	for mesh in meshes:
		if not mesh.mesh: continue
		for surface in mesh.mesh.get_surface_count():
			if mesh.mesh.surface_get_primitive_type(surface)!=Mesh.PRIMITIVE_TRIANGLES: continue
			var arrays=mesh.mesh.surface_get_arrays(surface); var vertices=arrays[Mesh.ARRAY_VERTEX]; var indices=arrays[Mesh.ARRAY_INDEX]
			if vertices==null: continue
			if indices==null or indices.is_empty():
				indices=PackedInt32Array()
				for vertex in vertices.size(): indices.append(vertex)
			for triangle in int(indices.size()/3):
				var points=PackedVector3Array()
				for vertex in 3: points.append(mesh.global_transform*vertices[indices[triangle*3+vertex]])
				if (points[1]-points[0]).cross(points[2]-points[0]).length_squared()>.0000000001: rail_surfaces.append(points)
func rail_contact(shoulder: Vector3) -> Dictionary:
	var best={}; var distance=INF
	for triangle in rail_surfaces:
		var point=Hands.closest_triangle(shoulder,triangle[0],triangle[1],triangle[2]); var gap=shoulder.distance_squared_to(point)
		if gap>=distance: continue
		distance=gap; best={"point":point,"normal":(point-shoulder).normalized()}
	return best
func build_handle(bounds: AABB):
	const Chest=preload("res://scripts/campaign/guide_chest.gd")
	var unit=case.scale.x
	var top=Vector3(bounds.get_center().x,bounds.end.y,bounds.get_center().z)
	Chest.fit(case,top,bounds.size,true)
	var bar=MeshInstance3D.new()
	bar.name="OriginalCaseMetalHandle"; bar.mesh=Chest.bar_mesh()
	case.add_child(bar); bar.scale=Vector3.ONE/unit
	bar.position=top+Vector3.UP*(.070/unit)
	case_grip=Marker3D.new(); case_grip.name="HandlePalmContact"; case.add_child(case_grip)
	case_grip.position=bar.position+Vector3.UP*(.009/unit)
func clear_hands():
	for modifier in hand_rigs.values():
		if is_instance_valid(modifier): modifier.release(); modifier.queue_free()
	hand_rigs={}; case_contact={}; support_token=""; support_acquire=0.0; cargo_token=""; cargo_acquire=0.0
func ensure_hands():
	if e==null: clear_hands(); return
	var f=e.c.public.get("five_day",{})
	if f.get("event","") not in ["E-01","E-02"] or not e.active(e.c.public) or f.get("world",{}).get("evacuation",{}).get("boarded",false): clear_hands(); return
	for id in hand_rigs.keys():
		var modifier=hand_rigs[id]; var p=e.c.game.players.get(id)
		if not is_instance_valid(modifier) or not is_instance_valid(p) or not is_instance_valid(p.equipment) or modifier.equipment!=p.equipment or modifier.rig!=p.equipment.rig:
			if is_instance_valid(modifier): modifier.release(); modifier.queue_free()
			hand_rigs.erase(id)
	for id in e.c.game.players:
		var p=e.c.game.players[id]
		if hand_rigs.has(id) or not is_instance_valid(p.equipment) or not is_instance_valid(p.equipment.rig): continue
		var modifier=Hands.new(); p.equipment.rig.add_child(modifier); modifier.build(self,p); hand_rigs[id]=modifier
func live_player(p,ladder: bool=false,case_equip: bool=false) -> bool:
	if e==null or not is_instance_valid(p) or not e.c.game.players.has(p.peer_id) or e.c.game.players[p.peer_id]!=p: return false
	if e.c.game.authority and p.peer_id!=1 and not e.c.ready_peers.has(p.peer_id): return false
	var busy=p.inventory.busy(p)
	var taking_out=case_equip and busy and p.inventory.action=="equip" and p.inventory.equipped=="evac_toolbox"
	return not p.downed and not p.hidden and not p.captured and p.death_until<=p.game.state.get("elapsed",0) and (not p.traversing or (ladder and e.c.access.riders.has(p.peer_id))) and not p.inventory.bag_open and (not busy or taking_out) and not p.monitor and p.hold_progress<=0
func bind_case(p,palm: Vector3):
	if not is_instance_valid(case) or not is_instance_valid(case_grip) or p.inventory.equipped!="evac_toolbox" or not live_player(p,true) or not carrying(e.c.public,p.peer_id): return
	# A turn of the head cannot yaw the bar out of the carrying hand.
	case.global_basis=(p.avatar.global_basis*Basis(Vector3.UP,PI)).orthonormalized()*Basis.from_scale(case.scale)
	case.global_position=palm-case.global_basis*case_grip.position
	var bounds: AABB=case.get_meta("box_bounds")
	case_contact={"peer":p.peer_id,"ticks":Time.get_ticks_msec(),"point":case.global_transform*bounds.get_center()-e.c.ORIGIN-Vector3.UP*.05}
	# The physical case stays with its carrier, even while a following
	# observer sees that same hand in the matching stretch of corridor.
	if is_instance_valid(passage.gallery) and passage.gallery.images.has(p):
		case_contact.point=passage.repeat_frame*case_contact.point
	if e.c.game.authority:
		var cargo=state().get("cargo",{})
		if cargo.get("mode","")=="held" and cargo.get("holder","")==e.c.member_tokens.get(p.peer_id,"!"):
			# Observe every final Skin binding at delivery. A slow draw can age
			# it past 250 ms before the next physics burst, even on successive
			# frames. Keep custody, but never use this timer as crossing proof.
			cargo_acquire=.25
			var point: Vector3=case_contact.point; cargo.position=[point.x,point.y,point.z]
func land_case(cargo: Dictionary,p=null):
	# Project the last observed box centre onto a real standing surface. The
	# original box bottom, rather than the pawn origin, supplies drop height.
	var bounds: AABB=case.get_meta("box_bounds")
	var center=e.c.ORIGIN+Vector3.UP*.05+case_contact.get("point",Vector3(cargo.position[0],cargo.position[1],cargo.position[2]))
	var query=PhysicsRayQueryParameters3D.create(center+Vector3.UP*.08,center-Vector3.UP*3,9)
	var excluded: Array[RID]=[]
	if is_instance_valid(case_body): excluded.append(case_body.get_rid())
	if is_instance_valid(p): excluded.append(p.get_rid())
	query.exclude=excluded
	var hit=case.get_world_3d().direct_space_state.intersect_ray(query)
	var point=center-e.c.ORIGIN-Vector3.UP*.05
	if not hit.is_empty(): point=hit.position-e.c.ORIGIN+Vector3.UP*(bounds.size.y*case.scale.y*.5-.05+.005)
	cargo.position=[point.x,point.y,point.z]; cargo.mode="ground"; cargo.holder=""; case_contact={}
	if is_instance_valid(p) and p.inventory.equipped=="evac_toolbox": p.inventory.equipped="none"
func support_patient():
	if e.c.game.authority: return injured_player()
	var token=e.c.public.get("five_day",{}).get("injury",{}).get("token","")
	for id in e.c.game.players:
		if e.identity(e.c.public,id)==token: return e.c.game.players[id]
	return null
func support_targets(helper,current_pose: bool=false) -> Dictionary:
	var patient=support_patient()
	if not live_player(helper) or not live_player(patient) or helper.global_position.distance_to(patient.global_position)>1.25: return {}
	if helper==patient:
		if e.c.game.players.size()!=1: return {}
		var point=helper.global_position-e.c.ORIGIN
		if absf(point.x-at.x)>3.55 or absf(point.z-at.z)>1.1 or absf(point.y-at.y)>.5: return {}
		# Target an actual triangle of the existing pipe mesh. No invisible
		# grip point follows the pawn across the water or beyond a rail end.
		var modifier=hand_rigs.get(helper.peer_id)
		if not is_instance_valid(modifier): return {}
		if current_pose:
			# Solve this frame from its real source shoulder even after a render
			# gap. Verification below still requires a fresh final Skin receipt.
			if not modifier.usable() or not modifier.equipment.chains.has("left") or not is_instance_valid(modifier.primary("left")): return {}
		elif not modifier.fresh() or not modifier.snapshot.body.has("left"): return {}
		# Solve from this frame's original rig shoulder. The cached final Skin
		# is only for verification; reusing its prior-frame shoulder while
		# walking leaves the palm behind the moving body at low render rates.
		var shoulder: Vector3=modifier.skin_shoulder("left") if current_pose else modifier.snapshot.body.left.shoulder
		# Lead the left shoulder along the fixed rail, not the camera yaw.
		# Project back onto the real pipe so the hand stops at either end.
		var forward=shoulder
		forward.x=maxf(helper.global_position.x-.32,shoulder.x-.265)
		forward.y=maxf(forward.y,e.c.ORIGIN.y+at.y+1.13)
		var rail=rail_contact(forward)
		return {"left":rail} if not rail.is_empty() else {}
	var cargo=e.c.public.five_day.world.get("evacuation",{}).get("route",{}).get("cargo",{})
	if cargo.get("mode","")=="held" and cargo.get("holder","")==e.identity(e.c.public,helper.peer_id): return {}
	var modifier=hand_rigs.get(patient.peer_id)
	if not is_instance_valid(modifier) or not modifier.fresh(): return {}
	var closest=""; var distance=INF
	for side in modifier.snapshot.body:
		var gap=helper.global_position.distance_squared_to(modifier.snapshot.body[side].shoulder)
		if gap<distance: distance=gap; closest=side
	if closest.is_empty(): return {}
	var body=modifier.snapshot.body[closest]; var result={}
	for spec in [["right","shoulder"],["left","forearm"]]:
		var reference: Vector3=body[spec[1]]; var toward=(helper.global_position+Vector3.UP*1.15-reference).normalized()
		var target=modifier.nearest(body.points,reference+toward*.055)
		result[spec[0]]={"point":target,"normal":-toward}
	return result
func carrying(view: Dictionary,id: int) -> bool:
	if e==null: return false
	var cargo=view.get("five_day",{}).get("world",{}).get("evacuation",{}).get("route",{}).get("cargo",{})
	return cargo.get("mode","")=="held" and cargo.get("holder","")==e.identity(view,id)
func solo_rail(p) -> bool:
	if e==null or e.c.game.players.size()!=1: return false
	var f=e.c.public.get("five_day",{})
	if f.get("event","")!="E-01": return false
	var s=f.world.get("evacuation",{}).get("route",{})
	var token=e.identity(e.c.public,p.peer_id)
	return not token.is_empty() and s.get("support","")==token and s.get("crossings",{}).get(token,0)!=3

func gripping_rail(p) -> bool:
	var hands=hand_rigs.get(p.peer_id)
	return solo_rail(p) and is_instance_valid(hands) and hands.touching(["left"])

func along_rail(p,input: Vector2) -> Vector2:
	# W/S move along the pipe even when the player turns to look at the
	# water. No automatic travel, no movement without directional input.
	var lateral=at.z+.25-(p.global_position.z-e.c.ORIGIN.z)
	return Vector2(input.y,clampf(lateral*3.,-.46,.46)*absf(input.y)).limit_length(1.)

func speed(id: int) -> float:
	if e==null: return INF
	var f=e.c.public.get("five_day",{}); var s=f.get("world",{}).get("evacuation",{}).get("route",{})
	var p=e.c.game.players.get(id)
	if f.get("event","")!="E-01" or not is_instance_valid(p): return INF
	var point=p.global_position-e.c.ORIGIN
	if absf(point.x-at.x)>3.4 or absf(point.z-at.z)>1.2 or absf(point.y-at.y)>.5: return INF
	return 1.1 if carrying(e.c.public,id) or e.identity(e.c.public,id)==f.injury.get("token","") or s.get("support","")==e.identity(e.c.public,id) else 1.6

# Until everyone clears the shutter, the safety interlock owns it. Only a
# locked gate can be reopened; only a manual hold can be released with E.
func gate_action(f: Dictionary) -> String:
	if f.get("event","") not in ["E-01","E-02"] or not f.done.has("open"): return ""
	var trip=f.world.get("evacuation",{})
	if trip.get("boarded",false) or not f.world.get("underground",{}).get("metro_power",false): return ""
	var route=trip.get("route",{})
	if route.get("gate_manual_open",false): return "auto"
	return "reopen" if route.get("gate_secured",false) else ""

func input(code: int) -> bool:
	if code==KEY_E:
		var key=e.c.aim()
		if key in METRO_CONTROLS:
			var intent=gate_action(e.c.public.five_day)
			if intent.is_empty(): return false
			e.c.request("five_evac_route",key,intent); return true
		if key=="five_evac_cargo": e.c.request("five_evac_route","take",""); return true
	if code in [MOUSE_BUTTON_LEFT,KEY_ESCAPE] and e.c.public.five_day.event=="E-01" and e.c.public.five_day.done.has("steps"):
		var token=e.identity(e.c.public,e.c.game.local_player.peer_id)
		var s=e.c.public.five_day.world.evacuation.route
		var offer=e.c.aim()=="five_evac_support" if e.c.game.players.size()==1 else pair.available(e.c.game.local_player,e.c.public.five_day)
		var supporting=not token.is_empty() and s.support==token
		if (code==MOUSE_BUTTON_LEFT and offer) or supporting:
			e.c.request("five_evac_route","support",""); return true
	return false
func hint(key: String) -> String:
	if e==null: return ""
	var f=e.c.public.get("five_day",{})
	if key in METRO_CONTROLS:
		match gate_action(f):
			"reopen": return "[ E ] 重新打开铁门"
			"auto": return "[ E ] 恢复自动关门"
		return ""
	if f.get("event","") not in ["E-01","E-02"] or f.world.evacuation.get("boarded",false): return ""
	if key=="five_evac_cargo": return "[ E ] 提起 07 号工具箱" if f.world.evacuation.route.cargo.mode=="ground" else "同伴提着工具箱"
	if key=="five_evac_support" and f.event=="E-01" and f.done.has("steps"):
		if f.world.evacuation.route.support==e.identity(e.c.public,e.c.game.local_player.peer_id): return "[ Esc ] 松手"
		if e.c.game.players.size()>1: return "[ 左键 ] 扶住伤者" if pair.available(e.c.game.local_player,f) else ""
		return "[ 左键 ] 扶住栏杆" if e.c.game.local_player.crouching else "[ Ctrl ] 蹲下，靠近黄标"
	return ""
func request(id: int,action: String,gate_intent: String=""):
	var c=e.c; var s=state(); var p=c.game.players.get(id)
	if action in METRO_CONTROLS:
		if (id!=1 and not c.ready_peers.has(id)) or e.w.request_context(id,action).is_empty(): return
		var intent=gate_action(c.model.data.five_day)
		# Two peers asking to reopen must not toggle the gate shut again.
		if intent.is_empty() or (not gate_intent.is_empty() and gate_intent!=intent): return
		s.gate_manual_open=intent=="reopen"
		update_gate(s)
		e.w.commit()
		if s.gate_manual_open: c.send_message(id,"铁门正在打开。可以原路返回，再按 E 恢复自动关门。")
		elif e.state().metro_goal<.5: c.send_message(id,"铁门正在落下。")
		else: c.send_message(id,"等所有人走出闸下，铁门会自动关上。")
		return
	if c.model.data.five_day.event not in ["E-01","E-02"] or e.state().get("boarded",false) or s.is_empty() or not live_player(p): return
	var token=c.member_tokens.get(id,""); var cargo=s.cargo; var point=p.global_position-c.ORIGIN
	if token.is_empty(): return
	if action=="take" and cargo.mode=="ground" and c.Reach.accessible(p,c.targets.five_evac_cargo,2):
		if not preload("res://scripts/campaign/physical_items.gd").aimed(p,c.targets.five_evac_cargo,2.5): return
		if not c.model.data.five_day.items.get("well_tools",false): c.send_message(id,"先取回卫生间储备处的工具箱。"); return
		cargo.mode="held"; cargo.holder=token
		if c.game.players.size()>1 and s.support==token: s.support=""
	elif action=="drop" and cargo.mode=="held" and cargo.holder==token:
		land_case(cargo,p)
	elif action=="support" and c.model.data.five_day.event=="E-01" and c.model.data.five_day.done.has("steps") and absf(point.x-at.x)<4 and absf(point.z-at.z)<1.4:
		var injured=injured_player()
		if s.support==token: s.support=""; e.w.commit(); return
		if c.game.players.size()>1 and not pair.available(p,c.model.data.five_day): return
		if c.game.players.size()==1:
			if not p.crouching: c.send_message(id,"蹲下，靠近左边的黄标。"); return
			if absf(point.y-at.y)>.5 or absf(point.z-at.z-.65)>.7 or not preload("res://scripts/campaign/physical_items.gd").aimed(p,c.targets.five_evac_support,1.55):
				c.send_message(id,"靠近左边的黄标再扶栏。"); return
		if not live_player(injured) or p.global_position.distance_to(injured.global_position)>1.25: c.send_message(id,"先贴近伤者肩臂再扶助；单人靠近栏杆蹲下扶栏。"); return
		s.support=token; support_token=token; support_acquire=.95
	else: return
	e.w.commit()
	if action=="take": c.equip_owned_item(id,"evac_toolbox")
func injured_player():
	var token=e.c.model.data.five_day.injury.get("token","")
	for id in e.c.game.players:
		if e.c.member_tokens.get(id,"!")==token: return e.c.game.players[id]
	return null
func supported() -> bool:
	var patient=injured_player(); var s=state()
	if not live_player(patient): return false
	for id in e.c.game.players:
		if e.c.member_tokens.get(id,"!")!=s.get("support",""): continue
		var helper=e.c.game.players[id]
		var modifier=hand_rigs.get(id); var targets=support_targets(helper)
		if not is_instance_valid(modifier) or targets.is_empty() or not modifier.touching(targets.keys()): return false
		# Refresh against the patient's current final Skin, so a prior-frame
		# pose cannot certify contact after the patient steps away.
		for side in targets:
			var hand: Vector3=modifier.snapshot.hands[side].point; var target: Vector3=targets[side].point
			if hand.distance_to(target)>.055: return false
			if not modifier.snapshot.body.has(side): return false
			var shoulder: Vector3=modifier.snapshot.body[side].shoulder
			var query=PhysicsRayQueryParameters3D.create(shoulder,target,9); query.exclude=[helper.get_rid(),patient.get_rid()]
			if not helper.get_world_3d().direct_space_state.intersect_ray(query).is_empty(): return false
		return true
	return false
func ensure_gate_roster(s: Dictionary):
	# The completed bathroom watch belongs to this dawn party. Historical
	# campaign members are not an evacuation roster and must not add debt.
	if not s.has("gate_cohort"):
		s["gate_cohort"]={}
		var rotation=e.c.model.data.five_day.world.get("medical_care",{}).get("rotation",{})
		if rotation.get("finished",false):
			for token in rotation.get("members",{}): s.gate_cohort[token]=true
		for token in e.state().get("manifest",{}): s.gate_cohort[token]=true
		for token in e.state().get("live",{}).values():
			if not str(token).is_empty(): s.gate_cohort[str(token)]=true
	if not s.has("gate_passed"): s["gate_passed"]={}
	if not s.has("gate_manual_open"): s["gate_manual_open"]=false
	for id in e.c.game.players:
		var token=str(e.c.member_tokens.get(id,""))
		if not token.is_empty(): s.gate_cohort[token]=true
	var patient=str(e.c.model.data.five_day.injury.get("token",""))
	if not patient.is_empty(): s.gate_cohort[patient]=true
func gate_geometry() -> Dictionary:
	var gate=e.w.underground.gates.get("metro")
	if not is_instance_valid(gate) or gate.collision_layer==0 or gate.collision_mask==0: return {}
	var box=null
	for node in gate.get_children():
		if not node is CollisionShape3D or node.disabled: continue
		if not node.shape is BoxShape3D or is_instance_valid(box): return {}
		box=node
	if not is_instance_valid(box): return {}
	var point=gate.position
	point.y=-10.0 if e.Space.active(e.c) else e.w.underground.FLOOR+.02
	var closed=gate.get_parent().global_transform*Transform3D(gate.basis,point)*box.transform
	if not unscaled_orthogonal(closed.basis): return {}
	return {"gate":gate,"box":box,"closed":closed}
func unscaled_orthogonal(basis: Basis) -> bool:
	return absf(basis.x.length()-1)<.0001 and absf(basis.y.length()-1)<.0001 and absf(basis.z.length()-1)<.0001 and absf(basis.x.dot(basis.y))<.0001 and absf(basis.x.dot(basis.z))<.0001 and absf(basis.y.dot(basis.z))<.0001
func whole_body_past_gate(p,g: Dictionary,far: bool=true) -> bool:
	if g.is_empty() or not p is CharacterBody3D or p.downed or p.hidden or p.traversing or not e.route_position(p.global_position): return false
	# Remote capsules ease toward accepted packets without move_and_slide.
	# Test the actual replicated feet, not their stale local slide flags.
	if far and not (p.has_floor_support() if p.local else p.motion_guard.supported(p,p.global_position)): return false
	if (p.collision_layer & g.gate.collision_mask)==0 or (p.collision_mask & g.gate.collision_layer)==0: return false
	var count=0; var half=g.box.shape.size*.5
	for owner in p.get_shape_owners():
		if p.is_shape_owner_disabled(owner): continue
		var world=p.global_transform*p.shape_owner_get_transform(owner)
		if not unscaled_orthogonal(world.basis): return false
		for index in p.shape_owner_get_shape_count(owner):
			var shape=p.shape_owner_get_shape(owner,index)
			if not shape is CapsuleShape3D: return false
			var local=g.closed.affine_inverse()*world
			var segment=maxf(0,shape.height*.5-shape.radius)
			var row=Vector3(local.basis.x.z,local.basis.y.z,local.basis.z.z)
			var extent=shape.radius*row.length()+segment*absf(local.basis.y.z)
			# The existing metro box local -Z faces the maintenance route.
			if far:
				if local.origin.z+extent>=-half.z-maxf(.01,p.safe_margin): return false
			elif local.origin.z-extent<=half.z+maxf(.01,p.safe_margin): return false
			count+=1
	return count>0
func update_gate(s: Dictionary):
	if e.c.model.data.five_day.event not in ["E-01","E-02"] or not e.c.model.data.five_day.done.has("open") or e.state().get("boarded",false): return
	ensure_gate_roster(s)
	var g=gate_geometry(); var online={}; var all_past=not g.is_empty() and not s.gate_cohort.is_empty(); var near_side=false
	# Clearance protects a moving leaf. Once seated, touching the mesh
	# must not trip the descent margin and raise it during the watch.
	var seated=is_zero_approx(float(e.w.underground.state().gates.metro))
	var latched=s.gate_secured and seated and not s.gate_manual_open and not g.is_empty()
	for id in e.c.game.players:
		var token=str(e.c.member_tokens.get(id,""))
		if token.is_empty() or online.has(token): all_past=false; continue
		var ready=id==1 or e.c.ready_peers.has(id)
		var player=e.c.game.players[id]
		var past=false
		if latched and ready and s.gate_passed.get(token,false) and is_instance_valid(player):
			past=(g.closed.affine_inverse()*player.global_position).z < -g.box.shape.size.z*.5
		elif ready:
			past=whole_body_past_gate(player,g)
		online[token]=past
		if past: s.gate_passed[token]=true
		else: all_past=false
		near_side=near_side or (ready and not past and whole_body_past_gate(player,g,false))
	for token in s.gate_cohort:
		if not online.has(token) and not s.gate_passed.get(token,false): all_past=false
	# A manual opening lasts until someone actually uses the return side, or
	# toggles the same original E control. Debt cannot be dismissed by closing.
	if near_side: s.gate_manual_open=false
	if all_past and not latched:
		var query=PhysicsShapeQueryParameters3D.new()
		query.shape=g.box.shape; query.transform=g.closed; query.collision_mask=g.gate.collision_mask
		query.exclude=[g.gate.get_rid()]; query.collide_with_bodies=true; query.collide_with_areas=false; query.margin=.01
		all_past=g.gate.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty()
	var close=all_past and not s.gate_manual_open
	e.state().metro_goal=0.0 if close else 1.0
	s.gate_secured=close and seated
func tick(delta: float):
	var s=state(); var c=e.c
	if s.is_empty(): return
	ensure_hands()
	if s.cargo.mode=="held":
		if cargo_token!=s.cargo.holder: cargo_token=s.cargo.holder; cargo_acquire=.95; case_contact={}
		cargo_acquire=maxf(0,cargo_acquire-delta)
		var found=false
		var carrier=null
		for id in c.game.players:
			if c.member_tokens.get(id,"!")!=s.cargo.holder: continue
			var p=c.game.players[id]
			# The original bathroom ladder carries the player's equipment. Other
			# traversals and an unavailable holder leave the last real landing.
			found=live_player(p,true,true); carrier=p
			# Custody survives the deliberate .46-second take-out action. Its
			# Skin cannot bind while busy; start the existing bounded reach
			# window after that action, without granting a contact receipt.
			if found and p.inventory.busy(p): cargo_acquire=.95
		var bound=not case_contact.is_empty() and Time.get_ticks_msec()-int(case_contact.ticks)<250 and is_instance_valid(carrier) and case_contact.peer==carrier.peer_id
		# A rendered Skin receipt can age during a frame hitch with no player
		# motion. Renew a short physics-time carry window only on real binding;
		# unavailable holders still release immediately, and crossing still
		# requires the fresh original hand receipt below.
		if bound: cargo_acquire=.25
		var original_ladder=is_instance_valid(carrier) and carrier.traversing and c.access.riders.has(carrier.peer_id)
		var packed_in_bag=is_instance_valid(carrier) and not carrier.downed and not carrier.hidden and carrier.inventory.equipped!="evac_toolbox"
		if not packed_in_bag and (not found or (not bound and cargo_acquire<=0 and not original_ladder)): land_case(s.cargo,carrier)
	else: cargo_token=""; cargo_acquire=0.0
	var contact=false
	if not s.support.is_empty():
		if support_token!=s.support: support_token=s.support; support_acquire=.95
		var valid_helper=false
		var support_peer=0
		for id in c.game.players:
			if c.member_tokens.get(id,"!")!=s.support: continue
			support_peer=id
			var helper=c.game.players[id]; var patient=injured_player()
			valid_helper=live_player(helper) and live_player(patient) and helper.global_position.distance_to(patient.global_position)<=1.25 and (helper!=patient or c.game.players.size()==1) and not (c.game.players.size()>1 and s.cargo.mode=="held" and s.cargo.holder==s.support)
		if not valid_helper: s.support=""
		# A locomotion frame can briefly move the palm off the rail. Keep the
		# chosen support for a short regrip, while crossing below still requires
		# actual fresh contact; invalid helpers continue to release immediately.
		elif supported():
			contact=true
			support_acquire=.25
		else:
			var acquiring=support_acquire>0
			support_acquire=maxf(0,support_acquire-delta)
			if support_acquire<=0:
				s.support=""
				if acquiring and support_peer>0: c.send_message(support_peer,"靠近栏杆蹲下，让左手扶稳再走。" if c.game.players.size()==1 else "贴近伤者肩臂，等双手扶稳再一起走。")
	else: support_token=""; support_acquire=0.0
	update_gate(s)
	if c.model.data.five_day.event!="E-01": return
	if not s.has("steady"): s["steady"]={}
	if not s.has("turns"): s["turns"]={}
	var crossing=Passage.active(c.model.data.five_day)
	var moving=false
	for id in c.game.players:
		var p=c.game.players[id]; var token=c.member_tokens.get(id,""); var point=p.global_position-c.ORIGIN
		if token.is_empty() or (id!=1 and not c.ready_peers.has(id)): continue
		var previous=poses.get(token,point)
		var distance=point.distance_to(previous); poses[token]=point
		moving=moving or (distance>.003 and distance<.4 and point.z< -33 and point.z> -39)
		if crossing:
			passage.walk(self,p,token,point,previous,delta,contact)
			passage.fold(self,p,token,point,previous)
	if not s.support.is_empty():
		var patient_token=c.model.data.five_day.injury.get("token","")
		if not pair.near(injured_player()) or (s.crossings.get(patient_token,0)==3 and s.crossings.get(s.support,0)==3): s.support=""
	if c.model.data.five_day.done.has("steps") or not s.gate_secured:
		previous_movement=false; extra_delay=-1
		return
	if moving: extra_delay=-1; extra_clock-=delta
	elif previous_movement: extra_delay=.5
	if extra_delay>=0:
		extra_delay-=delta
		if extra_delay<0: c.game.sound.spatial("step",c.ORIGIN+phantom.position,-19)
	if moving and extra_clock<=0: c.game.sound.spatial("step",c.ORIGIN+phantom.position,-22); extra_clock=.62
	previous_movement=moving
func guard() -> String:
	var s=state(); var c=e.c
	if s.is_empty(): return "桥头尚未准备。"
	var reason=Passage.missing(s,c)
	if not reason.is_empty(): return reason
	var cargo=s.cargo
	# A case safely held by its actual carrier on the far bank already
	# travelled with the team. Putting it down is optional; a forced drop
	# key must not be needed to certify an otherwise complete crossing.
	if not cargo.crossed or cargo.mode not in ["ground","held"] or Vector3(cargo.position[0],at.y,cargo.position[2]).distance_to(end)>1.3: return "把原工具箱传到桥另一端，等全员及伤者站稳。"
	return "" if e.all_near(end,3) else "让全员及伤者在桥另一端集合。"
func displace_water(offset: Vector3,now: float):
	water_surface.set_shader_parameter("trail",last_wake)
	last_wake=Vector3(offset.x,offset.z,now)
	water_surface.set_shader_parameter("wake",last_wake)
	water_surface.set_shader_parameter("clock",now)

func bridge_sound(c):
	var now=float(c.game.state.elapsed)
	if now-last_wake.z<1.5: water_surface.set_shader_parameter("clock",now)
	var stopped=true
	var listener=null
	for id in c.game.players:
		var p=c.game.players[id]; var offset=p.global_position-c.ORIGIN-at
		if absf(offset.x)>=3.3 or absf(offset.z)>=1.2 or absf(offset.y)>=.4 or p.downed or p.traversing: continue
		if c.game.sound.moved("evac_water_"+str(id),p.global_position,.60):
			# On a board the displaced water starts at its nearest edge.
			# Off the boards the contact is the actual player's footfall.
			offset.z=clampf(absf(offset.z),.52,1.2)*(-1 if offset.z<0. else 1)
			displace_water(offset,now)
			water_sound.global_position=p.global_position; water_sound.play()
		if p.velocity.length_squared()>.04: stopped=false
		if p==c.game.local_player and absf(offset.x)<2.27: listener=p
	if echoed: return
	# Repeat the extra step from the gate once, on the empty side of the
	# walkway. This pause is optional and never advances a crossing.
	if not listener or not stopped or c.public.five_day.event!="E-01":
		quiet_since=-1.
		return
	if quiet_since<0.: quiet_since=now
	if now-quiet_since<.55: return
	echoed=true
	var foot=listener.global_position-c.ORIGIN-at
	foot=Vector3(maxf(-2.87,foot.x-1.46),.01,-.86 if foot.z>=0. else .86)
	displace_water(foot,now)
	water_echo.position=at+foot
	water_echo.play()

func visuals():
	var c=e.c; var visible=e.active(c.public); props.visible=visible
	passage.sync(self,visible and Passage.active(c.public.five_day))
	ensure_hands()
	var bridge_layer=1 if visible else 0
	for solid in solids:
		if solid.collision_layer!=bridge_layer: solid.collision_layer=bridge_layer
	var s=c.public.get("five_day",{}).get("world",{}).get("evacuation",{}).get("route",{})
	if s.is_empty(): cargo_audio={}; return
	var cargo=s.cargo; var point=Vector3(cargo.position[0],cargo.position[1],cargo.position[2])
	if visible: bridge_sound(c)
	if cargo.mode!="held" or case_contact.is_empty():
		if case.rotation!=Vector3.ZERO: case.rotation=Vector3.ZERO
		var case_position=point+case.get_meta("base")+Vector3.UP*.05
		if cargo.mode=="packed" and c.public.five_day.world.evacuation.get("boarded",false): case_position.x+=e.travel(c.public.five_day.world.evacuation)
		if case.position!=case_position: case.position=case_position
	case.visible=visible and c.public.five_day.items.get("well_tools",false)
	if cargo.mode=="held":
		for id in c.game.players:
			if e.identity(c.public,id)==cargo.holder: case.visible=case.visible and c.game.players[id].inventory.equipped=="evac_toolbox"
	if is_instance_valid(case_body):
		var case_layer=1 if case.visible and cargo.mode=="ground" else 0
		if case_body.collision_layer!=case_layer: case_body.collision_layer=case_layer
	var cargo_target=case_grip.global_position-case.global_basis.y.normalized()*.009
	if c.targets.five_evac_cargo.global_position!=cargo_target: c.targets.five_evac_cargo.global_position=cargo_target
	if cargo.mode=="ground":
		var stop=e.w.approach("bath_storage")-c.ORIGIN if by_stock(cargo) else point
		c.targets.five_evac_cargo.set_meta("approach",stop)
	update_cargo_audio(cargo,visible and c.public.five_day.items.get("well_tools",false))
	var patient=injured_player() if c.game.authority else null
	if not c.game.authority:
		for id in c.game.players:
			if e.identity(c.public,id)==c.public.five_day.injury.get("token",""): patient=c.game.players[id]
	if is_instance_valid(patient):
		var solo=c.game.players.size()==1
		var support_target=patient.global_position+Vector3(.14,1.18,-.08)
		if solo:
			# The prompt slides along the actual left pipe. The Skin solver
			# below still has to reach its measured metal surface.
			var x=clampf(patient.global_position.x-c.ORIGIN.x-.46,end.x+.36,start.x-.36)
			support_target=c.ORIGIN+Vector3(x,at.y+.875,at.z+.652)
		var shape=c.targets.five_evac_support.get_child(0).shape
		var extent=Vector3(.72,.21,.19) if solo else Vector3(.52,.61,.4)
		if shape.size!=extent: shape.size=extent
		if c.targets.five_evac_support.global_position!=support_target: c.targets.five_evac_support.global_position=support_target
	# G releases the conserved case without aiming. Its interaction volume
	# must not intercept its own carrier's ray to a hatch or station device;
	# other players can still point at the held case or take it after a drop.
	var local_carrier=is_instance_valid(c.game.local_player) and carrying(c.public,c.game.local_player.peer_id)
	var cargo_layer=4 if case.visible and cargo.mode!="packed" and not local_carrier and c.public.five_day.event in ["E-01","E-02"] else 0
	if c.targets.five_evac_cargo.collision_layer!=cargo_layer: c.targets.five_evac_cargo.collision_layer=cargo_layer
	var near_bridge=is_instance_valid(patient) and absf(patient.global_position.x-c.ORIGIN.x-at.x)<4 and absf(patient.global_position.z-c.ORIGIN.z-at.z)<1.4 and absf(patient.global_position.y-c.ORIGIN.y-at.y)<.5
	# A teammate at the shoulder can use left click by proximity. Never intercept
	# the ray to a real player / case with a box attached to their chest.
	var support_layer=4 if visible and c.public.five_day.event=="E-01" and c.public.five_day.done.has("steps") and near_bridge and c.game.players.size()==1 else 0
	if c.targets.five_evac_support.collision_layer!=support_layer: c.targets.five_evac_support.collision_layer=support_layer
func update_cargo_audio(cargo: Dictionary,visible: bool):
	# Seed restored/hidden state silently; consume skipped cues immediately.
	var current={"mode":str(cargo.get("mode","")),"visible":visible}
	var previous=cargo_audio; cargo_audio=current
	if not visible or not previous.get("visible",false) or current==previous: return
	var cue=""
	if current.mode=="held" and previous.mode=="ground": cue="cargo_pickup"
	elif current.mode=="ground" and previous.mode=="held": cue="cargo_place"
	if not cue.is_empty(): preload("res://scripts/world_interaction_audio.gd").play(e.c,e.c.targets.five_evac_cargo,cue)
func boarding_ready() -> bool:
	var cargo=state().get("cargo",{})
	if cargo.get("mode","")=="held":
		for id in e.c.game.players:
			if e.c.member_tokens.get(id,"!")==cargo.holder: return live_player(e.c.game.players[id]) and e.aboard(e.c.game.players[id])
		return false
	if cargo.get("mode","")=="ground": return e.case_aboard(cargo)
	return cargo.get("mode","")=="packed" and e.state().get("boarded",false)
func stow():
	var cargo=state().cargo; var seat=0
	if cargo.mode=="held": seat=int(e.state().get("seats",{}).get(cargo.holder,0))
	seat=clampi(seat,0,e.ride.seats.size()-1)
	var point: Vector3=e.ride.seats[seat].point
	var bounds: AABB=case.get_meta("box_bounds")
	point.y+=bounds.size.y*case.scale.y*.5-.05+.015
	cargo.mode="packed"; cargo.holder=""; cargo.position=[point.x,point.y,point.z]; cargo["stowed"]=true
	state().support=""; clear_hands()
func release(id: int) -> bool:
	if e==null or not carrying(e.c.model.data,id): return false
	land_case(state().cargo,e.c.game.players.get(id)); return true
static func valid(s: Variant) -> bool:
	if not s is Dictionary or not s.get("crossings") is Dictionary or s.crossings.size()>128 or not s.get("support") is String or s.support.length()>64 or not s.get("gate_secured") is bool: return false
	if not Passage.valid(s): return false
	if s.has("source") and s.source!="well_tools": return false
	if s.has("gate_cohort")!=s.has("gate_passed") or s.has("gate_cohort")!=s.has("gate_manual_open"): return false
	if s.has("gate_cohort"):
		if not s.gate_cohort is Dictionary or not s.gate_passed is Dictionary or s.gate_cohort.size()>128 or s.gate_passed.size()>128 or not s.gate_manual_open is bool: return false
		for token in s.gate_cohort:
			if not token is String or token.is_empty() or token.length()>64 or not s.gate_cohort[token] is bool or not s.gate_cohort[token]: return false
		for token in s.gate_passed:
			if not s.gate_cohort.has(token) or not s.gate_passed[token] is bool or not s.gate_passed[token]: return false
	for token in s.crossings:
		if not token is String or token.is_empty() or token.length()>64: return false
		var number=s.crossings[token]
		if not (number is int or number is float) or not is_finite(float(number)) or number!=floor(number) or number<0 or number>3: return false
	var cargo=s.get("cargo")
	if not cargo is Dictionary or cargo.get("mode") not in ["ground","held","packed"] or not cargo.get("holder") is String or cargo.holder.length()>64 or not cargo.get("crossed") is bool: return false
	if cargo.has("stowed") and not cargo.stowed is bool: return false
	if (cargo.mode=="held")!=(not cargo.holder.is_empty()): return false
	var p=cargo.get("position")
	if not p is Array or p.size()!=3: return false
	for v in p:
		if not (v is int or v is float) or not is_finite(float(v)) or absf(float(v))>4000: return false
	return cargo.mode!="packed" or cargo.crossed
