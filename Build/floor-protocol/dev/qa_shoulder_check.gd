extends "res://dev/qa_alley_escape.gd"
## The route to the cabinet uses the normal walking driver. Once the
## visitor turns, lock the course with W, not with repeated yaw assignments.
var hooked=false
var rear_at=-INF
var got_prompt=false
var at_pull=-1.
var passed=false
var caught=false
var shades=[]
var grip=false

func watch():
	super.watch()
	if c.public.five_day.event!="D2-04": return
	var a=c.five_day.alley
	var h=a.fittings
	if h.lights_out>0 and h.lights_out not in shades: shades.append(h.lights_out)
	if is_instance_valid(h.twist) and h.twist.early>.84: snap("neck")
	if h.impact.playing and not caught:
		caught=true
		print("WIRE_IMPACT ",c.public.five_day.world.alley," at ",p.position-c.ORIGIN)
		snap("strike")
	var s=c.public.five_day.world.alley
	var age=c.public.total_time-float(s.get("pulled_at",-9.))
	if age>.106 and age<.20 and p.held_arms.is_visible_in_tree() and p.arm_motion.grip_error<.004:
		grip=true; snap("hand")


func press_glance(down: bool):
	var input=InputEventMouseButton.new()
	input.button_index=MOUSE_BUTTON_MIDDLE; input.pressed=down
	Input.parse_input_event(input); Input.flush_buffered_events()

func walk_line(label: String,to: Vector3,sprint: bool=false,precision: float=.18) -> bool:
	if label!="run through lit alley gate":
		var ok=await super.walk_line(label,to,sprint,precision)
		if ok and label=="house front threshold to alley":
			var facing=p.yaw
			press_glance(true); await step(16)
			check(p.shoulder.applied,"free look works before threats appear")
			key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(9)
			check(game.ui_block and not p.shoulder.applied and absf(angle_difference(p.yaw,facing))<.001,"pause interrupts the glance without adopting the rear heading")
			key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(10)
			check(not game.ui_block and not p.shoulder.applied,"resuming does not replay the held glance")
			press_glance(false); await step(5)
		return ok
	var gate=c.five_day.alley
	var start=p.global_position
	var course=to-start; course.y=0; course=course.normalized()
	var yaw=atan2(-course.x,-course.z)
	p.yaw=yaw; p.pitch=-.09
	reserve=int(Parts.owned(c.public,p.peer_id).get("wedge",0))
	if not check(reserve>0,"carrying a wedge, without a hand swap"): return false
	Input.action_press("forward"); Input.action_press("sprint")
	var pressed=false
	var first=-1.
	var run=0
	for frame in 160:
		await step()
		if c.failure or p.downed: break
		if p.view_running: run+=1
		var offset=p.position-c.ORIGIN-gate.GATE
		if not pressed:
			if c.handbook.quickbar.text.contains("回望"):
				got_prompt=true
				if frame>17: snap("cue")
			if offset.z> -2.95:
				snap("approach")
				press_glance(true); pressed=true
		elif p.shoulder.amount==1.:
			var forward=-p.camera.global_basis.z
			if not is_finite(rear_at):
				rear_at=offset.z
				print("LOOK_BACK ",offset," at ",frame," prompt=",got_prompt," camera=",forward," run=",p.velocity)
				check(forward.dot(course)<-.97 and p.velocity.dot(course)>4.7,"look behind without losing the forward sprint")
				check(avatar_aim().dot(forward)>.998,"look pose agrees with authoritative gaze")
				snap("runner")
			if offset.z>1.04 and first<0. and c.aim()=="five_alley_gate" and c.five_day.hint(c.aim()).contains("拉绳关门"): snap("reach")
			if offset.z>1.24 and first<0:
				check(shots.has("reach"),"the cord is offered before the key goes down")
				first=offset.z
				print("PULL_PASS ",offset," aim=",c.aim()," cue=",c.five_day.hint(c.aim()))
				if not through and c.aim()=="five_alley_gate":
					at_pull=p.velocity.dot(course)
					key(KEY_E); key(KEY_E,false); hooked=true
		if offset.z>=2.38: break
	press_glance(false)
	Input.action_release("forward"); Input.action_release("sprint")
	await step(13)
	passed=p.global_position.distance_to(start)>7.
	print("STRAIGHT_RUN at=",p.position-c.ORIGIN," frames=",run," yaw=",p.yaw," expected=",yaw," wedge=",hooked)
	if not check(rear_at> -3. and first>=1.24 and got_prompt and run>85 and passed,"the on-foot prompt, look-back and sight of the cord are all reachable"): return false
	if not check(not p.shoulder.applied and absf(angle_difference(yaw,p.yaw))<.001 and absf(p.pitch+.09)<.001,"release restores the exact heading and pitch"): return false
	return check(through or hooked and at_pull>4.7,"pull without stopping or choose not to")

func avatar_aim():
	return Vector3.FORWARD.rotated(Vector3.RIGHT,p.pitch).rotated(Vector3.UP,p.yaw)

func secure_alley() -> bool:
	if through: return await super.secure_alley()
	# Check the second binding after the grip, while the body is actually
	# behind the wire. Look toward one panel rather than straight into the sign.
	key(KEY_ALT,true,true)
	await step(19)
	check(p.shoulder.applied,"Alt is also a physical shoulder check")
	p.apply_mouse_look(Vector2(-.19/game.sensitivity,-.08/game.sensitivity))
	await step(8)
	var f=c.public.five_day
	if not check(f.done.has("wedge") and f.world.alley.gate>.99 and c.five_day.alley.wedge_visual.visible,"both leaves have closed behind the moving player"): return false
	for i in 175:
		if caught: break
		await step()
	await step(17)
	print("SHADES ",shades," hit=",caught," grip=",grip," phase=",c.public.five_day.world.actors.alley_figure.phase)
	snap("after-hit")
	key(KEY_ALT,false,true); await step(13)
	if not check(grip and caught and shades==[1,2,3],"skinned hand, three receding lights, one physical hit"): return false
	if not check(not p.shoulder.applied and absf(p.pitch+.09)<.001,"release also cancels temporary mouse corrections"): return false
	return check(int(Parts.owned(c.public,p.peer_id).get("wedge",0))==reserve-1,"one wedge spent without stopping")

func route():
	await super.route()
	if through and current_endpoint()=="D3-01": check(not caught and not grip and shades==[1,2,3],"open gate: no false impact or arm and three receding pools of light")
