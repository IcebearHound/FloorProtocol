extends RefCounted
const Space=preload("res://scripts/campaign/campaign_space.gd")
## Existing station and maintenance passages; no scene teleport on the false route.
const Library=preload("res://scripts/asset_library.gd")
const Containment=preload("res://scripts/campaign/false_platform_containment.gd")
var architecture
const FLOOR=-10.07639
var WAIT:
	get: return Space.point(c,"B10",Vector3(23,FLOOR+.025,-74))
const LINE=28.0
const LINE_NOTICE="platform_chain"
const BINDINGS={"false_platform":"five_false_platform"}
var _world: WeakRef
var w:
	get: return _world.get_ref() if _world else null
var c
var train=[]
var targets=[]
var labels=[]
var gate: AnimatableBody3D
var screen: Node3D
var near_line={}
var cues=preload("res://scripts/campaign/false_platform_cues.gd").new()
var crowd=[]
const Ballot=preload("res://scripts/campaign/retry_face.gd")
var retry_status: Ballot
var retry_confirm: Button
const RETRY_CONSENT="同意全队回到广播前"
var portal: MeshInstance3D
var portal_original={}
var platform_support: StaticBody3D
var platform_shapes=[]
var containment
var visuals_initialized=false
var visuals_active=false
var visuals_passage=false
# Leave enough space between shoulders
# for the person watching from WAIT to see one face turn ahead of the rest.
const MARKS=[
	Vector2(33.20,-73.57),Vector2(34.37,-75.63),
	Vector2(34.93,-72.72),Vector2(36.21,-75.02),
	Vector2(36.77,-73.94),Vector2(38.51,-75.81),
	Vector2(39.19,-72.81),Vector2(40.04,-74.59)]
const CROWD=8
const FLANKS=[Vector2.ZERO,Vector2(.76,.88),Vector2(1.65,.45),Vector2(1.52,1.39),Vector2(2.38,0)]
const WARNING=5.0
const CHASE=12.0
func state() -> Dictionary: return c.model.data.five_day.world.get("false_platform",{})
func active(view: Dictionary) -> bool: return view.five_day.event=="D5-05"
func setup(world):
	for job in setup_steps(world): job.call()

# The imported platform and its replacement supports form one collision
# operation. The gate, notices and each waiting passenger can yield.
func setup_steps(world) -> Array:
	var station=world.c.map.get_node("Underground/B10")
	var lib=Library.new()
	var jobs=[open_bay.bind(world,station),fit_station.bind(station),remember_train.bind(station,lib),
		fit_barrier,fit_screen.bind(lib)]
	for i in CROWD: jobs.append(fit_passenger.bind(i))
	return jobs

func open_bay(world,station):
	visuals_initialized=false
	_world=weakref(world); c=w.c; train=[]; targets=[]; labels=[]; crowd=[]
	# Keep the imported geometry intact for teardown. On the long B10
	# platform a single de-partitioned bay remains in place in every phase;
	# the shutter (not the floor or the walls) is the moving boundary.
	const Cut=preload("res://scripts/campaign/vent_geometry_cut.gd")
	var original=station.get_node("St_02")
	portal_original={"node":original,"visible":original.visible,"layers":{}}
	for body in original.find_children("*","PhysicsBody3D",true,false): portal_original.layers[body]=body.collision_layer
	portal=original.duplicate(); portal.name="FalsePlatformPassage"; w.root.add_child(portal); portal.global_transform=original.global_transform
	if Space.active(c):
		Cut.cut(self,portal,AABB(c.ORIGIN+Space.point(c,"B10",Vector3(28.8,FLOOR-.025,-79.1)),Vector3(.7,3.18,8.5)),false,true)
	else:
		# Remove both sides of the unused stair return in one operation.
		# The rear lining is at -70.185, just beyond the limit of the cut.
		Cut.cut(self,portal,AABB(c.ORIGIN+Vector3(23.82,FLOOR-.04,-77.19),Vector3(5.68,4.82,6.99)),false,true,"tile_tile")
		# The native flat platform is rendered at FLOOR. Its coplanar thin
		# triangle seams can recover the capsule below the one-sided surface.
		# Support only that measured standing slab, ending before the rail lip;
		# keep the source walls, sloped edge, end cap and track collisions.
		const Grades=preload("res://scripts/campaign/huaiyin_underground_grades.gd")
		var slab=AABB(Vector3(Grades.PLATFORM_START,FLOOR-.2,-78.55),Vector3(Grades.PLATFORM_END-Grades.PLATFORM_START,.2,78.55-70.185))
		platform_support=StaticBody3D.new(); platform_support.name="NativeStandingPlatformSupport"; w.root.add_child(platform_support)
		platform_support.position=slab.get_center()
		var support_shape=CollisionShape3D.new(); platform_support.add_child(support_shape)
		support_shape.shape=BoxShape3D.new(); support_shape.shape.size=slab.size
		platform_support.collision_layer=0
		var cut=AABB(c.ORIGIN+slab.position+Vector3.UP*.18,Vector3(slab.size.x,.04,slab.size.z))
		platform_shapes=[]
		var enclosure=c.map.get_node("Underground/MetroEnclosure")
		for floor_mesh in [portal,station.get_node("St_01"),station.get_node("St"),station.get_node("St_03"),enclosure.get_node("UnusedBayFloor"),enclosure.get_node("MaintenanceLanding")]:
			platform_shapes.append_array(preload("res://scripts/campaign/platform_collision.gd").replace(floor_mesh,cut))
		platform_support.collision_layer=1

