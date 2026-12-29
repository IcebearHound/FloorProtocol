extends SceneTree
## A second viewport configures its own atlas, not the scene pipelines
## already in use by every other camera. Exercise the real Forward+ path.
const Quality=preload("res://scripts/render_quality.gd")
var failures=0
var checks=0

func _initialize(): call_deferred("run")

func check(ok: bool,what: String):
	checks+=1
	if not ok:
		failures+=1
		print("FAIL ",what)

func draws() -> int:
	for i in 3: await RenderingServer.frame_post_draw
	return int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SPECIALIZATION))

func run():
	check(RenderingServer.get_current_rendering_method()=="forward_plus","requires Forward+")
	var world=Node3D.new(); root.add_child(world)
	var camera=Camera3D.new(); world.add_child(camera)
	camera.position.z=3.; camera.current=true
	camera.set_orthogonal(3.,.05,8.)
	var panel=MeshInstance3D.new(); panel.mesh=BoxMesh.new()
	panel.mesh.size=Vector3(6.,4.,.1)
	world.add_child(panel)
	# A skewed shadow gives both kernels an edge to sample. Keep the
	# blocker itself out of the image and exaggerate the penumbra.
	var blocker=MeshInstance3D.new(); blocker.mesh=BoxMesh.new()
	blocker.position.z=1.; blocker.rotation.z=.25
	blocker.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	world.add_child(blocker)
	var sun=DirectionalLight3D.new(); sun.shadow_enabled=true; sun.shadow_blur=5.
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance=6.
	world.add_child(sun)
	Quality.viewport(root,1)
	var baseline=await draws()
	check(baseline>0,"scene used a specialized pipeline")
	var staging=SubViewport.new()
	staging.render_target_update_mode=SubViewport.UPDATE_DISABLED
	world.add_child(staging)
	Quality.viewport(staging,1,{"atlas":0})
	var shared=await draws()
	check(staging.positional_shadow_atlas_size==1024 and root.positional_shadow_atlas_size==2048,"atlases remain per viewport")
	check(shared==baseline,"staging does not invalidate the active view")
	Quality.viewport(root,1,{"softness":0})
	var hard=await draws()
	check(hard>shared,"real filter change takes effect")
	Quality.viewport(root,1,{"softness":0,"aa":0})
	var same=await draws()
	check(same==hard and root.screen_space_aa==Viewport.SCREEN_SPACE_AA_DISABLED,"edge filtering preserves the current shadows")
	Quality.viewport(root,1)
	var restored=await draws()
	check(restored==same and Quality.forward_shadow_filter==RenderingServer.SHADOW_QUALITY_SOFT_LOW,"returning to soft shadows reuses the original pipelines")
	Quality.viewport(root,2)
	var fine=await draws()
	check(fine>restored and Quality.forward_shadow_filter==RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM,"fine preset has its own shadow samples")
	Quality.viewport(root,1)
	check(await draws()==fine and Quality.forward_shadow_filter==RenderingServer.SHADOW_QUALITY_SOFT_LOW,"balanced preset remains resident")
	# Hold atlas size, resolution and AA constant: a mere change in
	# pipeline counters doesn't prove that a new filter reached the GPU.
	var images=[]
	for softness in [1,2,1,2]:
		Quality.viewport(root,1,{"softness":softness,"aa":0,"atlas":0})
		await draws()
		images.append(root.get_texture().get_image())
	var distinct=images[0].compute_image_metrics(images[1],true).mean
	var repeated=maxf(images[0].compute_image_metrics(images[2],true).mean,images[1].compute_image_metrics(images[3],true).mean)
	check(distinct>.05,"low and medium produce different shadow edges")
	check(repeated<distinct*.1,"each filter restores its own image on a return visit")
	world.free()
	await process_frame
	print("SHADOW_REUSE ",checks," checks ",failures," failures; specializations=",[baseline,shared,hard,same,restored,fine])
	quit(1 if failures else 0)
