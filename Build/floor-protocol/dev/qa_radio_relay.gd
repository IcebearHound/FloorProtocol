extends SceneTree
## Exercise real reads, pulses, custody, shared clock, save shape and expiry
## without a map. Deliberate reads only; no proximity listening in this fixture.
const Band=preload("res://scripts/campaign/radio_sideband.gd")
const State=preload("res://scripts/campaign/campaign_state.gd")
const Film=preload("res://scripts/campaign/five_day_broadcast.gd")
class Receiver extends "res://scripts/campaign/five_day_refuge_radio.gd":
	func nearby(_id: int,_key: String) -> bool: return false
class Chapter extends RefCounted:
	const Domestic=preload("res://scripts/campaign/domestic.gd")
	var game={"authority":true,"players":{1:true,8:true}}
	var member_tokens={1:"host",8:"guest"}
	var model=State.new()
class World extends RefCounted:
	const Rules=preload("res://scripts/campaign/five_day_rules.gd")
	var out={}
	var commits=0
	var refuge_radio
	func commit(): commits+=1
	func request_context(id: int,_station: String) -> Dictionary: return {} if id in out else {"id":id}

var c=Chapter.new()
var w=World.new()
var r=Receiver.new()
var f={}
var failures=[]
var count=0

func check(ok: bool,title: String):
	count+=1
	print("PASS " if ok else "FAIL ",title)
	if not ok: failures.append(title)

func _initialize(): call_deferred("run")

func tick(host: String="",guest: String="",steps: int=1):
	for i in steps:
		if host!="": r.request(1,"pulse","radio:"+host)
		if guest!="": r.request(8,"pulse","radio:"+guest)
		c.model.data.total_time+=.1
		State.FiveDay.tick(c.model,.1,c.game.players.keys())
		r.tick(.1)

func check_morning_set():
	# A carried receiver is not a source at the shelf, even with the original
	# cell still installed. A second player may put it back for the group.
	var trip=preload("res://scripts/campaign/five_day_evacuation.gd").new()
	trip.c=c; trip._world=weakref(w); w.refuge_radio=r
	f.event="E-01"; f.done={}; f.world.evacuation={"observations":{}}
	c.model.data.flags.radio_location="packed"
	c.model.data.physical_items={"members":{"1":"host","8":"replacement"},"bags":{"replacement":{"radio":1}}}
	check("队友" in trip.guard("E-01","radio",1) and not r.powered(c.model.data),"a packed set sends the host to its actual custodian instead of granting a copy")
	c.model.data.flags.radio_location="bathroom"
	c.model.data.physical_items.bags.clear()
	f.world.reserve.radio_cell=false
	check("储备箱" in trip.guard("E-01","radio",1) and r.recovery(c.model.data,1).key=="five_lower_stock","a silent receiver returns to the battery slot")
	f.world.reserve.radio_cell=true
	check(r.in_use(c.model.data) and trip.guard("E-01","radio",1).is_empty(),"E is reserved while the working set still has a slip to copy")
	f.done.radio=true
	check(not r.in_use(c.model.data),"after copying the shared slip either player can pack the set")

