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
	var panel=MeshInstance3D.new(); panel.mesh=BoxMesh.new()
	world.add_child(panel)
	var sun=DirectionalLight3D.new(); sun.shadow_enabled=true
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
	check(restored>same,"returning to soft shadows takes effect")
	world.free()
	await process_frame
	print("SHADOW_REUSE ",checks," checks ",failures," failures; specializations=",[baseline,shared,hard,same,restored])
	quit(1 if failures else 0)
