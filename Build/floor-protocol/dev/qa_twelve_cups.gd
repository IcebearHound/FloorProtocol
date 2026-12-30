extends SceneTree
const Rail=preload("res://scripts/campaign/twelve_cups.gd")
const Fittings=preload("res://scripts/campaign/safe07_fittings.gd")
var checks=0
var failed=0
var dir=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")

func _initialize(): run.call_deferred()

func check(test: bool,title: String):
	checks+=1
	if not test:
		failed+=1
		print("FAIL "+title)

func expose(lens: Camera3D,at: Vector3,target: Vector3,fov: float,tag: String):
	lens.global_position=at; lens.look_at(target); lens.fov=fov
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_webp(dir+"/"+tag+".webp",true,.98)==OK,"exposure "+tag)

# Position reached by the meal route, including standing camera height.
const EYE=Vector3(0,1.624,-3.691)
const MEAL=Vector3(0,1.05,-4.57)

func inspect_notice(paper: MeshInstance3D,room: Node3D):
	var joinery=room.get_node("IntakeJoinery")
	var pipes=TriangleMesh.new()
	pipes.create_from_faces(joinery.transform*joinery.mesh.get_faces())
	var old=Vector3(2.576,1.975,-7.873)
	var before=0; var after=0; var rays=0
	var ink=paper.mesh.surface_get_arrays(0)
	var view=Basis.looking_at(MEAL-EYE).inverse()
	var cropped=0
	for i in ink[Mesh.ARRAY_VERTEX].size():
		var uv=ink[Mesh.ARRAY_TEX_UV][i]
		if uv.y<.03 or uv.y>.97: continue # Under the two clamps.
		var p=ink[Mesh.ARRAY_VERTEX][i]
		var target=paper.transform*p
		for eye in [EYE,EYE+Vector3.LEFT*.65,EYE+Vector3.RIGHT*.65,Vector3(.02,1.58,-3.76),Vector3(2.04,1.69,-6.15)]:
			rays+=1
			if not pipes.intersect_segment(eye,old+p).is_empty(): before+=1
			if not pipes.intersect_segment(eye,target).is_empty(): after+=1
		# Deliberately looking DOWN at the tray, not at the wall. Even then
		# the lower red band must be inside the 79 degree, 16:10 field.
		if uv.y>.81:
			var q=view*(target-EYE)
			var half=-q.z*tan(deg_to_rad(79.)*.5)
			if absf(q.y)>half or absf(q.x)>1.6*half: cropped+=1
	print("NOTICE joinery hits ",before," -> ",after," / ",rays,"; offscreen caption vertices ",cropped)
	check(before>0 and after==0 and cropped==0,"pipes and gauge clear both profiles and the ration caption")

func inspect_glaze(mug: MeshInstance3D):
	var data=mug.mesh.surface_get_arrays(0)
	var transfer=0; var core=0; var worst=0.
	for i in data[Mesh.ARRAY_VERTEX].size():
		var p=data[Mesh.ARRAY_VERTEX][i]
		var r=Vector2(p.x,p.z).length()
		if p.y>.02 and p.y<.083 and p.z>.03:
			transfer+=1
			worst=maxf(worst,absf(r-.041-.065*(p.y-.004)))
		if p.y>.1 and p.z>.038 and data[Mesh.ARRAY_COLOR][i].r<.45 and r<.0498: core+=1
	print("GLAZE transfer vertices ",transfer," max lift mm ",worst*1000.," recessed iron ",core)
	check(transfer>100 and worst<.00032 and core>=3,"transfer lies on ceramic, chip below rolled rim")
	check(absf(mug.get_aabb().position.y)<.00001 and mug.get_aabb().end.z<.05001,"foot plane and no applied bead at the chip")

