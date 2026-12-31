extends SceneTree
## Production motion deck, host pixel validation and asynchronous receipts.
## Injected reach, JPEGs and players; no full map, ENet or footage-readability claim.
const State=preload("res://scripts/campaign/campaign_state.gd")
const Rules=preload("res://scripts/campaign/five_day_rules.gd")
const Evidence=preload("res://scripts/campaign/optical_evidence.gd")
const DT=1.0/60.0
class Inventory extends RefCounted:
	func amount(_key,_player): return 0
class Player extends Node3D:
	var downed=false
	var hidden=false
	var traversing=false
	var inventory=Inventory.new()
class ReachStub extends RefCounted:
	const RANGE=preload("res://scripts/interaction_reach.gd").RANGE
	var reachable=true
	func accessible(_player,_target,reach: float=RANGE): return reachable and reach==RANGE
class PowerStub extends RefCounted:
	var level=60.
	var held=true
	func level_for(_id): return level
	func carried(_id): return held
	func can_operate(_id): return true
class Game extends RefCounted:
	var authority=true
	var players={}
	var local_player
class Context extends RefCounted:
	const RESIDENT_SKINS=["a","b","c"]
	var map: Node3D
	var model=State.new()
	var public={}
	var game=Game.new()
	var dialogue_audio={"current":{}}
	var Reach=ReachStub.new()
	var phone_power=PowerStub.new()
	var switchboard
	var member_tokens={1:"a".repeat(64)}
	var targets={}
	var paused=false
	var failure=false
	var modal_key="five_group_replay"
	var panel: Control
	var panel_body: Control
	var world
	var requests=[]
	var pending=[]
	var async_confirm=false
	var publish_after=-1.0
	var finished_at=-1.0
	var messages=[]
	func close_panel(): panel.hide()
	func label(text,_size):
		var node=Label.new(); node.text=text; return node
	func send_message(_id,text,_kind=""): messages.append(text)
	func request(action,value,station):
		if action=="five_group_confirm":
			requests.append({"at":float(model.data.total_time),"value":value,"station":station})
			if async_confirm:
				pending.append({"at":float(model.data.total_time)+.1,"action":action,"value":value,"station":station}); return
		world.transact(1,action,value,station)
		public=model.public_view()
	func deliver():
		for packet in pending.duplicate():
			if float(model.data.total_time)>=float(packet.at):
				world.transact(1,packet.action,packet.value,packet.station); pending.erase(packet)
		if async_confirm and finished_at>=0 and publish_after<0: publish_after=float(model.data.total_time)+1.5
		if publish_after>=0 and float(model.data.total_time)>=publish_after: public=model.public_view()
class World extends "res://scripts/campaign/five_day_world.gd":
	func enabled() -> bool: return true
	func commit(): c.public=c.model.public_view()
	func finish_task(event: String,task: String,who: Dictionary):
		if not group_visit.guard(event,task,who).is_empty(): return
		var response=Rules.act(c.model,event,task,who)
		if response.ok and task=="camera":
			c.model.data.five_day.world.group_visit["scan"]=who.motion_scan
			c.finished_at=float(c.model.data.total_time)
var c=Context.new()
var w=World.new()
var p=Player.new()
var checks=0
var failures=[]
func _initialize(): call_deferred("run")
func check(ok: bool,title: String):
	checks+=1; print("PASS " if ok else "FAIL ",title)
	if not ok: failures.append(title)
func host_done() -> bool: return c.model.data.five_day.done.has("camera")
func tap(deck,code: Key):
	var key=InputEventKey.new()
	key.physical_keycode=code; key.pressed=true
	deck.key_input(key); key.pressed=false; deck.key_input(key)
func film() -> Array:
	var image=Image.create_empty(384,216,false,Image.FORMAT_RGB8)
	image.fill(Color(.2,.4,.6))
	var jpeg=Marshalls.raw_to_base64(image.save_jpg_to_buffer(.81))
	var tile=Image.create_empty(160,120,false,Image.FORMAT_RGB8)
	tile.fill(Color(.9,.2,.1))
	var frames=[]
	for i in 6:
		var shot={"at":1000+i*.1,"jpeg":jpeg,"extension":1. if i in [2,3] else 0.,
			"subjects":[[58,90],[114,93],[156,88]],"boxes":[[36,51,44,98],[99,60,30,70],[146,55,20,66]]}
		if i==2:
			shot.jpeg=Marshalls.raw_to_base64(tile.save_jpg_to_buffer(.81))
			shot["tile"]=[0,25,40]
		frames.append(shot)
	return frames

