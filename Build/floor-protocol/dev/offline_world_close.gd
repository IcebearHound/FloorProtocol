extends RefCounted
## The recording tool owns its game instance and render pump. It must not
## destroy either from a resumed loading coroutine's active signal stack.
const Lifecycle=preload("res://scripts/resource_cache_lifecycle.gd")

static func schedule(tree: SceneTree,game: Node,pump: Callable,complete: Callable):
	close.call_deferred(tree,game,pump,complete)

static func settle(tree: SceneTree):
	await tree.process_frame
	if DisplayServer.get_name()!="headless": RenderingServer.force_draw(false)
	RenderingServer.force_sync()

static func close(tree: SceneTree,game: Node,pump: Callable,complete: Callable):
	if tree.process_frame.is_connected(pump): tree.process_frame.disconnect(pump)
	# Prevent the game's normal _exit_tree from releasing resources while the
	# renderer still has their retiring instances. This tool releases them below.
	game.quitting=true
	game.process_mode=Node.PROCESS_MODE_DISABLED
	var loader=game.campaign_loading
	var keep=loader.resources.duplicate()
	await settle(tree)
	game.return_menu() # Cancels the loader generation and queues live nodes.
	await loader.drain_requests()
	keep.merge(loader.resources,true)
	var drained=loader.pending_requests.is_empty()
	await tree.physics_frame
	await settle(tree)
	game.queue_free()
	await tree.physics_frame
	await settle(tree)
	var freed=not is_instance_valid(game) and not is_instance_valid(loader)
	Lifecycle.release()
	preload("res://scripts/campaign/offline_preparation.gd").recording=false
	keep.clear()
	await settle(tree)
	complete.call(drained and freed and not tree.process_frame.is_connected(pump))
