extends SceneTree
## No guessed grip axis. Measure the actual fitted passenger while the
## boned hands support opposite sides of the ticket and the punching tool.
const Fare=preload("res://scripts/campaign/river_fare.gd")
const Call=preload("res://scripts/campaign/yellow_line_call.gd")
const Cutter=preload("res://scripts/campaign/cutters_turn.gd")
var actor
var pose
var failures=0
var checks=0
var hand_gap={}
var samples=0

func _initialize(): call_deferred("run")

func expect(ok:bool,label:String):
	checks+=1
	if not ok:
		failures+=1
		print("FAIL ",label)

func test_paper():
	var s={"line":{"invited":false,"returned":true,"dial_at":-1.}}
	var f={"world":{"evacuation":s,"preparation":{"boarding":{"west_front":true}}},"event":"E-02","done":{"route":true}}
	var data={"five_day":f,"evidence":{}}
	expect(not Fare.valid(data),"no fare without receipt")
	data.evidence[Fare.FARE]={"day":4}
	expect(Fare.valid(data) and Call.valid(s),"punched ticket")
	s.line.invited=true
	expect(not Call.valid(s),"mutually exclusive")
	s.line.invited=false
	var restored=JSON.parse_string(JSON.stringify(data))
	var g=restored.five_day
	s=g.world.evacuation
	expect(Call.valid(s) and Fare.valid(restored) and Call.phase(g,74.)=="returned","return survives disk")
	g.world.preparation.boarding.west_front=false
	expect(not Fare.valid(restored),"no boat without pane")
	s.line.returned=1
	expect(not Call.valid(s),"typed disposition")
	s.line={"invited":true,"dial_at":-1.}
	expect(Call.valid(s) and Call.phase(g,75.)=="accepted","old invitation unchanged")
	s.erase("line")
	expect(Call.valid(s) and Call.phase(g,75.)=="incoming","old save unchanged")
	var previous=-1.
	for i in 61:
		var progress=float(i)/60.
		var distance=Cutter.retreat(progress)
		expect(distance>=previous and distance<=1.,"three strokes cannot bring him closer")
		previous=distance

func observe():
	if not pose.active: return
	samples+=1
	var frame=pose.world_pose(pose.bones.head).orthonormalized()
	expect(pose.cap.global_transform.is_equal_approx(frame),"peak follows neck and head")
	expect(actor.detailed_face.get_active_material(pose.hair)==pose.cut and pose.cut.get_shader_parameter("cap").is_equal_approx(frame),"hair and cap share the nod")
	for side in pose.chains:
		var right=side=="left"
		var origin=pose.world_pose(pose.chains[side].hand).origin
		var basis=pose.paper.global_basis
		var mark=pose.jaws if right else pose.paper
		var points=pose.palm_points(side,basis)
		var box=AABB(Vector3(.16,-.025,-.04),Vector3(.077,.04,.022)) if right else AABB(Vector3(-.106,-.068,-.002),Vector3(.086,.105,.004))
		var closest=INF
		for point in points:
			var p=mark.to_local(origin+basis*point)
			closest=minf(closest,p.distance_to(p.clamp(box.position,box.end)))
		hand_gap[side]=closest

func band():
	# Work in the bone's own space. At Male_34's forehead (~100 mm
	# forward) the lining should sit higher than at his nape, and the
	# leather must meet the temples rather than hovering beyond the ears.
	var low=INF
	var high=-INF
	var side=0.
	var front=INF
	var back=INF
	for p in pose.cap.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		# Exclude the thread on the bill outside the skull.
		if p.z>.109 or (p.z>.085 and absf(p.x)>.056): continue
		var height=p.y-.154*p.z
		low=minf(low,height)
		high=maxf(high,height)
		if height<.143:
			side=maxf(side,absf(p.x))
			if p.z>.098: front=minf(front,p.y)
			if p.z<-.098: back=minf(back,p.y)
	print("BAND half width=",side," brow=",front," nape=",back," rise=",high-low)
	expect(side>=.089 and side<=.096,"sweatband between temples and ears")
	expect(front>.149 and front<.158 and back>.116 and back<.130,"front clears brows, nape tucked in")
	expect(pose.hair>=0 and pose.cut!=actor.detailed_face.mesh.surface_get_material(pose.hair),"his cap cannot crop another passenger")

