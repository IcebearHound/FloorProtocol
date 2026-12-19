extends "res://dev/qa_five_day_continuous.gd"
## Start at the real visitors' doorstep checkpoint. Keep the body still, aim
## the camera and send native E events. No transform staging or synthetic hit.
func inspect(phase: String):
	var door=c.targets.home_door
	var cam=p.camera; var at=c.Reach.nearest(door,cam.global_position)
	var direction=cam.global_position.direction_to(at)
	var facing=-cam.global_basis.z.dot(direction)
	var result=c.aim()
	print("WAKE ",phase," key=",result," dot=",snappedf(facing,.01)," distance=",cam.global_position.distance_to(at)," at=",p.global_position-c.ORIGIN," badges=",c.prompt.text.replace("\n"," / "))
	check(c.presentation_aim()==result,"presentation and E agree at "+phase)
	check("加固" not in c.prompt.text and "[ C ]" not in c.prompt.text,"no construction during an ordinary call at "+phase)
	if phase=="wall":
		check(not result.begins_with("camera_") and "摄像头" not in c.prompt.text and not c.camera_install.preview,"no unowned camera on the quiet wall")
	await capture_endpoint(phase)
	return result

func route():
	var door=c.targets.home_door
	if not check(c.public.five_day.event=="D1-02" and not c.model.flag("home_door_open"),"the repairman has left the front door closed"): return
	if not c.near_peephole() and not await walk("return to door",point("home_door")): return
	await aim(door); await step(9)
	var face=p.yaw
	if not check(await inspect("porch")=="home_door" and "猫眼" in c.prompt.text,"face the closed door, E and Q are present"): return
	p.yaw=face+PI; p.pitch=-.13
	await step(16)
	check(await inspect("living")!="home_door" and "猫眼" not in c.prompt.text,"turn away to look into the room, no rear door controls")
	p.yaw=face+2.04; p.pitch=.34
	await step(11)
	check(await inspect("wall")!="home_door" and "猫眼" not in c.prompt.text,"do not name a door behind the player on a blank wall")
	await aim(door)
	dispatched_key(KEY_E); dispatched_key(KEY_E,false)
	await step(99)
	if not check(c.model.flag("home_door_open"),"E on the real leaf still opens it"): return
	var at=c.Reach.nearest(door,p.camera.global_position)
	var delta=at-p.camera.global_position
	p.yaw=atan2(-delta.x,-delta.z)+PI
	p.pitch=-.08
	await step(13)
	check(await inspect("turned")!="home_door" and "猫眼" not in c.prompt.text,"a stationary player can look away from an open door")
	await aim(door); await step(10)
	if not check(await inspect("return")=="home_door" and "猫眼" not in c.prompt.text,"an open doorway offers the leaf, not a closed-door lens"): return
	p.yaw=atan2(-delta.x,-delta.z)+1.12; p.pitch=.24
	await step(11)
	if not check(await inspect("side")=="home_door" and "猫眼" not in c.prompt.text,"keep an open leaf in pulling distance beside the shoulder"): return
	dispatched_key(KEY_E); dispatched_key(KEY_E,false)
	await step(96)
	check(not c.model.flag("home_door_open"),"side pull closes the door again")
