extends SceneTree
## Reproduce the same street contact with only the sightline, the rattle
## location and the runner changed. Move is recorded before pathfinding.
const Hunter=preload("res://scripts/campaign/five_day_pursuit.gd")

class Walker extends Node3D:
	var peer_id=1
	var downed=false
	var hidden=false
	var captured=false
	var crouching=false
	var traversing=false
	var lift_riding=false
	var hopping=false
	var velocity=Vector3.ZERO
	var travel_speed=0.
	func restrained() -> bool: return false
	func near(goal: Vector3,r: float):
		return global_position.distance_to(goal)<r

class Street:
	var c
	var game
	var vitals
	var model={"data":{"total_time":4.,"five_day":{"event":"D1-03"}}}
	var players={}
	var destination=Vector3.INF
	var shutter=false
	func clear_line(_a,b): return not shutter or b.x<=0.
	func team_downed(): return false
	func chase_travel(_body,goal,_delta): destination=goal

var w=Street.new()
var body=Walker.new()
var runner=Walker.new()
var pursuit=Hunter.new()
var state={"target":1,"until":0.,"chasing":true,"hit_at":-1.}
var sound=Vector3(4.,.03,1.)
var failures=[]
var checks=0

func test(ok: bool,why: String):
	checks+=1
	print("PASS " if ok else "FAIL ",why)
	if not ok: failures.append(why)

func hearing(at: Vector3) -> Vector3:
	w.destination=Vector3.INF
	pursuit.hear(w,body,at)
	pursuit.follow(w,body,state,.016)
	w.model.data.total_time+=.6
	return w.destination

func _initialize(): run.call_deferred()

func run():
	root.add_child(body); root.add_child(runner)
	w.c=w; w.game=w; w.vitals=w; w.players[1]=runner
	runner.position=Vector3(0,0,5.)
	test(hearing(sound)==runner.position,"sight beats the metal clink")
	runner.position=Vector3(0,0,-4.)
	w.shutter=true
	test(hearing(sound)==Vector3(0,0,5.),"no luring through closed shutters")
	w.shutter=false
	test(hearing(Vector3(15,0,1))==Vector3(0,0,5.),"too far to hear")
	test(hearing(Vector3(2,4.8,1))==Vector3(0,0,5.),"upstairs cannot pull an actor off a landing")
	runner.velocity=Vector3.FORWARD*4.
	test(hearing(sound)==runner.position,"a nearby sprint still gives you away")
	runner.crouching=true; runner.velocity=Vector3.FORWARD
	test(hearing(sound)==sound,"out of sight and quiet: pursuer turns to the exact impact")
	test(not pursuit.clink.is_finite() and state.target==1,"one hearing, no invented victim")
	var partner=Walker.new(); root.add_child(partner)
	partner.peer_id=2; partner.position=Vector3(0,0,7); w.players[2]=partner
	test(hearing(sound)==partner.position and state.target==2,"cannot pull the pursuer off a visible partner")
	partner.hidden=true
	pursuit.swing={"phase":"windup","id":2}
	pursuit.hear(w,body,sound)
	test(not pursuit.clink.is_finite(),"committed swing cannot be interrupted")
	pursuit.swing={}
	pursuit.hear(w,body,sound)
	w.model.data.total_time+=1.
	pursuit.follow(w,body,state,.016)
	test(w.destination==partner.position,"no stale sound after another script owned the hunter")
	pursuit.hear(w,body,sound)
	pursuit.reset()
	test(not pursuit.trail.is_finite() and not pursuit.clink.is_finite(),"no sound survives reset")
	w.game=null; w.vitals=null; w.c=null
	body.free(); runner.free(); partner.free()
	print("HEARING_RESULT ",checks," ",failures)
	quit(0 if failures.is_empty() else 1)