func fit_station(station):
	if Space.active(c): return
	var enclosure=c.map.get_node("Underground/MetroEnclosure")
	architecture=preload("res://scripts/campaign/huaiyin_station.gd").new()
	w.root.add_child(architecture)
	architecture.install(c,station,enclosure,portal)

func remember_train(station,lib):
	var box=lib.bounds(station.get_node("subway_car"),station.global_transform).grow(.08)
	for node in station.get_children():
		if not node is MeshInstance3D or str(node.name).begins_with("St"): continue
		var bounds=lib.bounds(node,station.global_transform)
		if box.has_point(bounds.get_center()):
			var record={"node":node,"visible":node.visible,"layers":{}}
			for body in node.find_children("*","PhysicsBody3D",true,false): record.layers[body]=body.collision_layer
			train.append(record)

func fit_barrier():
	# Navigation ends on WAIT. Observe through the open grille at eye level,
	# not by looking down at an invisible target between the player's feet.
	w.anchor("five_false_platform","二号站台 · 内侧栅栏线外",WAIT+Vector3(4.,1.5,0),WAIT)
	c.targets.five_false_platform.get_child(0).shape.size=Vector3(.22,.72,1.36)
	targets.append("five_false_platform")

	gate=AnimatableBody3D.new(); gate.name="FalsePlatformInnerGate"; gate.sync_to_physics=false; gate.collision_layer=1; gate.collision_mask=2; w.root.add_child(gate)
	gate.position=Space.point(c,"B10",Vector3(LINE,FLOOR,-73.8))
	fit_grid(gate,Vector3(.08,2.55,10),Vector3(-.04,0,-5),PI/2)
	w.underground.well.body_shape(gate,Vector3(0,1.275,0),Vector3(.08,2.55,10))
	# A gate partly lowered from the lintel leaves a visible standing passage.
	gate.position.y=FLOOR+2.05
	mount_gate_notice()
	containment=Containment.new(); containment.setup(self)

func fit_screen(lib):
	screen=mount_batch_station(lib)

func fit_passenger(i: int):
	var actor=w.Actor.new(); actor.name="FalseQueue_"+str(i); w.root.add_child(actor)
	actor.build(c.RESIDENT_SKINS[i%c.RESIDENT_SKINS.size()]); actor.position=queue_point(i); actor.rotation.y=PI/2
	actor.travel_speed=9.0; actor.precise_steps=true; crowd.append(actor)

func fit_grid(parent: Node3D,size: Vector3,at: Vector3,angle: float):
	# These grids have no live source edits to copy. Fit one fresh scene
	# directly to each body, including its own mesh node and animation player.
	var model=w.Assets.instantiate("isolation_grid")
	var pose=Transform3D(Basis(Vector3.UP,angle),Vector3.ZERO)
	w.underground.well.fit_instance(model,parent,pose,size,at)

func batch_piece(parent: Node3D,title: String,at: Vector3,size: Vector3,finish: Material) -> MeshInstance3D:
	var model=MeshInstance3D.new(); model.name=title
	var mesh=BoxMesh.new(); mesh.size=size; mesh.material=finish; model.mesh=mesh
	parent.add_child(model); model.position=at
	return model

func mount_gate_notice():
	# Mount the stencil on the moving steel gate, above the actual passage.
	# No interaction shape or invisible fence on the painted waiting line.
	var board=Node3D.new(); board.name="CheckInLane02"; gate.add_child(board)
	board.position=Vector3(-.105,.412,-.2); board.rotation.y=-PI*.5
	var enamel=StandardMaterial3D.new(); enamel.albedo_color=Color("182629"); enamel.roughness=.68
	var paint=StandardMaterial3D.new(); paint.albedo_color=Color("dda962")
	paint.emission_enabled=true; paint.emission=Color("d49147"); paint.emission_energy_multiplier=.48
	batch_piece(board,"Enamel",Vector3.ZERO,Vector3(4.6,.49,.045),enamel)
	batch_piece(board,"Line",Vector3(0,-.226,.025),Vector3(4.57,.028,.006),paint)
	const Signs=preload("res://scripts/campaign/station_signs.gd")
	var legend=Signs.fit(board,Signs.CHECK_IN,Vector3(0,.012,.026),Vector2(3.913,.414))
	legend.material_override.emission_energy_multiplier=.48

