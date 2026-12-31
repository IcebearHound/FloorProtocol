extends RefCounted
## Cut the original textured leaf into slats; wind them around the lintel.
const SLAT=.16
const APPROACH=6.
const CLEAR=.98

# Use the fixed doorway, not the moving slats or the driver's seat. The
# different widths and the offset of the rear opening come from the map.
static func approach_gap(door: Area3D,v) -> float:
	var speed=v.motion.speed
	var direction=signf(speed)
	if absf(speed)<.02:
		if v.holding or v.input_age>.34 or absf(v.stick.y)<.02: return INF
		direction=signf(v.stick.y)
	var pose: Transform3D=door.global_transform.affine_inverse()*v.frame
	var travel=-pose.basis.z*direction
	var at=pose.origin
	if absf(travel.z)<.5 or at.z*travel.z>=0.: return INF
	var size: Vector3=door.get_child(0).shape.size
	if absf(at.y+size.y*.5)>.75: return INF
	# Reject passing traffic and approaches aimed at the wall beside the door.
	if absf(at.x)>size.x*.5+.65 or absf(at.x-at.z*travel.x/travel.z)>size.x*.5: return INF
	var box: AABB=pose*v.footprint
	var gap=absf(box.get_center().z)-box.size.z*.5
	return gap if gap<=APPROACH else INF

# The player sweep uses layer 2. Chassis are on layer 1 like the building,
# so check their real footprints separately, even after the driver gets out.
static func occupied(door: Area3D,vehicles: Dictionary) -> bool:
	var size: Vector3=door.get_child(0).shape.size+Vector3(0,0,.4)
	for v in vehicles.values():
		if v.under_gate(door.global_transform,size): return true
	return false

static func clip(poly: Array,height: float,above: bool) -> Array:
	var out=[]
	for i in poly.size():
		var a=poly[i]; var b=poly[(i+1)%poly.size()]
		var inside_a=a.p.y>=height if above else a.p.y<=height
		var inside_b=b.p.y>=height if above else b.p.y<=height
		if inside_a: out.append(a)
		if inside_a!=inside_b:
			var t=(height-a.p.y)/(b.p.y-a.p.y)
			out.append({"p":a.p.lerp(b.p,t),"n":a.n.lerp(b.n,t).normalized(),"uv":a.uv.lerp(b.uv,t)})
	return out
static func build(pivot: Node3D,source: MeshInstance3D,bounds: AABB):
	var pose=pivot.global_transform.affine_inverse()*source.global_transform
	var height=bounds.size.y; var count=ceili(height/SLAT); var step=height/count
	var slats=[]
	for band in count:
		var low=-height+band*step; var high=low+step; var center=(low+high)*.5
		var mesh=ArrayMesh.new()
		for surface in source.mesh.get_surface_count():
			var a=source.mesh.surface_get_arrays(surface); var ids=a[Mesh.ARRAY_INDEX]; var st=SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var vertices=0
			if ids==null or ids.is_empty(): ids=range(a[Mesh.ARRAY_VERTEX].size())
			for i in range(0,ids.size(),3):
				var poly=[]
				for j in 3:
					var id=ids[i+j]
					poly.append({"p":pose*a[Mesh.ARRAY_VERTEX][id],"n":(pose.basis.inverse().transposed()*a[Mesh.ARRAY_NORMAL][id]).normalized(),"uv":a[Mesh.ARRAY_TEX_UV][id] if a[Mesh.ARRAY_TEX_UV]!=null else Vector2.ZERO})
				poly=clip(clip(poly,low,true),high,false)
				for j in range(1,poly.size()-1):
					for v in [poly[0],poly[j],poly[j+1]]:
						st.set_normal(v.n); st.set_uv(v.uv); st.add_vertex(v.p-Vector3(0,center,0)); vertices+=1
			if vertices>0: st.set_material(source.get_active_material(surface)); st.commit(mesh)
		var slat=MeshInstance3D.new(); slat.name="Slat"+str(band); slat.mesh=mesh; slat.position.y=center; slat.set_meta("rest_y",center); pivot.add_child(slat); slats.append(slat)
		var body=StaticBody3D.new(); body.collision_layer=1; body.collision_mask=2; body.set_meta("campaign_target",pivot.get_meta("door_key")); slat.add_child(body)
		var shape=CollisionShape3D.new(); shape.shape=BoxShape3D.new(); shape.shape.size=Vector3(bounds.size.x,step,.09); body.add_child(shape)
		var area=Area3D.new(); area.name="LeafInteraction"; area.collision_layer=4; area.collision_mask=0; area.set_meta("campaign_target",pivot.get_meta("door_key")); area.set_meta("door_secondary",true); slat.add_child(area)
		var hit=shape.duplicate(); hit.shape=shape.shape.duplicate(); hit.shape.size.z=.16; area.add_child(hit)
	var queries=[]
	for slat in slats:
		var q=PhysicsShapeQueryParameters3D.new(); q.shape=slat.get_child(0).get_child(0).shape; q.collision_mask=2; q.margin=.04; queries.append(q)
	pivot.set_meta("shutter_slats",slats.map(func(slat): return pivot.get_path_to(slat))); pivot.set_meta("shutter_queries",queries); pivot.set_meta("shutter_height",height); pivot.set_meta("opening",0.0)
	source.free()
