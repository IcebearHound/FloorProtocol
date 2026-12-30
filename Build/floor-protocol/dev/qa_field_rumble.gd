extends SceneTree
## Run with --headless --script res://dev/qa_field_rumble.gd. Both motor
## commands are intercepted; this fixture never enumerates or drives a pad.
const Rumble=preload("res://scripts/campaign/field_rumble.gd")
class Probe extends Rumble:
	signal played(id: int,pulse: Vector3)
	signal cancelled(id: int)
	var connected=[4,7]
	func _hardware(_game,id: int) -> bool: return id in connected
	func _play(pulse: Vector3) -> bool:
		played.emit(_device,pulse)
		return true
	func _cancel(): cancelled.emit(_device)

class Pad extends RefCounted:
	var pad=4
	var mode="field"
	var receiver={"opened":false}
class Rider extends RefCounted:
	var car=false
	var generation=1
	var bump=0.
	var motion={"speed":8.}
class Hero extends RefCounted:
	var local=true
	var peer_id=1
	var dev_flying=false
	var hidden=false
	var captured=false
	var downed=false
	var lift_riding=false
	var traversing=false
	var position_revision=0
	var trail_revision=0
	var global_position=Vector3.ZERO
	var grounded=true
	var velocity=Vector3.ZERO
	var sidestep={"until":-1.}
	var soles={"contacts":0}
	var health=90.
class Chapter extends RefCounted:
	var active=true
	var paused=false
	var failure=false
	var session_clock_epoch=1
	var public={"total_time":34.,"five_day":{"event":"D2-04"}}
	var rides={"riders":{}}
class Session extends RefCounted:
	var field_pad=Pad.new()
	var qa_mode=false
	var quitting=false
	var phase="playing"
	var ui_block=false
	var pointer={"focused":true}
	var local_player=Hero.new()
	var campaign=Chapter.new()
	var state={"elapsed":4.}

var probe=Probe.new()
var game=Session.new()
var p=game.local_player
var c=game.campaign
var pulses=[]
var stops=[]
var checks=0
var failures=0

func check(ok: bool,label: String):
	checks+=1
	if not ok:
		failures+=1
		print("FAIL ",label," pulses=",pulses," stops=",stops)

func step(dt=1./60.,gain=1.):
	c.public.total_time+=dt; game.state.elapsed+=dt
	probe.tick(game,game.field_pad.pad,gain,dt)

func settle():
	for i in 42: step()

func start():
	probe.stop()
	pulses.clear(); stops.clear()
	game=Session.new(); p=game.local_player; c=game.campaign
	step()

func gates():
	start()
	for level in [0.,-1.,1.1,NAN,INF]:
		p.set_meta("community_impact",checks+1); step(.016,level); step()
		check(pulses.is_empty(),"invalid/disabled intensity never replays")
	for change in [[game,"qa_mode"],[game,"ui_block"],[game,"quitting"],[c,"paused"],[c,"failure"],[p,"dev_flying"]]:
		change[0].set(change[1],true); p.set_meta("community_impact",checks+30); step()
		change[0].set(change[1],false); step()
		check(pulses.is_empty(),"silent in "+change[1]+" and on return")
	game.field_pad.mode="desk"; p.set_meta("community_impact",100); step()
	game.field_pad.mode="field"; step()
	game.field_pad.receiver.opened=true; p.set_meta("community_impact",101); step()
	game.field_pad.receiver.opened=false; step()
	game.pointer.focused=false; p.set_meta("community_impact",102); step()
	game.pointer.focused=true; step()
	probe.tick(game,7,1.,.016); p.set_meta("community_impact",103); probe.tick(game,7,1.,.016); step()
	check(pulses.is_empty(),"menu, remote, blur and inactive device are silent")
	p.set_meta("community_impact",104); step(.016,.5)
	var half=Vector3(Rumble.HURT.x*.5,Rumble.HURT.y*.5,Rumble.HURT.z)
	check(pulses==[[4,half]],"intensity scales motors, not time")
	game.field_pad.pad=7; step()
	check(stops==[4] and pulses.size()==1,"device handoff silences only the old pad")
	p.set_meta("community_impact",105); step()
	probe.connected.erase(7); step(); step(); probe.connected.append(7); step()
	check(stops==[4,7] and pulses.size()==2,"disconnect cancels once and replug is silent")
	p.set_meta("community_impact",106); step(); step(.016,0.); probe.stop()
	check(stops==[4,7,7] and pulses.size()==3,"mute immediately retires the command; stop is idempotent")

