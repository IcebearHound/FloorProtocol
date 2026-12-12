extends Node3D
## Event-only guard. Static shadow sources never need an idle callback.
var source: WeakRef
var parent: WeakRef
var pose: Transform3D
var invalidate: Callable
var revalidate: Callable
var resources=[]
var enabled=true
func deactivate():
	enabled=false; set_notify_transform(false)
	for resource in resources:
		if resource.changed.is_connected(invalidate): resource.changed.disconnect(invalidate)
func _enter_tree():
	if not enabled: return
	for resource in resources:
		if not resource.changed.is_connected(invalidate): resource.changed.connect(invalidate)
func _exit_tree():
	for resource in resources:
		if resource.changed.is_connected(invalidate): resource.changed.disconnect(invalidate)
func _ready(): set_notify_transform(true)
func _notification(what):
	if not enabled: return
	if what==NOTIFICATION_EXIT_TREE:
		if revalidate.is_valid(): revalidate.call_deferred()
	elif what==NOTIFICATION_TRANSFORM_CHANGED or what==NOTIFICATION_VISIBILITY_CHANGED:
		var node=source.get_ref() if source else null
		if not is_instance_valid(node): return
		if node.transform!=pose or node.get_parent()!=parent.get_ref() or not node.visible:
			if invalidate.is_valid(): invalidate.call()
