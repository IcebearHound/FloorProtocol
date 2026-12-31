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
	# Optional pacing only for the menu's speculative preparation.
	var slice_limit: Callable

	func cancel():
		var node = worker.get_ref() if worker != null else null
		if is_instance_valid(node): node.finish("cancelled")

var owner_ref: WeakRef
var ticket: Ticket
var generation := 0
var level := 0
var edits: Dictionary
var filtering := 0
var budget_usec := 2500
var started_usec := 0
var world_count := 0
var camera_count := 0
var geometry_count := 0
var edits_count := 0
var walk_nodes: Array[Node] = []
var walk_indices: Array[int] = []
var resume_children: Array[Node] = []
var discovered := 0
var thermal_branches := 0
var environments := {}
var seen: Dictionary = {}
var work_usec := 0
var apply_usec := 0
var visited := 0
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
	job.filtering = Quality.value(job.level, job.edits, "filter")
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
	var limit := budget_usec
	if ticket.slice_limit.is_valid():
		limit = mini(limit, int(ticket.slice_limit.call()))
		if limit <= 0: return
	var slice_start := Time.get_ticks_usec()
	# The settings panel or a moving prop can disappear between frames.
	# Resume at the same next sibling even when its index shifted to the
	# left. No rescan or signal connections on the thousands of leaves.
	for i in resume_children.size():
		var child := resume_children[i]
		if is_instance_valid(child) and is_instance_valid(walk_nodes[i]) and child.get_parent() == walk_nodes[i]:
			walk_indices[i] = child.get_index(true)
	resume_children.clear()
	var previous_edits := edits_count
	var previous_visits := visited
	ticket.report["work_started"] = true
	# The active camera and world were updated by the settings callback.
	# Apply the rest as we find them; never retain the whole city between
	# frames or drain a list of thousands of nodes on the next click.
	# Leave room on the first draw for new render targets and the atlas.
	# Still start immediately, even for a one-microsecond request.
	var allowance := mini(limit, 650) if slices.is_empty() else limit
	var complete := walk_slice(owner, slice_start + allowance)
	if ticket.done: return
	for i in walk_nodes.size():
		var parent := walk_nodes[i]
		var index := walk_indices[i]
		resume_children.append(parent.get_child(index,true) if is_instance_valid(parent) and index < parent.get_child_count(true) else null)
	var elapsed := Time.get_ticks_usec() - slice_start
	work_usec += elapsed
	ticket.report["materials_seen"] = seen.size()
	ticket.report["materials_changed"] = edits_count
	slices.append({"usec":elapsed,"visited":visited-previous_visits,"phase":"stream","frame":Engine.get_process_frames()})
	if edits_count > previous_edits: ticket.material_batch.emit()
	if complete: finish("completed")
	var callback_usec := Time.get_ticks_usec() - slice_start
	slices.back()["callback_usec"] = callback_usec
	ticket.report["callback_max_usec"] = maxi(int(ticket.report.get("callback_max_usec", 0)), callback_usec)

func walk_slice(owner: Node, deadline: int) -> bool:
	# Validate the path on each descent and resume, rather than repeating
	# is_ancestor_of() for every leaf in a row. No whole-row allocations.
	while not walk_nodes.is_empty():
		var top := walk_nodes.size()-1
		var parent := walk_nodes[top]
		var first := walk_indices[top]
		var end := 0
		if is_instance_valid(parent) and not parent.is_queued_for_deletion() and (parent == owner or owner.is_ancestor_of(parent)):
			end = parent.get_child_count(true)
		if first >= end:
			walk_nodes.pop_back()
			walk_indices.pop_back()
			continue
		var viewport := parent is SubViewport
		for i in range(first, end):
			var child := parent.get_child(i, true)
			walk_indices[top] = i+1
			if viewport and child.has_meta(Quality.THERMAL_PROXIES):
				thermal_branches += 1
				continue
			if child.is_queued_for_deletion(): continue
			discovered += 1
			var revisit := child.get_child_count(true) > 0
			if revisit:
				walk_nodes.append(child)
				walk_indices.append(0)
			var geometry := child is GeometryInstance3D
			var now := Time.get_ticks_usec()
			if geometry or child is WorldEnvironment or child is Camera3D:
				var start := now
				var before := edits_count
				apply_node(child)
				if ticket.done: return false
				now = Time.get_ticks_usec()
				apply_usec += now - start
				visited += 1
				# Resource changes can synchronously detach a branch.
				revisit = revisit or not geometry or before != edits_count
			if now >= deadline: return false
			if revisit: break
	return true

func apply_node(node: Node):
	if node is GeometryInstance3D:
		geometry_count += 1
		edits_count += Quality.geometry(node, filtering, seen)
		return
	if node is WorldEnvironment: world_count += 1
	else: camera_count += 1
	var env: Environment = node.environment
	if not env or environments.has(env.get_instance_id()): return
	environments[env.get_instance_id()] = true
	Quality.environment(env, level, edits)

func finish(status: String):
	if ticket == null or ticket.done: return
	var cleanup_started := Time.get_ticks_usec()
	var materials := seen.size()
	# Only IDs and the current path survive between slices.
	walk_nodes.clear()
	walk_indices.clear()
	resume_children.clear()
	ticket.report["thermal_branches"] = thermal_branches
	ticket.report["environments"] = environments.size()
	environments.clear()
	seen.clear()
	var owner = owner_ref.get_ref() if owner_ref != null else null
	if is_instance_valid(owner) and int(owner.get_meta(GENERATION_META, 0)) == generation:
		owner.remove_meta(JOB_META)
	var preparation_usec := work_usec - apply_usec
	var walk := {"type":"streaming_tree_walk","nodes":discovered,"usec":preparation_usec,
		"world_environments":world_count,"cameras":camera_count,"geometry":geometry_count}
	ticket.report.merge({"status":status,"elapsed_usec":Time.get_ticks_usec()-started_usec,
		"preparation_usec":preparation_usec,"apply_usec":apply_usec,"work_usec":work_usec,"visited":visited,"materials":materials,
		"collections":[walk],"slices":slices,"retained_nodes":walk_nodes.size()+resume_children.size(),
		"retained_materials":seen.size(),"cleanup_usec":Time.get_ticks_usec()-cleanup_started})
	ticket.done = true
	ticket.worker = null
	ticket.finished.emit()
	set_process(false)
	queue_free()

func _exit_tree():
	finish("owner_exit")
