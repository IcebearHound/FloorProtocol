extends SceneTree
## Check the real six boards and their aim/collision proxies across an idle
## cabinet, a live pickup, a dropped stack and an interrupted glass repair.
const World=preload("res://scripts/campaign/five_day_world.gd")
const Kit=preload("res://scripts/campaign/five_day_emergency_boards.gd")
var failures=0
var checks=0

class Cabinet extends Node3D:
	var opening=0.
	var inner=AABB(Vector3(-.5,0,-.25),Vector3(1,2.05,.5))
	func rig(_key): return self
	func exit_position(): return global_position+Vector3.FORWARD

class TestWindow extends RefCounted:
	var frame_bounds=AABB(Vector3(2,1,4),Vector3(.12,2.1,2.4))
	var progress=0.
	var hitches=0
	var press:
		get: return self
	func hitch(_pose): hitches+=1
	func removing(row): return progress if row==2 else 0.
	func lower(pose,_row): return pose.translated(Vector3.DOWN*progress)

class Probe extends Node3D:
	var changes=0
	func _ready(): set_notify_transform(true)
	func _notification(what):
		if what==NOTIFICATION_TRANSFORM_CHANGED: changes+=1

func _initialize(): call_deferred("run")
func check(ok: bool,label: String):
	checks+=1
	if not ok:
		failures+=1; print("FAIL ",label)

func settled(kit,label: String):
	var probes=[]
	for node in [kit.bundle,kit.target]+kit.bundle.get_children():
		var probe=Probe.new(); node.add_child(probe); probes.append(probe)
		probe.force_update_transform(); probe.changes=0
	for i in 6:
		kit.visuals()
		for probe in probes: probe.force_update_transform()
	check(probes.all(func(probe): return not probe.changes),"no repeated transforms: "+label)
	for probe in probes: probe.free()

func solid(kit,index: int):
	return kit.bundle.get_child(index).find_children("*","StaticBody3D",false,false)[0]

func run():
	var w=World.new()
	w.root=Node3D.new(); root.add_child(w.root); w.root.position.x=3000.
	var cabinet=Cabinet.new(); w.root.add_child(cabinet)
	var window=TestWindow.new()
	var s={"mode":"cabinet","position":[0.,0.,0.],"yaw":0.,"holder":0}
	var f={"event":"D1-01","world":{"emergency_boards":s,"window":{"broken":false}},"holds":{},"branches":{}}
	w.c={"game":{"authority":false,"players":{}},"targets":{},"wardrobe":{"cabinets":cabinet},"public":{"five_day":f,"total_time":0.}}
	var kit=Kit.new(); kit.setup(w,window)
	check(kit.bundle.get_child_count()==6 and solid(kit,0).collision_layer==1 and not kit.target.collision_layer,"resting stack")
	settled(kit,"inside cabinet")
	f.event="D1-03"; f.world.window.broken=true; cabinet.opening=.91; kit.visuals()
	check(not kit.target.collision_layer and solid(kit,5).get_meta("campaign_target")==kit.CABINET,"door below pickup threshold")
	cabinet.opening=.92; kit.visuals()
	check(kit.target.collision_layer==4 and solid(kit,5).get_meta("campaign_target")==kit.KEY,"cabinet open")
	cabinet.opening=0.; kit.visuals()
	check(not kit.target.collision_layer and solid(kit,5).get_meta("campaign_target")==kit.CABINET,"door closed")
	s.mode="held"; s.holder=1; kit.visuals()
	check(not solid(kit,2).collision_layer and not kit.target.collision_layer,"carried stack is not a wall")
	f.holds.board={"actor":1,"progress":.12}; kit.visuals()
	var in_flight=kit.bundle.get_child(0).global_transform
	f.holds.board.progress=.29; kit.visuals()
	check(kit.bundle.get_child(0).global_transform!=in_flight,"hold moves first plank without moving stack")
	f.holds.clear(); s.mode="ground"; s.holder=0; s.position[1]=.145; kit.visuals()
	check(kit.target.collision_layer==4 and solid(kit,3).collision_layer==1,"dropped stack is solid and available")
	settled(kit,"on ground")
	s.position[0]=1.75; s.yaw=.45; kit.visuals()
	check(kit.bundle.transform==kit.target.transform and kit.bundle.position.x==1.75 and kit.target.get_meta("approach")==kit.target.position-Vector3(0,.65,0),"host updates a position in place")
	kit.place_target({"mode":"cabinet"}); kit.visuals()
	check(kit.target.transform==kit.bundle.transform,"a rejected pickup restores the public target")
	s.mode="installed"; kit.visuals()
	check(not kit.target.collision_layer and kit.bundle.get_child(2).global_transform.is_equal_approx(kit.installed[2]),"installed on frame")
	var before=window.hitches
	settled(kit,"installed")
	check(window.hitches==before+6,"glass press remains hitched on each presentation")
	window.progress=.35; kit.visuals()
	check(not solid(kit,2).collision_layer and not kit.bundle.get_child(2).get_node("FrameFasteners").visible,"press loosens plank")
	window.progress=0.; kit.visuals()
	check(solid(kit,2).collision_layer==1 and kit.bundle.get_child(2).global_transform.is_equal_approx(kit.installed[2]),"interrupted repair restores plank")
	f.branches.glass_repaired=true; kit.visuals()
	check(not kit.bundle.visible and not solid(kit,2).collision_layer,"repaired glass clears timber collision")
	settled(kit,"after repair")
	kit.restore(); w.root.free()
	preload("res://scripts/resource_cache_lifecycle.gd").release()
	await process_frame
	print("BOARD_IDLE ",checks," checks ",failures," failures")
	quit(1 if failures else 0)