func reset_case(count: int=6,station: String="computer",called: bool=true):
	for node in c.panel_body.get_children(): node.free()
	c.model.begin_five_day(7412); Rules.enter(c.model,"D4-01")
	c.model.data.total_time=1094.466666666
	c.model.data.five_day.done={"ask":true}
	if called: c.model.data.five_day.done["callback"]=true
	var frames=film().slice(0,count)
	c.model.data.five_day.world={"actors":{},"preparation":{"boarding":{"east":true}},"group_visit":{"frames":frames,"sealed":count==6,"age":8.,"slit_progress":0}}
	c.phone_power.level=60.; c.phone_power.held=true
	w.group_visit.replay_station=station
	c.public=c.model.public_view(); c.paused=false; c.failure=false; c.Reach.reachable=true
	c.requests=[]; c.pending=[]; c.async_confirm=false; c.publish_after=-1; c.finished_at=-1
	w.group_visit.replay_sessions.clear(); c.panel.show()
	check(w.group_visit.panel("five_group_replay") and w.group_visit.replay_deck.stamps.size()==count and w.group_visit.replay_deck.feed.texture!=null,"panel indexes and decodes the recording")
func ordered_step(count: int):
	for i in count:
		# Chapter.tick: pause exits first, World visuals precede host total_time.
		if c.paused or c.failure: continue
		w.group_visit.visuals(DT)
		c.model.data.total_time+=DT
		c.deliver()