func survival():
	start()
	for i in 80:
		p.health-=1.; p.soles.contacts+=1; step()
	check(pulses.is_empty(),"depletion, low health and ordinary steps never vibrate")
	var pin={"grabbed":true,"released":false,"escape":{"phase":0}}
	var f={"event":"D5-06","world":{"hatch_struggle":pin},"injury":{"actor":2}}
	c.public.five_day=f; step()
	check(pulses.is_empty(),"another player's injury")
	f.injury.actor=1; game.field_pad.mode="pin"; p.set_meta("community_impact",1); step()
	p.set_meta("community_impact",2); step(); settle()
	check(pulses==[[4,Rumble.GRAB]],"grip owns the simultaneous wound; no sustained buzzing")
	pin.escape.phase=1; step(); settle(); pin.escape.phase=2; step(); settle()
	pin.grabbed=false; pin.released=true; game.field_pad.mode="field"; step(); settle()
	check(pulses==[[4,Rumble.GRAB],[4,Rumble.CATCH],[4,Rumble.CATCH],[4,Rumble.FREE]],"two assisted checkpoints and one confirmed release")
	start()
	c.active=false; step()
	p.sidestep.until=game.state.elapsed+.23; step()
	p.set_meta("community_impact",3); step()
	p.set_meta("community_impact",4); step(); settle()
	p.set_meta("deflected_until",game.state.elapsed+1.); step(); settle()
	check(pulses==[[4,Rumble.DODGE],[4,Rumble.HURT],[4,Rumble.DEFLECT]],"an impact cuts through a dodge, repeated hits do not stack")

func contacts():
	start()
	p.set_meta(&"phone_ring_ms",100); step(.016,.5); settle()
	check(pulses==[[4,Vector3(Rumble.PHONE.x*.5,Rumble.PHONE.y*.5,Rumble.PHONE.z)]],"one scaled pulse for the local ring, not for each displayed frame")
	p.set_meta(&"phone_ring_ms",200); p.set_meta("community_impact",1); step(); settle()
	check(pulses.size()==2 and pulses.back()==[4,Rumble.HURT],"an impact owns the motors over a simultaneous call")
	p.set_meta(&"phone_ring_ms",300); step(.016,0.); settle()
	check(pulses.size()==2,"muted phone pulse never replays")
	start()
	p.set_meta(&"cast_release_ms",500); step(); settle()
	p.remove_meta(&"cast_release_ms"); step()
	check(pulses==[[4,Rumble.CAST]],"one light release, never a second cue as the hand falls")
	start()
	p.set_meta(&"slap_contact",1); step(); settle()
	check(pulses==[[4,Rumble.SLAP]],"one short contact, no sustained vibration")
	p.set_meta(&"slap_contact",2); p.set_meta("community_impact",1); step(); settle()
	check(pulses==[[4,Rumble.SLAP],[4,Rumble.HURT]],"real damage takes priority over a slap")
	p.set_meta(&"slap_contact",3); step(.016,0.); step()
	check(pulses.size()==2,"muted palm contact never replays")
	start()
	for trial in ["gentle","no_floor","vault","teleport","real"]:
		p.grounded=false; p.velocity.y=-2. if trial=="gentle" else -6.
		p.traversing=trial=="vault"; step()
		p.grounded=true; p.velocity=Vector3.ZERO; p.traversing=false
		if trial!="no_floor": p.soles.contacts+=1
		if trial=="teleport": p.global_position.x+=8.
		step(); settle()
		check(pulses.size()==int(trial=="real"),"landing: "+trial)
	check(pulses==[[4,Rumble.LAND]],"only the supported hard landing")
	start()
	var v=Rider.new(); p.traversing=true
	c.rides.riders[1]={"v":v}; step()
	v.motion.speed=0.; step(); v.bump=.84; step()
	v.bump=0.; v.motion.speed=8.; step()
	v.generation+=1; v.motion.speed=0.; v.bump=.84; step()
	check(pulses.is_empty(),"handbrake, slow scrape, or a newly received vehicle")
	v.bump=0.; v.motion.speed=6.; step()
	v.motion.speed=0.; v.bump=.84; step(); settle(); v.bump=.84; step()
	check(pulses==[[4,Rumble.BUMP]],"a single actual chassis strike, not a held throttle")

