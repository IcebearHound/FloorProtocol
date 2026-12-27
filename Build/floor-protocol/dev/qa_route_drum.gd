extends SceneTree
## Only the authored station; no game boot, cast, player state or saves.
## Use FLOOR_PROTOCOL_QA_DIR with a display to also photograph the car.
const Line=preload("res://scripts/campaign/line_fittings.gd")
const Drum=preload("res://scripts/campaign/route_drum.gd")
const Press=preload("res://scripts/campaign/platform_press.gd")
var output=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
var tests=0
var misses=0
var refs: Dictionary
var sight=TriangleMesh.new()

func _initialize(): call_deferred("test")

func check(ok: bool,label: String):
	tests+=1
	if not ok:
		print("MISS ",label)
		misses+=1

func inspect(part: MeshInstance3D):
	var mesh=part.mesh
	var faces=mesh.get_faces()
	sight.create_from_faces(part.transform*faces)
	check(part.get_child_count()==0 and part.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and not part.is_processing(),"no extra actors, lights, bodies or updates")
	check(mesh.get_surface_count()<=3 and faces.size()/3<=4400,"single carriage batch")
	var straight=true
	for i in mesh.get_surface_count():
		var m=mesh.surface_get_material(i)
		check(not m.emission_enabled and m.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED,"no new luminous signal or glass")
		var a=mesh.surface_get_arrays(i)
		var v=a[Mesh.ARRAY_VERTEX]; var n=a[Mesh.ARRAY_NORMAL]; var idx=a[Mesh.ARRAY_INDEX]
		for j in range(0,idx.size(),3):
			var x=idx[j]; var y=idx[j+1]; var z=idx[j+2]
			if (v[z]-v[x]).cross(v[y]-v[x]).normalized().dot(n[x])<.52: straight=false
	check(straight,"visible side of each folded return")
	# Every trim triangle crossing the sliding leaves' reach stays on the
	# platform side of the swept outer plane, even when a door is half open.
	var clear=true
	for leaf in refs.leaves:
		var span=leaf.get_parent().transform*leaf.transform*leaf.get_aabb()
		span=span.merge(AABB(span.position+Vector3.BACK*leaf.get_meta("slide_sign")*.94,span.size))
		for i in range(0,faces.size(),3):
			var box=AABB(faces[i],Vector3.ZERO).expand(faces[i+1]).expand(faces[i+2])
			if box.intersects(span): clear=false
	check(clear,"all six moving leaf envelopes")

func read_face(centre: Vector3,size: Vector2,z: float) -> bool:
	for offset in [-.35,0.,.35]:
		var eye=Vector3(-3.95,3.1,z+offset)
		for i in 9:
			for j in 5:
				var sample=centre+Vector3(0,(j*.25-.5)*size.y,(i*.125-.5)*size.x)
				if not sight.intersect_segment(eye,sample).is_empty(): return false
	return true

func inspect_facts():
	for word in ["南出口","回收站"]:
		var type=refs.destination
		type.text=word
		var size=type.font.get_string_size(word,HORIZONTAL_ALIGNMENT_CENTER,-1,type.font_size)*type.pixel_size
		check(read_face(type.position,size,0.),"legible all across "+word)
	var title=refs.train.get_node("Baked_Label3D_229")
	check(read_face(title.position,title.font.get_string_size(title.text,HORIZONTAL_ALIGNMENT_CENTER,-1,title.font_size)*title.pixel_size,-7.),"lamp label")
	for lens in refs.indicators:
		var size=lens.mesh.size
		check(read_face(lens.position-Vector3.RIGHT*size.x*.5,Vector2(size.z,size.y),-7.),"whole lens "+str(lens.name))
	# The actual double is added by Subway. Sample its eye and torso envelope
	# from the approach; the existing bars and the glass stay untouched.
	for h in [1.23,1.5,1.72]:
		check(read_face(refs.silhouette.position+Vector3.UP*h,Vector2(.44,.13),-3.),"silhouette "+str(h))

func hit(from: Vector3,to: Vector3,mask: int) -> Dictionary:
	var query=PhysicsRayQueryParameters3D.create(from,to,mask)
	query.collide_with_areas=mask==13
	return refs.train.get_world_3d().direct_space_state.intersect_ray(query)

