extends SceneTree
## Controlled daylight crossings and the live operator session. The campaign
## route covers the same keys, steering collisions and night pursuit in-world.
const Rules=preload("res://scripts/campaign/five_day_rules.gd")
const Practice=preload("res://scripts/campaign/five_day_robot_practice.gd")

class Rig extends "res://scripts/campaign/spiderbot.gd":
	func controls(id: int) -> bool: return sessions.has(id) and id in [1,9]
	func join(id: int):
		sessions[id]={"motion":Vector3.ZERO,"action":"","action_until":0.,"at":c.model.data.total_time}
		mix_inputs()

class Body extends Node3D:
	func cancel_jump(): pass
	func grounded(): return true

class Course extends RefCounted:
	var lure=preload("res://scripts/campaign/five_day_lure.gd").new()
	var commits=0
	func enabled() -> bool: return true
	func commit(): commits+=1

var rig=Rig.new()
var course=Course.new()
var practice=Practice.new()
class Chapter extends RefCounted:
	var map
	var game={"authority":true}
	var member_tokens={1:"1".repeat(64),9:"9".repeat(64)}
	var model={"data":{}}
	var public={}
	var spiderbot
	var messages=[]
	func send_message(_id: int,words: String): messages.append(words)

var c=Chapter.new()
var bot=Body.new()
var failures=[]
var checks=0

func check(ok: bool,label: String):
	checks+=1
	if not ok:
		print("FAIL ",label)
		failures.append(label)

func _initialize(): call_deferred("run")

func lane(known: int,pilot: int=1) -> Dictionary:
	var prep={"route_index":0,"lure_tested":false,"bot_alarm":false}
	var f={"event":"D4-02","world":{"preparation":prep},"done":{"power":true}}
	c.model.data={"five_day":f,"spiderbot":{"battery":85.,"packed":false},"total_time":0.}
	c.public=c.model.data
	rig.sessions.clear()
	rig.join(1)
	# Cut across the apron without touching either intermediate waypoint.
	bot.position=practice.ROUTE[-1]+Vector3(-1.42,0,1.16)
	practice.tick(.05)
	check(prep.route_index==3 and practice.alarm_available(prep,bot),"off-axis yard arrival enables the actual siren")
	var drill=Rules.find_task(c.public,"lure")
	check("北" not in drill.title and "三秒" in Rules.action_words(c.public,drill),"the goal is the siren, not a mandatory run up the lane")
	if pilot!=1: rig.join(pilot)
	practice.robot_action(pilot,"alarm")
	practice.tick(2.9)
	c.messages.clear()
	practice.robot_action(1,"inspect")
	check(not practice.returning(c.public.spiderbot) and not prep.has("turn_back") and c.messages.size()==1,"cannot turn before the siren test")
	practice.tick(.11)
	check("回充" in Rules.action_words(c.public,drill) and "录制" in Rules.action_words(c.public,drill),"both options after the siren")
	check(prep.lure_tested and not prep.bot_alarm and practice.can_return(prep,bot),"side yard now offers a real choice")
	for i in known:
		bot.position=course.lure.AWAY[i]
		practice.tick(.05)
	return f

