extends SceneTree
## Native physics fixture for boarding access; no production scene replacement.
class Context extends RefCounted:
	var public={"stage":"home","five_day":{"event":"E-02","done":{},"world":{"evacuation":{}}}}
	var targets={}
	var paused=false
class Visuals extends RefCounted:
	var false_platform={"architecture":null}
	func visuals(): pass
	func sync(_time: float,_opening: float): pass
	# No seated avatars in this collision-only scene.
	func active(_view: Dictionary) -> bool: return false
var fixture: Node3D
func solid(parent: Node3D,x: float) -> StaticBody3D:
	var body=StaticBody3D.new(); parent.add_child(body); body.position.x=x
	var shape=CollisionShape3D.new(); shape.shape=BoxShape3D.new(); body.add_child(shape)
	return body
func barrier_blocks(body: StaticBody3D) -> bool:
	await physics_frame; await physics_frame
	var hit=body.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(body.global_position+Vector3.FORWARD*2,body.global_position-Vector3.FORWARD*2,1))
	return not hit.is_empty() and hit.collider==body
func _initialize(): call_deferred("run")
func run():
	fixture=Node3D.new(); root.add_child(fixture)
	var c=Context.new(); var e=preload("res://scripts/campaign/five_day_evacuation.gd").new(); e.c=c
	e.props=Node3D.new(); fixture.add_child(e.props)
	e.train_frame=Node3D.new(); e.props.add_child(e.train_frame)
	e.train_copy=MeshInstance3D.new(); e.train_frame.add_child(e.train_copy)
	e.train_source=MeshInstance3D.new(); fixture.add_child(e.train_source)
	e.threshold=MeshInstance3D.new(); e.props.add_child(e.threshold)
	var threshold_body=solid(e.threshold,-8); var station=solid(e.props,-12)
	e.station_solids=[station]
	var floor=solid(e.train_frame,4); e.bar=solid(e.train_frame,0)
	var source_body=solid(e.train_source,-16); e.train_layers={source_body:1}
	var boarding=Node3D.new(); e.train_frame.add_child(boarding); var boarding_body=solid(boarding,12)
	var other=Node3D.new(); e.train_frame.add_child(other); var other_body=solid(other,8)
	var external=solid(e.props,20)
	e.train_doors=[{"node":boarding,"closed":Vector3.ZERO,"side":1,"boarding":true,"bodies":[boarding_body,external]},{"node":other,"closed":Vector3.ZERO,"side":-1,"boarding":false,"bodies":[other_body]}]
	for key in e.BINDINGS.values():
		var target=Area3D.new(); e.props.add_child(target); c.targets[key]=target
	var label=Label3D.new(); e.props.add_child(label); e.signs.five_evac_inside=label
	e.route=Visuals.new(); e.observation=Visuals.new(); e.receiver=Visuals.new(); e.ride=Visuals.new(); e.sound_boarded=true; e.sound_departed=true
	e.keepsake=Visuals.new(); e._world=weakref(e.route)
	e.visuals(0)
	assert(floor.collision_layer==1 and other_body.collision_layer==1 and boarding_body.collision_layer==0 and external.collision_layer==0)
	assert(threshold_body.collision_layer==1 and station.collision_layer==1 and source_body.collision_layer==0)
	assert(await barrier_blocks(e.bar),"Before medical/train clearance the original boarding barrier must block")
	c.public.five_day.done={"medical":true,"train":true}; e.visuals(1)
	assert(e.door_open==1 and is_equal_approx(boarding.position.x,.74))
	assert(not await barrier_blocks(e.bar),"Verified boarding must open the physical entrance")
	for repeat in 64: e.visuals(0)
	assert(e.bar.collision_layer==0 and other_body.collision_layer==1 and external.collision_layer==0)
	c.public.five_day.world.evacuation={"boarded":true,"ride_seconds":0.0}; e.visuals(1)
	assert(e.door_open==0 and await barrier_blocks(e.bar),"Departure closes the boarding barrier")
	c.public.five_day.world.evacuation.ride_seconds=1.4; e.visuals(0)
	assert(e.threshold.visible and threshold_body.collision_layer==1,"The compact layout keeps its fixed landing")
	c.public.stage="intake"; e.visuals(0)
	for body in [floor,e.bar,other_body,boarding_body,external,threshold_body,station]: assert(body.collision_layer==0)
	for target in c.targets.values(): assert(target.collision_layer==0)
	assert(not await barrier_blocks(e.bar),"Inactive train must not leave an invisible boarding barrier")
	c.public.stage="home"; c.public.five_day.world.evacuation={}; e.visuals(1)
	assert(floor.collision_layer==1 and other_body.collision_layer==1 and boarding_body.collision_layer==0 and not await barrier_blocks(e.bar))
	fixture.free(); c.targets.clear(); e.c=null
	print("TRAIN_COLLISION_LAYERS clearance_blocked=true verified_boarding_open=true departure_closed=true stable_reuse=true inactive_no_barrier=true external_leaf_preserved=true reactivation=true")
	quit(0)