func garment():
	band()
	var surface=actor.detailed_face.mesh.surface_get_arrays(0)
	var uv=surface[Mesh.ARRAY_TEX_UV2]
	var tri=surface[Mesh.ARRAY_INDEX]
	var crosses=0
	var mitts=0
	for i in range(0,tri.size(),3):
		var n=0
		for j in 3: n+=int(uv[tri[i+j]].y<0.)
		if n in [1,2]: crosses+=1
		if n==3: mitts+=1
	expect(not crosses and mitts>1000,"no garment triangle straddles the sleeve opening")
	expect(actor.detailed_face.mesh.surface_get_material(0)!=pose.tunic,"work clothes are local to the caller")
	for piece in [pose.grip,pose.holder]:
		var points=piece.mesh.surface_get_arrays(0)[0]
		var finger=INF
		var thumb=INF
		for p in points:
			if piece==pose.grip:
				finger=minf(finger,p.distance_to(Vector3(.197,-.003,.016)))
				thumb=minf(thumb,p.distance_to(Vector3(.2,.002,-.027)))
			elif p.x>-.105 and p.y>-.067 and p.y<.067:
				if p.z>0.: thumb=minf(thumb,p.z)
				else: finger=minf(finger,-p.z)
		print("CLOTH ",piece.name," ",finger," ",thumb)
		var tolerance=.014 if piece==pose.grip else .003
		expect(finger<tolerance and thumb<tolerance,"both sides meet "+piece.name)

func setup():
	actor=preload("res://scripts/staff_avatar.gd").new()
	root.add_child(actor)
	actor.build(false,4,"cast/psx/Character_Male_34")
	actor.install_detail(true)
	actor.set_process(false)
	pose=Cutter.new()
	pose.install(actor)
	pose.cache_palms()
	garment()
	pose.rig.skeleton_updated.connect(observe)
	var camera=Camera3D.new()
	root.add_child(camera)
	camera.position=Vector3(.35,1.48,1.8)
	camera.fov=28.
	camera.look_at(Vector3(0,1.38,.25))
	camera.environment=Environment.new()
	camera.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color=Color("c3dfda")
	camera.environment.ambient_light_energy=.61
	camera.environment.background_mode=Environment.BG_COLOR
	camera.environment.background_color=Color("212628")
	var light=DirectionalLight3D.new()
	root.add_child(light)
	light.rotation=Vector3(-.47,.5,0)
	light.light_energy=1.07

func run():
	test_paper()
	setup()
	var out=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	for progress in [0.,.03,.06,.09,.12,.19,.36,.51,.83,.97]:
		pose.present(true,(.19+progress*12.) if progress<.13 else 6.+progress,progress,false)
		var start=samples
		for i in 5:
			await process_frame
		print("PUNCH ",progress," skin=",hand_gap," solve=",pose.hand_error," samples=",samples-start)
		expect(hand_gap.size()==2 and samples>start,"live skin")
		expect(pose.cap.is_visible_in_tree() and pose.tunic.get_shader_parameter("fitted_gloves"),"only the gloved skin")
		expect(pose.hand_error<.004,"stays within both arm lengths")
		for side in hand_gap: expect(hand_gap[side]<.011,side+" at the grip")
		if DisplayServer.get_name()!="headless" and not out.is_empty():
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_webp(out.path_join("notch%d.webp"%roundi(progress*100)),false,.94)
	pose.present(false,14.,1.,false)
	expect(not pose.cap.visible and not pose.tunic.get_shader_parameter("fitted_gloves"),"no loose uniform")
	expect(actor.detailed_face.get_surface_override_material(pose.hair)==null,"uncapped hair restored")
	expect(not pose.active and not pose.paper.is_visible_in_tree(),"no stray ticket")
	actor.queue_free()
	await process_frame
	print("RETURN_PUNCH ",checks," checks ",failures," failures")
	quit(1 if failures else 0)
