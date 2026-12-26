extends SceneTree
## Quick in-engine bench. One real set at both scales, no campaign save.
const SetPiece=preload("res://scripts/campaign/desk_exchange.gd")
const Cast=SetPiece.Cast
var sink=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
var camera: Camera3D
var issues=[]

func _initialize(): call_deferred("run")

func check(ok: bool,title: String):
	if not ok: issues.append(title)
	print("PASS " if ok else "FAIL ",title)

func frame(tag: String):
	if sink.is_empty() or DisplayServer.get_name()=="headless": return
	for i in 4: await RenderingServer.frame_post_draw
	var result=root.get_texture().get_image()
	if result.save_webp(sink.path_join(tag+".webp"),false,.96)!=OK: issues.append("output")

func contacts(hand,desk,angle: float):
	var node=hand.model.get_node("Skeleton3D/FieldHand")
	var skin=node.bake_mesh_from_current_skeleton_pose()
	var index=(desk.global_transform*Cast.DIAL).affine_inverse()*node.global_transform
	var hole=Cast.direction(9).rotated(Vector3.UP,-angle)*Cast.RING
	var guard=Basis(Vector3.UP,-Cast.GUARD)
	var clearance=1.
	var foot=1.
	var span=0.
	for v in skin.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		var pt=index*v
		foot=minf(pt.y,foot)
		if pt.y<.005: span=maxf(span,Vector2(pt.x-hole.x,pt.z-hole.z).length())
		if pt.y>.036: continue
		var edge=(guard*pt-Vector3(.068,.013,0)).abs()-Vector3(.0245,.0015,.0065)
		var tip=(guard*pt-Vector3(.051,.016,.001)).abs()-Vector3(.008,.0035,.0065)
		clearance=minf(clearance,minf(edge[edge.max_axis_index()],tip[tip.max_axis_index()]))
	print("FINGER mm: floor=",foot*1000.," inner=",span*1000.," guard=",clearance*1000.)
	check(foot>.001 and foot<.0032 and span>0. and span<.011,"real fingertip inside the bore and above the stator")
	check(clearance>=0. and (angle<Cast.travel(9) or clearance<.002),"no steel through the fingertip")

func run():
	var scene=Node3D.new()
	root.add_child(scene)
	var env=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("302920")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("fff4e0")
	env.ambient_light_energy=.52
	camera=Camera3D.new()
	camera.fov=38.; camera.near=.02; camera.far=10.
	camera.environment=env
	scene.add_child(camera)
	for at in [Vector3(-.23,.41,-.18),Vector3(.42,.29,.19)]:
		var lamp=OmniLight3D.new()
		lamp.light_color=Color("ffe5be") if at.x<0 else Color("d6ebff")
		lamp.light_energy=.45 if at.x<0 else .24
		lamp.omni_range=1.; lamp.shadow_enabled=true
		lamp.position=at; scene.add_child(lamp)
	var bench=Cast.new()
	bench.soft(Vector3(0,-.022,0),Vector3(.92,.044,.86),.02,Color("855b3c"),Cast.WOOD)
	bench.mount(scene,"Top")
	for label in ["Phone","Phone_01"]:
		var old=Node3D.new()
		old.name=label; scene.add_child(old)
	SetPiece.install(scene,scene,1)
	var desk=scene.get_node("HallTelephone")
	var bed=scene.get_node("BedsideTelephone")
	check(not scene.get_node("Phone").visible and not scene.get_node("Phone_01").visible,"no old props")
	check(desk.mesh==bed.mesh and desk.get_node("Flex").material_override!=bed.get_node("Flex").material_override,"shared geometry, independent cord tension")
	desk.transform=Transform3D.IDENTITY
	camera.position=Vector3(.255,.346,.4)
	camera.look_at(Vector3(0,.086,0))
	await frame("cradle")
	var ear=Transform3D(Basis(Vector3.FORWARD,1.1),Vector3(-.35,.42,.26))
	SetPiece.raise_handset(desk,1.,ear)
	check(desk.get_node("Receiver").transform.is_equal_approx(ear),"handset lifted")
	var wheel=desk.get_node("Wheel")
	for i in 10:
		SetPiece.rotate_wheel(desk,Cast.travel(i))
		var expected=Cast.DIAL*Vector3(cos(Cast.STOP)*Cast.RING,0,-sin(Cast.STOP)*Cast.RING)
		check((wheel.transform*(Cast.direction(i)*Cast.RING)).distance_to(expected)<.0001,"stop "+str((i+1)%10))
	SetPiece.rotate_wheel(desk,0.)
	camera.position=Cast.DIAL*Vector3(.007,.376,.068)
	camera.look_at(Cast.DIAL.origin,-Cast.DIAL.basis.z)
	await frame("face")
	SetPiece.rotate_wheel(desk,1.4)
	await frame("turn")
	var hand=preload("res://scripts/campaign/switch_hand.gd").new()
	hand.fit(desk)
	for angle in [0.,2.54,Cast.travel(9)]:
		SetPiece.rotate_wheel(desk,angle)
		var pad=Cast.direction(9).rotated(Vector3.UP,-angle)*Cast.RING+Vector3.UP*.0019
		hand.place(pad,1.)
		await frame("wind%d"%int(angle*100))
		if DisplayServer.get_name()!="headless": contacts(hand,desk,angle)
		check((hand.model.transform*hand.PAD).distance_to(Cast.DIAL*pad)<.00005,"pad follows rotating 0")
	hand.remove()
	SetPiece.raise_handset(desk,0.,ear)
	check(desk.get_node("Receiver").transform.is_equal_approx(SetPiece.ORIGIN) and is_zero_approx(desk.get_node("Fork").position.y),"receiver seated, switch closed")
	scene.queue_free()
	await process_frame
	print("EXCHANGE_CAST failures=",issues)
	quit(0 if issues.is_empty() else 1)
