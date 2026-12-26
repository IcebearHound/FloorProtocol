extends "res://dev/qa_clinic_medical_card.gd"
## Inspect the actual posed skins at the campaign's offset. The ordinary-E
## route checks moving doors, player control, the signed card and inventory.
var folder=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
var eye: Camera3D
var desk: Vector3
var wipe=INF
var point=INF
var thumb=INF
var index_gap=INF
var support=INF
var marker=Vector3.INF

var soles={}
func measure_boots():
	if not soles.is_empty(): return
	var chair=w.clinic.chair
	var pose=w.clinic.demo.passenger
	var root_to_local=chair.global_transform.affine_inverse()*pose.rig.global_transform
	for mesh in pose.actor.model.find_children("*","MeshInstance3D",true,false):
		if not mesh.skin or mesh.get_node_or_null(mesh.skeleton)!=pose.rig: continue
		var binds=[]
		var feet={}
		for bind in mesh.skin.get_bind_count():
			var index=mesh.skin.get_bind_bone(bind)
			if index<0: index=pose.rig.find_bone(mesh.skin.get_bind_name(bind))
			for side in pose.chains:
				if index==pose.chains[side].foot: feet[bind]=side
			binds.append(root_to_local*pose.rig.get_bone_global_pose(index)*mesh.skin.get_bind_pose(bind) if index>=0 else Transform3D.IDENTITY)
		for i in pose.arm_surface_count(mesh.mesh):
			var arrays=mesh.mesh.surface_get_arrays(i)
			var vertices=arrays[Mesh.ARRAY_VERTEX]
			var bones=arrays[Mesh.ARRAY_BONES]
			var weights=arrays[Mesh.ARRAY_WEIGHTS]
			if bones==null or vertices.is_empty(): continue
			var stride=int(bones.size()/vertices.size())
			for v in vertices.size():
				var local=Vector3.ZERO
				var side=""
				for j in stride:
					var slot=bones[v*stride+j]
					if weights[v*stride+j]<=0: continue
					if feet.has(slot): side=feet[slot]
					local+=(binds[slot]*vertices[v])*weights[v*stride+j]
				if side.is_empty() or absf(local.x)<.155 or absf(local.x)>.282 or local.z<.457 or local.z>.606: continue
				var top=.115+(local.z-.457)*.2
				soles[side]=minf(soles.get(side,INF),local.y-top)

func skin():
	var demo=w.clinic.demo
	var hands=demo.hands
	if hands.wiping:
		wipe=INF
		var cloth=demo.dirty
		var ref=cloth.to_local(hands.world_pose(hands.chains.left.hand).origin)
		for v in hands.palm_points("left",cloth.global_basis):
			var local=v+ref
			var u=local.x/.85+.5
			var z=local.z/1.05+.5
			if u<0. or u>1. or z<0. or z>1.: continue
			# Same drape equation as build_missing_five_day_models.cloth.
			var y=.05+sin(u*PI*4.)*.015+sin(z*PI*3.)*.008-.10*pow(absf(u-.5)*2.,3)
			wipe=minf(wipe,(local.y-y)*cloth.scale.y)
	elif hands.writing:
		point=INF
		thumb=INF
		index_gap=INF
		var ref=demo.pen.to_local(hands.world_pose(hands.chains.right.hand).origin)
		var points=hands.palm_points("right",demo.pen.global_basis)
		for i in points.size():
			var local=points[i]+ref
			if local.y<.014 or local.y>.132: continue
			var d=Vector2(local.x,local.z).length()-.006
			if d<.01:
				var name=""
				var weight=0.
				for bone in hands.palms.right.skin[i]:
					if bone[2]>weight:
						name=hands.rig.get_bone_name(bone[0])
						weight=bone[2]
				if "Thumb" in name: thumb=minf(thumb,d)
				if "Index" in name: index_gap=minf(index_gap,d)
			if d<point:
				point=d
				marker=local
	elif hands.attention>.98:
		support=INF
		var arm=hands.world_pose(hands.chains.right.hand).origin
		for v in hands.palm_points("right",Basis.IDENTITY):
			support=minf(support,(v+arm-hands.shoulder).length())

func frame(tag: String,at: Vector3,target: Vector3,lens: float=49.):
	eye.position=at
	eye.look_at(w.root.to_global(target))
	eye.fov=lens
	for i in 4: await RenderingServer.frame_post_draw
	if not folder.is_empty(): root.get_texture().get_image().save_webp(folder.path_join(tag+".webp"),false,.93)

