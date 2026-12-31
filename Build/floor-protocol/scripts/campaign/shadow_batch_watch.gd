extends Node3D
## Event-only guard. Static shadow sources never need an idle callback.
# One receiver per batch. Godot compares signal targets without bound
# arguments, so binding the same static method to several batch IDs loses
# invalidations when different batches share a mesh or material.
class Batch:
	var target: WeakRef
	var resources={}
	var pending=false
	var active=false
	func start():
		if resources.is_empty(): return
		active=true
		for resource in resources: resource.changed.connect(invalidate)
		if pending: check()
	func stop():
		if not active: return
		active=false
		for resource in resources: resource.changed.disconnect(invalidate)
	func invalidate():
		var batch=target.get_ref()
		if not is_instance_valid(batch) or batch.get_meta("disabled",false): return
		stop(); resources.clear()
		batch.set_meta("disabled",true); batch.hide()
		for reference in batch.get_meta("guards",[]):
			var guard=reference.get_ref()
			if is_instance_valid(guard): guard.deactivate()
		for row in batch.get_meta("sources",[]):
			var node=row[0].get_ref()
			if is_instance_valid(node): node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	func request():
		# Siblings leave together on a transfer or a teardown. Recheck only
		# once, and only if the batch is still live or later re-enters.
		if pending: return
		pending=true
		if active: check.call_deferred()
	func check():
		if not active or not pending: return
		pending=false
		var batch=target.get_ref()
		if not is_instance_valid(batch): return
		for row in batch.get_meta("sources",[]):
			var node=row[0].get_ref()
			if not is_instance_valid(node) or node.get_parent()!=batch.get_parent() or node.transform!=row[1] or not node.visible:
				invalidate(); return

var source: WeakRef
var parent: WeakRef
var pose: Transform3D
var batch: Batch
# Only merge_group binds a guard. Duplicating a live prop also copies its
# children and cast_shadow=OFF, but not this runtime group or its weak refs.
var enabled=false
func _ready():
	var mesh=get_parent() as MeshInstance3D
	if not batch or not source or source.get_ref()!=mesh:
		# A detached prop must cast its own shadow; it cannot borrow the
		# original wall's geometry or request work on that wall's batch.
		if mesh and mesh.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		queue_free()
		return
	enabled=true
	set_notify_transform(true)
func deactivate():
	enabled=false; set_notify_transform(false)
func _exit_tree():
	if enabled and batch: batch.request()
func _notification(what):
	if not enabled: return
	if what==NOTIFICATION_TRANSFORM_CHANGED or what==NOTIFICATION_VISIBILITY_CHANGED:
		var node=source.get_ref() if source else null
		if not is_instance_valid(node): return
		if node.transform!=pose or node.get_parent()!=parent.get_ref() or not node.visible:
			batch.invalidate()