func round_trip(known: int):
	var f=lane(known)
	var prep=f.world.preparation
	check(practice.recorded(prep)==known,"only passed turns are available")
	practice.robot_action(1,"inspect")
	check(practice.returning(c.public.spiderbot) and not practice.guard("lure").is_empty(),"departed but not at the dock")
	check(prep.get("escape_practiced",false)==(known==5) and prep.has("turn_back")==(known<5),"full rehearsal is not forged")
	var home=practice.return_route(prep)
	check(home.size()==known+4 and home[-1]==practice.DOCK and home[known]==practice.ROUTE[-1],"reverse visits only crossed bends")
	check(Practice.valid_turn(JSON.parse_string(JSON.stringify(prep))),"save a partial return")
	var end=bot.position
	bot.position=practice.DOCK
	practice.tick(.05)
	check(not practice.guard("lure").is_empty(),"jumping to the dock cannot satisfy the inbound path")
	bot.position=end
	for i in home.size():
		bot.position=home[i]
		practice.tick(.05)
		if i+1<home.size():
			check(not practice.guard("lure").is_empty(),"intermediate target is not the dock")
	check(practice.completed(prep) and practice.guard("lure").is_empty(),"the exact reverse route reaches the dock")
	check(Practice.valid_turn(JSON.parse_string(JSON.stringify(prep))),"save a completed trip")
	var receipt=Rules.task_receipt("D4-02",Rules.find_task(c.public,"lure"),f)
	check(("手动驾驶" in receipt) if known==0 else ("%d 段路"%known in receipt),"receipt reflects the actual path, including a direct return")
	rig.release(0); rig.join(1)
	f.event="D4-04"
	f.world.lure={"source":"bot","away_index":0}
	prep.bot_alarm=true
	practice.toggle_follow(1,f)
	check(not practice.following(c.public.spiderbot),"cannot begin without live outside observation")
	f.done.outside=true
	practice.toggle_follow(1,f)
	check(practice.following(c.public.spiderbot)==(known>0),"night steering requires a real recording")
	if known==0: return
	bot.position=practice.ROUTE[-1]
	bot.rotation.y=PI*.5
	var motion=practice.assist(1./60.,rig.sessions[1],1,bot)
	check(motion.y<-.9 and f.world.lure.away_index==0,"steering delivers movement, not a night checkpoint")
	rig.join(9)
	rig.submit(9,Vector3.RIGHT)
	check(not practice.following(c.public.spiderbot),"a second operator's steering takes over")
	rig.submit(9,Vector3.ZERO)
	practice.toggle_follow(1,f)
	prep.bot_alarm=false
	motion=practice.assist(1./60.,rig.sessions[1],1,bot)
	rig.mix_inputs()
	check(motion.is_zero_approx() and not practice.following(c.public.spiderbot),"silencing the lure disengages the pilot")
	prep.bot_alarm=true
	practice.toggle_follow(1,f)
	f.world.lure.away_index=known
	motion=practice.assist(1./60.,rig.sessions[1],1,bot)
	rig.mix_inputs()
	check(motion.is_zero_approx() and not practice.can_follow(f) and not practice.following(c.public.spiderbot),"end of the known route always returns control")

func reverse_before_return():
	var f=lane(3)
	var prep=f.world.preparation
	var away=course.lure.AWAY
	bot.position=away[1].lerp(away[0],.5)
	practice.tick(.05)
	check(practice.recorded(prep)==3 and practice.navigation().target==away[1],"reversing changes the daytime bearing, not the recording")
	practice.robot_action(1,"inspect")
	var home=practice.return_route(prep)
	check(home[rig.sessions[1].pilot.next]==away[0] and practice.navigation().target==away[0],"a late request uses the bend towards the garage, not the furthest recorded point")
	check(prep.return_index==0 and not practice.guard("lure").is_empty(),"choosing a shorter approach cannot deliver the robot")
	bot.position=practice.ROUTE[-1]
	practice.tick(.05)
	var earned=prep.return_index
	rig.submit(1,Vector3.RIGHT)
	bot.position=away[0].lerp(away[1],.5)
	practice.tick(.05)
	rig.submit(1,Vector3.ZERO)
	practice.robot_action(1,"inspect")
	check(earned>2 and prep.return_index==earned and home[rig.sessions[1].pilot.next]==away[0],"reconnect the reverse route after manual takeover without losing progress")
	check(practice.navigation().target==away[0] and practice.recorded(prep)==3,"the lens and pilot rejoin on the same leg")

