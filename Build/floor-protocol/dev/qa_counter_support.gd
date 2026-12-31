extends "res://dev/qa_dispatch_counter.gd"
## Same real counter route (including --counter-expired), stock lens and keys.
## Freeze the final bone matrices at render time; skin and encode afterwards.
var motion=[]
var pictures={}
var last_pose=Transform3D.IDENTITY
var hand_mesh: Mesh
var binds=[]
var inherited=false

func draw_pickup(key_name: String) -> bool:
	if key_name!="parcel": return await super.draw_pickup(key_name)
	RenderingServer.frame_post_draw.connect(watch_load)
	var taken=await super.draw_pickup(key_name)
	RenderingServer.frame_post_draw.disconnect(watch_load)
	return taken

func save_stage(label: String):
	if pictures.has(label): return
	pictures[label]=root.get_texture().get_image()

func watch_load():
	if inherited or not is_instance_valid(box): return
	if p.inventory.equipped!="parcel":
		last_pose=box.global_transform
		return
	var tray=counter.get_node("WeighPlaten")
	var shell=box.get_node("SealedCarton")
	var deck=tray.get_aabb()
	var base=shell.get_aabb().position.y
	var local=tray.global_transform.affine_inverse()*shell.global_transform
	var gap=INF
	var on_deck=0
	# Front and rear tape folds, only where the actual pan is underneath.
	for x in [-.189,.189]:
		for z in [-.1805,.1805]:
			var v=local*Vector3(x,base,z)
			var height=v.y-deck.end.y
			gap=minf(gap,height)
			if absf(height)<=.002 and absf(v.x)<deck.end.x-.01 and absf(v.z)<deck.end.z-.01: on_deck+=1
	var at=counter.to_local(box.global_position)
	var arms=p.arm_motion
	var pair=p.equipment.push
	var closeup=arms.overlay.visible and arms.surface.visible and arms.hand.visible() and arms.driver_hand.visible()
	var original=pair.active and is_instance_valid(pair.sleeves) and pair.sleeves.is_visible_in_tree()
	var moved=last_pose.origin.distance_to(box.global_position)>.001
	var shot={"on":on_deck,"gap":gap,"moved":moved,"at":at,"t":shift.leave,"skins":[],"margin":INF,
		"only":box==c.five_day.parcel and box.is_visible_in_tree() and not (closeup and original)}
	motion.append(shot)
	if closeup:
		var lens=arms.view_camera
		var ratio=lens.get_camera_projection().y.y/p.camera.get_camera_projection().y.y
		var reverse=Transform3D(Basis.from_scale(Vector3(ratio,ratio,1.)),Vector3.ZERO)
		var frame=box.global_transform.affine_inverse()*p.camera.get_camera_transform()*reverse*lens.get_camera_transform().affine_inverse()
		for palm in [arms.driver_hand,arms.hand]:
			var bottom=Vector3(0,1,-1./lens.get_camera_projection().y.y).normalized()
			var rim=palm.bone_pose(palm.sleeve)*Vector3(0,-.335,0)
			shot.margin=minf(shot.margin,-bottom.dot(rim-lens.global_position)-.060)
			var mesh=palm.mesh
			var skin=[]
			var basis=frame*mesh.global_transform
			for i in mesh.skin.get_bind_count():
				var bone=mesh.skin.get_bind_bone(i)
				if bone<0: bone=palm.rig.find_bone(mesh.skin.get_bind_name(i))
				if hand_mesh==null: binds.append(str(palm.rig.get_bone_name(bone)).trim_suffix("Roll"))
				skin.append(basis*palm.rig.get_bone_global_pose(bone)*mesh.skin.get_bind_pose(i))
			hand_mesh=mesh.mesh
			shot.skins.append(skin)
		if not moved and arms.hand.curl>=.999: save_stage("seat")
		if moved and gap>.002: save_stage("rise")
		if at.z>.72 and at.y<.29: save_stage("in")
	elif original:
		# Use the eye skeleton, not the full body's requested wrist targets.
		var frame=box.global_transform.affine_inverse()*pair.view.global_transform
		var gaps=[]
		var copies={}
		for part in pair.parts:
			if part.copy.is_visible_in_tree(): copies[part.side]=true
		for key in ["left","right"]:
			var closest=INF
			var poses={}
			for vertex in p.equipment.palms[key].skin:
				var v=Vector3.ZERO
				var total=0.
				for part in vertex:
					if not poses.has(part[0]): poses[part[0]]=frame*pair.view.get_bone_global_pose(part[0])
					v+=(poses[part[0]]*part[1])*part[2]
					total+=part[2]
				if total<=0.: continue
				v/=total
				if absf(v.y)<.15 and absf(v.z)<.18:
					closest=minf(closest,absf(v.x*(-1. if key=="left" else 1.)-Grip.RIM))
			gaps.append(closest*1000.)
		print("COUNTER_SUPPORT inherited_mm=",gaps)
		inherited=gaps.max()<6. and copies.has_all(["left","right"]) and pair.targets.size()==2
		shot["fitted"]=inherited

