extends Node
## Cooperative runtime quality changes; the synchronous implementation stays authoritative.
## A fresh traversal on every request observes subsequent mesh/material replacements.
const Quality = preload("res://scripts/render_quality.gd")
const JOB_META = &"quality_job"
const GENERATION_META = &"quality_generation"

class Ticket extends RefCounted:
	signal finished
	signal material_batch

	var done := false
	var report: Dictionary = {}
	var worker: WeakRef

	func cancel():
		var node = worker.get_ref() if worker != null else null
		if is_instance_valid(node): node.finish("cancelled")

var owner_ref: WeakRef
var ticket: Ticket
var generation := 0
var level := 0
var edits: Dictionary
var budget_usec := 2500
var started_usec := 0
var phase := 0
var cursor := 0
var nodes: Array = []
var queues: Array = [[],[],[]]
var walk_nodes: Array[Node] = []
var walk_indices: Array[int] = []
var discovered := 0
var seen: Dictionary = {}
var preparation_usec := 0
var work_usec := 0
var visited := 0
var collection_rows: Array = []
var slices: Array = []

static func scene_deferred(owner: Node, quality_level: int, slice_budget_usec: int = 2500, detail: Dictionary = {}) -> Ticket:
	var requested_at := Time.get_ticks_usec()
	var receipt := Ticket.new()
	if not is_instance_valid(owner) or not owner.is_inside_tree() or owner.is_queued_for_deletion():
		receipt.done = true
		receipt.report = {"status":"invalid_owner", "call_usec":Time.get_ticks_usec()-requested_at}
		return receipt
	var previous: WeakRef = owner.get_meta(JOB_META) if owner.has_meta(JOB_META) else null
	var old = previous.get_ref() if previous != null else null
	if is_instance_valid(old): old.finish("superseded")
	var job = load("res://scripts/render_quality_deferred.gd").new()
	job.owner_ref = weakref(owner)
	job.ticket = receipt
	job.level = clampi(quality_level, 0, 2)
	job.edits = detail.duplicate()
	job.budget_usec = maxi(1, slice_budget_usec)
	job.started_usec = requested_at
	job.generation = int(owner.get_meta(GENERATION_META, 0)) + 1
	job.name = "RenderQualityUpdate" + str(job.generation)
	job.walk_nodes.append(owner)
	job.walk_indices.append(0)
	owner.set_meta(GENERATION_META, job.generation)
	owner.set_meta(JOB_META, weakref(job))
	receipt.worker = weakref(job)
	job.process_mode = Node.PROCESS_MODE_ALWAYS
	owner.add_child(job)
	receipt.report = {"quality":job.level,"budget_usec":job.budget_usec,"generation":job.generation,"call_usec":Time.get_ticks_usec()-requested_at}
	return receipt

func _process(_delta: float):
	var owner = owner_ref.get_ref()
	if not is_instance_valid(owner) or not owner.is_inside_tree() or owner.is_queued_for_deletion():
		finish("owner_exit")
		return
	if int(owner.get_meta(GENERATION_META, 0)) != generation:
		finish("superseded")
		return
	var slice_start := Time.get_ticks_usec()
	var previous_materials := seen.size()
	ticket.report["work_started"] = true
	var slice_visited := 0
	while phase < 4:
		if phase == 0:
			var before := Time.get_ticks_usec()
			var found := next_walk_node(owner)
			if found == null:
				collection_rows.append({"type":"incremental_tree_walk","nodes":discovered,"usec":preparation_usec,"world_environments":queues[0].size(),"cameras":queues[1].size(),"geometry":queues[2].size()})
				phase = 1
				nodes = queues[0]
			else:
				discovered += 1
				if found is WorldEnvironment: queues[0].append(found)
				elif found is Camera3D: queues[1].append(found)
				elif found is GeometryInstance3D: queues[2].append(found)
			preparation_usec += Time.get_ticks_usec() - before
		else:
			if cursor >= nodes.size():
				nodes.clear()
				phase += 1
				cursor = 0
				if phase < 4: nodes = queues[phase-1]
				continue
			var node = nodes[cursor]
			cursor += 1
			if is_instance_valid(node) and not node.is_queued_for_deletion() and owner.is_ancestor_of(node):
				apply_node(node)
				visited += 1
				slice_visited += 1
		if Time.get_ticks_usec() - slice_start >= budget_usec: break
	var elapsed := Time.get_ticks_usec() - slice_start
	work_usec += elapsed
	ticket.report["materials_seen"] = seen.size()
	slices.append({"usec":elapsed,"visited":slice_visited,"phase":phase,"frame":Engine.get_process_frames()})
	if seen.size() > previous_materials: ticket.material_batch.emit()
	if phase == 4: finish("completed")
	var callback_usec := Time.get_ticks_usec() - slice_start
	slices.back()["callback_usec"] = callback_usec
	ticket.report["callback_max_usec"] = maxi(int(ticket.report.get("callback_max_usec", 0)), callback_usec)

