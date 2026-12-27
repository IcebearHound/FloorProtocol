extends SceneTree
## Real B02 monitor, siding, workbench and imported light response. For the
## staffed handover use qa_forecourt.gd, post-laundry, D2-03 before register.
const WindowFrame=preload("res://scripts/campaign/fuel_service_window.gd")
const Arm=preload("res://scripts/campaign/till_boom.gd")
const Prep=preload("res://scripts/campaign/neighborhood_preparation.gd")
const SHOP=Vector3(-110.777596,0,22.466948)
const CUSTOMER=Vector3(.0563,.426433,1.38035)
const SHIFT=Vector3(33.7776,0,.533)
var failures=0
var checks=0
var camera: Camera3D
var output=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")

func _initialize(): test.call_deferred()

func check(ok: bool,note: String):
	checks+=1
	if not ok:
		failures+=1
		push_error(note)

func in_cone(light: SpotLight3D,p: Vector3) -> bool:
	var delta=p-light.position
	return delta.length()<light.spot_range and -light.basis.z.dot(delta.normalized())>cos(deg_to_rad(light.spot_angle))

func shape(frame: Node3D,part: MeshInstance3D) -> TriangleMesh:
	var mesh=TriangleMesh.new()
	# Source 6twelve is scaled 100x. Calling Mesh.get_faces() before that
	# transform welds on a centimetre grid; transform drawn vertices first.
	var points=PackedVector3Array()
	var pose=frame.global_transform.affine_inverse()*part.global_transform
	for i in part.mesh.get_surface_count():
		var streams=part.mesh.surface_get_arrays(i)
		var vertices=pose*streams[Mesh.ARRAY_VERTEX]
		for index in streams[Mesh.ARRAY_INDEX]: points.append(vertices[index])
	mesh.create_from_faces(points)
	return mesh

func verify(map: Node3D,lot: Node3D,hatch: Node3D):
	var lcd=lot.get_node("Management_008")
	var source=lcd.mesh
	var glass=lcd.get_active_material(2)
	var stand=lcd.global_transform
	var bodies=map.find_children("*","CollisionObject3D",true,false).size()
	check(glass is ShaderMaterial and glass.resource_name=="B02 idle monitor glass","use the original idle screen")
	var children=hatch.get_child_count()
	Arm.install(map,hatch); Arm.install(map,hatch)
	var frame=hatch.get_node("RegisterArm")
	var bulb=frame.get_node("DeskReturn")
	check(hatch.get_child_count()==children+1 and frame.get_child_count()==1,"no duplicate fittings on a prepared map")
	check(lcd.mesh==source and lcd.get_active_material(2)==glass and lcd.global_transform==stand,"original glass, monitor and support")
	check(bodies==map.find_children("*","CollisionObject3D",true,false).size(),"no extra contact surface")
	check(frame.mesh.get_surface_count()<=3 and frame.mesh.get_faces().size()/3<2100 and not bulb.shadow_enabled and not frame.is_processing(),"fixed inexpensive fitting")
	var depth=shape(hatch,lot.get_node("6twelve"))
	var wall=depth.intersect_segment(Arm.ANCHOR+Vector3.LEFT*.2,Arm.ANCHOR+Vector3.RIGHT*.1)
	var p=Vector3(0,1.898,Arm.POST)
	var column=depth.intersect_segment(p+Vector3.BACK*.4,p+Vector3.FORWARD*.2)
	check(not wall.is_empty() and wall.position.distance_to(Arm.ANCHOR)<.002,"lamp anchor on plaster over the rack")
	check(not column.is_empty() and column.position.distance_to(p)<.002,"rear plate against pillar")
	var pose=hatch.global_transform.affine_inverse()*lcd.global_transform
	var stock=pose*source.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var deepest=INF
	for v in stock: deepest=minf(deepest,v.z)
	check(deepest<Arm.POST-.14,"original steel bracket penetrates the column")
	var faces=pose*source.surface_get_arrays(2)[Mesh.ARRAY_VERTEX]
	var normal=(faces[2]-faces[0]).cross(faces[1]-faces[0]).normalized()
	var centre=(faces[0]+faces[2])*.5
	var shell=shape(hatch,frame)
	var low=1.
	for corner in faces:
		check(in_cone(bulb,corner),"monitor corner outside work pool")
		var incident=(bulb.position-corner).normalized()
		low=minf(low,incident.dot(normal))
		check(shell.intersect_segment(bulb.position,corner).is_empty(),"lamp blocked by hood or cable")
		check(shell.intersect_segment(CUSTOMER,corner).is_empty(),"fixture crosses monitor glass")
	check(low>.85 and normal.dot((CUSTOMER-centre).normalized())>.74,"screen faces rider and lamp")
	check(not in_cone(hatch.get_node("Downlight"),centre),"screen outside original light")
	for name in ["Management_003","Management_009"]:
		var pc=lot.get_node(name)
		var at=hatch.to_local(pc.global_transform*pc.get_aabb().get_center())
		check(in_cone(bulb,at),name+" missed by desk light")
	for at in [Vector3(0,.53,-.89),Vector3(-.12,.30,-.36),Vector3(.10,.30,-.36),Vector3(0,.2,.46),CUSTOMER,Vector3(1.4,.45,.18)]:
		check(not in_cone(bulb,at),"spill on attendant, transfer or caller")
		check(shell.intersect_segment(CUSTOMER,at).is_empty(),"obstructed customer view")
	print("TILL_BOOM shift=",hatch.position-WindowFrame.SILL," screen=",centre," normal=",normal," support_mm=",(Arm.POST-deepest)*1000.," min_dot=",low," triangles=",frame.mesh.get_faces().size()/3)
	return frame

