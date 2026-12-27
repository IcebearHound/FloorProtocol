extends SceneTree
## Headless cut/fit/slide test. Exercise the controller's actual motion,
## including restored-open and single-drawer states, without opting these
## decorative cabinets into a gameplay interaction.
const Cases=preload("res://scripts/campaign/walnut_cases.gd")
const Native=preload("res://scripts/campaign/native_cabinet_layout.gd")
const Policy=preload("res://scripts/campaign/cabinet_policy.gd")
const LAYER=1<<19
var checks=0
var failures=0

func _initialize(): call_deferred("run")
func check(ok: bool,detail: String):
	checks+=1
	if not ok:
		failures+=1
		print("MISS ",detail)

func visual_group() -> Node3D:
	# Same local axes, physical sizes and handedness as the two A02 assets.
	var group=Node3D.new()
	for i in Cases.SETS.size():
		var name_id=Cases.SETS[i]
		var wide=name_id.begins_with("05")
		var east=name_id in ["05_017","03","03_002","03_011","03_012"]
		var scale_factor=100. if wide else 32.380066
		var body=MeshInstance3D.new(); body.name="Chest_drawers_"+name_id
		body.mesh=BoxMesh.new()
		body.mesh.size=(Vector3(1.741334,.684941,1.052063) if wide else Vector3(.698256,.592548,.925695))/scale_factor
		body.material_override=StandardMaterial3D.new()
		var axis=Vector3.LEFT if east else Vector3.RIGHT
		body.basis=Basis(Vector3.BACK if wide else axis.cross(Vector3.UP),axis,Vector3.UP).scaled(Vector3.ONE*scale_factor)
		body.position=Vector3(-3 if east else 3,4.3,i*2.)
		group.add_child(body)
	return group

func solids(rig,body) -> Array:
	var result=[]
	for node in [rig,body]:
		for shape in node.find_children("*","CollisionShape3D",true,false):
			var parent=shape.get_parent()
			result.append([shape,shape.shape,shape.global_transform,shape.disabled,parent.collision_layer,parent.collision_mask,parent.get_meta("campaign_target","")])
	return result

func bounds(rig,part: MeshInstance3D) -> AABB:
	return (rig.global_transform.affine_inverse()*part.global_transform)*part.mesh.get_aabb()

func supports(body: MeshInstance3D,top: AABB):
	# Charger offsets are measured from the exact pre-fit top centre.
	var suffix=str(body.name).trim_prefix("Chest_drawers_")
	var offsets={"03_002":Vector2(.11,.18),"03_006":Vector2(-.11,-.18),"03_012":Vector2(.11,-.18)}
	if suffix in offsets:
		var centre=top.get_center()
		var offset=offsets[suffix]
		var pad=Vector3(centre.x+offset.x,top.end.y+.025,centre.z+offset.y)
		for side in [Vector3.LEFT,Vector3.RIGHT,Vector3.FORWARD,Vector3.BACK]:
			var contact=pad+side*.13
			check(top.has_point(contact-Vector3.UP*.026),suffix+" induction pad within rim")
	if not suffix.begins_with("05"): return
	var tv=body.get_parent().get_node_or_null("TV_03_001" if suffix=="05" else "TV_04")
	if not tv: return
	var vertices=tv.mesh.surface_get_arrays(1)[Mesh.ARRAY_VERTEX]
	var shift=0.
	if suffix=="05_017":
		var frame=tv.global_transform*tv.mesh.get_aabb()
		shift=top.end.y+.006-frame.position.y
	for v in vertices:
		check(tv.to_global(v).y+shift>top.end.y+.10,suffix+" TV image above eased rim")

func inspect_part(node: MeshInstance3D) -> bool:
	if not node.is_visible_in_tree() or node.layers!=LAYER or node.mesh.get_surface_count()!=2: return false
	var mat=node.get_active_material(0)
	if not mat is StandardMaterial3D or not mat.albedo_texture or not mat.normal_enabled: return false
	for i in 2:
		var arrays=node.mesh.surface_get_arrays(i)
		var points=arrays[Mesh.ARRAY_VERTEX]; var normals=arrays[Mesh.ARRAY_NORMAL]
		if i==0 and (arrays[Mesh.ARRAY_TEX_UV]==null or arrays[Mesh.ARRAY_TANGENT]==null): return false
		var index=arrays[Mesh.ARRAY_INDEX]
		# Mirrored south-room geometry must not turn its front faces inside out.
		for k in range(0,index.size(),3):
			var a=index[k]; var b=index[k+1]; var d=index[k+2]
			var normal=(points[d]-points[a]).cross(points[b]-points[a])
			if normal.dot(normals[a]+normals[b]+normals[d])<-.00000000001: return false
	return true

