extends "res://dev/qa_five_day_continuous.gd"
func route():
	if not await take_out_owned("portable_power"):return
	await step(37)
	await verify_station(self)

# Also used in the rail walk after the clerk has withdrawn the tray.
static func verify_station(test):
	var e=test.p.equipment
	var model=e.items.get("portable_power")
	var hand=test.p.arm_motion.item_models.get("portable_power")
	if not test.check(is_instance_valid(model) and is_instance_valid(hand) and model.visible and hand.visible,"real device in both equipped representations"): return
	var b=model.get_child(0)
	var local=hand.get_child(0)
	if not test.check(b.has_node("BatteryHousing") and local.has_node("BatteryHousing") and b.get_meta("meter",-1)==local.get_meta("meter",-2),"both device meters share current battery level"): return
	# Godot restores the unmodified animation pose after skeleton_updated.
	# Measure the rendered wrist inside the callback, in its original world.
	var contacts=[]
	var sample=func():
		var palm=e.flashlight_skin_contact()
		if palm.is_empty():return
		var base=b.get_node("RubberFeet")
		var plane=base.mesh.get_aabb().position.y
		var nearest=INF
		for point in palm.points:
			var relative=base.to_local(point)
			if absf(relative.x)>.129 or absf(relative.z)>.079: continue
			nearest=minf(nearest,absf(relative.y-plane)*base.global_basis.y.length())
		contacts.append(nearest)
	e.rig.skeleton_updated.connect(sample)
	for i in 12:await RenderingServer.frame_post_draw
	e.rig.skeleton_updated.disconnect(sample)
	if not test.check(contacts.size()>=6,"continuously evaluated palm skin"):return
	var max_glide=contacts.max()
	print("STATION_CONTACT ",max_glide," value ",b.get_meta("meter",-1)," visible ",model.is_visible_in_tree()," ",local.is_visible_in_tree())
	await test.capture_endpoint("station")
	if not test.check(max_glide<.006,"power station on palm, not at actor origin"):return
	if DisplayServer.get_name()=="headless": return
	var view=test.p.arm_motion
	if not test.check(view.hand.visible() and view.grip_error<.003,"right sleeve and wrist on the pack"): return
	verify_pads(test,view.hand,local,-1.)
	if view.driver_hand.visible(): verify_pads(test,view.driver_hand,local,1.)
	await side_view(test,view,local)

# Evaluate the dressed view mesh in the original casting's metre coordinates,
# independent of the clip and its socket. +X is the inspected side, +Z the face.
static func verify_pads(test,palm,pack: Node3D,side: float):
	var mesh=palm.mesh
	var data=mesh.mesh.surface_get_arrays(0)
	var joints=[]
	var names=[]
	var inverse=pack.global_transform.affine_inverse()*mesh.global_transform
	for i in mesh.skin.get_bind_count():
		var bone=mesh.skin.get_bind_bone(i)
		if bone<0: bone=palm.rig.find_bone(mesh.skin.get_bind_name(i))
		joints.append(inverse*palm.rig.get_bone_global_pose(bone)*mesh.skin.get_bind_pose(i))
		names.append(str(palm.rig.get_bone_name(bone)))
	var pads={"IndexTip":INF,"MiddleTip":INF,"RingTip":INF,"LittleTip":INF,"ThumbTip":INF,"Wrist":INF}
	var vertices=data[Mesh.ARRAY_VERTEX]
	var bones=data[Mesh.ARRAY_BONES]
	var weights=data[Mesh.ARRAY_WEIGHTS]
	var uv=data[Mesh.ARRAY_TEX_UV2]
	var stride=int(bones.size()/vertices.size())
	var clear=INF
	var top=-INF
	for i in vertices.size():
		if uv[i].y>=.1875: continue
		var at=Vector3.ZERO
		var main=i*stride
		for j in stride:
			var k=i*stride+j
			if weights[k]>weights[main]: main=k
			if weights[k]>.00001: at+=(joints[bones[k]]*vertices[i])*weights[k]
		at.x*=side
		at.z*=-1.
		top=maxf(top,at.y)
		var key=names[bones[main]]
		# Central rubber plate, housing and the straight face of the guard.
		clear=minf(clear,maxf(-at.y,maxf(at.x-.1335,absf(at.z)-.085)))
		clear=minf(clear,maxf(.0145-at.y,maxf(at.x-.171,absf(at.z)-.112)))
		if at.y>.062 and at.z>.070 and at.z<.114: clear=minf(clear,at.x-.1755)
		if key=="ThumbTip":
			if at.y>.07 and at.y<.135 and at.z>.070 and at.z<.114:
				pads[key]=minf(pads[key],absf(at.x-.1755))
		elif key=="Wrist":
			# The last 9 mm of the front boot are bevelled.
			if at.x>.16 and absf(at.z-.092)<.0175:
				var edge=Vector2(maxf(0.,at.x-.1725),maxf(0.,.009-at.y)).length()-.009
				clear=minf(clear,edge)
				pads[key]=minf(pads[key],absf(edge))
		elif pads.has(key) and at.x>0. and at.x<.119 and absf(at.z)<.071:
			pads[key]=minf(pads[key],absf(at.y))
	var mm=pack.global_basis.x.length()*1000.
	for key in pads: pads[key]*=mm
	print("STATION_PADS ",("right" if side<0. else "left")," clearance_mm=",clear*mm," gaps_mm=",pads," display_margin_mm=",mm*(.17-top))
	test.check(clear*mm>-.5 and pads.values().max()<3. and top<.17,"four pads below, heel on boot and thumb outside upright below display "+str(side))

static func side_view(test,view,pack: Node3D):
	var path=OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_RESULT")
	if path.is_empty(): return
	var side=SubViewport.new()
	side.size=Vector2i(896,640)
	side.world_3d=view.view_camera.get_world_3d()
	side.render_target_update_mode=SubViewport.UPDATE_ONCE
	test.root.add_child(side)
	var eye=Camera3D.new()
	eye.cull_mask=view.view_camera.cull_mask
	eye.fov=46.; eye.near=.01
	side.add_child(eye)
	eye.global_position=pack.to_global(Vector3(-.449,-.317,.225))
	eye.look_at(pack.to_global(Vector3(-.074,.017,-.03)),pack.global_basis.y.normalized())
	await RenderingServer.frame_post_draw
	var image=side.get_texture().get_image()
	side.queue_free()
	test.check(image!=null and not image.is_empty() and image.save_webp(path.get_basename()+"-station-side-detail.webp",true,.93)==OK,"original pack and supporting fingers seen from underneath")