func wheel():
	start()
	var v=Rider.new(); v.car=true; p.traversing=true
	v.motion={"speed":7.2,"gear":1,"skid":0.}
	c.rides.riders[1]={"v":v,"seat":1}; step()
	v.motion.gear=2; v.motion.speed=9.; v.motion.skid=.63; step()
	c.rides.riders[1].seat=0; step()
	v.generation+=1; v.motion.gear=3; v.motion.speed=12.; step()
	check(pulses.is_empty(),"passenger, driver handoff and new trip stay quiet")
	v.motion.gear=2; v.motion.speed=9.; v.motion.skid=.28; step()
	check(pulses.is_empty(),"no pulse on engine braking or a straight stop")
	v.motion.gear=3; v.motion.speed=11.; step(); settle()
	v.motion.skid=.55; step(); settle(); v.motion.skid=.8; step()
	check(pulses==[[4,Rumble.SHIFT],[4,Rumble.SLIP]],"one shift and one grip loss, no continuous rumble")
	v.motion.skid=.15; v.motion.speed=0.; v.bump=.45; step()
	check(pulses.size()==3 and pulses[-1]==[4,Rumble.BUMP],"driver still feels the chassis hit")
	c.rides.riders.clear(); p.traversing=false

func socket():
	start()
	c.public.five_day.event="D3-05"
	# Start on a deformed work pose as a joining player might.
	var driver=preload("res://scripts/campaign/frame_driver.gd")
	driver.feel(p,1,0,true,0,1); step()
	driver.feel(p,2,2,true,0,1); step()
	driver.feel(p,1,1,false,2,3); step()
	driver.feel(p,1,1,true,1,1); step()
	driver.feel(p,1,1,true,1,2); step()
	check(pulses.is_empty(),"no click on join, neighbour, changed hardware, held stop or backswing")
	driver.feel(p,1,1,true,0,1); step()
	for i in 23: step()
	driver.feel(p,1,1,true,2,3); step()
	check(pulses==[[4,Rumble.SOCKET],[4,Rumble.SOCKET]],"two real strokes on a single socket")
	p.set_meta("community_impact",777); step()
	check(pulses.size()==3 and pulses[-1]==[4,Rumble.HURT],"an impact can interrupt the driver")
	settle()
	game.ui_block=true; driver.feel(p,1,1,true,0,1); step()
	game.ui_block=false; step()
	c.public.five_day.event="D3-06"; driver.feel(p,1,1,true,2,3); step()
	check(pulses.size()==3,"no feedback in bag or after work")

func timing():
	start()
	for i in 6:
		match i:
			0: c.session_clock_epoch+=1
			1: p.trail_revision+=1
			2: p.position_revision+=1
			3: c.public.total_time-=3.
			4: c.public.total_time+=20.
			5: p=Hero.new(); game.local_player=p
		p.set_meta("community_impact",i+10); step(); step()
	check(pulses.is_empty(),"reload, correction, clock discontinuity and a new player resample silently")
	for hz in [30,60,120]:
		start()
		for i in hz:
			if i in [0,int(.4*hz),int(.6*hz)]: p.set_meta("community_impact",i+1)
			step(1./hz)
		check(pulses==[[4,Rumble.HURT],[4,Rumble.HURT]],"wall-time refractory interval at "+str(hz)+" Hz")

func _initialize():
	if DisplayServer.get_name()=="headless":
		check(not Rumble.new()._hardware(game,4),"headless build gate")
	probe.played.connect(func(id,pulse): pulses.append([id,pulse]))
	probe.cancelled.connect(func(id): stops.append(id))
	if "--cars" in OS.get_cmdline_user_args(): wheel()
	else:
		gates(); survival(); contacts(); wheel(); socket(); timing()
	probe.stop()
	print("FIELD_RUMBLE ",checks," checks ",failures," failures")
	quit(1 if failures else 0)
