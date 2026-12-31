extends RefCounted
## Host owns aperture; clients render the same articulated scissor geometry.
const TRAVEL_SECONDS=6.0
const HOLD_SECONDS=8.0
const CELLS=12
const Fittings=preload("res://scripts/campaign/street_fittings.gd")
var c
var map_id=0
var gates={}
var pressed={}

func setup(chapter):
	c=chapter
	if c.map_kind!="home" or not is_instance_valid(c.map): gates.clear(); map_id=0; return
	if map_id==c.map.get_instance_id(): return
	gates.clear(); pressed.clear(); map_id=c.map.get_instance_id()
	var root=c.map.get_node_or_null("CompoundGates")
	if not root: return
	# Staged activation builds the gates before the street render pass.
	preload("res://scripts/campaign/courtyard_rail.gd").install(c.map)
	for gate in root.get_children():
		if str(gate.name) in ["G-N","G-S","G-E","G-W"]: build(gate)

func state(key: String) -> Dictionary:
	var data=c.model.data if c.game.authority else c.public
	return data.get("compound_gates",{}).get(key,{"opening":1.0,"target":1.0,"pressure":0.0,"forced_until":0.0})

func build(gate: Node3D):
	if preload("res://scripts/campaign/campaign_space.gd").active(c) and str(gate.name) in ["G-E","G-W"]:
		# Express source posts in the local X articulation frame, preserving world poses.
		var poses={}
		for child in gate.get_children():
			if child is Node3D: poses[child]=child.global_transform
		gate.rotation.y=PI/2
		for child in poses: child.global_transform=poses[child]
	var key="compound_"+str(gate.name)
	# Fit the post shafts against the masonry, not the old folded models.
	# The packaged south gate still has an editor offset on its left mesh.
	var faces: Vector2=gate.get_meta("rail_faces",Vector2.ZERO)
	var left=faces.x+Fittings.GATE_POST_WIDTH*.5
	var right=faces.y-Fittings.GATE_POST_WIDTH*.5
	var meshes=gate.find_children("*","MeshInstance3D",true,false)
	if faces==Vector2.ZERO:
		# Compact layouts without stone piers still use their source posts.
		var bounds=AABB(); var first=true
		for mesh in meshes:
			var box=(gate.global_transform.affine_inverse()*mesh.global_transform)*mesh.get_aabb()
			bounds=box if first else bounds.merge(box); first=false
		left=bounds.position.x; right=bounds.end.x
	for mesh in meshes: mesh.hide()
	for shape in gate.find_children("*","CollisionShape3D",true,false): shape.disabled=true
	var middle=(left+right)*.5
	var row={"node":gate,"leaves":[],"left":left,"right":right,"middle":middle}
	for side in [-1,1]:
		var anchor=left if side<0 else right
		var leaf=Node3D.new(); leaf.name="FoldingLeft" if side<0 else "FoldingRight"; gate.add_child(leaf)
		var span=absf(middle-anchor)
		var parts={"node":leaf,"anchor":anchor,"sign":-side,"span":span}
		parts.posts=lattice(leaf,"Uprights","upright",CELLS+1)
		parts.bars=lattice(leaf,"Crossbars","crossbar",CELLS*4)
		var head=Node3D.new()
		head.name="ContactEdge"
		head.rotation.y=PI if side>0 else 0.
		leaf.add_child(head); parts.head=head
		var body=AnimatableBody3D.new(); body.name="GateBarrier"; body.collision_layer=1; body.collision_mask=0; body.sync_to_physics=false; body.set_meta("compound_gate",key); leaf.add_child(body)
		var collider=CollisionShape3D.new(); collider.shape=BoxShape3D.new(); body.add_child(collider); parts.body=body; parts.collider=collider
		row.leaves.append(parts)
		var area=Area3D.new(); area.name="GateSwitchLeft" if side<0 else "GateSwitchRight"; area.collision_layer=4; area.collision_mask=0; area.position=Vector3(anchor,1,0)
		area.set_meta("campaign_target",key); area.set_meta("title","小区折叠门 · 缓慢开关"); gate.add_child(area)
		var trigger=CollisionShape3D.new(); trigger.shape=BoxShape3D.new(); trigger.shape.size=Vector3(.65,1.7,1.3); area.add_child(trigger)
		Fittings.gate(area,head)
		preload("res://scripts/campaign/scene_wayfinding.gd").gate(area,str(gate.name),side)
		# A broad interaction area covers both faces; keep the nearer switch selectable.
		if side<0: c.targets[key]=area
		else:
			area.set_meta("campaign_target",key+"_right"); c.targets[key+"_right"]=area
	gates[key]=row
	if c.game.authority:
		if not c.model.data.has("compound_gates"): c.model.data.compound_gates={}
		if not c.model.data.compound_gates.has(key): c.model.data.compound_gates[key]=state(key).duplicate()
	pose(row,float(state(key).opening))

# The moving lattice cannot use a static shadow batch: it breaks apart
# on the first motion. Keep two instance streams per hinged half, and
# leave the drive, barrier, signs and switches on their original nodes.
func lattice(parent: Node3D,label: String,part: String,count: int) -> MultiMesh:
	var mesh=load("res://assets/after_hours/winch/"+part+".res")
	var copies=MultiMesh.new(); copies.transform_format=MultiMesh.TRANSFORM_3D
	copies.mesh=mesh; copies.instance_count=count
	var node=MultiMeshInstance3D.new(); node.name=label
	node.multimesh=copies; parent.add_child(node)
	return copies

