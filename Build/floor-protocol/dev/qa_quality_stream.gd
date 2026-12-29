extends SceneTree
## Exercise traversal and resource lifetime without requiring a display or a save.
const Jobs=preload("res://scripts/render_quality_deferred.gd")
const Quality=preload("res://scripts/render_quality.gd")
const MIPS=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
const ANISO=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
var checks=0
var failures=0
var batches=0

func _initialize():
	call_deferred("run")

func check(ok: bool,label: String):
	checks+=1
	if ok: return
	failures+=1
	push_error(label)

func pass_finished(owner: Node,tier: int,edits: Dictionary={}):
	batches=0
	var task=Jobs.scene_deferred(owner,tier,2500,edits)
	task.material_batch.connect(func(): batches+=1)
	if not task.done: await task.finished
	check(task.report.status=="completed" and task.report.retained_nodes==0 and task.report.retained_materials==0,"release all work at completion")
	return task.report

func run():
	var street=Node3D.new()
	street.hide()
	root.add_child(street)
	var first=MeshInstance3D.new()
	first.mesh=BoxMesh.new()
	first.material_override=StandardMaterial3D.new()
	var original=weakref(first.material_override)
	street.add_child(first)
	var interior=Node3D.new()
	street.add_child(interior,false,Node.INTERNAL_MODE_BACK)
	var shared=StandardMaterial3D.new()
	var pixel=StandardMaterial3D.new()
	pixel.texture_filter=BaseMaterial3D.TEXTURE_FILTER_NEAREST
	shared.next_pass=pixel
	for i in 128:
		var mesh=MeshInstance3D.new()
		mesh.mesh=first.mesh
		mesh.material_override=shared
		interior.add_child(mesh)
	var sensor=SubViewport.new()
	sensor.render_target_update_mode=SubViewport.UPDATE_DISABLED
	street.add_child(sensor)
	var camera=Camera3D.new()
	camera.environment=Environment.new()
	sensor.add_child(camera)
	var heat=MeshInstance3D.new()
	heat.set_meta(Quality.THERMAL_PROXIES,true)
	heat.material_override=StandardMaterial3D.new()
	heat.mesh=first.mesh
	sensor.add_child(heat)

	var slow=Jobs.scene_deferred(street,1,1)
	while not slow.done and not slow.report.get("work_started",false): await process_frame
	check(not slow.done and first.material_override.texture_filter==ANISO,"apply first mesh before collecting the rest of the tree")
	first.material_override=StandardMaterial3D.new()
	check(original.get_ref()==null,"replacing a material does not pin the previous one to an unfinished ticket")
	var report=await pass_finished(street,2)
	check(slow.done and slow.report.status=="superseded" and slow.report.retained_nodes==0 and slow.report.retained_materials==0,"repeated click retires the previous pass")
	check(report.materials==3 and report.materials_changed>=1 and batches>0 and first.material_override.texture_filter==ANISO and shared.texture_filter==ANISO,"observe replacement, internal children and shared next passes")
	check(pixel.texture_filter==BaseMaterial3D.TEXTURE_FILTER_NEAREST,"preserve pixel art")
	check(report.thermal_branches==1 and report.environments==1 and heat.material_override.texture_filter==MIPS,"visit sensor environment but not thermal proxy")
	report=await pass_finished(street,1)
	check(report.materials_changed==0 and batches==0,"unchanged material sampling does not request any surface draws")
	report=await pass_finished(street,2,{"filter":0})
	check(report.materials_changed==2 and first.material_override.texture_filter==MIPS and shared.texture_filter==MIPS,"restore original filters for a custom preset")
	var cancelled=Jobs.scene_deferred(street,1,1)
	cancelled.cancel()
	check(cancelled.report.status=="cancelled" and not street.has_meta(Jobs.JOB_META),"explicit cancellation releases owner")
	# Rebuilding a menu can remove an earlier sibling while a later one
	# still needs its own material. Use distinct materials so a skipped
	# mesh cannot inherit the right setting from a neighbour.
	var aisle=Node3D.new(); street.add_child(aisle)
	for i in 32:
		var panel=MeshInstance3D.new(); panel.mesh=first.mesh
		panel.material_override=StandardMaterial3D.new()
		aisle.add_child(panel)
	var moving=Jobs.scene_deferred(aisle,2,1)
	while not moving.done and not moving.report.get("work_started",false): await process_frame
	check(not moving.done and aisle.get_child(0).material_override.texture_filter==ANISO,"pause inside a live row")
	aisle.get_child(0).free()
	if not moving.done: await moving.finished
	check(moving.report.materials_changed==32 and moving.report.retained_nodes==0,"a retiring sibling cannot skip the next mesh")
	await process_frame # The final ticket emits from inside its worker.
	street.free()
	print("QUALITY_STREAM checks=",checks," failures=",failures)
	quit(1 if failures else 0)