func run():
	root.add_child(p); c.game.players={1:p}; c.game.local_player=p
	c.targets.computer=Node3D.new(); root.add_child(c.targets.computer)
	c.panel=Control.new(); root.add_child(c.panel); c.panel_body=Control.new(); c.panel.add_child(c.panel_body)
	c.world=w; w.c=c; w.group_visit.c=c; w.group_visit.w=w; w.interaction.setup(w)
	reset_case(6,"computer",false)
	var deck=w.group_visit.replay_deck
	deck.select(2); deck.mark(Vector2(38,53))
	check(c.requests.is_empty() and w.group_visit.replay_sessions.is_empty() and not host_done(),"an open monitor cannot replace the interrupted callback")
	c.model.data.five_day.done["callback"]=true; c.public=c.model.public_view(); ordered_step(1)
	check(w.group_visit.replay_sessions.has(1) and deck.ready_to_mark,"the same open viewer unlocks on callback")
	deck.restart(); ordered_step(620)
	check(c.requests.is_empty() and not host_done(),"no amount of visible looping is evidence")
	var age=deck.cursor
	c.panel.hide(); ordered_step(80); deck.mark(Vector2(38,53))
	check(deck.cursor==age and c.requests.is_empty(),"a hidden viewer neither plays nor submits")
	c.panel.show(); c.paused=true; ordered_step(90)
	check(deck.cursor==age,"pausing the chapter stops the viewer")
	c.paused=false; tap(deck,KEY_SPACE); ordered_step(69)
	check(not deck.playing and deck.cursor==age,"Space pauses at the cursor")
	deck.seek(.035); deck.mark(Vector2(58,90))
	check(deck.index==0 and c.requests.is_empty(),"a visible person in a normal frame is not evidence")
	tap(deck,KEY_RIGHT); tap(deck,KEY_RIGHT)
	check(deck.index==2 and deck.anomaly(),"two single steps find the first anomalous frame")
	var image=deck.image.get_image()
	check(image.get_size()==Vector2i(384,216) and image.get_pixel(58,90).r>.75 and image.get_pixel(0,0).b>.4,"random seek restores a changed region over its full base exposure")
	deck.mark(Vector2(178,60))
	check(not host_done() and c.requests.is_empty(),"empty pixels in an abnormal frame never count")
	var answer="D4-01/camera/motion:2:38:53"
	for bad in ["", "/0:58:90:2:114:93","/person:2:0","/motion:0:38:53","/motion:2:300:60","/motion:-1:38:53","/motion:7:38:53","/motion:2:38:nan","/motion:2:384:53","/motion:2:38:53/extra"]:
		c.request("five_group_confirm","D4-01/camera"+bad,"computer")
		check(not host_done(),"host rejects a passive, old, normal, missed or malformed proof: "+bad)
	var session=w.group_visit.replay_sessions[1]
	session.token="old"; c.request("five_group_confirm",answer,"computer")
	check(not host_done(),"a hit needs the viewer's original identity")
	session.token=c.member_tokens[1]; session.station="phone"
	c.request("five_group_confirm",answer,"computer")
	check(not host_done(),"a phone session cannot be submitted as a computer")
	session.station="computer"; c.Reach.reachable=false
	c.request("five_group_confirm",answer,"computer")
	check(not host_done(),"the desk must still be within reach")
	c.Reach.reachable=true; c.requests.clear()
	deck.mark(Vector2(38,53)); ordered_step(1)
	check(host_done() and deck.credited and deck.scan==[2,0] and c.requests.size()==1,"one click just inside a measured corner saves that person and frame")
	check(not c.model.data.five_day.world.group_visit.has("pair"),"no second position is invented")
	check(not deck.ready_to_mark and Rules.objective(c.public)==Rules.DECISIONS.visitors,"a filed scan leaves the doorstep decision, not a second scan prompt")
	tap(deck,KEY_RIGHT); tap(deck,KEY_D); tap(deck,KEY_ENTER)
	check(c.requests.size()==1 and deck.scan==[2,0],"review cannot overwrite a filed frame")
	reset_case(6,"phone")
	deck=w.group_visit.replay_deck
	c.phone_power.level=0.; c.request("five_group_confirm",answer,"phone")
	check(not host_done(),"a depleted phone cannot submit")
	c.phone_power.level=60.; c.phone_power.held=false; c.request("five_group_confirm",answer,"phone")
	check(not host_done(),"a dropped phone cannot submit")
	c.phone_power.held=true; c.requests.clear(); c.async_confirm=true
	deck.seek(.33); tap(deck,KEY_D); tap(deck,KEY_D); tap(deck,KEY_ENTER); ordered_step(18)
	deck.mark(Vector2(38,53))
	check(host_done() and not deck.credited and c.requests.size()==1,"a second click while awaiting a public answer does not resubmit")
	ordered_step(110)
	check(deck.credited and deck.scan==[3,1] and deck.index==3 and not deck.playing and c.requests.size()==1,"the delayed receipt freezes the selected person on the handset")
	var shots=[
		{"camera":"yard","phase":"approach","jpeg":"a","subjects":[[75,89]]},
		{"camera":"yard","phase":"shutter","jpeg":"b","subjects":[[110,124]]},
		{"camera":"garage","phase":"garage","jpeg":"c","subjects":[[165,117]]},
		{"camera":"garage","phase":"inner","jpeg":"d","subjects":[]}]
	check(Evidence.possible(shots,false) and not Evidence.possible(shots.slice(0,2),false),"night investigation needs both locations")
	check(Evidence.hit_box(Evidence.still_boxes(shots[2],false),Vector2(165,117))==0 and Evidence.still_boxes(shots[3],false).is_empty(),"legacy chest coordinates give a box only on the occupied still")
	for bad in ["0:75:89:1:110:124","0:75:89:3:165:117","0:75:89:2:12:30"]:
		check(Evidence.validate(shots,bad,false).is_empty(),"reject same camera, missing person or empty wall: "+bad)
	check(Evidence.validate(shots,"2:165:117:0:75:89",false)==[[0,75,89],[2,165,117]],"garage and yard are filed in chronological order")
	reset_case(1,"phone")
	ordered_step(90)
	check(not host_done() and w.group_visit.replay_sessions.is_empty(),"one early image is not a complete recording")
	c.model.data.five_day.world.group_visit.frames.append_array(film().slice(1))
	c.public=c.model.public_view(); ordered_step(2)
	deck=w.group_visit.replay_deck
	check(deck.stamps.size()==6 and w.group_visit.replay_sessions.has(1) and not host_done(),"late frames unlock the existing viewer without automatic credit")
	deck.select(2); deck.mark(Vector2(155,90)); ordered_step(1)
	check(host_done() and deck.scan==[2,2],"an early phone viewer can identify without reopening")
	w.group_visit.resume_arrival()
	check(c.model.data.five_day.world.group_visit.scan==[2,2],"loading a solved visit preserves its scan")
	reset_case()
	var day=c.model.data.five_day
	day.world.group_visit.erase("sealed")
	day.branches.visitors="open"
	w.group_visit.resume_arrival()
	check(day.world.actors.is_empty() and not host_done(),"a legacy admission never restarts the visit or invents a scan")
	day.branches.erase("visitors")
	w.group_visit.resume_arrival()
	var recording=day.world.group_visit
	check(day.done.has_all(["ask","callback"]) and w.group_visit.all_phase("arriving") and recording.frames.is_empty(),"only an unfinished legacy walk is recaptured; the call is retained")
	var shot=film()[0]
	shot.erase("jpeg")
	var next=shot.duplicate(true)
	next.at+=.08; next.extension=1.
	var recorder=w.group_visit
	recorder.readbacks=[{"id":11,"row":shot,"last":false},{"id":12,"row":next,"last":true}]
	var exposure=Image.create_empty(384,216,false,Image.FORMAT_RGB8)
	exposure.fill(Color(.81,.32,.1))
	recorder._receive_optical_frame("entry",12,exposure)
	check(recording.frames.is_empty() and not recording.sealed,"an early GPU response cannot reorder the recording")
	recorder._receive_optical_frame("entry",11,exposure)
	check(recording.sealed and recording.frames.size()==2 and recording.frames[1].tile[0]==0 and recording.frames[1].at>recording.frames[0].at,"the ordered reply seals a full exposure and its patch")
	recorder._receive_optical_frame("entry",11,exposure)
	check(recording.frames.size()==2 and recorder.readbacks.is_empty(),"an expired frame cannot append twice")
	# A sealed pair can contain a real anomaly, but is still too short for
	# the three-sample session guard. It must not strand the handset.
	c.public=c.model.public_view()
	check(recorder.Motion.abnormal(recording.frames[1]) and recorder.Motion.missed(recording),"an abnormal pair is not a usable motion recording")
	check(not Rules.available(c.public,Rules.find_task(c.public,"camera")) and Rules.available(c.public,Rules.find_task(c.public,"reject")) and "隔门" in Rules.objective(c.public),"missing motion does not send the player to a dead end")
	recorder.resume_arrival()
	check(day.done.has_all(["ask","callback"]) and day.world.group_visit.frames.is_empty() and not day.world.group_visit.sealed,"an unfinished short exposure can be recaptured without repeating the call")
	reset_case(1,"phone")
	day=c.model.data.five_day
	day.world.group_visit.sealed=true; c.public=c.model.public_view()
	ordered_step(1)
	deck=w.group_visit.replay_deck
	check(not deck.ready_to_mark and "隔门" in deck.caption.text and w.group_visit.replay_sessions.is_empty(),"once a partial clip seals the panel stops promising more frames")
	reset_case()
	day=c.model.data.five_day
	check(Rules.available(c.model.data,Rules.find_task(c.model.data,"reject")) and not host_done(),"turning visitors away is still an independent decision")
	check("Tab" in Rules.objective(c.public),"the interrupted call points at the phone monitor")
	deck=w.group_visit.replay_deck
	c.async_confirm=true
	deck.select(2); deck.mark(Vector2(38,53))
	check(deck.awaiting>0. and c.pending.size()==1,"the requested frame is in flight")
	day.branches.visitors="reject"; day.done.reject=true
	c.public=c.model.public_view()
	ordered_step(200)
	check(not host_done() and not deck.ready_to_mark and not deck.credited and not deck.retry_view and deck.awaiting==0.,"a concurrent refusal retires the pending scan without a retry or evidence")
	Rules.enter(c.model,"D4-03")
	day=c.model.data.five_day
	day.done={"wake":true}; day.world.intrusion={"frames":shots,"inner_broken":true}
	c.phone_power.held=false
	w.transact(1,"five_intrusion_view","start","phone")
	check(w.intrusion.replay_sessions.is_empty(),"a dropped phone cannot start the garage recording")
	c.phone_power.held=true; c.phone_power.level=0.
	w.transact(1,"five_intrusion_view","start","phone")
	check(w.intrusion.replay_sessions.is_empty(),"a dead phone cannot start the garage recording")
	c.phone_power.level=60.
	w.transact(1,"five_intrusion_view","start","phone")
	check(w.intrusion.replay_sessions.has(1),"a recovered powered phone starts the garage recording")
	c.panel.free(); c.targets.computer.free(); p.free()
	w.group_visit.restore(); w.group_visit.c=null; w.c=null; c.world=null
	print("GROUP_REPLAY_TIMING ",checks," checks ",failures.size()," failures; actual production replay/session guards, injected reach/JPEGs and delayed transport")
	quit(0 if failures.is_empty() else 1)
