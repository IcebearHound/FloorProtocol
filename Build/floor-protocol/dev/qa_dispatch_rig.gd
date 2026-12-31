extends SceneTree
## Measure deformed palm vertices and both wrists with the actual imported
## actor. The separate live test covers pathfinding, traffic and authority.
const Shift=preload("res://scripts/campaign/dispatch_shift.gd")
const Carton=preload("res://scripts/campaign/post_carton.gd")
var camera: Camera3D
var view: SubViewport
var counter: Node3D
var shift
var box: Node3D
var lid=INF
var side_panel=INF
var thumb_gap=INF
var finger_gap=INF
var thumb_ids={}
var finger_ids={}
var measured=0
var failed=0
var folder=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")

class Visitor extends Node3D:
	var downed=false
	var hidden=false
	var captured=false
	var crouching=false

func waiting_line():
	var desk=preload("res://scripts/campaign/counter_handover.gd").new()
	desk.counter=counter
	var first=Visitor.new()
	var second=Visitor.new()
	counter.add_child(first)
	counter.add_child(second)
	first.position=Vector3(.06,-.94,1.06)
	second.position=Vector3(-.7,-.94,1.63)
	second.crouching=true
	var ok=desk.customer([second,first],null).distance_to(first.position+Vector3.UP*1.58)<.001
	for queue in [[first,second],[second,first]]:
		ok=ok and desk.customer(queue,second).distance_to(second.position+Vector3.UP*1.19)<.001
	first.hidden=true
	second.position.z=-1.
	ok=ok and not desk.customer([first,second],second).is_finite() and not desk.customer([],null).is_finite()
	if not ok: failed+=1
	print("PASS " if ok else "FAIL ","face nearest visitor, then the crouched holder, ignore hidden or behind-counter peers")
	first.free()
	second.free()

func _initialize(): call_deferred("run")

# Derive the two pressure patches from the actual 08 palm charts, not
# the rig target. Both use the same Index chain, including the thumb.
func index_pads():
	for panel in shift.palms.left.panels:
		var mesh=panel[0] as ArrayMesh
		if not mesh or mesh.surface_get_name(panel[1])!="garment": continue
		var data=mesh.surface_get_arrays(panel[1])
		var chart=data[Mesh.ARRAY_TEX_UV2]
		var digit=data[Mesh.ARRAY_TEX_UV]
		for i in panel[2]:
			var slot=panel[2][i]
			if chart[i].x>50. and chart[i].y< -105.: thumb_ids[slot]=true
			if chart[i].y< -141. and digit[i].y<=20.: finger_ids[slot]=true

func observe():
	if not shift.on_scale and shift.leave<0.: return
	lid=INF
	side_panel=INF
	thumb_gap=INF
	finger_gap=INF
	for side in ["right","left"]:
		var wrist=shift.world_pose(shift.chains[side].hand)
		var at=box.to_local(wrist.origin)
		var points=shift.palm_points(side,box.global_basis)
		for i in points.size():
			var local=at+points[i]
			if not shift.on_scale:
				# Both hands must clear their old planes before the box
				# reaches the crest of the owner's .18 s draw.
				if side=="right": lid=minf(lid,local.y-.154)
				else: side_panel=minf(side_panel,local.x-.251)
				continue
			if side=="right" and absf(local.x)<.25 and absf(local.z)<.18:
				lid=minf(lid,local.y-.154)
			elif side=="left" and absf(local.y)<.15 and absf(local.z)<.18:
				side_panel=minf(side_panel,local.x-.251)
				if thumb_ids.has(i): thumb_gap=minf(thumb_gap,local.x-.251)
				if finger_ids.has(i): finger_gap=minf(finger_gap,local.x-.251)
	measured+=1