func guest_operator():
	var f=lane(0,9)
	var s=f.world.preparation
	var guest=c.member_tokens[9]
	check(s.get("siren_pilot","")==guest,"the guest ran the siren, not the first operator in the roster")
	practice.packed()
	check(not s.has("siren_pilot"),"a cancelled drill cannot pay a previous pilot")
	s.cargo=true
	practice.remember_operator(s,"fetch_pilot",9)
	c.model.data.supplies={"battery":0}
	c.model.data.physical_items={"bags":{guest:{},c.member_tokens[1]:{}},"members":{}}
	rig.release(9)
	c.member_tokens[9]="a".repeat(64)
	bot.position=practice.DOCK
	practice.tick(.05); practice.tick(.05)
	var bags=c.model.data.physical_items.bags
	check(bags[guest].battery==1 and bags[c.member_tokens[1]].is_empty() and not bags.has(c.member_tokens[9]),"automatic unload belongs to the person who picked up the cell")
	check(c.model.data.supplies.battery==1 and not s.has("fetch_pilot"),"one cell after account switch and duplicate ticks")
	c.member_tokens[9]=guest

func saved_bends():
	var full={"route_index":3,"escape_index":5,"return_index":9,"lure_tested":true,"escape_practiced":true}
	check(Practice.valid_turn(JSON.parse_string(JSON.stringify(full))) and Practice.valid_turn({}),"read a full old rehearsal and a fresh run")
	for pair in [["route_index",4],["escape_index",-1],["return_index",10],["escape_index",1.5],["bot_alarm_seconds",INF],["cargo","true"]]:
		var bad=full.duplicate()
		bad[pair[0]]=pair[1]
		check(not Practice.valid_turn(bad),"reject invalid daytime "+pair[0]+" even without a short return")
	check(Rules.Work.valid_seal({"route_index":3.0,"away_index":5.0}),"complete JSON night run")
	for index in [-2,6,.5,NAN,"2",true]:
		check(not Rules.Work.valid_seal({"away_index":index}),"no out-of-range or fractional night bearing")

func run():
	saved_bends()
	rig.c=c; c.spiderbot=rig
	course.lure.c=c
	practice.c=c; practice.w=course
	rig.actor=bot
	check(not practice.in_yard(practice.DOCK) and not practice.in_yard(practice.ROUTE[-1]+Vector3.UP*3),"no garage or upstairs alarm credit")
	check(practice.lane_progress(course.lure.AWAY[0]+Vector3(1.8,0,4.),0)==1,"passing wide counts the bend")
	check(practice.lane_progress(course.lure.AWAY[2]+Vector3(-4.,0,-1.8),0)==3,"rejoin along the alley without backtracking")
	check(practice.lane_progress(course.lure.AWAY[-1]+Vector3(1.9,0,1.5),3)==5,"arrival does not require the last marker centre")
	var manual=lane(0)
	bot.position=practice.ROUTE[0]+Vector3(-1.5,0,0)
	practice.tick(.05)
	bot.position=practice.DOCK
	practice.tick(.05)
	check(practice.completed(manual.world.preparation) and practice.guard("lure").is_empty(),"manual shutter crossing and docking complete a short return")
	for n in 6: round_trip(n)
	guest_operator()
	reverse_before_return()
	var f=lane(1)
	practice.robot_action(1,"inspect")
	var prep=f.world.preparation
	for invalid in [-1,2.5,5,true,"1",3,INF]:
		var bad=prep.duplicate()
		bad.turn_back=invalid
		check(not Practice.valid_turn(bad),"reject malformed turn")
	var extra=prep.duplicate()
	extra.return_index=6
	check(not Practice.valid_turn(extra),"reject extra inbound segment")
	rig.submit(1,Vector3.RIGHT)
	bot.position=course.lure.AWAY[1]
	practice.tick(.05)
	check(not prep.has("turn_back") and practice.recorded(prep)==2 and not practice.completed(prep),"steering to another mark extends a cancelled recording")
	rig.submit(1,Vector3.ZERO)
	practice.robot_action(1,"inspect")
	practice.packed()
	check(not prep.has("turn_back") and not practice.can_return(prep,bot) and practice.recorded(prep)==0,"packing the unit clears the unfinished run")
	c.spiderbot=null
	bot.free()
	print("ROUTE_MEMORY checks=",checks," failures=",failures.size())
	quit(0 if failures.is_empty() else 1)