func travel(rig,which: int):
	if which>=0: rig.set_meta("selected_drawer",which)
	var slides=rig.drawers
	var ok=true
	for goal in [1.,0.]:
		for i in 25:
			rig.advance(goal,.025)
			var previous=0.
			for n in slides.size():
				var drawer=slides[n]
				var travel_z=rig.opening*minf(.38,rig.size.z*.75) if which in [-1,n] else 0.
				var pos=drawer.rest+Vector3.BACK*travel_z
				var box=bounds(rig,drawer.node)
				ok=ok and drawer.node.position.is_equal_approx(pos) and absf(box.end.z-travel_z+.002)<.001
				ok=ok and box.position.y>previous and box.end.y<rig.size.y-.05 and box.position.z>=-rig.size.z
				ok=ok and box.position.x>-rig.size.x*.5+.05 and box.end.x<rig.size.x*.5-.05
				previous=box.end.y
		ok=ok and is_equal_approx(rig.opening,goal)
	check(ok,rig.key+" closed / moving / open / rest "+str(which))
	if which>=0: rig.remove_meta("selected_drawer")

func run():
	var map=Node3D.new(); root.add_child(map)
	var visual=visual_group(); map.add_child(visual)
	var group=Node3D.new(); group.name="Cabinets"; map.add_child(group)
	var before={}
	for suffix in Cases.SETS:
		var body=visual.get_node("Chest_drawers_"+suffix)
		var normal=Vector3.LEFT if suffix=="05" or Native.bounds(body).get_center().x>=visual.global_position.x else Vector3.RIGHT
		var rig=Native.merged(group,"cabinet_housea_chest_drawers_"+suffix,body,normal,true)
		Policy.apply(rig)
		check(rig.drawers.size()==3 and not rig.get_meta("can_open"),rig.key+" original small-cabinet policy")
		before[rig]={"body":body,"deck":body.global_transform*body.mesh.get_aabb(),"transform":body.global_transform,"solids":solids(rig,body)}
		if suffix=="05_017":
			for i in 25: rig.advance(1.,.025)
	var start=Time.get_ticks_usec()
	var jobs=Cases.steps(map,visual,LAYER)
	for job in jobs: job.call()
	print("WALNUT_BUILD ",jobs.size()," cabinets ",Time.get_ticks_usec()-start," us")
	check(jobs.size()==9 and Cases.steps(map,visual,LAYER).is_empty(),"fresh / prepared fit only once")
	var pieces={}
	for rig in before:
		var old=before[rig]; var body=old.body
		pieces[body.mesh]=true
		for slide in rig.drawers: pieces[slide.node.mesh]=true
		var top: AABB=body.global_transform*body.mesh.get_aabb()
		check(top.position.distance_to(old.deck.position)<.0001 and top.end.distance_to(old.deck.end)<.0001 and old.transform==body.global_transform,rig.key+" TV / charger support position")
		supports(body,top)
		check(inspect_part(body) and rig.drawers.all(func(slide):return inspect_part(slide.node)),rig.key+" lit solids, grain UV, winding and tangent space")
		if rig.opening>0.:
			check(bounds(rig,rig.drawers[0].node).end.z>.37,"restored opening uses rest frame")
			for i in 25: rig.advance(0.,.025)
		travel(rig,-1); travel(rig,1)
		check(not rig.get_meta("can_open") and old.solids==solids(rig,body),rig.key+" same bodies, triggers and layers")
	check(pieces.size()==12,"three shared profiles including the mirror, four meshes each: "+str(pieces.size()))
	map.free()
	print("WALNUT_CASES ",checks," checks ",failures," failures")
	quit(int(failures>0))
