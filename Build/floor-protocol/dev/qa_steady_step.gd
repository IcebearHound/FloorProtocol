extends "res://dev/qa_field_instruments.gd"
## Exercise the production controller at real curbs, with the same hands,
## body, ray, momentum, axes and focus as an actual home chapter.
const Player=preload("res://scripts/player.gd")
var start: Vector3

func wait_frames(count: int):
	for frame in count: await physics_frame

func mouse_down(down: bool):
	var press=InputEventMouseButton.new()
	press.button_index=MOUSE_BUTTON_MIDDLE
	press.position=root.get_visible_rect().size*.5
	press.global_position=press.position
	press.pressed=down
	game.pointer.engaged=true
	Input.parse_input_event(press)
	Input.flush_buffered_events()
	print("LENS ",down," allowed=",p.study.allowed(p)," input=",Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE)," free=",p.free_look_presented," pointer=",game.pointer.engaged," held=",p.study.held)

func reset_walk(spot:Vector3,angle:float):
	p.global_position=spot; p.velocity=Vector3.ZERO
	p.target_pos=spot; p.last_safe=spot; p.step_supported=false
	p.yaw=angle; p.pitch=0.
	await wait_frames(29)

func sight(zoom: bool) -> Dictionary:
	await reset_walk(start,PI)
	if zoom: mouse_down(true)
	await wait_frames(21)
	var pos=p.global_position
	var a=p.camera.global_basis
	var peak=0.
	var low=100.
	var high=-100.
	var rate=0.
	Input.action_press("forward")
	# Cover a full stride even at the slower reading speed. Exclude
	# acceleration, but measure the same 102 ticks for both passes.
	for n in 115:
		await physics_frame
		var v=Vector2(p.velocity.x,p.velocity.z).length()
		if n>12:
			low=minf(low,p.camera.position.y)
			high=maxf(high,p.camera.position.y)
			rate+=v/102.
		peak=maxf(peak,v)
	print("PACE zoom=",zoom," speed=",rate," peak=",peak," from=",pos-c.ORIGIN," to=",p.global_position-c.ORIGIN," y=",low,",",high," field=",p.camera.fov," held=",p.study.held," scale=",p.study.scale)
	if zoom:
		check(p.study.held and p.camera.fov<45. and a.is_equal_approx(p.camera.global_basis),"walking keeps the player's own sight line")
		mouse_down(false)
		await wait_frames(19)
		check(not p.study.held and is_equal_approx(p.study.scale,1.) and absf(p.velocity.length()-2.85)<.15,"release restores foot speed and view")
	var stop=p.global_position
	Input.action_release("forward")
	await wait_frames(10)
	check(p.global_position.distance_to(stop)<.14,"brake at a handle")
	return {"speed":rate,"sway":high-low}

func curbs():
	await reset_walk(start,0.)
	var jumps=[]
	var total=0.
	var largest=0.
	var time=0
	Input.action_press("forward")
	for tick in 103:
		var body=p.global_position.y; var eye=p.camera.global_position.y
		await physics_frame
		var rise=p.global_position.y-body; var jump=p.camera.global_position.y-eye
		total+=rise
		largest=maxf(largest,absf(jump))
		if absf(rise)>.016: jumps.append([tick,rise,jump])
		time=tick
		if p.global_position.z-c.ORIGIN.z < -18.25: break
	Input.action_release("forward"); await wait_frames(24)
	print("CURBS ",p.global_position-c.ORIGIN," total=",total," peak_eye=",largest," jump=",jumps," ticks=",time," eye=",p.camera.position)
	check(total>.23 and absf(p.camera.position.y-1.64)<.012,"A02 porch reached at ordinary eye height")
	check(largest<.039,"no one-frame stair jolt")
	await reset_walk(c.Layout.home_point(c,"EntryInside","HouseA"),PI)
	print("DOOR ",c.aim()," ",c.prompt.text)
	check(c.near_peephole() and "看猫眼" in c.prompt.text,"facing the grille still offers Q")
	p.yaw=-.8032
	await wait_frames(7)
	print("AWAY ",c.aim()," ",c.prompt.text)
	check("看猫眼" not in c.prompt.text,"door tip clears when facing the road")

func leave_detail():
	await reset_walk(start,PI)
	mouse_down(true); await wait_frames(20)
	Input.action_press("forward"); Input.action_press("sprint")
	await wait_frames(19)
	check(p.view_running and p.velocity.length()>4.6 and p.study.phase==0. and not p.study.held,"sprint breaks away with no focus penalty")
	mouse_down(false)
	Input.action_release("forward"); Input.action_release("sprint"); await wait_frames(15)
	Input.action_press("crouch"); await wait_frames(25)
	mouse_down(true); await wait_frames(21)
	Input.action_press("forward"); await wait_frames(14)
	var v=Vector2(p.velocity.x,p.velocity.z).length()
	check(p.crouching and p.camera.position.y<1.08 and v>.68 and v<.92,"crouched sight retains the low silhouette")
	Input.action_release("forward"); Input.action_release("crouch"); mouse_down(false)
	await wait_frames(18)

func drill():
	check(Player.tread_eye(1.64,1.64,.48)==1.64 and Player.tread_eye(1.64,1.64,.004)==1.64,"teleports and floor skin are not steps")
	var upright=Player.tread_eye(1.64,1.64,-.32)
	var low=Player.tread_eye(1.04,1.04,-.32)
	print("TREAD_LIMITS ",upright," / ",low)
	check(is_equal_approx(upright,1.735) and is_equal_approx(low,1.16),"descent reaches exactly the stance cap")
	start=c.Layout.home_point(c,"Visitor","HouseA")+Vector3(0.,0.,3.6)
	start.y=c.ORIGIN.y+.14
	game.head_bob=true
	await create_timer(.67).timeout
	var base=await sight(false)
	var zoom=await sight(true)
	check(absf(base.speed-2.85)<.10 and zoom.speed>1.26 and zoom.speed<1.70,"reading pace, ordinary speed intact")
	check(zoom.sway<base.sway*.35,"the detail does not bounce at 2.75x")
	await leave_detail()
	await curbs()
	game.head_bob=false
	var angle=p.camera.rotation
	p.set_meta("community_impact",Time.get_ticks_msec()-26)
	await wait_frames(1)
	check(angle.is_equal_approx(p.camera.rotation),"motion setting suppresses impact roll")
	print("TREAD DONE")