func mount_batch_station(lib) -> Node3D:
	var fixture=Node3D.new(); fixture.name="PlatformBatchFixture"; w.root.add_child(fixture)
	# The inside face of the original tiled bay wall. Everything stays
	# above standing/jumping headroom; the bay itself stays traversable.
	const BACK=-70.185
	const SHELF=3.18
	fixture.position=Space.point(c,"B10",Vector3(25.88,FLOOR+SHELF,BACK))
	var steel=StandardMaterial3D.new(); steel.albedo_color=Color("#526462"); steel.roughness=.76
	var enamel=StandardMaterial3D.new(); enamel.albedo_color=Color("#242e2c"); enamel.roughness=.83
	batch_piece(fixture,"WallMountPlate",Vector3(0,.16,-.015),Vector3(.80,.42,.035),steel)
	batch_piece(fixture,"ScreenShelf",Vector3(0,.015,-.355),Vector3(.76,.03,.710),steel)
	for side in [-1,1]:
		var support=batch_piece(fixture,"DiagonalShelfBrace",Vector3(side*.29,-.015,-.244),Vector3(.06,.065,.52),steel)
		support.rotation.x=.25
	var monitor=lib.instantiate("office/computer_monitor")
	monitor.name="BatchCRT"; fixture.add_child(monitor)
	var original=lib.bounds(monitor)
	monitor.scale=Vector3.ONE*(.40/original.size.y)
	monitor.rotation.y=PI*.5+.28
	var adjusted=lib.bounds(monitor)
	monitor.position=Vector3(-adjusted.get_center().x,.03-adjusted.position.y,-.357-adjusted.get_center().z)
	# The printed batch designation is part of the metal face, not a
	# separate floating label. The original signal surface remains blank.
	var batch_plate=batch_piece(fixture,"BatchPlate",Vector3(0,.060,-.720),Vector3(.754,.134,.022),enamel)
	batch_plate.rotation.x=-.24
	var plate_text=label("批次：——",Vector3.ZERO,PI)
	plate_text.reparent(batch_plate,false)
	plate_text.position=Vector3(0,0,-.012)
	plate_text.pixel_size=.0046
	# The long station has recessed white stops in the shared deck.
	if architecture: return fixture
	# Use worn white stops along the actual drop plane, separate from the
	# original continuous yellow stripe on the rail edge. No extra collider.
	var paint=StandardMaterial3D.new(); paint.albedo_color=Color("#deddd1"); paint.roughness=1
	var stripe=Node3D.new(); stripe.name="InnerGateStopMarks"; fixture.add_child(stripe)
	stripe.global_position=w.root.to_global(Space.point(c,"B10",Vector3(LINE-.04,FLOOR+.008,-74.30)))
	# Keep the row inside the actual tiled waiting bay, before the track side.
	for i in range(3,12):
		batch_piece(stripe,"FadedStopMark",Vector3(0,0,(i-5.5)*.59),Vector3(.14,.0025,.43),paint)
	return fixture

func queue_point(i: int) -> Vector3:
	return Space.point(c,"B10",Vector3(MARKS[i].x,FLOOR+.025,MARKS[i].y))

func collision_for(mesh: MeshInstance3D):
	var body=StaticBody3D.new(); mesh.add_child(body)
	var shape=CollisionShape3D.new(); body.add_child(shape)
	if Space.active(c):
		shape.shape=mesh.mesh.create_trimesh_shape()
		return
	# The v6 import is mirrored. Keep physics in an unreflected frame,
	# like the source kit, rather than reversing the working wall faces.
	var faces=mesh.transform*mesh.mesh.get_faces()
	if mesh.transform.basis.determinant()<0:
		for i in range(0,faces.size(),3):
			var tmp=faces[i+1]; faces[i+1]=faces[i+2]; faces[i+2]=tmp
	body.transform=mesh.transform.affine_inverse()
	var skin=ConcavePolygonShape3D.new()
	skin.set_faces(faces); skin.backface_collision=true; shape.shape=skin

func label(text: String,at: Vector3,angle: float) -> Label3D:
	var node=Label3D.new(); w.root.add_child(node); node.text=text; node.position=at; node.rotation.y=angle
	node.font=preload("res://scripts/horror_typography.gd").FONT; node.font_size=24; node.pixel_size=.007; node.double_sided=true; labels.append(node)
	return node

func online_event_cohort() -> Dictionary:
	var tokens={}
	for id in c.game.players:
		var token=str(c.member_tokens.get(id,""))
		if not token.is_empty(): tokens[token]=true
	return tokens

func extend_event_cohort(s: Dictionary):
	# Migration cannot reconstruct unseen past attendance. Retain every recorded
	# danger token plus current real online identities; never claim past quorum.
	if not s.has("cohort"):
		s.cohort=online_event_cohort(); s.cohort_origin="legacy_current_plus_recorded_danger"
		for token in s.danger: s.cohort[token]=true
	if s.group: return
	for token in online_event_cohort(): s.cohort[token]=true
	# A disconnect removes member_tokens/players but never removes this token.

func closed_inner_gate_box():
	if not is_instance_valid(gate) or gate.collision_layer==0 or gate.collision_mask==0: return null
	var found=null
	for node in gate.get_children():
		if not node is CollisionShape3D or node.disabled: continue
		if not node.shape is BoxShape3D or is_instance_valid(found): return null
		found=node
	return found

func closed_inner_gate_transform(box: CollisionShape3D) -> Transform3D:
	var at=gate.position; at.y=FLOOR
	return gate.get_parent().global_transform*Transform3D(gate.basis,at)*box.transform

func unscaled_orthogonal(basis: Basis) -> bool:
	return absf(basis.x.length()-1)<.0001 and absf(basis.y.length()-1)<.0001 and absf(basis.z.length()-1)<.0001 and absf(basis.x.dot(basis.y))<.0001 and absf(basis.x.dot(basis.z))<.0001 and absf(basis.y.dot(basis.z))<.0001

