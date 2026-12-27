extends SceneTree
## One shared material must follow the live light lists of each draw, even
## when a type goes from one to zero. Cover ordinary and instanced surfaces,
## both shadow sampler types, and selective occlusion with both lights on.
var failures=0
var checks=0
var lamps=[]
var blockers=[]
var tests=[]

func _initialize(): call_deferred("run")

func tile(world,mesh,point,instanced):
	var panel
	if instanced:
		panel=MultiMeshInstance3D.new()
		var batch=MultiMesh.new()
		batch.transform_format=MultiMesh.TRANSFORM_3D
		batch.mesh=mesh
		batch.instance_count=1
		batch.set_instance_transform(0,Transform3D.IDENTITY)
		panel.multimesh=batch
	else:
		panel=MeshInstance3D.new()
		panel.mesh=mesh
	world.add_child(panel)
	panel.position=point
	var bulb=OmniLight3D.new(); var spot=SpotLight3D.new()
	bulb.light_color=Color.RED; spot.light_color=Color.BLUE
	bulb.omni_range=1.6; spot.spot_range=1.6
	for light in [bulb,spot]:
		world.add_child(light)
		light.position=point+Vector3.BACK
	lamps.append([bulb,spot])
	tests.append(point)

func run():
	var world=Node3D.new(); root.add_child(world)
	var camera=Camera3D.new(); world.add_child(camera)
	camera.position.z=4.; camera.current=true
	camera.keep_aspect=Camera3D.KEEP_WIDTH
	camera.set_orthogonal(12.,.05,8.)
	var env=Environment.new(); camera.environment=env
	env.ambient_light_source=Environment.AMBIENT_SOURCE_DISABLED
	env.reflected_light_source=Environment.REFLECTION_SOURCE_DISABLED
	var tile_mesh=BoxMesh.new(); tile_mesh.size=Vector3(1.,1.,.1)
	var material=ShaderMaterial.new(); tile_mesh.material=material
	material.shader=Shader.new()
	material.shader.code="shader_type spatial; void fragment(){ ALBEDO=vec3(1.0); ROUGHNESS=1.0; } void light(){ DIFFUSE_LIGHT+=LIGHT_COLOR*ATTENUATION*0.5; }"
	for row in 2:
		for i in 4: tile(world,tile_mesh,Vector3(3.*i-4.5,row*2.4-1.2,0),row==1)
	await sample_masks(camera,"direct")
	var blocker_mesh=BoxMesh.new(); blocker_mesh.size=Vector3(.2,.45,.055)
	for i in lamps.size():
		var pair=[]
		for j in 2:
			var light=lamps[i][j]
			var offset=Vector3(-.45 if j==0 else .45,0,1.)
			light.position=tests[i]+offset
			light.look_at(tests[i])
			light.light_energy=2.
			light.shadow_enabled=true
			# Each blocker crosses just one ray to the front of the tile.
			var blocker=MeshInstance3D.new()
			blocker.mesh=blocker_mesh
			blocker.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			blocker.visible=false
			world.add_child(blocker)
			blocker.position=tests[i]+Vector3(offset.x*.5,0,.525)
			pair.append(blocker)
		blockers.append(pair)
	# Keep a green shadow-casting sun in the scene. With the tile layer
	# excluded, it must not suppress a base draw or add any green light.
	var sun=DirectionalLight3D.new()
	sun.light_color=Color.GREEN
	sun.light_cull_mask=2
	sun.shadow_enabled=true
	world.add_child(sun)
	root.transparent_bg=true
	await sample_masks(camera,"transparent")
	root.transparent=false
	root.transparent_bg=false
	await sample_masks(camera,"opaque")
	sun.light_cull_mask=1
	await sample_masks(camera,"sunlit")
	sun.light_cull_mask=2
	await sample_masks(camera,"occluded")
	world.free()
	await process_frame
	print("LOCAL_LIGHT_SETS ",checks," checks ",failures," failures")
	quit(1 if failures else 0)

func sample_masks(camera,phase):
	for shift in [0,1,3,2,0]:
		for i in lamps.size():
			var mask=(i+shift)%4
			for j in 2:
				var lit=bool(mask&(1<<j))
				lamps[i][j].visible=phase=="occluded" or lit
				if phase=="occluded": blockers[i][j].visible=not lit
		for frame in 3: await RenderingServer.frame_post_draw
		if shift==1:
			print("LOCAL_LIGHT_DRAWS ",phase," ",root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME))
		var image=root.get_texture().get_image()
		for i in tests.size():
			var mask=(i+shift)%4
			var pixel=Vector2i(camera.unproject_position(tests[i]))
			var color=image.get_pixelv(pixel)
			var red_ok=color.r>.15 if mask&1 else color.r<.04
			var blue_ok=color.b>.15 if mask&2 else color.b<.04
			var green_ok=color.g>.15 if phase=="sunlit" else color.g<.04
			checks+=1
			if not red_ok or not blue_ok or not green_ok:
				failures+=1
				print("FAIL light mask ",mask," phase ",phase," cell ",i," got ",color)