func shot(name: String):
	if DisplayServer.get_name()=="headless" or output.is_empty(): return
	await process_frame
	await RenderingServer.frame_post_draw
	var image=root.get_texture().get_image()
	check(image.save_webp(output.path_join("till-boom-"+name+".webp"),false,.98)==OK,"capture "+name)

func test():
	var map=Node3D.new(); root.add_child(map); map.position=Vector3(3000,0,-800)
	var buildings=Node3D.new(); buildings.name="Buildings"; map.add_child(buildings)
	var lot=load("res://huaiyin_v6/map/prefabs/gas.tscn").instantiate()
	lot.name="B02"; buildings.add_child(lot); lot.position=SHOP
	Prep.restore_fuel_monitor_glass(map)
	var b=WindowFrame.new(); b.joinery()
	var hatch=b.mount(map,"CashWindow",1,0.); hatch.position=WindowFrame.SILL
	b.workstation(map,hatch)
	var original=b.task_light(hatch,Vector3(-.29,1.136,-.108),2.36,1.62)
	original.spot_angle=65.; original.light_specular=.48
	lot.get_node("Glass_003").hide()
	camera=Camera3D.new(); hatch.add_child(camera)
	camera.position=CUSTOMER; camera.fov=79.; camera.current=true
	camera.look_at(hatch.to_global(Vector3(0,.2,.46)))
	var env=Environment.new(); camera.environment=env
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("c4cced"); env.ambient_light_energy=.09
	await shot("before")
	var fitting=verify(map,lot,hatch)
	await shot("counter")
	camera.position=Vector3(.04,.47,.44); camera.fov=44.
	camera.look_at(hatch.to_global(Vector3(.12,1.07,-3.75)))
	await shot("inside")
	fitting.free()
	lot.position+=SHIFT; hatch.position+=SHIFT
	map.set_meta("prepared_runtime_render",true)
	map.set_meta("v8_offsets",{"B02":SHIFT})
	verify(map,lot,hatch)
	map.free()
	print("TILL_BOOM checks=%d failures=%d" % [checks,failures])
	quit(1 if failures else 0)