func whole_body_past_closed_gate(p,box: CollisionShape3D,closed: Transform3D) -> bool:
	if not p is CharacterBody3D or p.downed or p.hidden or p.traversing or not inside(p) or not p.has_floor_support(): return false
	if (p.collision_layer & gate.collision_mask)==0 or (p.collision_mask & gate.collision_layer)==0: return false
	var count=0; var half=box.shape.size*.5
	for owner in p.get_shape_owners():
		if p.is_shape_owner_disabled(owner): continue
		var world=p.global_transform*p.shape_owner_get_transform(owner)
		if not unscaled_orthogonal(world.basis): return false
		for index in p.shape_owner_get_shape_count(owner):
			var shape=p.shape_owner_get_shape(owner,index)
			if not shape is CapsuleShape3D: return false
			var local=closed.affine_inverse()*world
			var segment=maxf(0,shape.height*.5-shape.radius)
			var row=Vector3(local.basis.x.x,local.basis.y.x,local.basis.z.x)
			var extent=shape.radius*row.length()+segment*absf(local.basis.y.x)
			if local.origin.x-extent<=half.x+maxf(.01,p.safe_margin): return false
			# Certify the complete capsule against all three standing grids too.
			# A legacy pose on the track or past the blind end cannot count as a
			# member safely enclosed on the original platform slab.
			if local.origin.x+extent>=Containment.END-LINE-.04-maxf(.01,p.safe_margin): return false
			var z_row=Vector3(local.basis.x.z,local.basis.y.z,local.basis.z.z)
			var z_extent=shape.radius*z_row.length()+segment*absf(local.basis.y.z)
			if local.origin.z-z_extent<=Containment.RAIL+73.8+.04+maxf(.01,p.safe_margin): return false
			if local.origin.z+z_extent>=Containment.WALL+73.8-.04-maxf(.01,p.safe_margin): return false
			count+=1
	return count>0

func safe_group_can_close(s: Dictionary) -> bool:
	if s.cohort.is_empty() or s.cohort.size()>128: return false
	# Existing online sessions have at most eight members and eight pursuers.
	# The physical side/end grids must already be present before the original
	# door closes; sealing must never fabricate a blocker around a player.
	if containment==null or not containment.enabled or s.cohort.size()>crowd.size(): return false
	var box=closed_inner_gate_box()
	if not is_instance_valid(box): return false
	var closed=closed_inner_gate_transform(box)
	# Current original box local +X is inward. Unknown scale/orientation fails
	# conservatively; no constant center threshold substitutes for real bodies.
	if not unscaled_orthogonal(closed.basis) or closed.basis.x.dot(gate.get_parent().global_transform.basis.x)<.9999: return false
	var online={}
	for id in c.game.players:
		var token=str(c.member_tokens.get(id,""))
		if token.is_empty() or online.has(token) or not s.cohort.has(token): return false
		online[token]=c.game.players[id]
	for token in s.cohort:
		if not online.has(token) or s.danger.get(token,{}).get("phase","")=="caught" or online[token].hurt_until>c.survival.clock(): return false
		if not whole_body_past_closed_gate(online[token],box,closed): return false
	# Query the existing original box in its proposed closed transform. All
	# bodies selected by the actual gate mask must be clear, not only centers.
	var query=PhysicsShapeQueryParameters3D.new()
	query.shape=box.shape; query.transform=closed; query.collision_mask=gate.collision_mask
	query.exclude=[gate.get_rid()]; query.collide_with_bodies=true; query.collide_with_areas=false; query.margin=.01
	return gate.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty()

func initialize():
	if not active(c.model.data) or not state().is_empty(): return
	var rows=[]
	for i in CROWD:
		var at=queue_point(i); rows.append({"position":[at.x,at.y,at.z],"yaw":PI/2,"moving":false})
	c.model.data.five_day.world.false_platform={"gate_goal":0.0,"seen":{},"opened":false,"returned":false,"danger":{},"votes":{},"group":false,"gate":0.0,"crowd":rows,"cohort":online_event_cohort(),"cohort_origin":"event_current_online"}

func inside(p) -> bool:
	var at=Space.legacy(c,"B10",p.global_position-c.ORIGIN)
	return at.x>LINE+.25 and at.x<72 and at.y>FLOOR-.6 and at.y<FLOOR+1.8 and at.z> -80 and at.z< -70

func caught(id: int) -> bool:
	if c.game.authority: return state().get("danger",{}).get(c.member_tokens.get(id,""),{}).get("phase","")=="caught"
	return c.public.five_day.world.get("false_platform",{}).get("danger",{}).values().any(func(row): return int(row.get("peer",0))==id and row.phase=="caught")

func route_position(pos: Vector3) -> bool:
	if not active(c.model.data) or not state().get("opened",false): return false
	var at=pos-c.ORIGIN
	if Space.active(c): return Space.underground(c,pos)
	return preload("res://scripts/campaign/huaiyin_metro_layout.gd").contains(c.map,pos) or AABB(Vector3(-14,-11,-57),Vector3(19,4,32)).has_point(at)

func restorable_route_position(pos: Vector3) -> bool:
	if not route_position(pos): return false
	if not state().get("group",false): return true
	var platform=Space.legacy(c,"B10",pos-c.ORIGIN)
	# Route classification stays broad so the director actually calls this
	# position repair for an old underground pose outside the new side grids.
	return platform.x>LINE+.45 and platform.x<Containment.END-.35 and platform.z>Containment.RAIL+.35 and platform.z<Containment.WALL-.35 and absf(platform.y-FLOOR)<.2

