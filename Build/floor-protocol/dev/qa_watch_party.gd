extends SceneTree
## The host takes receipts from deliberate reads. No video decoder or map.
const TV=preload("res://scripts/campaign/five_day_tv.gd")
const State=preload("res://scripts/campaign/campaign_state.gd")

class Viewer extends RefCounted:
	var downed=false
	var hidden=false
	var traversing=false

class Chapter extends RefCounted:
	var model=State.new()
	var game={"authority":true,"practice":false,"players":{1:Viewer.new(),7:Viewer.new()}}
	var member_tokens={1:"owner",7:"guest"}
	var warnings=[]
	func send_message(_id: int,text: String): warnings.append(text)

class Room extends RefCounted:
	var c
	var receipts=0
	var answers=[]
	func commit(): receipts+=1
	func finish_task(event: String,task: String,who: Dictionary):
		answers.append(State.FiveDay.act(c.model,event,task,who))

var c=Chapter.new()
var room=Room.new()
var tv=TV.new()
var checked=0
var failed=[]

func _initialize(): call_deferred("exercise")

func check(ok: bool,note: String):
	checked+=1
	if not ok:
		failed.append(note)
		print("FAIL ",note)

func tick(dt=.25):
	c.model.data.total_time+=dt
	tv.tick(dt)

func start():
	c.model.begin_five_day(26141227)
	State.FiveDay.enter(c.model,"D5-01")
	c.model.data.five_day.world={}
	room.c=c
	tv.w=room
	tv.c=c
	tv.initialize("D5-01")

func exercise():
	start()
	var s=tv.state()
	var shots=tv.programme_shots()
	var origin=float(s.elapsed)
	tv.request(1,"signoff","yes")
	check(shots.size()==12 and s.elapsed==origin and c.model.tv_lamps.is_empty(),"no vote without a visible tuner")
	for page in shots.size():
		for peer in [1,7]: tv.request(peer,"read",str(page))
		var frames=ceili(TV.read_time(shots[page])/.25)
		for step in frames:
			if step==frames-1:
				tv.request(7,"signoff","yes")
				check(tv.receipt(7).seen.size()==page and c.model.tv_lamps.is_empty(),"no early lamp on cue %d"%page)
			for peer in [1,7]: tv.request(peer,"pulse",str(page))
			tick()
		check(tv.receipt(1).seen.size()==page+1 and tv.receipt(7).seen.size()==page+1,"two timed receipts on cue %d"%page)
	check(tv.qualified(1) and tv.qualified(7) and room.receipts==24,"all real receipts")
	check(not s.finished and s.elapsed<TV.LEAD+tv.duration(),"personal digest does not advance the broadcast")
	tv.request(1,"end_reading","")
	tv.request(7,"signoff","invalid")
	check(not s.finished and tv.panel_lights().is_empty(),"a host cannot use the offline command")
	tv.request(1,"signoff","yes")
	tv.request(1,"signoff","yes")
	check(not s.finished and c.model.tv_lamps==[1],"a repeated request still lights just one lamp")
	var view=c.model.public_view().five_day.world.broadcast
	check(view.get("lamps",[])==[1] and not s.has("lamps") and TV.valid(s),"confirmation is not a save receipt")
	view.get("lamps",[]).clear()
	check(c.model.tv_lamps==[1],"the public lights do not alias the host")
	tv.request(1,"signoff","no")
	check(c.model.tv_lamps.is_empty() and not s.finished,"withdraw consent")
	tv.request(1,"signoff","yes")
	tv.request(1,"stop","")
	tv.request(1,"signoff","yes")
	check(c.model.tv_lamps.is_empty(),"closing the set cancels consent")
	tv.request(1,"read","11")
	tv.request(1,"signoff","yes")
	tv.request(1,"read","2")
	check(c.model.tv_lamps.is_empty(),"changing the channel cancels consent")
	tv.request(1,"signoff","yes")
	tick(.8)
	tv.request(1,"pulse","2")
	tv.request(7,"pulse","11")
	check(c.model.tv_lamps.is_empty() and tv.live_reader(1) and tv.live_reader(7),"a delayed heartbeat restores the display, not consent")
	tv.request(1,"signoff","yes")
	c.game.players[1].downed=true
	tick()
	c.game.players[1].downed=false
	check(c.model.tv_lamps.is_empty() and not tv.live_reader(1),"a downed viewer cannot keep a vote")
	tv.request(1,"read","11")
	tv.request(7,"signoff","yes")
	c.member_tokens[7]="newcomer"
	tick()
	check(not tv.qualified(7) and not tv.sessions.has(7) and c.model.tv_lamps.is_empty(),"a replacement cannot inherit a receipt or lamp")
	c.member_tokens[7]="guest"
	tv.request(7,"read","11")
	tv.request(1,"signoff","yes")
	c.game.players.erase(7)
	tick()
	check(not s.finished and c.model.tv_lamps.is_empty() and not tv.sessions.has(7),"disconnect needs a fresh decision")
	c.game.players[7]=Viewer.new()
	tv.request(7,"read","11")
	tv.request(1,"pulse","11")
	tv.request(7,"signoff","yes")
	check(c.model.tv_lamps==[7] and not s.finished,"returning player sees no inherited consent")
	tv.request(1,"signoff","yes")
	tv.request(1,"signoff","yes")
	tick()
	check(s.finished and c.model.tv_lamps.is_empty() and not s.has("lamps"),"unanimous current viewers sign off")
	check(room.answers.size()==1 and room.answers[0].ok and c.model.data.five_day.done.has("broadcast"),"authoritative narrative task accepted once: "+str(room.answers))
	check(c.warnings.is_empty() and TV.valid(s),"no narrative guard bypass or invalid save")
	start()
	tick(TV.LEAD+tv.duration())
	check(tv.state().finished and not tv.guard().is_empty() and room.answers.size()==1,"live expiry still requires all receipts")
	print("WATCH_PARTY checks=",checked," failures=",failed.size())
	quit(0 if failed.is_empty() else 1)