func dock(open: bool):
	for leaf in refs.leaves:
		leaf.position=leaf.get_meta("closed_position")
		if open: leaf.position.z+=leaf.get_meta("slide_sign")*.94
	refs.barrier.collision_layer=0 if open else 1
	await physics_frame
	await physics_frame
	for centre in [45.,52.,59.]:
		var valid=true
		for dz in [-.36,0.,.36]:
			for y in [.34,1.3,1.91]:
				var at=Vector3(.65,y,centre+dz)
				if hit(at,at+Vector3.RIGHT*2.45,1).is_empty()!=open: valid=false
		check(valid,"platform crossing "+str(centre)+" open="+str(open))

func test():
	var scene=load("res://scenes/metro_platform.tscn").instantiate()
	root.add_child(scene)
	refs=scene.decode(scene.registry)
	var train=refs.train
	var press=Press.new()
	press.build(refs)
	var prior=[]
	for piece in refs.indicators+refs.lights+refs.leaves+[refs.destination,refs.silhouette]:
		prior.append([piece,piece.transform])
	var collisions=scene.find_children("*","CollisionObject3D",true,false).size()
	Line.platform(scene,train)
	var trim=train.get_node("RouteDrum")
	Drum.install(train)
	check(train.get_node("RouteDrum")==trim and scene.find_children("*","CollisionObject3D",true,false).size()==collisions,"re-entry and collision inventory")
	for row in prior: check(row[0].transform==row[1],"same "+str(row[0].name))
	inspect(trim)
	inspect_facts()
	var at=trim.global_position
	train.position.z+=55.
	check(trim.global_position.distance_to(at+Vector3.BACK*55.)<.001,"moves with approaching train")
	train.position=train.get_meta("docked_position")
	await dock(false)
	await dock(true)
	for key in ["metro_destination","metro_lights","metro_window"]:
		var target=refs.targets[key].area
		var eye=Vector3(-.55,1.64,target.global_position.z)
		var aims=[target.global_position]
		if key=="metro_destination": aims.append(refs.destination.global_position)
		if key=="metro_lights":
			for lens in refs.indicators: aims.append(lens.global_position)
		for aim in aims:
			var ray=hit(eye,eye+eye.direction_to(aim)*4.6,13)
			check(ray.get("collider")==target,"live inspection area "+key+" from yellow line")
	if DisplayServer.get_name()!="headless" and not output.is_empty():
		await photos(scene)
	print("ROUTE_DRUM checks=",tests," failures=",misses," triangles=",trim.mesh.get_faces().size()/3," surfaces=",trim.mesh.get_surface_count())
	scene.free()
	quit(1 if misses else 0)

func frame(camera: Camera3D,key: String,eye: Vector3,aim: Vector3):
	camera.position=eye; camera.look_at(aim)
	await process_frame
	await RenderingServer.frame_post_draw
	var image=root.get_texture().get_image()
	check(image.save_png(output.path_join("metro-"+key+".png"))==OK,key)

func photos(scene: Node3D):
	var e=Environment.new()
	e.background_mode=Environment.BG_COLOR; e.background_color=Color("11100e")
	e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color=Color("a49a86"); e.ambient_light_energy=.115
	e.tonemap_mode=Environment.TONE_MAPPER_FILMIC; e.tonemap_exposure=1.06
	e.fog_enabled=true; e.fog_light_color=Color("39332b")
	e.fog_light_energy=.55; e.fog_density=.019
	var camera=Camera3D.new(); scene.add_child(camera)
	camera.environment=e; camera.fov=75.; camera.current=true
	for lamp in refs.lights: lamp.light_energy=.75
	await frame(camera,"return",Vector3(-.55,1.64,52),refs.destination.global_position)
	refs.destination.text="南出口"
	await frame(camera,"south",Vector3(-.55,1.64,52),refs.destination.global_position)
	await frame(camera,"window",Vector3(-.55,1.64,49),refs.targets.metro_window.area.global_position)
	await frame(camera,"doors",Vector3(-4.3,1.64,58.2),Vector3(2,1.45,50))
	await frame(camera,"white",Vector3(-.55,1.64,45),refs.indicators[1].global_position)
	var red=StandardMaterial3D.new()
	red.albedo_color=Color("ff5d42"); red.roughness=.5
	red.emission_enabled=true; red.emission=red.albedo_color; red.emission_energy_multiplier=2.
	refs.indicators[1].material_override=red
	refs.lights[1].light_color=Color("d92519"); refs.lights[1].light_energy=1.6
	await frame(camera,"red",Vector3(-.55,1.64,45),refs.indicators[1].global_position)