func restore_position(pos: Vector3,fallback: Vector3) -> Vector3:
	# Chapter's generic bathroom restore clamps all underground saves upstairs.
	# A false-route save instead keeps its real, supported and unobstructed floor.
	for radius in [0.0,.35,.7]:
		for angle in 8:
			var next=pos+Vector3(cos(angle*PI/4),0,sin(angle*PI/4))*radius
			if restorable_route_position(next) and c.residential_space.supported(c,next) and c.game.get_world_3d().direct_space_state.intersect_shape(c.residential_space.query(next),1).is_empty(): return next
	if state().get("group",false):
		# Only a save-position repair uses these supported original queue spots;
		# the live chase never relocates either a player or a pursuer.
		for i in CROWD:
			var next=c.ORIGIN+queue_point(i)
			if restorable_route_position(next) and c.residential_space.supported(c,next) and c.game.get_world_3d().direct_space_state.intersect_shape(c.residential_space.query(next),1).is_empty(): return next
	return fallback

func guard(task: String,id: int) -> String:
	var f=c.model.data.five_day
	if task=="descend":
		if not w.underground.state().get("metro_power",false): return "通往车站的铁门还没电，先别下去。"
		if not c.Layout.in_bathroom(c,c.game.players[id].global_position): return "请在原卫生间活地板旁操作。"
	if task=="inspect":
		if float(state().get("seen",{}).get(c.member_tokens.get(id,""),0))<3: return "别过白线。停下，看看核验区里的人。"
	if task=="back":
		if not state().get("danger",{}).is_empty(): return "仍有队员在危险区。请先撤回；已有队员遇难时请由全队选择统一重试。"
		if not all_back(): return "通路仍可返回。请让全队沿原路爬回卫生间，再关好活地板。"
		if float(w.underground.state().gates.metro)>=.01 or float(state().gate_goal)>.5: return "最后一人关好通往车站的铁门，再沿原路回卫生间。"
	if task=="cross": return "轨道上没有列车，核验岗也没人。沿来路还能返回。"
	return ""

func effect(task: String,who: Dictionary):
	if task=="descend":
		# A pre-broadcast save can contain the old, unopened two-file queue.
		# Place only these untouched extras, never a seen or pursuing body.
		var s=state()
		if not s.opened and not s.returned and not s.group and s.seen.is_empty() and s.danger.is_empty() and s.crowd.size()==CROWD:
			for i in crowd.size():
				var row=s.crowd[i]
				var old=Space.point(c,"B10",Vector3(34+floori(i*.5)*2,FLOOR+.025,-73-(i%2)*2))
				if row.moving or not Vector3(row.position[0],row.position[1],row.position[2]).is_equal_approx(old): continue
				var at=queue_point(i)
				crowd[i].position=at
				row.position=[at.x,at.y,at.z]
		state().opened=true
		var opening="黄环横杆已放回箱边。" if c.model.data.five_day.branches.get("extra_bar",false) else "盖板打开了。"
		c.send_message(int(who.id),opening+"对准梯口按 E，按住 S 下行，W 返回。通往车站的铁门用 E 开关。")
	elif task=="back":
		state().returned=true; state().opened=false
		# The authoritative input can precede the next rendered frame
		# (or an immediate pause). Silence the gate in the same step.
		cues.reset()

func request(id: int,value: String,key: String):
	if not c.game.players.has(id) or not active(c.model.data): return
	if value=="gate": gate_request(id,key); return
	if value!="vote" or not state().danger.values().any(func(row): return row.phase=="caught"): return
	var token=str(c.member_tokens.get(id,""))
	if token.is_empty(): return
	state().votes[token]=true
	for peer in c.game.players:
		if not state().votes.has(c.member_tokens.get(peer,"!")): w.commit(); c.send_message(id,"已提交同意。在线名单变动后需重新确认。"); return
	w.Rules.fail(c.model,"深入者已遇难。全体在线队员同意从假广播前恢复人员与物资。","false_platform_local")
	w.commit(); c.call_deferred("perform",1,"retry","","")

func can_vote(view: Dictionary) -> bool:
	return active(view) and view.five_day.world.get("false_platform",{}).get("danger",{}).values().any(func(row): return row.phase=="caught")

# While the last traveller climbs, aiming at the lid still means
# "descend". The hint and the actual E press must make the same decision.
func all_back() -> bool:
	return c.game.players.values().all(func(p): return not p.downed and not p.traversing and c.Layout.in_bathroom(c,p.global_position))

func can_close() -> bool:
	var f=c.public.five_day
	if not w.Rules.available(c.public,w.Rules.find_task(c.public,"back")) or not all_back(): return false
	var platform=f.world.false_platform
	return platform.danger.is_empty() and float(platform.gate_goal)<.5 and float(f.world.underground.gates.metro)<.01

func return_step() -> Dictionary:
	var f=c.public.five_day
	var platform=f.world.get("false_platform",{})
	if not platform.get("opened",false) or not platform.get("danger",{}).is_empty(): return {}
	if not c.Layout.in_bathroom(c,c.game.local_player.global_position): return {}
	if not all_back(): return {"key":"five_hatch","title":"留在梯口接应，等同伴爬回来"}
	if float(platform.gate_goal)>.5:
		return {"key":"five_gate_metro_near","title":"沿梯子下去，关好通往车站的铁门"}
	if float(f.world.underground.gates.metro)>=.01:
		return {"key":"five_hatch","title":"等铁门落到底，再关盖板"}
	return {"key":"five_hatch","title":"对准活地板按 E，扣好盖板"}

