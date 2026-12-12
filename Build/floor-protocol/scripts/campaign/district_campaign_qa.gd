extends RefCounted
var qa
var c
var player: CharacterBody3D
var points=[]
func walk(to: Vector3,label: String):
	var end=c.ORIGIN+to; var vertical=0.0
	var frames=int(player.position.distance_to(end)/2.0*60)+180
	var valid_network=true
	for frame in range(frames):
		await qa.get_tree().physics_frame
		var d=end-player.position; d.y=0
		if d.length()<.10: break
		vertical=-.4 if player.is_on_floor() else maxf(-16,vertical-9.8/60)
		var before=player.position
		player.velocity=d.normalized()*2.0; player.velocity.y=vertical; player.try_step(player.get_physics_process_delta_time()); player.move_and_slide()
		if frame%6==0:
			points.append(player.position)
			if not player.motion_guard.accept(player,before,player.position,player.get_physics_process_delta_time(),5.6,Time.get_ticks_msec()/1000.0): valid_network=false
	qa.check(Vector2(player.position.x,player.position.z).distance_to(Vector2(end.x,end.z))<.18,"campaign walk "+label)
	qa.check(absf(player.position.y-end.y)<.23,"campaign floor "+label)
	qa.check(valid_network,"network capsule accepts "+label)