func run():
	c.model.begin_five_day(572091)
	State.FiveDay.enter(c.model,"D5-05")
	f=c.model.data.five_day; f.world={}
	r.c=c; r._world=weakref(w)
	c.model.data.flags.radio_location="bathroom"; f.world.reserve={"radio_cell":true,"gear":{},"goods":{}}
	r.initialize()
	f.elapsed=r.length("wire"); f.wire_finished_at=f.elapsed; f.done={"wire":true,"archive":true,"radio":true}
	var deadline=f.elapsed+Film.correction_delay(f)
	check(r.valid(r.state()) and Band.parts(f)==0,"original read format without a tuner counter is supported")
	for invalid in [-1,3.5,4,"3",true]:
		var bad=r.state().duplicate(true); bad.fragments=invalid
		check(not r.valid(bad),"invalid relay counter blocked: "+str(invalid))
	r.request(1,"read","radio"); r.request(8,"read","radio")
	var first=str(Band.peak(f,0))
	tick("watch","watch",10)
	check(Band.parts(f)==0 and not r.sessions[1].watch,"a pair of watch packets cannot invent a reception")
	var baseline=f.elapsed
	f.done.erase("archive")
	tick("wait","wait",3)
	check(is_equal_approx(f.elapsed-baseline,.3) and r.votes()==0,"skipping the leak cannot bypass comparing both actual sources")
	f.done.archive=true
	baseline=f.elapsed; tick("wait","50",3)
	check(is_equal_approx(f.elapsed-baseline,.3) and r.votes()==1,"only one radio is ready; the team still hears ordinary time")
	baseline=f.elapsed; tick("wait","wait",3)
	check(is_equal_approx(f.elapsed-baseline,1.8) and r.votes()==2 and Band.parts(f)==0 and not c.model.has_fact(Band.FACT),"all listeners can stay on the public station; the separate leak is not solved")
	baseline=f.elapsed; f.world.false_platform={"opened":true}; tick("wait","wait",3)
	check(is_equal_approx(f.elapsed-baseline,.3) and r.votes()==0,"no fast-forward with an open hatch")
	f.world.erase("false_platform"); f.branches.broadcast_choice="descend"
	baseline=f.elapsed; tick("wait","wait",2)
	check(is_equal_approx(f.elapsed-baseline,.2) and r.votes()==0,"the committed descent cannot be bypassed")
	f.branches.erase("broadcast_choice")
	tick(first,first,4); tick("100","0",2); tick(first,first,4)
	check(Band.parts(f)==0,"searching past the peak interrupts stability")
	tick(first,first,6)
	check(Band.parts(f)==1 and w.commits==1,"both receivers hear the same first fragment, with one shared commit")
	f.world.false_platform={"opened":true}
	tick(str(Band.peak(f,1)),"",11)
	check(Band.parts(f)==1,"no more fragments with hatch open")
	f.world.erase("false_platform")
	for i in [1,2]: tick(str(Band.peak(f,i)),"0",11)
	check(Band.parts(f)==3 and c.model.has_fact(Band.FACT) and w.commits==3,"host can finish shared recording independently")
	r.request(8,"read","radio") # rejoin after absence during hatch check
	var before=f.elapsed
	tick("watch","0",10)
	check(is_equal_approx(f.elapsed-before,1.0),"one listener cannot move a companion's clock")
	tick("watch","watch",2)
	check(is_equal_approx(f.elapsed-before,2.8),"unanimous current listeners advance the narrative clock")
	before=f.elapsed; w.out[8]=true
	tick("watch","watch",3)
	check(not r.sessions.has(8) and is_equal_approx(f.elapsed-before,.3),"loss of reach revokes consent before advancing time")
	w.out.clear(); r.request(8,"read","radio"); tick("watch","watch",2)
	c.member_tokens[8]="replacement"; before=f.elapsed; tick("watch","watch",3)
	check(not r.sessions.has(8) and is_equal_approx(f.elapsed-before,.3),"new identity at the same peer address must explicitly join")
	r.request(8,"read","radio"); tick("watch","watch",1); tick("watch","",9)
	check(not r.sessions.has(8),"silent remote listener cannot hold consent")
	r.request(8,"read","radio"); tick("watch","watch",1); f.world.reserve.radio_cell=false; before=f.elapsed; tick("watch","watch",3)
	check(r.sessions.is_empty() and is_equal_approx(f.elapsed-before,.3),"loss of power cancels both votes")
	f.world.reserve.radio_cell=true; r.request(1,"read","radio"); r.request(8,"read","radio")
	f.done.erase("archive"); before=f.elapsed; tick("watch","watch",3)
	check(is_equal_approx(f.elapsed-before,.3),"the daytime comparison cannot be bypassed")
	f.done.archive=true
	for i in 180:
		tick("watch","watch")
		if f.correction_published: break
	check(f.correction_published and f.elapsed>=deadline and f.elapsed<=deadline+.1001,"publication remains tied to the stored programme time")
	check(r.receipt(1).correction==0 and r.receipt(8).correction==0 and not f.done.has("correction"),"no invented playback credit or task completion for either listener")
	check_morning_set()
	print("RADIO_RELAY checks=",count," failures=",failures)
	quit(0 if failures.is_empty() else 1)
