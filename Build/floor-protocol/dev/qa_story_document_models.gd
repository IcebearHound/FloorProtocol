extends SceneTree
const Docs=preload("res://scripts/story_document_model.gd")
const Factory=preload("res://scripts/held_prop_factory.gd")
const SAVE="E:/GameDevelop/Tools/game/diagnostics/continuous-20261025/dawn-station-r1/report-save.json"
class Preparation extends Node:
	var generation=1
var checks=[]
var failures=[]
func _initialize(): call_deferred("run")
func check(ok: bool,text: String):
	checks.append({"pass":ok,"detail":text})
	if not ok: failures.append(text); push_error(text)
func warm_papers():
	var preparation=Preparation.new(); root.add_child(preparation)
	await Docs.prepare(preparation,1)
	check(Docs.textures is Dictionary and Docs.textures.size()==4 and Docs.textures.values().all(func(page): return page is Texture2D) and Docs.Medical.diagram_texture!=null,"production loading preparation resolves all printed textures before input")
	preparation.free()

# The first launch must work before the player has any story save.
# Exercise both call sites, including the actual held card's lazy rig.
func warmup_only():
	var sound=load("res://scripts/sound.gd")
	check(sound is Script and sound.can_instantiate(),"sound and the held-prop graph compile together")
	await warm_papers()
	var library=preload("res://scripts/asset_library.gd").new()
	var card=Factory.carried("medical_card",library)
	root.add_child(card)
	var writing=card.get_node_or_null("BedsideWriting")
	check(is_instance_valid(writing),"the held medical card includes its writer")
	if is_instance_valid(writing):
		writing.mount(2)
		check(writing.pen==writing.get_node_or_null("WritingPen") and is_instance_valid(writing.pen) and writing.pen.layers==2,"the named pen follows the first-person paper layer")
		writing.prepare({"time":425,"part":"前臂","used":["敷料"]})
		writing.draw_to(.35)
		check(writing.ink.get_surface_count()>0 and writing.nib.is_finite(),"the pen traces the recorded time")
	var demo=preload("res://scripts/campaign/intake_pen.gd").attach(card)
	check(is_instance_valid(demo) and card.get_node_or_null("IntakePen")==demo,"clinic demo keeps the single-argument mount")
	card.free()
	library.cache.clear(); library.material_cache.clear(); library.manifest_cache.clear()
	print("STORY_DOCUMENT_WARMUP ",checks.size()," checks ",failures.size()," failures")
	quit(0 if failures.is_empty() else 1)

func run():
	if "--warmup-only" in OS.get_cmdline_user_args():
		await warmup_only()
		return
	var output=OS.get_environment("FLOOR_STORY_DOCUMENT_RESULT")
	if output.is_empty() or FileAccess.file_exists(output): push_error("Choose fresh document evidence"); quit(2); return
	var source=OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_FILE")
	if source.is_empty(): source=SAVE
	if not FileAccess.file_exists(source): push_error("Provide a solo E-02 save in FLOOR_PROTOCOL_CONTINUOUS_FILE"); quit(2); return
	var view=JSON.parse_string(FileAccess.get_file_as_string(source)); var original=JSON.stringify(view)
	var library=preload("res://scripts/asset_library.gd").new()
	await warm_papers()
	root.size=Vector2i(1440,900); root.unfocusable=true
	var camera=Camera3D.new(); root.add_child(camera); camera.fov=58; camera.near=.02; camera.far=3; camera.position.y=-.028; camera.current=true
	var environment=Environment.new(); environment.background_mode=Environment.BG_COLOR; environment.background_color=Color("35413b"); environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; environment.ambient_light_color=Color.WHITE; environment.ambient_light_energy=.7; camera.environment=environment
	var light=DirectionalLight3D.new(); root.add_child(light); light.rotation_degrees=Vector3(-35,-25,0); light.light_energy=1.2
	var warm_creation=[]
	for key in Docs.TYPES:
		var started=Time.get_ticks_usec(); var model=Factory.create(key,library); root.add_child(model); Docs.update(model,view)
		warm_creation.append({"item":key,"cpu_creation_ms":(Time.get_ticks_usec()-started)/1000.0})
		model.transform=Docs.first_person_pose()
		check(str(model.get_meta("asset_source",""))=="res://assets/library/office/paper_single_sheet.glb","indexed existing paper source retained: "+key)
		var original_meshes=0
		for mesh in model.find_children("*","MeshInstance3D",true,false):
			if mesh.mesh is ArrayMesh: original_meshes+=1
			check(not mesh.mesh is BoxMesh,"no crude box substitutes for the paper: "+key+"/"+str(mesh.name))
		check(original_meshes>0,"real imported sheet triangles present: "+key)
		var local=library.bounds(model); var inside=true
		for index in 8:
			var corner=local.position+local.size*Vector3(index&1,(index>>1)&1,(index>>2)&1)
			var screen=camera.unproject_position(corner)
			inside=inside and screen.x>=8 and screen.x<=1432 and screen.y>=8 and screen.y<=892
		check(inside,"entire first-person document footprint fits the production lens: "+key)
		check(model.global_basis.z.normalized().dot((camera.global_position-model.global_position).normalized())>.8,"printed face points toward reader: "+key)
		if key in ["medical_card","medical_record"]:
			var provider=model.get_meta("medical_document_provider")
			var record=view.five_day.world.medical_care.record
			check(provider.record==record and provider.record_label.text.contains(str(record.part)),"actual saved injury record printed without fictional data: "+key)
		if key=="plate_rubbing": check(model.get_node("SectionIdentifier").text.begins_with(str(view.five_day.codes.section)),"actual saved section code used on rubbing")
		for frame in 3: await process_frame
		if DisplayServer.get_name()!="headless":
			RenderingServer.force_draw(false)
			root.get_texture().get_image().save_png(output.get_basename()+"-"+key+".png")
		model.free()
	check(JSON.stringify(view)==original,"all presentation updates leave actual save data untouched")
	library.cache.clear(); library.material_cache.clear(); library.manifest_cache.clear()
	FileAccess.open(output,FileAccess.WRITE).store_string(JSON.stringify({"checks":checks.size(),"failures":failures,"results":checks,"warm_creation":warm_creation,"saveSha256":FileAccess.get_sha256(SAVE),"renderer":RenderingServer.get_current_rendering_method(),"scope":"Real factory meshes after production document loading preparation, original saved record/section, production document transform and exact viewmodel lens. Staged native render, not actual inventory ownership, remote hand grip or a foreground FPS/input latency claim."},"\t"))
	print("STORY_DOCUMENT_MODELS ",checks.size()," checks ",failures.size()," failures"); quit(0 if failures.is_empty() else 1)