static func pose(rest: float,travel: float,direction: float) -> Transform3D:
	var y=rest+travel
	if y<=0: return Transform3D(Basis.IDENTITY,Vector3(0,y,0))
	var angle=y/.30; var radius=.30+angle*.012
	return Transform3D(Basis(Vector3.RIGHT,direction*angle),Vector3(0,radius*sin(angle),direction*(radius*(1-cos(angle)))))
static func resolve_slats(pivot: Node3D) -> Array:
	# PackedScene cannot retain runtime Node references or physics queries.
	# Rebind the authored slats to this instance after loading a baked map.
	var stored=pivot.get_meta("shutter_slats",[])
	var slats=[]
	for entry in stored:
		var slat=pivot.get_node_or_null(entry) if typeof(entry)==TYPE_NODE_PATH else entry
		if typeof(slat)!=TYPE_OBJECT or not is_instance_valid(slat) or not slat is MeshInstance3D or slat.get_parent()!=pivot:
			slats.clear(); break
		slats.append(slat)
	var rebound=slats.is_empty()
	if rebound:
		for slat in pivot.get_children():
			if not slat is MeshInstance3D or not str(slat.name).begins_with("Slat"): continue
			slats.append(slat)
	if rebound or stored.is_empty() or typeof(stored[0])!=TYPE_NODE_PATH:
		pivot.set_meta("shutter_slats",slats.map(func(slat): return pivot.get_path_to(slat)))
	var queries=pivot.get_meta("shutter_queries",[])
	if queries.size()!=slats.size() or not slats.is_empty() and (not is_instance_valid(queries[0]) or not queries[0] is PhysicsShapeQueryParameters3D or queries[0].shape!=slats[0].get_child(0).get_child(0).shape):
		queries=[]
		for slat in slats:
			var query=PhysicsShapeQueryParameters3D.new(); query.shape=slat.get_child(0).get_child(0).shape; query.collision_mask=2; query.margin=.04; queries.append(query)
		pivot.set_meta("shutter_queries",queries)
	return slats
static func advance(pivot: Node3D,opened: bool,delta: float,target: float=-1.0,door: Area3D=null,vehicles: Dictionary={}):
	var current=float(pivot.get_meta("opening",0.0)); var goal=1.0 if opened else 0.0
	# A story position uses the same swept collision motion as normal controls.
	# Negative targets leave the original bool door operation in charge.
	if target>=0.0: goal=clampf(target,0.0,1.0)
	var remaining=minf(absf(goal-current),maxf(delta,0)*.45)
	pivot.set_meta("door_obstructed",false)
	# The bound slats and their live shape queries are only used by
	# a sweep. Resolve again on the first motion after a map replacement.
	if remaining<=.00001: return
	if goal<current and door and not vehicles.is_empty() and occupied(door,vehicles):
		pivot.set_meta("door_obstructed",true); return
	var slats=resolve_slats(pivot)
	var queries=pivot.get_meta("shutter_queries")
	var height=float(pivot.get_meta("shutter_height")); var direction=signf(float(pivot.get_meta("open_angle")))
	while remaining>.00001:
		var step=minf(remaining,.01); var next=move_toward(current,goal,step); var poses=[]
		for i in slats.size():
			var transform=pose(float(slats[i].get_meta("rest_y")),next*(height+.42),direction); poses.append(transform)
			queries[i].transform=pivot.global_transform*transform
			if not pivot.get_world_3d().direct_space_state.intersect_shape(queries[i],1).is_empty():
				pivot.set_meta("door_obstructed",true); return
		for i in slats.size(): slats[i].transform=poses[i]
		current=next; remaining-=step; pivot.set_meta("opening",current)