func inspect_slots(part: MeshInstance3D,expected: Array):
	var ink={}; var prints={}; var fade=true
	for s in part.mesh.get_surface_count():
		var m=part.mesh.surface_get_material(s)
		if m.albedo_texture: continue
		var data=part.mesh.surface_get_arrays(s)
		for i in data[Mesh.ARRAY_VERTEX].size():
			var p=part.global_transform*data[Mesh.ARRAY_VERTEX][i]
			var c=data[Mesh.ARRAY_COLOR][i]
			var slot=roundi((p.x-Rail.seat(0).x)/Rail.STEP)
			if m.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA:
				var offset=p-Rail.seat(slot)
				var r=Vector2(offset.x,offset.z).length()
				fade=fade and offset.y>0. and offset.y<.00025 and c.a<=.58
				if r>.057: fade=fade and c.a<.01
				if r<.041 and c.a>.4: prints[slot]=true
			elif absf(c.r-Rail.PEN.r)<.006 and p.distance_to(Rail.tag(slot))<.019:
				ink[slot]=true
	check(ink.keys()==expected and prints.keys()==expected and fade,"matching slot tickets and feathered contacts "+part.name)

func run():
	var actual=Fittings.new(); root.add_child(actual)
	actual.spare=Rail.install_counter(actual)
	var playback=Node3D.new()
	var copy=Rail.install(playback,true)
	var withdrawn=Node3D.new()
	var single=Rail.install(withdrawn,false)
	check(not single.visible and copy.visible,"withdrawing the ticket changes only the spare on tape")
	check(withdrawn.get_node("ReturnShelf").mesh==playback.get_node("ReturnShelf").mesh,"both recordings reuse the same clamps")
	check(withdrawn.get_node("OneEach").position==Rail.NOTICE and playback.get_node("OneEach").position==Rail.NOTICE,"the recorded notice stays put without the thirteenth diner")
	var mug=actual.get_node("TeaTwelve")
	check(not actual.spare.visible and copy.visible,"separate takes do not share visibility")
	check(mug.mesh==copy.mesh and mug.mesh==actual.spare.mesh,"both chips have the identical physical shape")
	check(actual.spare.is_inside_tree() and not copy.is_inside_tree(),"no live replay before the tape plays")
	var back=actual.get_node("ReturnShelf").mesh
	check(back.get_surface_count()<=4 and mug.mesh.get_surface_count()==1,"batch the static fittings; do not draw 13 handles separately")
	var card=actual.get_node("OneEach")
	check(card.position==Rail.COUNTER_NOTICE and card.position.x-Rail.SPAN.x*.5>2.65*.5,"notice clears the live kitchen ledger")
	check(back!=playback.get_node("ReturnShelf").mesh,"the narrower kitchen has its own wall clamps")
	var normal=card.mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
	var bounds=card.mesh.get_aabb()
	check(normal.size()>200 and normal[200].z>.88,"front of bowed paper faces diners")
	check(bounds.size.z>.009 and bounds.size.z<.019,"clamped edges and shallow curl")
	check(card.mesh.surface_get_material(0).albedo_texture==Rail.PRINT,"right artwork")
	check(Rail.PRINT.get_width()*3==Rail.PRINT.get_height()*2,"printed at two to three, no distortion")
	var geometry=AABB(Vector3(-1.12,1.,-7.91),Vector3(4.96,2.,.219))
	var triangles=0
	var surfaces=0
	var loose=actual.spare.get_node("LooseSlip")
	for node in actual.find_children("*","MeshInstance3D",true,false):
		surfaces+=node.mesh.get_surface_count()
		check(node is MeshInstance3D and geometry.encloses(node.global_transform*node.get_aabb()),"clear of the wall returns, diner and existing shelf "+node.name)
		triangles+=node.mesh.get_faces().size()/3
	check(surfaces<=9 and triangles<=20000,"full shelf including the last slip fits its budget")
	inspect_glaze(mug)
	inspect_slots(actual.get_node("ReturnShelf"),range(12))
	inspect_slots(loose,[12])
	# Millimetre rays just below the contact pass. The steel, not the
	# translucent ring, must support the two separately instanced cups.
	var steel=TriangleMesh.new()
	steel.create_from_faces(back.get_faces())
	for cup in [mug,actual.spare]:
		for side in [-1,1]:
			var foot=cup.position+Vector3.RIGHT*.038*side
			var hit=steel.intersect_segment(foot-Vector3.UP*.002,foot+Vector3.UP*.0001)
			check(not hit.is_empty() and hit.position.distance_to(foot)<.00005,"foot touches tray "+cup.name)
	check(not actual.find_child("*Collision*",true,false),"nothing added to the interaction ray")
	for i in 12:
		check(Rail.seat(i+1).x-Rail.seat(i).x>mug.mesh.get_aabb().size.x+.012,"thumb and handle clearance "+str(i))
	# Run the real observation switch without constructing a second chapter.
	actual.hands=MeshInstance3D.new(); actual.add_child(actual.hands)
	actual.paper=Node3D.new(); actual.add_child(actual.paper); actual.paper.hide()
	actual.display=Label3D.new(); actual.add_child(actual.display)
	actual.breakfast=Label3D.new(); actual.add_child(actual.breakfast)
	var v={"stage":"intake","evidence":{}}
	actual.sync(v)
	check(not loose.is_visible_in_tree(),"no loose slip or mark at dinner")
	check(not actual.spare.visible and actual.breakfast.text.contains("12"),"only one red cup at dinner")
	v.stage="morning"; actual.sync(v)
	check(actual.spare.visible and actual.breakfast.text.contains("13"),"same shift as the thirteenth serving")
	check(loose.is_visible_in_tree(),"temporary slip on insertion")
	v.evidence={"morning_list":{},"morning_bowl":{},"morning_log":{}}
	actual.sync(v)
	check(actual.spare.visible and actual.breakfast.text.contains("13"),"the thirteenth diner signed, even after the bowl went missing")
	v.evidence={"morning_list":{},"morning_stub":{}}; actual.sync(v)
	check(not actual.spare.visible and copy.visible and actual.breakfast.text.contains("撤"),"withdrawing the ticket cancels that portion on this take only")
	check(not loose.is_visible_in_tree(),"number and occlusion leave with cup")
	print("RETURN_SHELF triangles=",triangles," surfaces=",surfaces)
	var room=Node3D.new(); root.add_child(room)
	var negative=preload("res://scripts/campaign/canteen_negative.gd").new()
	negative.room_slice(room,actual)
	# This room is the reverse shot with two pressure reducers. Test both
	# ticket outcomes against that room, not the narrower service hatch.
	inspect_notice(playback.get_node("OneEach"),room)
	inspect_notice(withdrawn.get_node("OneEach"),room)
	actual.hide()
	root.add_child(playback)
	if DisplayServer.get_name()!="headless" and not dir.is_empty():
		# Use the actual sign from the replay, with its frame, meal ledger and heat lamp.
		var plate=actual.group(room,Vector3(0,2.255,-7.81))
		actual.Wayfinding.enamel(plate,Vector3.ZERO,Vector3(3.7,.872,.038),Color("603526"))
		actual.ink(plate,Vector3(0,.155,.031),"03       /       集 中 配 餐",.167)
		actual.ink(plate,Vector3(0,-.163,.031),"早餐     ·     本批 13 份",.15,"ffb586")
		v.evidence={}; actual.sync(v)
		var lamp=OmniLight3D.new(); room.add_child(lamp)
		lamp.position=Vector3(.61,2.47,-6.1)
		lamp.omni_range=5.; lamp.light_energy=2.6; lamp.light_color=Color("ffe4c9")
		var camera=Camera3D.new(); room.add_child(camera)
		camera.environment=Environment.new()
		camera.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
		camera.environment.ambient_light_color=Color("afc4d8")
		camera.environment.ambient_light_energy=.32
		await expose(camera,Vector3(.02,1.58,-3.76),Vector3(.45,1.58,-7.8),52.,"canteen")
		await expose(camera,Vector3(1.02,1.55,-7.15),Vector3(.934,1.405,-7.8),28.,"twins")
		await expose(camera,Vector3(2.04,1.69,-6.15),Rail.NOTICE,46.,"print")
		await expose(camera,EYE,MEAL,79.,"counter")
		v.evidence={"morning_stub":{}}; actual.sync(v)
		playback.hide(); root.add_child(withdrawn)
		await expose(camera,Vector3(1.02,1.55,-7.15),Vector3(.934,1.405,-7.8),28.,"withdrawn")
	room.free()
	playback.free(); withdrawn.free(); actual.free()
	await process_frame
	print("TWELVE_CUPS ",checks," checks ",failed," failures")
	quit(0 if failed==0 else 1)
