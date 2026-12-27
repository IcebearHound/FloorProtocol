extends SceneTree
## A stopped door must stop moving its subtree, but still release passengers.
const Swing=preload("res://scripts/campaign/door_separation.gd")
var checks=0
var failures=0

class Leaf extends StaticBody3D:
	var changes=0
	func _ready(): set_notify_transform(true)
	func _notification(what):
		if what==NOTIFICATION_TRANSFORM_CHANGED: changes+=1

class Passenger extends CharacterBody3D:
	var hidden=false
	var traversing=false
	var lift_riding=false

func _initialize(): call_deferred("run")

func check(ok: bool,label: String):
	checks+=1
	if not ok:
		failures+=1
		print("FAIL ",label)

func run():
	var pivot=Node3D.new(); root.add_child(pivot)
	var leaf=Leaf.new(); pivot.add_child(leaf)
	var collider=CollisionShape3D.new(); collider.shape=BoxShape3D.new(); leaf.add_child(collider)
	var player=Passenger.new(); player.position.x=4.; player.collision_layer=2; root.add_child(player)
	var c={"game":{"players":{1:player},"authority":true}}
	await physics_frame
	Swing.advance(c,pivot,0.,1./60.)
	check(not pivot.has_meta("door_separation"),"a closed, untouched door builds no collision queries")
	for angle in [PI*.52,-PI*.5]:
		Swing.advance(c,pivot,angle,.04)
		check(is_equal_approx(pivot.rotation.y,signf(angle)*.1),"swing retains the physics speed limit")
		Swing.advance(c,pivot,angle,2.,false)
		leaf.force_update_transform()
		check(leaf in player.get_collision_exceptions(),"interpolated cabinet keeps its collision exception")
		var at_rest=leaf.changes
		for i in 12:
			Swing.advance(c,pivot,angle,1./60.)
			leaf.force_update_transform()
		check(leaf.changes==at_rest and pivot.rotation==Vector3(0,angle,0),"fractional rest angle never dirties descendants")
		check(player.get_collision_exceptions().is_empty(),"a resting leaf still releases a cleared passenger")
		var trim=angle+.000001
		Swing.advance(c,pivot,trim,.04)
		check(pivot.rotation==Vector3(0,trim,0),"representable final increments are not rounded away")
		Swing.advance(c,pivot,0.,2.)
		check(pivot.rotation.y==0. and player.get_collision_exceptions().is_empty(),"reverse motion closes and releases")
	print("DOOR_MOTION ",checks," checks ",failures," failures")
	quit(1 if failures else 0)