func sample(key: String,seat: float,away: float,at: Vector3,target: Vector3):
	box.visible=away<0. and key!="idle"
	box.transform=Transform3D(Basis.IDENTITY,Shift.SCALE)*Shift.slide(seat)
	camera.global_position=counter.to_global(at)
	camera.look_at(counter.to_global(target))
	shift.serve(Vector3(.05,.56,1.27),box.visible,seat*.8,seat,away,.46)
	for i in 4: await RenderingServer.frame_post_draw
	var pass_pose=shift.hand_error<.006 and (not box.visible or (absf(lid)<.006 and absf(side_panel)<.006))
	if box.visible:
		pass_pose=pass_pose and absf(thumb_gap)<.005 and absf(finger_gap)<.005
		print("SIDE_CONTACT ",key," thumb=",thumb_gap," pads=",finger_gap)
	elif key=="peel":
		pass_pose=pass_pose and lid>.062 and side_panel>.10
	elif key=="tuck":
		pass_pose=pass_pose and shift.final_pose.right.z< -.19 and shift.final_pose.left.z< -.13
	elif key=="open":
		pass_pose=pass_pose and shift.final_pose.left.distance_to(Vector3(-.148,.278,-.217))<.006
		pass_pose=pass_pose and shift.final_pose.right.y<.205 and shift.final_pose.right.z< -.31
	if not pass_pose: failed+=1
	print("PASS " if pass_pose else "FAIL ",key," nearest skin to lid=",lid," / side=",side_panel," wrist residual=",shift.hand_error," taps=",shift.final_pose)
	if not folder.is_empty():
		var frame=view.get_texture().get_image()
		frame.save_webp(folder.path_join(key+".webp"),true,.93)

func run():
	root.unfocusable=true
	root.position=Vector2i(-32000,-32000)
	view=SubViewport.new()
	view.own_world_3d=true
	view.size=Vector2i(1136,810)
	view.msaa_3d=Viewport.MSAA_4X
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	camera=Camera3D.new()
	camera.fov=47.
	view.add_child(camera)
	var env=Environment.new()
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("dae6ff")
	env.ambient_light_energy=.47
	camera.environment=env
	var lamp=DirectionalLight3D.new()
	lamp.rotation_degrees=Vector3(-37,11,0)
	lamp.light_energy=1.53
	view.add_child(lamp)
	counter=Node3D.new()
	view.add_child(counter)
	counter.position=Vector3(2961.2,.96,68.51)
	counter.rotation.y=PI
	lamp.rotation.y+=PI
	var courier=preload("res://scenes/neighborhood/npc_worker.tscn").instantiate()
	counter.add_child(courier)
	courier.position=Vector3(-1.8,-.92,.25)
	var actor=preload("res://scripts/dialogue/dialogue_actor.gd").find_avatar(courier)
	actor.change_appearance("cast/psx/Character_08")
	actor.set_process(false)
	actor.animation.pause()
	shift=Shift.new()
	shift.attach(courier,actor,counter)
	if not is_instance_valid(shift.vest):
		print("FAIL incomplete bones ",shift.body," / ",shift.chains)
		quit(1)
		return
	box=Carton.aunt()
	counter.add_child(box)
	shift.cache_palms()
	index_pads()
	shift.rig.skeleton_updated.connect(observe)
	print("DISPATCH rig ",shift.socket[shift.body.hips]," / ",shift.socket[shift.body.neck]," / ",shift.socket[shift.body.head])
	waiting_line()
	await sample("idle",0.,-1.,Vector3(-.45,.61,1.15),Vector3(-.43,.41,-.26))
	await sample("waiting",0.,-1.,Vector3(-.3,.61,1.08),Vector3(-.56,.467,-.21))
	await sample("side",0.,-1.,Vector3(.098,.594,.29),Vector3(-.429,.438,-.029))
	await sample("tap",.43,-1.,Vector3(-.94,.946,.837),Vector3(-.574,.478,-.107))
	await sample("pass",1.,-1.,Vector3(-.04,.62,.995),Vector3(-.55,.49,-.23))
	await sample("pressure",1.,-1.,Vector3(.098,.594,.29),Vector3(-.382,.438,.084))
	await sample("peel",1.,.09,Vector3(-.34,.579,.98),Vector3(-.41,.452,-.249))
	await sample("tuck",1.,.31,Vector3(-.34,.579,.98),Vector3(-.41,.452,-.249))
	await sample("open",1.,.58,Vector3(-.34,.579,.98),Vector3(-.41,.452,-.249))
	shift.serve(Vector3.INF,false,0.,0.,-1.,1.)
	if shift.active or shift.influence!=0.: failed+=1
	print("DISPATCH_RIG samples=",measured," failures=",failed)
	quit(0 if failed==0 and measured>0 else 1)
