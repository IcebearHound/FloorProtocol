extends "res://dev/qa_dispatch_counter.gd"
## Same real counter route (including --counter-expired), stock lens and keys.
## Freeze the final bone matrices at render time; skin and encode afterwards.
var motion=[]
var pictures={}
var last_pose=Transform3D.IDENTITY
var hand_mesh: Mesh
var binds=[]
var inherited=false
var offered_frames=0
var carried_on_pan=true
var reached=true
var hooks=0
var seam_error=Vector2.INF
var side_queue="--counter-side" in OS.get_cmdline_user_args()

func walk_target(label: String,key_name: String,to: Vector3) -> bool:
	if not await super.walk_target(label,key_name,to): return false
	if not side_queue or key_name!="parcel_desk": return true
	var station=c.map.get_node("Dispatch/Counter")
	var mark=station.to_global(Vector3(-.65,-1.13,1.28))
	if not await walk_line("join queue beside the scale",mark,false,.093): return false
	await step(12)
	return check(station.to_local(p.global_position).x<-.48,"approach the other side with ordinary movement")

func draw_pickup(key_name: String) -> bool:
	if key_name!="parcel": return await super.draw_pickup(key_name)
	RenderingServer.frame_post_draw.connect(watch_load)
	var taken=await super.draw_pickup(key_name)
	RenderingServer.frame_post_draw.disconnect(watch_load)
	return taken

# The extended tray itself now crosses z=.22. Retain the original
# duplicate check, but don't label a stationary loaded tray "clear".
func transfer():
	if c.five_day.dispatch.receiver==p.peer_id and c.five_day.dispatch.bearing_weight():
		if p.held_item.shows("cargo") and counter.to_local(box.global_position).z<.32: copy_visible=true
		return
	super.transfer()

func save_stage(label: String):
	if pictures.has(label): return
	pictures[label]=root.get_texture().get_image()

func reach_shape(palm,lens: Camera3D,frame: Transform3D,tag: String):
	var wrist=palm.bone_pose(palm.wrist)
	var elbow=palm.bone_pose(palm.forearm).origin
	var shoulder=palm.bone_pose(palm.sleeve)*Vector3(0,-.345,0)
	var fore=(frame*wrist.origin).distance_to(frame*elbow)
	var upper=(frame*shoulder).distance_to(frame*elbow)
	var eye=(frame*lens.global_position).distance_to(frame*wrist.origin)
	var a=lens.unproject_position(wrist.origin)
	var b=lens.unproject_position(elbow)
	var end=lens.unproject_position(shoulder)
	var height=lens.get_viewport().get_visible_rect().size.y
	var cut=b.lerp(end,clampf((height-b.y)/maxf(.001,end.y-b.y),0.,1.))
	var ratio=a.distance_to(b)/maxf(1.,b.distance_to(cut))
	var bend=rad_to_deg(((frame*elbow)-(frame*wrist.origin)).angle_to((frame*shoulder)-(frame*elbow)))
	print("COUNTER_REACH ",tag," wrist_m=",eye," forearm_m=",fore," upper_m=",upper," projected=",a.distance_to(b)/height," ratio=",ratio," bend_deg=",bend," elbow_y=",b.y/height)
	reached=reached and eye<.87 and absf(fore-.268)<.002 and upper<.405 and a.distance_to(b)>.16*height and ratio>.49
	reached=reached and b.y>.70*height and bend>35. and bend<100.

func watch_load():
	if inherited or not is_instance_valid(box): return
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
	if p.inventory.equipped!="parcel":
		if shift.on_scale and shift.travel>.04 and shift.travel<.99:
			offered_frames+=1
			var guide=box.to_local(counter.to_global(shift.final_pose.left))
			var guiding=absf(guide.x-.252)<.009 and absf(guide.y)<.15 and absf(guide.z)<.16
			carried_on_pan=carried_on_pan and on_deck>=2 and guiding and shift.hand_error<.009
			if shift.travel>.48: save_stage("offer")
		last_pose=box.global_transform
		return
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
		# Keep the last close-up sample for comparison with the original
		# high seam, in metres and on the two actual camera projections.
		seam_error=Vector2.ZERO
		for palm in [arms.driver_hand,arms.hand]:
			var mark=Vector3(-Grip.RIM if palm==arms.driver_hand else Grip.RIM,Grip.RISE,.007)
			var pad=arms.carton_pad(palm)
			var uv=lens.unproject_position(pad)/Vector2(arms.viewport.size)
			var target=p.camera.unproject_position(box.to_global(mark))/p.camera.get_viewport().get_visible_rect().size
			seam_error.x=maxf(seam_error.x,(frame*pad).distance_to(mark))
			seam_error.y=maxf(seam_error.y,uv.distance_to(target))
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
		if not moved and shift.leave>=.047 and arms.hand.curl<.9: save_stage("open")
		var tag="seat" if not moved and arms.hand.curl>=.999 else "rise" if moved and gap>.002 else ""
		if not tag.is_empty() and not pictures.has(tag):
			save_stage(tag)
			for palm in [arms.driver_hand,arms.hand]: reach_shape(palm,lens,frame,tag)
			shot["eye"]=box.to_local(p.camera.global_position)
		if moved and gap>.035: save_stage("draw")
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