func input(event: InputEvent) -> bool:
	if not active(c.public) or not event is InputEventKey or not event.pressed or event.echo: return false
	var code=event.physical_keycode if event.physical_keycode else event.keycode
	if code==KEY_J and can_vote(c.public):
		c.open_panel("five_false_retry"); return true
	if code==KEY_E and c.aim() in ["five_gate_metro_near","five_gate_metro_far"]:
		c.request("five_false_platform","gate",c.aim()); return true
	if code==KEY_E and c.aim()=="five_hatch":
		var f=c.public.five_day
		if not f.world.get("false_platform",{}).get("opened",false):
			if w.Rules.available(c.public,w.Rules.find_task(c.public,"descend")): c.request("five_act","D5-05/descend","hatch")
			return true
		if can_close():
			c.request("five_act","D5-05/back","hatch"); return true
		var key="access_"+w.underground.SHAFT+"_down"
		if c.game.authority: c.access.request(1,key)
		else: c._access_request.rpc_id(1,key)
		return true
	return false

func panel(key: String) -> bool:
	if key!="five_false_retry": return false
	if c.actions.gathering: return true
	Ballot.new().open(self)
	refresh_retry_panel()
	return true

func refresh_retry_panel():
	if c.modal_key!="five_false_retry" or not c.panel.visible or not is_instance_valid(retry_status) or not is_instance_valid(retry_confirm): return
	var s=c.public.five_day.world.get("false_platform",{})
	if not active(c.public) or not s.get("danger",{}).values().any(func(row): return row.phase=="caught"):
		c.close_panel(); return
	var votes=s.get("votes",{})
	var token: String
	var confirmed: int
	var total: int
	if c.game.authority:
		# Match request(): only identities with a body in the current team count.
		total=c.game.players.size()
		token=str(c.member_tokens.get(c.game.multiplayer.get_unique_id(),""))
		for id in c.game.players:
			if votes.has(c.member_tokens.get(id,"!")): confirmed+=1
	else:
		var online=c.public.get("team_requirements",{}).get("online",[])
		# Lobby and campaign messages can arrive in different frames. Wait for
		# the already-replicated roster that votes were rebased against.
		if online.size()!=c.game.roster.size() or not online.all(func(id): return c.game.roster.has(int(id))):
			retry_status.tally(0,-1,false)
			retry_confirm.disabled=true; retry_confirm.text=RETRY_CONSENT
			return
		total=online.size()
		confirmed=votes.size() # TeamScaling clears all prior votes on a roster change.
		token=c.game.reconnect_token.sha256_text()
	var voted=votes.has(token)
	var waiting=voted and confirmed<total
	retry_status.tally(confirmed,total,voted)
	retry_confirm.disabled=waiting
	retry_confirm.text="已同意" if waiting else RETRY_CONSENT
	retry_confirm.tooltip_text=retry_confirm.text

func gate_request(id: int,key: String):
	if not active(c.model.data) or not state().get("opened",false) or key not in ["five_gate_metro_near","five_gate_metro_far"] or w.request_context(id,key).is_empty(): return
	if not w.underground.state().metro_power: return
	state().gate_goal=0.0 if float(state().gate_goal)>.5 else 1.0; w.commit()
	c.send_message(id,"通往车站的铁门正在打开。排水道的栅栏没动。" if state().gate_goal>.5 else "通往车站的铁门正在落下。等它合严再走。")

