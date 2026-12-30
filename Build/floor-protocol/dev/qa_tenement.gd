extends SceneTree
## All eight prefab variants on the two published plans. For live lighting
## (including night transfer), also run qa_district_light.gd.
const Roof=preload("res://scripts/campaign/tenement_roof.gd")
const STREET="res://huaiyin_v6/assets/urban/"
const SHAPES=["flat_Lshape_vertical_stripes","flat_square_brick","flat_square_concrete","flat_Lshape","flat_Lshape_brick","flat_Lshape_large_alt","flat_square_brick_alt","flat_square_concrete_alt"]
var camera=Camera3D.new()
var folder=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
var failures=0

func _initialize(): run.call_deferred()

func check(value: bool,message: String):
	if value: print("PASS ",message)
	else:
		failures+=1
		push_error(message)

func photo(label: String,at: Vector3,target: Vector3):
	camera.global_position=at
	camera.look_at(target,Vector3.UP)
	for tick in 4: await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_webp(folder.path_join(label+".webp"),false,.95)==OK,label)

func run():
	var env=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("a6bccc")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("adc6d9")
	env.ambient_light_energy=.33
	camera.environment=env
	camera.fov=62.
	root.add_child(camera)
	camera.current=true
	var sun=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-42,141,0)
	sun.light_color=Color("fff3da")
	sun.light_energy=1.55
	sun.shadow_enabled=true
	root.add_child(sun)
	var row: Array[MeshInstance3D]=[]
	var originals: Array[Material]=[]
	for i in SHAPES.size():
		var family=SHAPES[i]
		var model=load(STREET+family+"/"+family+".glb").instantiate()
		root.add_child(model)
		var facade=model.find_children("*","MeshInstance3D",true,false)[0]
		facade.global_transform=Transform3D(Basis.IDENTITY,Vector3(24*i,0,0))
		originals.append(facade.get_active_material(0))
		row.append(facade)
	var near_eye=Vector3(24,1.64,-29)
	var near_aim=Vector3(13,12,0)
	await photo("before",near_eye,near_aim)
	var roof=Roof.new()
	var start=Time.get_ticks_usec()
	for i in row.size(): roof.fit(row[i],18 if i==2 else i+8)
	print("TENEMENT_FIT_US ",Time.get_ticks_usec()-start)
	for i in row.size():
		var facade=row[i]
		var kit=facade.get_node_or_null("RainGoods")
		var s=facade.material_override
		check(s is ShaderMaterial and s.shader==Roof.WALL and s.get_shader_parameter("atlas")==originals[i].albedo_texture and facade.mesh.surface_get_material(0)==originals[i],"preserve source and doors "+SHAPES[i])
		if not kit or not s: continue
		check(s.get_shader_parameter("elbow")==SHAPES[i].begins_with("flat_Lshape"),"use own floor plan "+SHAPES[i])
		var profile=1 if "brick" in SHAPES[i] else (2 if "vertical_stripes" in SHAPES[i] else 0)
		check(s.get_shader_parameter("frontage")==profile and (profile!=1 or (s.get_shader_parameter("clay") and s.get_shader_parameter("pointing"))),"distinct finish "+SHAPES[i])
		check(s.get_shader_parameter("residents")== (Roof.Courts.BRICK if profile==1 else Roof.Courts.TILE)
			and s.get_shader_parameter("weave")==Roof.WEAVE and kit.multimesh.mesh.material.get_shader_parameter("weave")==Roof.WEAVE,
			"unit entrances, occupied glazing, appliances and washing use the same district sheets "+SHAPES[i])
		var aligned=kit.multimesh.instance_count>40
		var stacks=0
		var retracting=0
		var fixed=0
		for part in kit.multimesh.instance_count:
			var xf=kit.multimesh.get_instance_transform(part)
			var anchor=kit.multimesh.get_instance_custom_data(part)
			if is_equal_approx(xf.basis.y.y,.918) and is_equal_approx(anchor.r,.5): stacks+=1
			if absf(anchor.g-.5)+absf(anchor.b-.5)>.2:
				retracting+=1
				if anchor.a<0. or anchor.a>1.: aligned=false
			else: fixed+=1
			if xf.origin.y-xf.basis.y.y*.5<3.45: aligned=false
		check(fixed>=8 and retracting>20 and kit.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"persistent roof, retractable fittings "+SHAPES[i])
		check(stacks>=6,"continuous upper-storey loggias "+SHAPES[i])
		roof.fit(facade,18 if i==2 else i+8)
		check(aligned and kit==facade.get_node("RainGoods") and s==facade.material_override and facade.find_children("*","MultiMeshInstance3D",false,false).size()==1,"one batch above the street "+SHAPES[i])
	var service=row[2].get_node("Discharge")
	var lane=service.get_aabb()
	check(lane.position.z>=-.15 and lane.end.z<=.005 and service.get_meta("optical_only",false),"hoods and collars stay flush")
	await photo("discharge",Vector3(58.92,1.54,-4.4),Vector3(59.52,2.38,0))
	await photo("after",near_eye,near_aim)
	await photo("street",Vector3(14,1.65,-76),Vector3(14,11,0))
	await photo("sill",Vector3(23,4,-17),Vector3(18,8,-9))
	await photo("side",Vector3(104,1.6,-13),Vector3(120,11,3))
	await photo("end-wall",Vector3(34.3,1.63,-4.2),Vector3(32.54,2.43,0.))
	await photo("jamb",Vector3(21.34,1.69,6.93),Vector3(24.08,1.71,8.47))
	await photo("skyline",Vector3(41.,8.,-146.),Vector3(67.,11.,2.))
	for facade in row: facade.material_override.set_shader_parameter("wetness",1.)
	await photo("shower",Vector3(21.83,1.57,8.29),Vector3(24.01,1.88,9.67))
	for facade in row: facade.material_override.set_shader_parameter("wetness",0.)
	# Compare the same pixel in two exposures. A light painted onto
	# the original atlas instead of the replacement frame fails this.
	env.ambient_light_energy=.075
	env.background_color=Color("243040")
	sun.light_energy=.08
	var lamps=preload("res://scripts/campaign/dusk_lamps.gd").new()
	lamps.towers=row
	lamps.windows(19.,true)
	await photo("evening",near_eye,near_aim)
	lamps.windows(23.9,true)
	await photo("late",near_eye,near_aim)
	lamps.flats.set_shader_parameter("lit_fraction",1.)
	for point in [Vector3(32.5,6.38,0.),Vector3(16.5,6.38,-9.),Vector3(16.5,10.38,-9.)]:
		camera.global_position=point+Vector3(0,0,-6.5)
		camera.look_at(point)
		var values=[]
		for rate in [0.,1.]:
			lamps.flats.set_shader_parameter("lit_fraction",rate)
			await process_frame; await process_frame; await RenderingServer.frame_post_draw
			var img=root.get_texture().get_image()
			var light=[]
			for offset in [0.,1.96]:
				var pixel=camera.unproject_position(point+Vector3(offset,0.,0.))
				light.append(img.get_pixelv(Vector2i(pixel)).get_luminance())
			values.append(Vector2(light[0],light[1]))
		var change=values[1]-values[0]
		print("LAMP_DELTA ",point," ",change)
		check(absf(change.y)<.02,"render next to the pane stays dark")
		check(absf(change.x)<.02 if point.y>9. else change.x>.04,"glazing follows this plan except the story window")
	lamps.windows(10.,false)
	check(row.all(func(mesh):return mesh.material_overlay==null),"daylight removes every lit overlay")
	print("TENEMENT_RESULT failures=",failures)
	quit(0 if not failures else 1)