func next_walk_node(owner: Node) -> Node:
	# One child at a time avoids an atomic get_children/find_children allocation
	# on large parents. find_children includes internal children, so both child
	# APIs explicitly include them. The owner itself is never selected.
	while not walk_nodes.is_empty():
		var top := walk_nodes.size()-1
		var parent: Node = walk_nodes[top]
		if not is_instance_valid(parent) or parent.is_queued_for_deletion() or (parent != owner and not owner.is_ancestor_of(parent)):
			walk_nodes.pop_back()
			walk_indices.pop_back()
			continue
		var child_index: int = walk_indices[top]
		if child_index >= parent.get_child_count(true):
			walk_nodes.pop_back()
			walk_indices.pop_back()
			continue
		walk_indices[top] = child_index+1
		var child := parent.get_child(child_index,true)
		walk_nodes.append(child)
		walk_indices.append(0)
		return child
	return null

func apply_node(node: Node):
	if node is WorldEnvironment or node is Camera3D:
		Quality.environment(node.environment, level, edits)
	elif node is GeometryInstance3D:
		var filtering: int = Quality.value(level, edits, "filter")
		Quality.material(node.material_override, filtering, seen)
		Quality.material(node.material_overlay, filtering, seen)
		if node is MeshInstance3D and node.mesh:
			for surface in node.mesh.get_surface_count(): Quality.material(node.get_active_material(surface), filtering, seen)
		elif node is MultiMeshInstance3D and node.multimesh and node.multimesh.mesh:
			for surface in node.multimesh.mesh.get_surface_count(): Quality.material(node.multimesh.mesh.surface_get_material(surface), filtering, seen)

func finish(status: String):
	if ticket == null or ticket.done: return
	var cleanup_started := Time.get_ticks_usec()
	var materials := seen.size()
	# Release all strong Resource references before signalling or waiting for deletion.
	nodes.clear()
	for queue in queues: queue.clear()
	walk_nodes.clear()
	walk_indices.clear()
	seen.clear()
	var owner = owner_ref.get_ref() if owner_ref != null else null
	if is_instance_valid(owner) and int(owner.get_meta(GENERATION_META, 0)) == generation:
		owner.remove_meta(JOB_META)
	ticket.report.merge({"status":status,"elapsed_usec":Time.get_ticks_usec()-started_usec,"preparation_usec":preparation_usec,"work_usec":work_usec,"visited":visited,"materials":materials,"collections":collection_rows,"slices":slices,"retained_nodes":nodes.size()+walk_nodes.size()+queues[0].size()+queues[1].size()+queues[2].size(),"retained_materials":seen.size(),"cleanup_usec":Time.get_ticks_usec()-cleanup_started})
	ticket.done = true
	ticket.worker = null
	ticket.finished.emit()
	set_process(false)
	queue_free()

func _exit_tree():
	finish("owner_exit")
