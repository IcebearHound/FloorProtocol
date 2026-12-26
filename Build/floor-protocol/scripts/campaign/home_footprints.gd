extends RefCounted
## Ambient occlusion from the underside of a table or bed is missing from
## the camera's depth image when the top hides its supports. Reuse the
## shallow, receiver-tested volumes under actors. No floor planes.
const Moving=preload("res://scripts/campaign/moving_receivers.gd")
const Island=preload("res://scripts/campaign/kitchen_island.gd")
const Fruit=preload("res://scripts/campaign/still_life.gd")
const Pot=preload("res://scripts/campaign/ink_bay.gd")
const Dining=preload("res://scripts/campaign/tea_room.gd")
var poses:Array[Transform3D]=[]
var shapes:Array[int]=[]

func footprint(at: Vector3,span: Vector3,shape:=Moving.PARCEL,yaw:=0.):
	poses.append(Transform3D(Basis(Vector3.UP,yaw).scaled_local(span),at))
	shapes.append(shape)

func round_base(at: Vector3,r: float,height:=.074):
	footprint(at,Vector3(3.55*r,height,3.55*r),Moving.FALLBACK)

func seat(at: Vector3,span: Vector2,legs: Vector2):
	footprint(at,Vector3(1.34*span.x,.27,1.42*span.y))
	for x in [-legs.x,legs.x]:
		for z in [-legs.y,legs.y]:
			round_base(at+Vector3(x,0,z),.083)

func furniture(home: Node3D,visual: Node3D):
	# Match the two returns of the sectional separately. Its inside
	# corner and the space for the ottoman are not covered by cushions.
	seat(Vector3(3.982,.45,2.661),Vector2(2.076,.86),Vector2(.92,.34))
	seat(Vector3(3.096,.461,6.237),Vector2(2.554,1.051),Vector2(1.153,.405))
	seat(Vector3(2.338,.474,4.93),Vector2(1.026,1.526),Vector2(.389,.642))
	seat(Vector3(4.023,.476,4.573),Vector2(.762,.761),Vector2(.299,.301))
	for pot in Pot.POTS: round_base(pot[1],.27*pot[2])
	var relative=home.global_transform.affine_inverse()
	for chair in Dining.CHAIRS:
		var mesh=visual.get_node(chair[0])
		var box=relative*mesh.global_transform*mesh.get_aabb()
		var at=box.get_center(); at.y=box.position.y
		footprint(at,Vector3(.98,.26,.98),Moving.FALLBACK)
		for x in [-.231,.231]:
			for z in [-.221,.221]:
				round_base(at+Vector3(x,0,z).rotated(Vector3.UP,chair[1]),.074)
	for item in visual.get_children():
		if not item is MeshInstance3D: continue
		var key=str(item.get_meta("source_node",item.name))
		if key=="Table" or key.begins_with("bed_0") or key.begins_with("Bedside"):
			var box=relative*item.global_transform*item.get_aabb()
			var at=box.get_center(); at.y=box.position.y
			footprint(at,Vector3(1.45*box.size.x,.3,1.45*box.size.z),Moving.FALLBACK if key=="Table" else Moving.PARCEL)
			if key=="Table":
				for x in [-1.,1.]:
					for z in [-1.,1.]:
						round_base(at+Vector3((box.size.x*.5-.131)*x,0,(box.size.z*.5-.129)*z),.086)
	for i in 3:
		var dish=visual.get_node("Dish_00"+str(i+1))
		var at=(relative*dish.global_transform*dish.get_aabb()).get_center()
		at.y=1.36
		# A plate is only 12 mm thick at the centre. The footprint must
		# stop below the enamel and reach only the wood beneath the rim.
		round_base(at,.157,.023)
		round_base(Vector3(4.59,1.36,.323) if i==0 else at+Vector3(.341,0,0),.072,.026)
	round_base(Vector3(3.694,1.36,.05),.095,.027)
	round_base(Vector3(2.98,1.36,.045),.133,.034)
	footprint(Island.BOARD-Vector3.UP*.033,Vector3(.57,.051,.805))
	footprint(Vector3(2.994,Island.TOP,-3.305),Vector3(.606,.045,.606),Moving.PARCEL,-1.32)
	footprint(Island.MOTOR,Vector3(.36,.04,.355))
	round_base(Vector3(3.213,Island.TOP,-4.049),.09,.026)
	round_base(Vector3(3.431,Island.TOP,-3.695),.149,.02)

func install(room: Node3D,visual: Node3D):
	var home=room.get_parent().get_parent()
	furniture(home,visual)
	var shade=ShaderMaterial.new()
	shade.shader=Moving.CONTACT
	shade.set_shader_parameter("fitted_base",true)
	shade.render_priority=preload("res://scripts/render_quality.gd").STREET_AIR_PRIORITY-2
	var batch=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.use_custom_data=true
	batch.mesh=BoxMesh.new()
	batch.instance_count=poses.size()
	for i in poses.size():
		batch.set_instance_transform(i,poses[i])
		batch.set_instance_custom_data(i,Color(float(shapes[i])/3.,0.,0.))
	var body=MultiMeshInstance3D.new()
	body.name="Undersides"
	body.multimesh=batch
	fit(room,body,shade,room.layer)
	# An eaten fruit vanishes with its own parent, even on rollback.
	for i in Fruit.TARGETS.size():
		var host=home.get_node("Orchard/"+Fruit.TARGETS[i])
		var fruit=MeshInstance3D.new()
		fruit.name="UnderApple"
		fruit.mesh=batch.mesh
		fruit.scale=Vector3(3.32,.29,3.32)*Fruit.RADIUS[i]
		fruit.position.y=host.get_node("OrchardFruit").position.y
		fit(host,fruit,shade,room.layer)

static func fit(parent: Node3D,node: GeometryInstance3D,shade: Material,mask: int):
	node.material_override=shade
	node.layers=mask; node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.set_meta("optical_only",true)
	parent.add_child(node)