func tick(delta: float):
	if not active(c.model.data) or state().is_empty(): return
	var dt=clampf(delta,0,.25); var u=w.underground.state()
	containment.advance(dt)
	extend_event_cohort(state())
	if state().opened:
		u.gates.metro=move_toward(float(u.gates.metro),float(state().gate_goal),dt*.35)
		u.metro_latched=float(u.gates.metro)<.01
	for id in c.game.players:
		var p=c.game.players[id]; var token=str(c.member_tokens.get(id,""))
		if token.is_empty() or p.downed or p.hidden or p.traversing: continue
		var at=p.global_position-c.ORIGIN
		var lane=Space.legacy(c,"B10",at)
		if lane.x<LINE-5 or not state().opened: near_line.erase(token)
		if state().opened and lane.x>LINE-3.6 and lane.x<LINE and absf(lane.y-FLOOR)<1.8 and lane.z> -80 and lane.z< -70 and not near_line.has(token):
			near_line[token]=true
			c.send_message(int(id),"最后一个人越过白线，身后的闸就会锁死。",LINE_NOTICE)
		if state().opened and at.distance_squared_to(WAIT)<9 and lane.x<LINE and float(state().seen.get(token,0))<3 and w.interaction.looking(p,c.targets.five_false_platform):
			state().seen[token]=minf(3,float(state().seen.get(token,0))+dt)
		if state().opened and inside(p) and not state().danger.has(token):
			state().danger[token]={"phase":"warning","elapsed":0.0,"peer":id}
	var s=state()
	if not s.opened: return
	# A disconnected identity keeps its existing danger; it cannot freeze a
	# committed group chase or donate that state to a replacement identity.
	var online_tokens=c.game.players.keys().map(func(id): return c.member_tokens.get(id,""))
	for token in s.danger:
		if token in online_tokens: continue
		var row=s.danger[token]; row.peer=0; row.elapsed=minf(CHASE+WARNING,float(row.elapsed)+dt)
		if row.phase=="warning" and row.elapsed>=WARNING: row.phase="chase"; row.elapsed=0.0
		elif row.phase=="chase" and row.elapsed>=CHASE: row.phase="caught"
	if not s.group and safe_group_can_close(s):
		# Actual original leaf is closed in this same tick before group/chase.
		# No await, body push, teleport, freeze or immunity between query/commit.
		gate.position.y=FLOOR; s.gate=1.0; s.group=true
		for id in c.game.players:
			var token=str(c.member_tokens.get(id,"")); s.danger[token]={"phase":"chase","elapsed":0.0,"peer":id}
	var group_sealed=s.group and is_instance_valid(gate) and gate.collision_layer!=0 and gate.position.y<=FLOOR+.025
	var new_loss=false
	for id in c.game.players:
		var token=str(c.member_tokens.get(id,"")); var p=c.game.players[id]
		if not s.danger.has(token): continue
		var row=s.danger[token]; row.peer=id
		# Before safe full-party commitment, actual living retreat remains available.
		# Old already-committed saves retain their existing gradual gate phase.
		# Caught or disconnected identities never donate or erase their danger.
		if not group_sealed and row.phase in ["warning","chase"] and not p.downed and not p.hidden and not p.traversing and Space.legacy(c,"B10",p.global_position-c.ORIGIN).x<LINE-.3:
			s.danger.erase(token); s.votes.clear()
			c.send_message(int(id),"退回白线外了。沿原路回卫生间，最后一人过门后关好铁门。")
			continue
		row.elapsed=minf(CHASE+WARNING,float(row.elapsed)+dt)
		if row.phase=="warning" and row.elapsed>=WARNING: row.phase="chase"; row.elapsed=0.0
		if row.phase=="chase":
			var contact=crowd.find_custom(func(actor): return actor.global_position.distance_to(p.global_position)<1.05 and c.game.clear_line(actor.global_position+Vector3.UP,p.global_position+Vector3.UP))
			# Online bodies are caught by the actual crowd, never a remote timer.
			var helping=p.revive_target!=0 and caught(p.revive_target)
			if row.elapsed>=2.5 and contact>=0 and not helping and c.survival.clock()>=p.hurt_until:
				row.phase="caught"
				c.vitals.down(p,{"kind":"platform","skin":crowd[contact].avatar.appearance})
				s.votes.clear()
				new_loss=true
	var close_gate=s.group
	s.gate=move_toward(float(s.gate),1.0 if close_gate else 0.0,dt*.8)
	# Assign each living danger identity its own original queue body. Eight
	# online members cannot all draw the same nearest pursuer away from one
	# survivor. No pursuer spawns beside, jumps to or remotely kills a target.
	var chasers=[]
	for id in c.game.players:
		var token=str(c.member_tokens.get(id,"")); var p=c.game.players[id]
		if s.danger.get(token,{}).get("phase","")=="chase" and not p.downed: chasers.append({"token":token,"player":p})
	chasers.sort_custom(func(left,right): return left.token<right.token)
	for i in crowd.size():
		var actor=crowd[i]; var target=null
		if not chasers.is_empty(): target=chasers[i%chasers.size()].player
		if target:
			# The same physical speed advantage applies after save/reconnect and
			# to progression-enhanced sprinting. It does not depend on elapsed.
			var sprint=5.0*target.speed_multiplier()
			actor.travel_speed=maxf(9.0,sprint+4.0)
			pursue(i,actor,target,chasers.size(),dt)
		else:
			actor.moving=false
			if not s.danger.is_empty(): actor.rotation.y=rotate_toward(actor.rotation.y,-PI*.5,dt*(8.+.6*i))
			elif i==0 and s.seen.values().any(func(t): return t>=2.0):
				# One person breaks ranks before the rest, while there is still
				# room to reconsider. Facing is replicated through the crowd row.
				actor.rotation.y=rotate_toward(actor.rotation.y,-PI*.5,dt*2.35)
		var at=actor.position; s.crowd[i]={"position":[at.x,at.y,at.z],"yaw":actor.rotation.y,"moving":actor.moving}
	if new_loss:
		for peer in c.game.players: c.send_message(int(peer),"队员倒在白线内。靠近救援；按 J 可发起统一重试。")

func rescued(p):
	var s=state()
	s.danger.erase(c.member_tokens.get(p.peer_id,"")); s.votes.clear()
	# A hand brought back from beyond the line buys a retreat, not a
	# completed objective. The original gate can actually open again.
	s.group=false
	p.hurt_until=c.survival.clock()+7.

func pursue(index: int,actor,target,count: int,dt: float):
	var goal=containment.chase_goal(index,actor,target)
	var offset=goal-target.global_position
	offset.y=0
	if offset.length_squared()>.25*.25 or not actor.near(target.global_position,3.3):
		actor.move_direct(goal,dt)
		return
	# One pursuer per player still closes directly into physical reach.
	# Flankers spread to either side only on a clear last approach; piling
	# eight non-blocking bodies on the lens hides the very first strike.
	var place=floori(float(index)/count)
	if place>0:
		var side=-1 if place%2 else 1
		var mark=FLANKS[ceili(place*.5)]
		var spot=goal+Vector3(mark.x,0,mark.y*side)
		if containment.sweep(actor,actor.global_position,spot):
			actor.move_direct(spot,dt,.12)
			if actor.near(spot,.22):
				var toward=target.global_position-actor.global_position
				actor.rotation.y=rotate_toward(actor.rotation.y,atan2(toward.x,toward.z),dt*12.)
			return
	actor.move_direct(goal,dt,.78 if c.game.clear_line(actor.global_position+Vector3.UP,target.global_position+Vector3.UP) else .05)
	if not actor.moving:
		var toward=target.global_position-actor.global_position
		actor.rotation.y=rotate_toward(actor.rotation.y,atan2(toward.x,toward.z),dt*12.)