func stage():
	root.unfocusable=true
	root.position=Vector2i(-32000,-32000)
	w.c=c
	c.ORIGIN=Vector3(3020.,0.,86.)
	w.root=Node3D.new()
	w.root.position=c.ORIGIN
	root.add_child(w.root)
	c.map=Node3D.new()
	w.root.add_child(c.map)
	c.model.begin_five_day(81352)
	Rules.enter(c.model,"D3-02")
	c.model.data.five_day["world"]={}
	w.clinic.setup(w)
	w.clinic.initialize("D3-02")
	w.clinic.chair.position=w.clinic.CHAIR_ROUTE.back()
	w.clinic.chair.rotation.y=-PI*.5
	w.clinic.patient.animation.play("motion/seated")
	w.clinic.patient.animation.seek(.51,true)
	desk=w.clinic.card.position
	var table=MeshInstance3D.new()
	var surface=BoxMesh.new()
	surface.size=Vector3(2.,.068,1.87)
	var finish=StandardMaterial3D.new()
	finish.albedo_color=Color("967057")
	surface.material=finish
	table.mesh=surface
	w.root.add_child(table)
	table.position=desk+Vector3(-.44,-.045,-.727)
	eye=Camera3D.new()
	w.root.add_child(eye)
	eye.current=true
	var sky=Environment.new()
	sky.background_mode=Environment.BG_COLOR
	sky.background_color=Color("81908f")
	sky.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	sky.ambient_light_energy=.43
	eye.environment=sky
	var lamp=DirectionalLight3D.new()
	lamp.rotation_degrees=Vector3(-41,156,0)
	sky.ambient_light_color=Color("e6eee8")
	var fill=OmniLight3D.new()
	w.root.add_child(fill)
	fill.position=w.clinic.chair.position+Vector3(-.9,1.739,-1.125)
	fill.light_energy=.71
	lamp.light_energy=.67
	lamp.shadow_enabled=true
	w.root.add_child(lamp)
	view()
	w.clinic.demo.visuals()
	w.clinic.nurse.skeleton.skeleton_updated.connect(skin)
	w.clinic.demo.hands.modification_processed.connect(measure)
	w.clinic.patient.skeleton.skeleton_updated.connect(measure_boots)

func run():
	stage()
	var demo=w.clinic.demo
	var seat=w.clinic.chair.position
	var chair=w.clinic.chair
	for n in [0,1]:
		w.clinic.fittings.listener.turn=n
		demo.visuals()
		await frame("seated"+str(n),seat+Vector3(-1.78,1.05,-1.789),seat+Vector3(0,.674,0))
		print("PASSENGER ",n," shoulder=",chair.to_local(demo.passenger.shoulder)," IK ",demo.passenger.wrist_error," / ",demo.passenger.other_error)
		check(demo.passenger.wrist_error<.005 and demo.passenger.other_error<.005,"supported wrists at turn "+str(n))
		if n: await frame("listener",seat+Vector3(.957,1.6,0),seat+Vector3(0,1.18,0),71.)
	await frame("boots",seat+Vector3(-1.42,.242,-.697),seat+Vector3(-.532,.199,0),34.)
	print("FOOTREST shoe gaps (m) ",soles)
	check(soles.size()==2 and absf(soles.left)<.009 and absf(soles.right)<.009,"both boots meet existing foot plates")
	w.clinic.fittings.listener.turn=0.
	for task in ["surface","supplies","record"]:
		for k in [13,24,42,54,68,75,88,96]:
			var t=k*.01
			hold(task,t)
			var near=k in [24,54,75]
			var focus=Vector3(.038,.049,.0) if task=="record" else Vector3(-.112,.174,-.042)
			if task=="surface": focus=demo.dirty.position-desk+Vector3(0,.024,0)
			if near:
				await frame(task+str(k),desk+focus+(Vector3(-.066,.147,-.56) if k==75 else Vector3(.467,.263,-.224)),desk+focus,45.)
			else:
				await frame(task+str(k),desk+Vector3(1.088,.622,-.54),desk+Vector3(-.127,.206,.066))
			if task=="surface":
				print("WIPE ",t," palm/cloth=",wipe," IK=",demo.hands.wipe_error," other=",demo.hands.other_error)
				if k in [24,42,54,68,75]: check(absf(wipe)<.008 and demo.hands.wipe_error<.009,"press the cloth "+str(k))
			elif task=="record":
				print("PEN ",t," radial gap=",point," thumb=",thumb," index=",index_gap," / ",marker," IK=",demo.hands.wrist_error," brace=",demo.hands.other_error)
				if k>=24 and k<=88: check(absf(point)<.003 and absf(thumb)<.003 and absf(index_gap)<.003 and demo.hands.wrist_error<.009,"fingers meet barrel "+str(k))
			else:
				print("PEEL ",t," IK=",demo.hands.package_error," gap=",gap)
				if k in [42,54,68,75]: check(demo.hands.package_error<.005 and gap.length()<.003,"hold separate seal edges "+str(k))
		w.clinic.effect("D3-02",task,{"id":1})
	c.model.data.five_day.holds={}
	view()
	demo.visuals()
	await frame("offer",desk+Vector3(1.088,.622,-.54),desk+Vector3(-.127,.206,.066))
	w.clinic.effect("D3-02","kit",{})
	c.model.data.five_day.holds={}
	c.model.data.five_day.event_seconds=2.
	view()
	demo.visuals()
	await frame("visit",seat+Vector3(-1.28,1.49,.97),seat+Vector3(-.186,1.102,-.207))
	await frame("touch",seat+Vector3(.486,1.53,-.736),seat+Vector3(-.135,1.07,-.231),38.)
	print("PATIENT shoulder distance=",support," IK=",demo.hands.wrist_error," / ",demo.hands.other_error)
	check(demo.hands.attention>.99 and support<.11 and demo.hands.wrist_error<.008,"after handoff stop beside patient with hand on shoulder")
	w.clinic.restore()
	w.root.free()
	print("CLINIC_HANDS checks=",checks," failures=",failures.size())
	quit(0 if failures.is_empty() else 1)
