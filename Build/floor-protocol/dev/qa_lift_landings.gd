extends SceneTree
## Drive the installed seven-storey rig with replicated snapshots, including
## jumps that skip the closing sequence on the previous landing.
const Lift=preload("res://scripts/campaign/elevator.gd")
var checks=0
var failures=0

class Runtime extends RefCounted:
	var authority=false
	var players={}
	var local_player

class Context extends RefCounted:
	const ORIGIN=Vector3(3000,0,0)
	var active=true
	var paused=false
	var failure=false
	var map_kind="home"
	var map: Node3D
	var targets={}
	var public={}
	var game=Runtime.new()

func _initialize(): call_deferred("run")
func check(ok: bool,detail: String):
	checks+=1
	if not ok:
		failures+=1
		push_error(detail)

func install(ctx) -> Node3D:
	var scene=load("res://scenes/neighborhood/apartment_interior.scn").instantiate()
	var rig=scene.get_node("ResidentialElevator")
	scene.remove_child(rig); scene.free()
	ctx.map.add_child(rig)
	return rig

func partition_ready(rig: Node3D,ctx: Context) -> bool:
	var partition=rig.get_node_or_null("Landing6/NightShift")
	if not is_instance_valid(partition) or not is_instance_valid(partition.door): return false
	var door=partition.door
	if not is_instance_valid(door.face) or door.chain.size()!=24 or partition.telltales.size()!=3: return false
	return is_instance_valid(partition.target) and ctx.targets.get("duty_partition")==partition.target

func aligned(rig: Node3D,at: int,opening: float) -> bool:
	for index in range(-1,7):
		var row=rig.get_node("Car" if index<0 else "Landing"+str(index))
		var slide=opening if index<0 or index==at else 0.
		if row.get_node("ClosedGate").collision_layer!=(0 if slide>.96 else 1): return false
		var edge=.505+slide*1.04
		if not is_equal_approx(row.get_node("LeftLeaf").position.x,-edge) or not is_equal_approx(row.get_node("RightLeaf").position.x,edge): return false
	return true

func run():
	var ctx=Context.new(); ctx.map=Node3D.new(); root.add_child(ctx.map)
	var rig=install(ctx)
	var lift=Lift.new(); lift.c=ctx
	var heights=lift.heights()
	var s={"floor":0,"target":0,"y":heights[0],"phase":"idle","door":1.,"queue":[]}
	ctx.public.elevator=s
	for floor_id in [0,6,2,2,1,4,3,5,0]:
		s.floor=floor_id; s.target=floor_id; s.y=heights[floor_id]
		for amount in [1.,1.,.960001,.96,.7,0.,0.,.95,1.]:
			s.door=amount
			lift.tick(.016)
			check(aligned(rig,floor_id,amount),"cabin and exactly one landing follow the door threshold")
			check(lift.carrier.face.at==floor_id and is_equal_approx(rig.get_node("Car").position.y,s.y),"display and car follow floor snapshot")
	check(partition_ready(rig,ctx),"seventh landing installs Door 07, its chain, knock lights and target")
	s.queue=[2]; s.intercom=1.
	lift.tick(.016)
	check(lift.carrier.face.busy and lift.carrier.face.lit==4,"cabin controls stay live at a stationary stop")
	var rider={"lift_riding":true,"lift_offset":Vector3.ZERO}
	ctx.game.players[1]=rider
	s.phase="moving"; s.target=3; s.door=0.
	lift.tick(.1)
	var first=rig.get_node("Car").position.y; var previous=rider.position.y
	lift.tick(.1)
	check(rig.get_node("Car").position.y>first and aligned(rig,0,0.),"prediction continues while all doors stay closed")
	check(rider.position.y>previous and rider.position==rider.target_pos,"passenger follows the predicted cabin even with unchanged gates")
	s.phase="idle"; s.target=0; s.door=1.
	lift.tick(0.)
	rig.get_node("Landing0/ClosedGate").collision_layer=1
	lift.reset(); lift.tick(0.)
	check(aligned(rig,0,1.),"reset restores the current landing without a state change")
	rig.free(); rig=install(ctx); lift.tick(0.)
	check(aligned(rig,0,1.),"replacement rig receives an identical snapshot")
	check(partition_ready(rig,ctx),"replacement rig installs a complete Door 07 and rebinds the knock target")
	ctx.map.free()
	await process_frame
	print("LIFT_LANDINGS ",checks," checks ",failures," failures")
	quit(0 if failures==0 else 1)
