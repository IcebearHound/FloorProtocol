extends SceneTree
var checks=0
var failures=[]
var scene: Node3D
var qa_dir=OS.get_environment("FLOOR_PROTOCOL_QA_DIR") if OS.has_environment("FLOOR_PROTOCOL_QA_DIR") else "res://qa"
func _initialize(): call_deferred("run")
func check(ok: bool,title: String):
	checks+=1; print("PASS " if ok else "FAIL ",title)
	if not ok: failures.append(title)
func draw():
	await process_frame
	await RenderingServer.frame_post_draw
func run():
	root.unfocusable=true
	scene=Node3D.new(); root.add_child(scene)
	var pack=load("res://assets/five-day/alarm-beacon.tscn")
	var beacon=pack.instantiate(); scene.add_child(beacon)
	var other=pack.instantiate(); scene.add_child(other); other.position.x=.32
	beacon.set_process(false); other.set_process(false)
	var bounds=AABB()
	for key in ["Base","Skirt","Lens","Crown"]:
		var node=beacon.get_node(key); var b=node.transform*node.mesh.get_aabb()
		bounds=b if bounds.size==Vector3.ZERO else bounds.merge(b)
	var grille=beacon.get_node("Cage")
	var die=grille.get_aabb()
	var radial=0.
	for i in grille.mesh.get_surface_count():
		for p in grille.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]: radial=maxf(radial,Vector2(p.x,p.z).length())
	print("CLEARANCE height_mm=",die.size.y*1000.," radius_mm=",radial*1000.)
	check(radial<=.09001,"all of the cage clears the barrel, including the corners of the slots")
	check(grille.visible and not grille.material_override and die.position.y>=-.0001 and die.end.y<=.2101 and die.size.x<.1805 and die.size.z<.1805,"passive guard stays inside the original clearances")
	check(absf(bounds.size.x-.18)<.001 and absf(bounds.size.y-.21)<.001,"real model is 18 cm wide and 21 cm high")
	check(beacon.get_node("Lens").material_override!=other.get_node("Lens").material_override,"independent beacon flash materials")
	beacon.present(false,true,.15)
	check(not beacon.visible and not beacon.powered and not beacon.is_processing(),"uninstalled alarm is hidden and consumes no frame updates")
	beacon.present(true,false,.15)
	check(beacon.visible and beacon.flash_level==0 and not beacon.light.visible,"standby is visible with no emission or red spill")
	beacon.present(true,true,.15); beacon.set_process(false)
	other.present(true,false,.15)
	check(beacon.flash_level==1 and beacon.light.visible and beacon.light.light_energy>0,"ON pulse lights lens and surrounding surfaces together")
	check(other.flash_level==0 and not other.light.visible,"service-side standby is independent from fixed alarm")
	beacon.present(true,true,.5); beacon.set_process(false)
	check(beacon.flash_level==0 and not beacon.light.visible,"active alarm has a true dark interval")
	beacon.present(true,true,1.0); beacon.set_process(false)
	check(beacon.flash_level==1,"pulse repeats every 0.85 seconds")
	beacon.present(true,false,1.0)
	check(beacon.flash_level==0 and not beacon.light.visible and not beacon.is_processing(),"stop immediately extinguishes flash and stops processing")
	check(not beacon.light.shadow_enabled and beacon.light.omni_range<1.5,"short-range unshadowed light respects rendering budget")
	if DisplayServer.get_name()!="headless":
		var env=WorldEnvironment.new(); env.environment=Environment.new()
		env.environment.background_mode=Environment.BG_COLOR; env.environment.background_color=Color(.035,.045,.06)
		env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color=Color(.75,.8,1); env.environment.ambient_light_energy=.5
		scene.add_child(env)
		var sun=DirectionalLight3D.new(); scene.add_child(sun); sun.rotation_degrees=Vector3(-40,-30,0); sun.light_energy=1.5
		var floor_mesh=MeshInstance3D.new(); floor_mesh.mesh=BoxMesh.new(); floor_mesh.mesh.size=Vector3(2,.02,2); floor_mesh.position=Vector3(.16,-.022,0)
		var material=StandardMaterial3D.new(); material.albedo_color=Color(.22,.25,.3); floor_mesh.material_override=material; scene.add_child(floor_mesh)
		var camera=Camera3D.new(); scene.add_child(camera); camera.position=Vector3(.47,.32,.76); camera.look_at(Vector3(.16,.07,0)); camera.current=true; camera.fov=37
		beacon.present(true,true,.15); beacon.set_process(false)
		await draw(); await draw()
		root.get_texture().get_image().save_png(qa_dir+"/alarm-beacon-"+RenderingServer.get_current_rendering_method()+".png")
	var result={"checks":checks,"failures":failures,"diameter_m":bounds.size.x,"height_m":bounds.size.y,"period_seconds":.85,"renderer":RenderingServer.get_current_rendering_method()}
	FileAccess.open(qa_dir+"/alarm-beacon-"+RenderingServer.get_current_rendering_method()+".json",FileAccess.WRITE).store_string(JSON.stringify(result,"\t"))
	print("ALARM_BEACON_QA ",checks," checks ",failures.size()," failures")
	scene.queue_free(); await process_frame; quit(0 if failures.is_empty() else 1)