func run(owner,chapter) -> Array:
	qa=owner; c=chapter; player=qa.game.local_player
	var saved=player.position; player.set_physics_process(false)
	player.position=c.ORIGIN+Vector3(6.5,0,8)
	await qa.get_tree().physics_frame; await qa.get_tree().physics_frame
	for step in [
		[Vector3(12.4,0,8.7),"internal descending landing 0"],
		[Vector3(12.4,-1.6,15.35),"internal descending landing 1"],
		[Vector3(9.6,-1.6,15.35),"internal descending landing 2"],
		[Vector3(9.6,-3.2,8.7),"internal descending landing 3"],
		[Vector3(12.4,-3.2,8.7),"internal descending landing 4"],
		[Vector3(12.4,-4.8,15.35),"internal descending landing 5"],
		[Vector3(9.6,-4.8,15.35),"internal descending landing 6"],
		[Vector3(9.6,-6.4,8.7),"internal descending landing 7"],
		[Vector3(17,-6.4,8.55),"internal descending landing 8"],
		[Vector3(17,-6.4,21),"internal descending landing 9"],
		[Vector3(12.5,-6.4,23.5),"street sidewalk"],
		[Vector3(-18,-6.4,23.5),"courier crossing north"],
		[Vector3(-18,-6.55,28),"courier crossing road"],
		[Vector3(-18,-6.4,32),"courier crossing south"],
		[Vector3(10,-6.4,32),"courier south sidewalk approach"],
		[Vector3(10,-6.4,34),"courier frontage"],
		[Vector3(10,-6.4,40),"courier entrance"],
		[Vector3(13,-6.4,41),"parcel desk"],
		[Vector3(10,-6.4,40),"courier return"],
		[Vector3(10,-6.4,34),"courier sidewalk"],
		[Vector3(10,-6.4,32),"courier south sidewalk return"],
		[Vector3(-18,-6.4,32),"return courier crossing south"],
		[Vector3(-18,-6.55,28),"return courier crossing road"],
		[Vector3(-18,-6.4,23.5),"return courier crossing north"],
		[Vector3(-28,-6.4,23.5),"store sidewalk"],
		[Vector3(-28,-6.4,16.7),"store automatic door"],
		[Vector3(-33,-6.4,16.7),"store front aisle"],
		[Vector3(-33,-6.4,12.9),"store checkout aisle"],
		[Vector3(-34.3,-6.4,12.9),"store checkout"],
		[Vector3(-33,-6.4,12.9),"leave checkout"],
		[Vector3(-33,-6.4,16.7),"return front aisle"],
		[Vector3(-28,-6.4,16.7),"return store doorway"],
		[Vector3(-28,-6.4,23.5),"exit store"],
		[Vector3(-18,-6.4,23.5),"crossing approach"],
		[Vector3(-18,-6.55,28),"north curb ramp"],
		[Vector3(-18,-6.4,32),"south curb ramp"],
		[Vector3(-12,-6.4,32),"rescue pickup"],
		[Vector3(-18,-6.4,32),"return pickup"],
		[Vector3(-18,-6.4,23.5),"crossing return"],
		[Vector3(12.5,-6.4,23.5),"return street sidewalk"],
		[Vector3(17,-6.4,21),"internal ascending landing 0"],
		[Vector3(17,-6.4,8.55),"internal ascending landing 1"],
		[Vector3(9.6,-6.4,8.7),"internal ascending landing 2"],
		[Vector3(9.6,-4.8,15.35),"internal ascending landing 3"],
		[Vector3(12.4,-4.8,15.35),"internal ascending landing 4"],
		[Vector3(12.4,-3.2,8.7),"internal ascending landing 5"],
		[Vector3(9.6,-3.2,8.7),"internal ascending landing 6"],
		[Vector3(9.6,-1.6,15.35),"internal ascending landing 7"],
		[Vector3(12.4,-1.6,15.35),"internal ascending landing 8"],
		[Vector3(12.4,0,8.7),"internal ascending landing 9"],
		[Vector3(6.5,0,8),"return residential hallway"],
	]: await walk(step[0],step[1])
	qa.check(not c.residential_space.contains(c,c.ORIGIN+Vector3(100,-6.4,28)),"district rejects out of bounds positions")
	qa.check(not c.residential_space.clear_position(c,c.ORIGIN+Vector3(16,0,1)),"removed terrace cannot restore a floating save")
	qa.check(not c.residential_space.valid_motion(c,c.ORIGIN+Vector3(-34,-6.4,12.9),c.ORIGIN+Vector3(-37,-6.4,12.9)),"network movement cannot cross store counter")
	qa.check(not c.residential_space.inside_home(c,c.ORIGIN+Vector3(5,-6.4,-4)),"street below bathroom is not the home floor")
	var safe=c.residential_space.restore_position(c,c.ORIGIN+Vector3(16,0,1),c.ORIGIN+Vector3(-3,0,3.5))
	qa.check(safe.distance_to(c.ORIGIN+Vector3(-3,0,3.5))<.1,"old terrace save migrates to residential spawn")
	player.position=c.ORIGIN+Vector3(-7,-6.4,-11.4)
	await walk(Vector3(-11,-6.4,-11.4),"block B ground entrance")
	await walk(Vector3(-11,-6.4,-12.5),"block B distribution box")
	# Verify each authored corridor with the same player capsule, from stair landing
	# to its far end and back. These samples also cover the new door interactions.
	for block in [Vector3.ZERO,Vector3(-24,0,-20)]:
		for level in range(4):
			var y=-6.4+3.2*level
			player.position=c.ORIGIN+block+Vector3(11,y,8)
			await qa.get_tree().physics_frame; await qa.get_tree().physics_frame
			await walk(block+Vector3(-6.5,y,8),"all-floor corridor far end %s/%s"%[block,level])
			await walk(block+Vector3(11,y,8),"all-floor corridor stair return %s/%s"%[block,level])
	# The new basement call point must be reached by the real stairs as well.
	player.position=c.ORIGIN+Vector3(12.4,-6.4,8.7)
	await qa.get_tree().physics_frame; await qa.get_tree().physics_frame
	for at in [Vector3(12.4,-8,15.35),Vector3(9.6,-8,15.35),Vector3(9.6,-9.6,8.7),Vector3(12,-9.6,7.1),Vector3(9.6,-9.6,8.7),Vector3(9.6,-8,15.35),Vector3(12.4,-8,15.35),Vector3(12.4,-6.4,8.7)]:
		await walk(at,"basement lift landing "+str(at))
	player.position=c.ORIGIN+Vector3(11,0,7.1)
	await qa.get_tree().physics_frame; await qa.get_tree().physics_frame
	await walk(Vector3(11,0,4.65),"open elevator cabin and physical controls")
	await walk(Vector3(11,0,7.1),"leave elevator cabin")
	player.position=saved; player.set_physics_process(true)
	return points
