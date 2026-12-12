extends "res://scripts/campaign/loading_screen.gd"
## Isolation only: investigate native material_set_shader crash during worker loading.
## The ordinary game loader and its asynchronous UI remain unchanged.
func read_resources(paths: Array,ticket: int) -> bool:
	for i in paths.size():
		if ticket!=generation: return false
		var asset=paths[i]
		if resources.has(asset): continue
		caption.text="诊断读取 · "+resource_label(asset)
		await get_tree().process_frame
		if ticket!=generation: return false
		var trace=preload("res://scripts/campaign/loading_trace.gd").new("main_thread_load "+asset)
		resources[asset]=ResourceLoader.load(asset)
		trace.mark("load")
		if resources[asset]==null:
			push_error("Diagnostic main-thread resource failed: "+asset); finish(false); return false
		progress.value=maxf(progress.value,(i+1.0)/paths.size()*60.0)
	return ticket==generation
