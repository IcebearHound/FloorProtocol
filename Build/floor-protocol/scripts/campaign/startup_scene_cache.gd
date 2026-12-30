extends RefCounted
## Derived static scenes and immutable motion libraries. The sidecar is checked
## before requesting the large GPU resources; stale data never enters the tree.
const VERSION=2
# These controllers run after static_scene_prepared. They cannot change the
# shell, paged geometry, immutable motion libraries or cast profile recipes.
# Keep all assets/scenes and every other script in the dependency inventory.
const RUNTIME_ONLY=["chapter_director.gd","five_day_interaction.gd","five_day_phone.gd","five_day_recovery.gd","five_day_rules.gd","five_day_workflow.gd","handbook.gd","task_focus.gd","item_introduction.gd"]
# Player gear and printed story items are instantiated after the static capture
# signal. Changes here cannot alter paged streets/buildings or motion recipes.
const RUNTIME_PRESENTATION=["res://scripts/actor_equipment.gd","res://scripts/view_arms.gd","res://scripts/held_prop_factory.gd","res://scripts/story_document_model.gd"]
static func normalized_inputs(inputs: Dictionary,static_only: bool=false) -> Dictionary:
	var result={}
	for key in inputs:
		if static_only and key in RUNTIME_PRESENTATION: continue
		if static_only and key.begins_with("res://scripts/campaign/") and key.get_file() in RUNTIME_ONLY: continue
		var row=inputs[key]
		if not row is Array or row.size()!=2: return {}
		result[key]=[int(row[0]),row[1] if row[1] is String else int(row[1])]
	return result
static func static_fingerprint(inputs: Dictionary) -> String:
	return JSON.stringify(normalized_inputs(inputs,true),"",true).sha256_text()
static func origin_signature() -> String:
	# The chapter director supplies ORIGIN before the static capture; keep that
	# dependency even though its live campaign controller is excluded above.
	var expression=RegEx.new()
	expression.compile("(?m)^const\\s+ORIGIN\\s*=\\s*(Vector3\\([^\\n]*\\))\\s*(?:#.*)?$")
	var found=expression.search(FileAccess.get_file_as_string("res://scripts/campaign/chapter_director.gd"))
	return found.get_string(1).replace(" ","").replace("\t","") if found else ""
static var recording=false
static var checked=false
static var valid=false
static var task=-1
static var result={}
static var skip_thermal=false
static func path() -> String:
	return "res://assets/prepared/startup_"+RenderingServer.get_current_rendering_method()+".res"
static func manifest_path() -> String: return path()+".json"
static func validate(cache_path: String,result: Dictionary):
	var manifest=cache_path+".json"
	var has_pages=FileAccess.file_exists(manifest) and FileAccess.file_exists(cache_path)
	# A fresh source checkout may have none of the three derived products.
	# Don't walk the entire asset library just to discover that. A partial
	# bake still needs the same input check before loading world or heat.
	if OS.has_feature("editor"):
		var offline=preload("res://scripts/campaign/offline_preparation.gd")
		var thermal=preload("res://scripts/campaign/thermal_preparation.gd")
		if has_pages or FileAccess.file_exists(offline.path()) or FileAccess.file_exists(thermal.path()):
			result.inputs=offline.inventory("res://",{})
	if not has_pages: result.valid=false; return
	var data=JSON.parse_string(FileAccess.get_file_as_string(manifest))
	result.valid=data is Dictionary and int(data.get("version",0))==VERSION
	if result.valid:
		# Reuse the bake's own input revision (including material/shader
		# dependencies), not a per-process resource ID or a save timestamp.
		var revision=data.get("fingerprint","")
		if revision is String: result.view_revision=revision
	if result.valid and OS.has_feature("editor"):
		# JSON parses numbers as floats; comparing parsed inventory arrays with
		# integer timestamps always fails. Hash the canonical source inventory.
		var expected=normalized_inputs(data.get("inputs",{}))
		var origin=origin_signature()
		var verified=not expected.is_empty() and data.get("fingerprint","")==JSON.stringify(expected,"",true).sha256_text()
		result.valid=verified and not origin.is_empty() and data.get("static_origin","")==origin
		if result.valid:
			var inventory=preload("res://scripts/campaign/offline_preparation.gd")
			result.valid=inventory.inputs_match(normalized_inputs(expected,true),normalized_inputs(result.inputs,true))
		var thermal_path=preload("res://scripts/campaign/thermal_preparation.gd").path()
		# The thermal baker requires these exact street pages. A staged
		# build writes the thermal file AFTER this manifest, so its mtime
		# alone cannot tell us when a source edit invalidated both.
		var rejected=data.get("thermal_valid",true)==false and int(data.get("thermal_modified",-1))==FileAccess.get_modified_time(thermal_path)
		result.skip_thermal=verified and (not result.valid or rejected)
static func begin_check():
	if not recording and not checked and task<0:
		task=WorkerThreadPool.add_task(validate.bind(path(),result),false,"Validate startup scene inputs")
static func check(loading,ticket: int) -> bool:
	if recording: return false
	if not checked:
		begin_check()
		while not checked and not WorkerThreadPool.is_task_completed(task): await loading.get_tree().process_frame
		if not checked:
			WorkerThreadPool.wait_for_task_completion(task)
			task=-1; valid=result.get("valid",false); checked=true
			skip_thermal=result.get("skip_thermal",false)
			preload("res://scripts/campaign/offline_preparation.gd").validated_inputs=result.get("inputs",{})
			if skip_thermal:
				# Match the normal failed-validation state, including future phone
				# opens, so they cannot synchronously retry the known-stale file.
				var thermal=preload("res://scripts/campaign/thermal_preparation.gd")
				thermal.checked=true; thermal.data=null
	return valid and ticket==loading.generation