func visuals():
	var visible=active(c.public); var f=c.public.five_day; var s=f.world.get("false_platform",{})
	var passage=visible or f.event in ["E-01","E-02"]
	if visuals_initialized and not visible and not visuals_active and passage==visuals_passage: return
	if visible and not visuals_active:
		preload("res://scripts/campaign/rainmark_sign.gd").fit(gate)
		for body in crowd:
			preload("res://scripts/campaign/visiting_clothes.gd").imitation(body.avatar)
	visuals_initialized=true; visuals_active=visible; visuals_passage=passage
	if architecture: architecture.gate(passage,f.event in ["E-01","E-02"])
	var fitted=architecture!=null or passage
	portal_original.node.visible=not fitted and portal_original.visible; portal.visible=fitted
	for body in portal_original.layers: body.collision_layer=0 if fitted else portal_original.layers[body]
	for body in portal.find_children("*","PhysicsBody3D",true,false): body.collision_layer=1 if fitted else 0
	for record in train:
		if is_instance_valid(record.node): record.node.visible=false if visible else record.visible
		for body in record.layers:
			if is_instance_valid(body): body.collision_layer=0 if visible else record.layers[body]
	for key in targets: c.targets[key].collision_layer=4 if visible else 0
	for node in labels: node.visible=visible
	gate.visible=visible; gate.collision_layer=1 if visible else 0; screen.visible=visible
	containment.visuals(visible)
	gate.position.y=FLOOR+2.05*(1-float(s.get("gate",0)))
	for i in crowd.size():
		var actor=crowd[i]; actor.visible=visible; actor.collision_layer=2 if visible else 0
		if visible and s.get("crowd",[]).size()==CROWD:
			var row=s.crowd[i]; actor.position=Vector3(row.position[0],row.position[1],row.position[2]); actor.rotation.y=row.yaw; actor.moving=row.moving
			actor.avatar.locomotion="run" if row.moving else "idle"
	if visible: cues.present(self,s)
	else: cues.reset()
	refresh_retry_panel()

func restore():
	visuals_initialized=false; near_line.clear(); cues.reset()
	if is_instance_valid(architecture): architecture.restore()
	architecture=null
	if containment!=null: containment.restore(); containment=null
	preload("res://scripts/campaign/platform_collision.gd").restore(platform_shapes); platform_shapes=[]
	if is_instance_valid(portal_original.get("node")):
		portal_original.node.visible=portal_original.visible
		for body in portal_original.layers:
			if is_instance_valid(body): body.collision_layer=portal_original.layers[body]
	for record in train:
		if is_instance_valid(record.node): record.node.visible=record.visible
		for body in record.layers:
			if is_instance_valid(body): body.collision_layer=record.layers[body]
	train=[]; targets=[]; labels=[]; gate=null; screen=null; crowd=[]; portal=null; portal_original={}; platform_support=null

static func valid(s: Variant) -> bool:
	if not s is Dictionary or not s.get("opened") is bool or not s.get("returned") is bool or not s.get("seen") is Dictionary or s.seen.size()>128: return false
	var n=s.get("gate_goal")
	if not (n is float or n is int) or not is_finite(float(n)) or (float(n)!=0 and float(n)!=1): return false
	if s.returned and s.opened: return false
	for token in s.seen:
		if not token is String or token.is_empty() or token.length()>64: return false
		n=s.seen[token]
		if not (n is float or n is int) or not is_finite(float(n)) or n<0 or n>3: return false
	if not s.get("group") is bool or not s.get("votes") is Dictionary or not s.get("danger") is Dictionary or s.danger.size()>128 or s.votes.size()>128: return false
	n=s.get("gate")
	if not (n is float or n is int) or not is_finite(float(n)) or n<0 or n>1: return false
	for token in s.danger:
		if not token is String or token.is_empty() or token.length()>64: return false
		var row=s.danger[token]
		if not row is Dictionary or row.get("phase") not in ["warning","chase","caught"]: return false
		if row.has("peer"):
			var peer=row.peer
			if not (peer is float or peer is int) or not is_finite(float(peer)) or peer<0 or peer>2147483647 or peer!=floor(peer): return false
		n=row.get("elapsed")
		if not (n is float or n is int) or not is_finite(float(n)) or n<0 or n>CHASE+WARNING: return false
	for token in s.votes:
		if not token is String or token.is_empty() or token.length()>64 or not s.votes[token] is bool or not s.votes[token]: return false
	if not s.get("crowd") is Array or s.crowd.size()!=CROWD: return false
	for row in s.crowd:
		if not row is Dictionary or not row.get("position") is Array or row.position.size()!=3 or not row.get("moving") is bool: return false
		for value in row.position+[row.get("yaw")]:
			if not (value is float or value is int) or not is_finite(float(value)) or absf(value)>500: return false
	if s.has("cohort"):
		if not s.cohort is Dictionary or s.cohort.size()>128 or s.get("cohort_origin") not in ["event_current_online","legacy_current_plus_recorded_danger"]: return false
		for token in s.cohort:
			if not token is String or token.is_empty() or token.length()>64 or not s.cohort[token] is bool or not s.cohort[token]: return false
	if s.returned and not s.danger.is_empty(): return false
	return true
