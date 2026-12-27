extends SceneTree
## Stock bench, plaque and three removable modules in the service-well frame.
const Gauge=preload("res://scripts/campaign/bypass_badge.gd")
const Bank=preload("res://scripts/campaign/return_bank.gd")
const Work=preload("res://scripts/campaign/five_day_well_repair.gd")
const Enclosure=preload("res://assets/five-day/authored/maintenance_plate.tscn")
const Module=preload("res://assets/five-day/authored/bypass_module.tscn")
var checks=0
var failed=0
var focus: Gauge
var rig=Node3D.new()

func _initialize(): call_deferred("run")

func check(ok: bool,label: String):
	checks+=1
	if not ok:
		print("MISS ",label)
		failed+=1

func area(label: Label3D) -> Rect2:
	var span=label.font.get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,label.font_size)*label.pixel_size
	# Full font metrics include the ascender and descender beyond the
	# printed capitals. Width and the optical axis matter for this fit.
	return Rect2(Vector2(label.position.x,label.position.y)-span*.5,span)

func pieces():
	var plaque=Enclosure.instantiate()
	rig.add_child(plaque)
	plaque.scale=Vector3.ONE*1.5
	plaque.rotation.y=PI
	plaque.position=Vector3(-.52,1.3875,-.22)
	focus=Gauge.new()
	focus.fit(plaque)
	check(focus.global_position.distance_to(Vector3(-.52,1.5,-.22))<.01,"lettering at the optical target")
	var face=plaque.get_node("Plate")
	check(face.mesh is QuadMesh and face.material_override.albedo_texture==Gauge.Paper,"enamel on the real plate")
	var z=-face.global_position.z
	check(z>.2275 and z<.229 and -focus.global_position.z>z and -focus.global_position.z<z+.002,"rack, enamel and transfer in depth order")
	for n in range(21,90):
		var mark="M-"+str(n)
		var slot=Work.expected({"five_day":{"codes":{"section":mark}}})
		focus.stamp(mark,slot)
		check(focus.section.text==mark and focus.bypass.text=="BP-"+str(slot) and slot==n%3+1,"service record "+mark)
		check(focus.strokes.mesh.get_faces().size()==36*slot,"same tally "+str(n))
		var title=area(focus.get_node("SectionName"))
		var code=area(focus.section)
		var bp=area(focus.bypass)
		var ticks=focus.strokes.mesh.get_aabb()
		check(title.position.x>-.103 and title.end.x<code.position.x-.003 and code.end.x<.099,"upper line "+str(n))
		check(area(focus.get_node("BypassName")).end.x<bp.position.x-.003 and bp.end.x<ticks.position.x-.001 and ticks.end.x<.104,"lower line "+str(n))
		var mesh=focus.strokes.mesh
		focus.stamp(mark,slot)
		check(mesh==focus.strokes.mesh,"no frame bake "+str(n))
	print("BADGE section=",area(focus.section)," slot=",area(focus.bypass)," ticks=",focus.strokes.mesh.get_aabb())

func cabinet():
	var die=Bank.new()
	die.station()
	var bank=die.attach(rig,"ReturnCabinet")
	var marks=[0,0,0]
	var anchors=[Work.tray_offset(0),Work.tray_offset(1),Work.tray_offset(2)]
	for surface in bank.mesh.get_surface_count():
		var points=bank.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
		for v in points:
			if absf(v.z+.327)>.0015 or absf(v.y-1.266)>.012: continue
			for i in 3:
				if absf(v.x-anchors[i].x)<.07: marks[i]+=1
	for i in 3:
		check(marks[i]==24*(i+1),"the turned shelf matches module "+str(i+1))
		var part=Module.instantiate()
		rig.add_child(part)
		part.position=anchors[i]
		part.rotation.y=PI
		part.get_node("ModuleID").text="BP-"+str(i+1)+"\n24V"
		Work.BPFace.install(part)
		check(part.get_node("ModuleID").text=="BP-"+str(i+1),"matching removable part")
	print("BADGE rack vertices=",marks)

func photo():
	var path=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if path.is_empty() or DisplayServer.get_name()=="headless": return
	var camera=Camera3D.new()
	rig.add_child(camera)
	camera.current=true
	camera.fov=71
	var lamp=OmniLight3D.new()
	rig.add_child(lamp)
	lamp.position=Vector3(.08,1.79,-.81)
	lamp.light_color=Color("ffe3ba"); lamp.light_energy=.96; lamp.omni_range=2.
	var env=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("14181b")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("e0eeff"); env.ambient_light_energy=.18
	camera.environment=env
	for i in 3:
		focus.stamp("M-"+str(51+i),i+1)
		camera.position=focus.global_position+Vector3(.18,.14,-.42) if i!=1 else Vector3(-.34,1.62,-.92)
		camera.look_at(focus.global_position-Vector3.UP*(.075 if i!=1 else .16))
		for pass_id in 5: await process_frame
		await RenderingServer.frame_post_draw
		var photo=root.get_texture().get_image()
		check(photo.save_webp(path.path_join("enamel-"+str(i+1)+".webp"),false,.95)==OK,"write badge")

func run():
	root.add_child(rig)
	pieces()
	cabinet()
	await photo()
	rig.free()
	print("BYPASS_BADGE ",checks," checks ",failed," failures")
	quit(mini(failed,1))