func pose(row: Dictionary,opening: float):
	if row.get("last_opening",-1.0)==opening: return
	row.last_opening=opening
	for leaf in row.leaves:
		var span=lerpf(float(leaf.span),.65,opening); var step=span/CELLS
		var posts: MultiMesh=leaf.posts; var bars: MultiMesh=leaf.bars
		var start: float=leaf.anchor; var stride: float=leaf.sign*step
		for i in CELLS+1:
			posts.set_instance_transform(i,Transform3D(Basis.IDENTITY,Vector3(start+stride*i,.8,0)))
		# Crossed rigid bars pivot as the wheeled uprights draw together.
		var length=sqrt(pow(float(leaf.span)/CELLS,2)+.72*.72)
		var height=sqrt(maxf(.01,length*length-step*step))
		var stretch=Basis.from_scale(Vector3(1,length,1))
		# A half turn around the brace's own shaft puts the two faces
		# on opposite sides of the pivot. Endpoints do not move.
		var down=Basis(Vector3.BACK,-atan2(stride,-height))*Basis(Vector3.UP,PI)*stretch
		var up=Basis(Vector3.BACK,-atan2(stride,height))*stretch
		for i in CELLS:
			var at=Vector3(start+stride*(i+.5),.8,-.16)
			bars.set_instance_transform(i*4,Transform3D(down,at))
			bars.set_instance_transform(i*4+1,Transform3D(up,at))
			at.z=.16
			bars.set_instance_transform(i*4+2,Transform3D(down,at))
			bars.set_instance_transform(i*4+3,Transform3D(up,at))
		leaf.head.position=Vector3(leaf.anchor+leaf.sign*span,.8,0)
		leaf.body.position=Vector3(leaf.anchor+leaf.sign*span*.5,.8,0)
		leaf.collider.shape.size=Vector3(span+.23,1.6,.52)

func obstructed(row: Dictionary,opening: float) -> bool:
	for leaf in row.leaves:
		var span=lerpf(float(leaf.span),.65,opening)
		var query=PhysicsShapeQueryParameters3D.new(); query.shape=BoxShape3D.new(); query.shape.size=Vector3(span+.3,1.65,.65); query.collision_mask=2
		query.transform=row.node.global_transform*Transform3D(Basis.IDENTITY,Vector3(leaf.anchor+leaf.sign*span*.5,.85,0))
		if not row.node.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty(): return true
		for vehicle in c.rides.vehicles.values():
			if vehicle.under_gate(query.transform,query.shape.size): return true
	return false

func request(id: int,station: String):
	var key=station.trim_suffix("_right")
	if c.five_day.camp.intercept(id,key): return
	if not c.game.authority or not gates.has(key) or c.paused or c.failure or not c.game.players.has(id) or not c.targets.has(station): return
	var p=c.game.players[id]
	if p.downed or p.hidden or p.captured or not c.Reach.accessible(p,c.targets[station]): return
	var s=state(key)
	if float(c.model.data.total_time)<float(s.forced_until): c.send_message(id,"门机正在复位，暂时无法关门。"); return
	s.target=0.0 if float(s.target)>.5 else 1.0
	c.model.data.revision=int(c.model.data.get("revision",0))+1; c.public=c.model.public_view(); c.sync_state(); c.model.save_game()
	c.send_message(id,"折叠门正在缓慢关闭，关严后可暂时阻挡伪人。" if s.target==0 else "折叠门正在缓慢开启。")

func contact(body: CharacterBody3D):
	for i in body.get_slide_collision_count():
		var other=body.get_slide_collision(i).get_collider()
		if is_instance_valid(other) and other.has_meta("compound_gate"): pressed[other.get_meta("compound_gate")]=true

func tick(delta: float):
	setup(c)
	for key in gates:
		if c.game.authority:
			if not c.model.data.has("compound_gates"): c.model.data.compound_gates={}
			if not c.model.data.compound_gates.has(key): c.model.data.compound_gates[key]=state(key).duplicate()
		var s=state(key); var row=gates[key]
		if c.game.authority and not c.paused and not c.failure and not c.five_day.camp.owns_gate(key):
			if pressed.has(key) and float(s.opening)<.95:
				s.pressure=minf(HOLD_SECONDS,float(s.pressure)+delta)
				if s.pressure>=HOLD_SECONDS: s.target=1.0; s.forced_until=float(c.model.data.total_time)+10; s.pressure=0
			else: s.pressure=maxf(0,float(s.pressure)-delta)
			var next=move_toward(float(s.opening),float(s.target),delta/TRAVEL_SECONDS)
			if next>=float(s.opening) or not obstructed(row,next): s.opening=next
		pose(row,float(s.opening))
	pressed.clear()

static func valid(data: Dictionary) -> bool:
	var saved=data.get("compound_gates",{})
	if not saved is Dictionary or saved.size()>4: return false
	for key in saved:
		if key not in ["compound_G-N","compound_G-S","compound_G-E","compound_G-W"] or not saved[key] is Dictionary: return false
		var row=saved[key]
		for field in ["opening","target","pressure","forced_until"]:
			var value=row.get(field)
			if not (value is float or value is int) or not is_finite(float(value)) or value<0: return false
		if row.opening>1 or (row.target!=0 and row.target!=1) or row.pressure>HOLD_SECONDS: return false
	return true
