extends "res://dev/qa_five_day_continuous.gd"
## Enter through the ordinary call and cabinet. After handing over, turn
## back from the ordinary Esc replay exit and follow the tool using the
## normal yaw/pitch controls. Keep the handoff position.
const Repair=preload("res://scripts/campaign/five_day_repair_tool.gd")
var shots=[["receive",.22],["stoop",2.66],["snip",3.76],["crimp",6.26],["seat",9.2],["tray",10.7]]
var began=-1
var last_gap=0.
var pressed=0
var peek=false

func watch():
	var repair=c.five_day.repair_tool
	var s=repair.state()
	if s.mode!="repairing": return
	if began<0:
		began=Time.get_ticks_msec()
		print("WORKER ROOT ",repair.bench.to_local(c.five_day.actors.repair.global_position)," PLAYER ",repair.bench.to_local(p.global_position))
	var t=float(s.elapsed)*Repair.TAKE_SECONDS/Repair.SECONDS
	if not peek and t>1.34 and c.dialogue_audio.replay.active:
		peek=true
		key(KEY_ESCAPE); key(KEY_ESCAPE,false)
		await step(12)
		check(not c.dialogue_audio.replay.active,"Esc returns to original cabinet; the work clock continues")
		await aim(repair.visual)
	if not is_instance_valid(repair.hands) or repair.hands.final_pose.is_empty(): return
	var hands=repair.hands
	if hands.t>.23 and hands.t<10.59:
		var grip=hands.final_pose.right.origin
		last_gap=maxf(last_gap,grip.distance_to(repair.visual.to_global(Repair.Bench.Crimper.GRIP)))
	if absf(hands.t-hands.CRIMP_AT)<.095 and repair.visual.closure>.85: pressed+=1
	if not shots.is_empty() and t>=shots[0][1]:
		var row=shots.pop_front()
		print("WORKER ",row," t=",hands.t," pose=",repair.visual.position," grip gap=",last_gap," residual=",hands.hand_error)
		await capture_endpoint(row[0])
		if row[0]=="crimp": await aim(repair.bench.plug)

func d1_repair_tool() -> bool:
	process_frame.connect(watch)
	var ok=await super.d1_repair_tool()
	process_frame.disconnect(watch)
	if not ok: return false
	var elapsed=(Time.get_ticks_msec()-began)*.001
	var repair=c.five_day.repair_tool
	await step(8)
	check(peek and shots.is_empty() and pressed>0 and last_gap<.005,"ordinary E: worker wrist, pliers and die, max error %.5f m"%last_gap)
	check(repair.bench.online and repair.bench.lamp.visible and not repair.bench.fault.visible,"committed network result reaches LEDs")
	check(not repair.visual.visible and p.inventory.amount("repair_pliers",p)==1,"loan returned without leaving a duplicate in the cabinet")
	print("WORKER_WALL_SECONDS ",elapsed)
	await capture_endpoint("connected")
	return failures.is_empty()