func pads(data: Array,skin: Array,side: float) -> Vector2:
	var vertices=data[Mesh.ARRAY_VERTEX]
	var joints=data[Mesh.ARRAY_BONES]
	var weights=data[Mesh.ARRAY_WEIGHTS]
	var uv=data[Mesh.ARRAY_TEX_UV2]
	var stride=int(joints.size()/vertices.size())
	var contacts={"IndexTip":INF,"MiddleTip":INF,"RingTip":INF,"LittleTip":INF,"Wrist":INF}
	var clearance=INF
	for i in vertices.size():
		if uv[i].y>=.1875: continue
		var v=Vector3.ZERO
		var main=i*stride
		var total=0.
		for j in stride:
			var k=i*stride+j
			if weights[k]>weights[main]: main=k
			if weights[k]<=0.: continue
			v+=(skin[joints[k]]*vertices[i])*weights[k]
			total+=weights[k]
		if total<=0.: continue
		v/=total
		if absf(v.y)>.15 or absf(v.z)>.18: continue
		# The seam tape is only 59 mm wide; the exposed paper is 1 mm inset.
		var distance=v.x*side-(Grip.RIM if absf(v.z)<.0295 and v.y>.015 else .25)
		clearance=minf(clearance,distance)
		var name=binds[joints[main]]
		if contacts.has(name): contacts[name]=minf(contacts[name],absf(distance))
	return Vector2(contacts.values().max(),clearance)*1000.

func route():
	if not check(qa_timing=="realtime" and DisplayServer.get_name()!="headless","rendered real-time counter transfer"): return
	await super.route()
	if not check(hand_mesh!=null and not motion.is_empty(),"observed both rendered Carry meshes"): return
	var data=hand_mesh.surface_get_arrays(0)
	var continuous=true
	var pressed=false
	var lifted=false
	for shot in motion:
		var gaps=[]
		var fitted=shot.get("fitted",false)
		if shot.skins.size()==2:
			gaps=[pads(data,shot.skins[0],-1.),pads(data,shot.skins[1],1.)]
			fitted=maxf(gaps[0].x,gaps[1].x)<3. and minf(gaps[0].y,gaps[1].y)>-1.
		var supported=shot.on>=2 and not shot.moved
		if not supported:
			if not pressed or not fitted: continuous=false
			lifted=true
		elif lifted: continuous=false
		elif fitted: pressed=true
		if not shot.only or shot.margin<0.: continuous=false
		print("COUNTER_SUPPORT t=",shot.t," center=",shot.at," pan_mm=",shot.gap*1000.," bearings=",shot.on," (pad_max,clearance)_mm=",gaps," sleeve_mm=",shot.margin*1000.," fitted=",fitted)
	check(continuous and pressed and lifted and inherited,"one carton, bilateral skin contact before departure and through the original carrying palms")
	for label in ["seat","rise","in"]:
		if not check(pictures.has(label),"normal camera: "+label): continue
		var path=OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_RESULT").get_basename()+"-counter-"+label+"-detail.webp"
		check(pictures[label].save_webp(path,true,.94)==OK,"write counter-"+label)
