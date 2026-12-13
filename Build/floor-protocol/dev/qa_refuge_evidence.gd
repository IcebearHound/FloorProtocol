extends SceneTree
## Host timing boundaries, using synthetic pulses and two known positions.
## The rendered route in qa_last_room checks actual movement and live pixels.
const Pressure=preload("res://scripts/campaign/five_day_refuge_pressure.gd")
class Viewer:
	var downed=false
	var hidden=false
	var traversing=false
	var captured=false
class Link:
	func state(_id): return {"level":82}
	func household_link(_id): return true
class World:
	var actors={"siege_0":Node3D.new()}
	var commits=0
	func commit(): commits+=1
var failures=0
var checks=0
func check(ok: bool,title: String):
	checks+=1
	if not ok: failures+=1; print("FAIL ",title)

func _initialize():
	var world=World.new()
	var r=Pressure.new()
	var door={"strength":100,"charge":0,"fraction":0,"uses":0,"hit_at":-100,"breached":false}
	var s={"alarm_seconds":3,"repelled":["siege_0"],"viewed":[],"doors":{"front":door.duplicate(),"garage":door.duplicate()}}
	var data={"stage":"home","day":5,"power":100,"cameras":{"entry":{"online":true}},"total_time":0.,
		"five_day":{"event":"D5-04","world":{"refuge_pressure":s}}}
	var profile=Viewer.new()
	r._world=weakref(world)
	r.c={"map":null,"model":{"data":data},"game":{"players":{1:profile}},"member_tokens":{1:"local"},"phone_power":Link.new()}
	var actor=world.actors.siege_0
	actor.position=r.OUTSIDE.front
	r.viewed(1,"start","entry")
	check(r.sessions.has(1),"the powered live observation opens a host session")
	for i in range(1,11):
		data.total_time=i*.25
		r.viewed(1,"pulse","entry")
	check(s.viewed.is_empty(),"watching an occupied approach does not count")
	actor.position+=Vector3.RIGHT*4
	for i in range(11,19):
		data.total_time=i*.25
		r.viewed(1,"pulse","entry")
	check(s.viewed.is_empty(),"the clock starts only when the path clears")
	data.total_time+=.25; r.viewed(1,"pulse","entry")
	check(s.viewed==["entry"] and world.commits==1,"two uninterrupted clear seconds register once")
	check(not r.guard("delay").is_empty(),"clear imagery alone cannot replace the stops")
	s.doors.front.breached=true; s.doors.front.strength=0
	check(not r.guard("delay").is_empty(),"the intact entrance still needs a stop")
	s.doors.garage.uses=1
	check(Pressure.valid(s) and r.guard("delay").is_empty(),"a ruined entrance does not require an impossible first use")
	actor.position=r.OUTSIDE.front
	check(not r.guard("delay").is_empty(),"returning resident invalidates the old observation immediately")
	actor.free()
	print("REFUGE_EVIDENCE ",checks," checks ",failures," failures")
	quit(1 if failures else 0)
