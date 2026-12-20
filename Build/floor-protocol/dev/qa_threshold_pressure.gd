extends "res://dev/qa_route_frames.gd"
## Resume the real correction checkpoint after both entrances have failed.
## Press, carry, pull the pin, break free and latch with the normal inputs.
var previous_watcher=Vector3.INF
var travel=0.
var max_step_xz=0.
var blocked=0
var entered=false
var crossed=false
var lip=-1.
var grip_frames=0
var dual_gauges=0
var start_ticks=0
var last_at=0
var display_frames=[]
var prior_capture=false
var ending_gap=0.

func observe_threshold():
	if current_endpoint()!="D5-06": return
	var gate=c.door_pivot("garage_front")
	var actor=c.five_day.actors.get("well_watcher")
	if not is_instance_valid(gate) or not is_instance_valid(actor): return
	var point=actor.global_position
	if gate.get_meta("door_obstructed",false): blocked+=1
	if previous_watcher.is_finite():
		var dx=point-previous_watcher
		var length=Vector2(dx.x,dx.z).length()
		travel+=length
		max_step_xz=maxf(max_step_xz,length)
		if previous_watcher.z>=gate.global_position.z and point.z<gate.global_position.z:
			crossed=true; lip=gate.get_meta("opening",0.)
	if c.public.five_day.world.actors.well_watcher.get("refuge_inside",false):
		entered=true
		var other=c.five_day.actors.get("siege_0")
		if is_instance_valid(other): ending_gap=other.global_position.distance_to(point)
	previous_watcher=point

func observe_grip():
	var cue=c.interaction_indicator
	if cue.escape_cue.is_visible_in_tree():
		grip_frames+=1
		if c.hatch_meter.is_visible_in_tree(): dual_gauges+=1
	var now=Time.get_ticks_usec()
	if last_at>0 and not captures and not prior_capture: display_frames.append((now-last_at)*.001)
	prior_capture=captures>0
	last_at=now

func route():
	if not check(current_endpoint()=="D5-06" and c.public.five_day.world.refuge_pressure.doors.garage.breached,"actual breach before the grab"): return
	var gate=c.door_pivot("garage_front")
	var observer=c.five_day.actors.get("well_watcher")
	if not check(is_instance_valid(gate) and is_instance_valid(observer) and observer.global_position.z>gate.global_position.z,"watcher starts on pavement"): return
	start_ticks=Engine.get_physics_frames()
	physics_frame.connect(observe_threshold)
	RenderingServer.frame_post_draw.connect(observe_grip)
	await super.route()
	RenderingServer.frame_post_draw.disconnect(observe_grip)
	physics_frame.disconnect(observe_threshold)
	check(crossed and lip>=.98 and entered,"the actual slats clear before the garage attacker crosses")
	check(travel>3. and max_step_xz<.065 and blocked<60,"no teleport, no blocked-motor loop")
	check(grip_frames>0 and dual_gauges==0,"exactly one pressure meter from the very first grip frame")
	check(current_endpoint()=="D5-07" and not c.interaction_indicator.escape_cue.is_visible_in_tree(),"the escape ends at wound care")
	display_frames.sort()
	if display_frames.size()>0:
		print("THRESHOLD blocked=",blocked," ticks=",Engine.get_physics_frames()-start_ticks," travel=",travel," gate=",lip," largest_step=",max_step_xz," gap=",ending_gap," grip=",grip_frames," dual=",dual_gauges," frames=",display_frames.size()," median_ms=",display_frames[display_frames.size()/2]," p95_ms=",display_frames[floori(display_frames.size()*.95)])