func pads(data: Array,skin: Array,side: float,eye: Vector3) -> Vector2:
	var vertices=data[Mesh.ARRAY_VERTEX]
	var joints=data[Mesh.ARRAY_BONES]
	var weights=data[Mesh.ARRAY_WEIGHTS]
	var uv=data[Mesh.ARRAY_TEX_UV2]
	var stride=int(joints.size()/vertices.size())
	var contacts={"IndexTip":INF,"MiddleTip":INF,"RingTip":INF,"LittleTip":INF,"Wrist":INF}
	var clearance=INF
	var hand_points=0
	var thumb_points=0
	var front=INF
	var depth=INF
	var body=AABB(Vector3(-.249,-.149,-.179),Vector3(.498,.298,.358))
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
		if eye.is_finite() and binds[joints[main]]!="Wrist" and body.intersects_segment(eye,v)==null:
			hand_points+=1
			if binds[joints[main]]=="ThumbTip" and v.x*side>.18 and v.x*side<.23 and absf(v.y)<.13:
				# Transverse packing tape projects 1.15 mm from the paper.
				var offset=v.z-(.18115 if absf(v.x)<.2085 else .18)
				front=minf(front,absf(offset))
				depth=minf(depth,offset)
				thumb_points+=1
		if absf(v.y)>.15 or absf(v.z)>.18: continue
		# The seam tape is only 59 mm wide; the exposed paper is 1 mm inset.
		var distance=v.x*side-(Grip.RIM if absf(v.z)<.0295 and v.y>.015 else .25)
		clearance=minf(clearance,distance)
		var name=binds[joints[main]]
		if contacts.has(name): contacts[name]=minf(contacts[name],absf(distance))
	if eye.is_finite():
		print("COUNTER_REACH side=",side," exposed_digit_vertices=",hand_points)
		reached=reached and hand_points>550
		print("COUNTER_HOOK side=",side," visible_tip=",thumb_points," front_mm=",front*1000.," clearance_mm=",depth*1000.)
		if thumb_points>100 and front<.002 and depth>-.001: hooks+=1
	return Vector2(contacts.values().max(),clearance)*1000.

func route():
	if not check(qa_timing=="realtime" and DisplayServer.get_name()!="headless","rendered real-time counter transfer"): return
	await super.route()
	print("COUNTER_RUNNERS side=",side_queue," moving_frames=",offered_frames," supported=",carried_on_pan)
	check(carried_on_pan and offered_frames>0 and absf(counter.get_node("WeighPlaten").position.z-shift.SCALE.z)<.001,"clerk and original tray bear on moving offer; runners return home")
	if not check(hand_mesh!=null and not motion.is_empty(),"observed both rendered Carry meshes"): return
	var data=hand_mesh.surface_get_arrays(0)
	var continuous=true
	var pressed=false
	var lifted=false
	var previous=counter.to_local(last_pose.origin)
	var stride=0.
	var lowest=INF
	for shot in motion:
		stride=maxf(stride,shot.at.distance_to(previous))
		previous=shot.at
		lowest=minf(lowest,shot.at.y)
		var gaps=[]
		var fitted=shot.get("fitted",false)
		if shot.skins.size()==2:
			var eye=shot.get("eye",Vector3.INF)
			gaps=[pads(data,shot.skins[0],-1.,eye),pads(data,shot.skins[1],1.,eye)]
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
	check(reached,"both exposed hands, arm lengths and projected forearms at closure and first lift")
	check(hooks==4,"both visible thumb pads bear against the front folds at closure and first lift")
	print("COUNTER_PATH max_step_m=",stride," undershoot_m=",previous.y-lowest," seam_mm=",seam_error.x*1000.," seam_uv=",seam_error.y)
	check(stride<.18 and previous.y-lowest<.015,"the lifted carton never jumps to the lowered slot or dips below the final hold")
	check(seam_error.x<.010 and seam_error.y<.012,"both middle pads slide back to the original upper seams before the old palms take over")
	for label in ["offer","open","seat","rise","draw","in"]:
		if not check(pictures.has(label),"normal camera: "+label): continue
		var path=OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_RESULT").get_basename()+"-counter-"+label+"-detail.webp"
		check(pictures[label].save_webp(path,true,.94)==OK,"write counter-"+label)
