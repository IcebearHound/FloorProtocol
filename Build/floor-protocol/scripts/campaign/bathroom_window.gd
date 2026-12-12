extends RefCounted
## The authored upstairs bathroom window is a fixed jamb and outward casement.
const Layout=preload("res://scripts/campaign/neighborhood_layout.gd")
static func build(map: Node3D,visual: Node3D,g: Node3D):
	var home=g.get_parent(); var house=str(home.name); var key=Layout.scoped(house,"bath_window")
	var frame=visual.get_node("Window_frame_009") as MeshInstance3D
	var pane=visual.get_node("Glass_004") as MeshInstance3D
	var bounds: AABB=frame.global_transform*frame.mesh.get_aabb()
	var pivot=Node3D.new(); pivot.name="Door_BathroomWindow"; home.add_child(pivot)
	pivot.global_position=Vector3(bounds.get_center().x,bounds.position.y,bounds.position.z+.055)
	pivot.set_meta("hinge",true); pivot.set_meta("door_key",key); pivot.set_meta("door_motion","bath_window"); pivot.set_meta("open_angle",PI*.52)
	pivot.set_meta("world_interactable","window"); pivot.set_meta("opening",0.0)
	# Use a duplicate of the original timber frame for the inset moving sash.
	var sash=frame.duplicate() as MeshInstance3D; sash.name="OriginalWindowSash"; pivot.add_child(sash)
	sash.global_transform=frame.global_transform
	var fit=Transform3D(Basis.IDENTITY.scaled(Vector3(.7,.94,.89)),Vector3.ZERO)
	fit.origin=bounds.get_center()-fit.basis*bounds.get_center()
	sash.global_transform=fit*sash.global_transform
	for body in sash.find_children("*","StaticBody3D",true,false): body.free()
	sash.create_trimesh_collision()
	pane.reparent(pivot,true)
	# Fixed pane collision must move with the glass, never remain in the opening.
	for body in pane.find_children("*","StaticBody3D",true,false): body.free()
	# A volume blocks both directions; the imported single-sided glass triangles
	# otherwise let a ray or small robot pass through the back of a closed pane.
	var glass_body=StaticBody3D.new(); glass_body.name="GlassCollision"; pane.add_child(glass_body)
	var glass_shape=CollisionShape3D.new(); glass_shape.shape=BoxShape3D.new(); glass_shape.shape.size=pane.mesh.get_aabb().size
	glass_shape.position=pane.mesh.get_aabb().get_center(); glass_body.add_child(glass_shape)
	var area=Area3D.new(); area.name="BathroomWindowInteraction"; area.collision_layer=4; area.collision_mask=0; g.add_child(area)
	area.global_position=bounds.get_center(); area.set_meta("campaign_target",key); area.set_meta("title","卫生间窗户 · 开关 / 放出机器狗")
	area.set_meta("approach",g.to_local(Vector3(bounds.get_center().x-.85,3.82+map.global_position.y,bounds.get_center().z)))
	var shape=CollisionShape3D.new(); shape.shape=BoxShape3D.new(); shape.shape.size=bounds.size+Vector3(.08,0,0); area.add_child(shape)
	for source in [frame,sash,pane]:
		for body in source.find_children("*","StaticBody3D",true,false): body.set_meta("campaign_target",key)
	# Fixed interaction survives the sash moving outside the house.
	var panel_bounds: AABB=pivot.global_transform.affine_inverse()*pane.global_transform*pane.mesh.get_aabb()
	var query=PhysicsShapeQueryParameters3D.new(); query.shape=BoxShape3D.new(); query.shape.size=panel_bounds.size+Vector3(.035,.025,.025); query.collision_mask=2
	pivot.set_meta("window_query",query); pivot.set_meta("window_center",panel_bounds.get_center())
	var route=Node3D.new(); route.name="BathroomWindowRoute"; g.add_child(route)
	var center=bounds.get_center(); center.y=bounds.position.y+.09
	for spec in [["Inside",center+Vector3(-.43,0,0)],["Outside",center+Vector3(.45,0,0)]]:
		var marker=Marker3D.new(); marker.name=spec[0]; route.add_child(marker); marker.global_position=spec[1]
	route.set_meta("window_key",key)
	var relays=g.get_node("SpiderbotDuct"); relays.name="SpiderbotRoute"
	relays.get_node("duct_relay").global_position=Vector3(center.x-.85,map.global_position.y+4.10,center.z+.40)
	relays.get_node("landing_relay").global_position=Vector3(center.x+1.25,map.global_position.y+.43,center.z+1.0)
	for spec in [["DuctEntry",center+Vector3(-.43,0,0)],["DuctInspect",center+Vector3(.45,0,0)],["DuctExit",center+Vector3(.45,0,0)],["FoyerInspect",Vector3(center.x+1.25,map.global_position.y+.1,center.z+1.0)]]:
		relays.get_node(spec[0]).global_position=spec[1]
	pivot.set_meta("asset_source","House :: Window_frame_009 + Glass_004")
	return pivot

static func advance(pivot: Node3D,opened: bool,delta: float):
	# Physics queries are RefCounted runtime objects, absent from PackedScene.
	if not pivot.has_meta("window_query"):
		var pane=pivot.get_node_or_null("Glass_004") as MeshInstance3D
		if not pane: return
		var bounds=pivot.global_transform.affine_inverse()*pane.global_transform*pane.mesh.get_aabb()
		var rebuilt=PhysicsShapeQueryParameters3D.new(); rebuilt.shape=BoxShape3D.new(); rebuilt.shape.size=bounds.size+Vector3(.035,.025,.025); rebuilt.collision_mask=2
		pivot.set_meta("window_query",rebuilt); pivot.set_meta("window_center",bounds.get_center())
	var goal=float(pivot.get_meta("open_angle")) if opened else 0.0
	var remaining=minf(absf(goal-pivot.rotation.y),maxf(delta,0)*1.5)
	pivot.set_meta("door_obstructed",false)
	var query: PhysicsShapeQueryParameters3D=pivot.get_meta("window_query")
	while remaining>.00001:
		var step=minf(remaining,.025); var next=move_toward(pivot.rotation.y,goal,step)
		query.transform=pivot.get_parent().global_transform*Transform3D(Basis(Vector3.UP,next),pivot.position)*Transform3D(Basis.IDENTITY,pivot.get_meta("window_center"))
		if not pivot.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty():
			pivot.set_meta("door_obstructed",true); return
		pivot.rotation.y=next; remaining-=step
	pivot.set_meta("opening",pivot.rotation.y/float(pivot.get_meta("open_angle")))
