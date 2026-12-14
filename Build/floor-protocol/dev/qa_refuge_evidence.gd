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
	r.c={"map":null,"public":data,"model":{"data":data},"game":{"players":{1:profile}},"member_tokens":{1:"local"},"phone_power":Link.new()}
	check(r.approaches(s)==["entry"],"a missing yard lens cannot be offered")
	data.cameras.yard={"online":true}
	check(r.approaches(s)==["entry"],"the first clear approach takes priority")
	s.repelled.append("well_watcher")
	check(r.approaches(s)==["entry","yard"],"both clear approaches are selectable")
	data.cameras.entry.online=false
	check(r.approaches(s)==["yard"],"offline lens isn't offered even after clearance")
	data.cameras.entry.online=true; s.repelled.erase("well_watcher")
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
	var echo=Pressure.Echo
	var entrance=door.duplicate()
	data.five_day.world.laundry={"beats":[720,1030,1860]}
	var beats=echo.replies(data.five_day)
	check(beats.size()==3 and is_equal_approx(beats[1]-beats[0],.31) and is_equal_approx(beats[2]-beats[1],.83),"the same uneven intervals return at the door")
	check(echo.calling(entrance,data.five_day,10.) and echo.calling(entrance,data.five_day,11.7),"quiet gap follows the borrowed taps")
	check(not echo.calling(entrance,data.five_day,12.5) and entrance.reply_at==10. and entrance.strength==100,"waiting never repeats the greeting or consumes a hit")
	entrance.reply_at=-1.
	check(not echo.calling(entrance,data.five_day,13.),"a diverted visitor never continues at an empty entrance")
	for garage in [false,true]:
		var duration=0.
		for count in 3:
			entrance.strength=100-count*2
			duration+=echo.interval(entrance,garage)
		check(is_equal_approx(duration,6.),"asymmetric beats preserve the pressure budget")
	for field in ["reply_at","pressed_by"]:
		var bad=s.duplicate(true); bad.doors.front[field]=NAN
		check(not Pressure.valid(bad),"reject invalid catch state: "+field)
	var spare=preload("res://scripts/campaign/five_day_hatch_brace.gd")
	var ending={"event":"D5-04","done":{"cache":true},"world":{"hatch_brace":{"mode":"ready"},"reserve":{"goods":{"parts":1}}}}
	check(not spare.available(ending),"final pin materials cannot be offered for the optional brace")
	ending.world.reserve.goods.parts=2
	check(spare.available(ending),"finished cache with surplus reveals the spare")
	ending.world.hatch_brace.mode="installed"
	check(not spare.available(ending),"installed brace loses its take action")
	actor.position=r.OUTSIDE.front
	check(not r.guard("delay").is_empty(),"returning resident invalidates the old observation immediately")
	actor.free()
	print("REFUGE_EVIDENCE ",checks," checks ",failures," failures")
	quit(1 if failures else 0)
