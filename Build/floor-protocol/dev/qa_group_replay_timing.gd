extends SceneTree
## Production replay panel/visuals and World.transact session/time guards.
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
class Game extends RefCounted:
	var authority=true
	var players={}
	var local_player
class Context extends RefCounted:
	var model=State.new()
	var public={}
	var game=Game.new()
	var dialogue_audio={"current":{}}
	var Reach=ReachStub.new()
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
			var session=world.group_visit.replay_sessions.get(1,{})
			requests.append({"at":float(model.data.total_time),"elapsed":float(model.data.total_time)-float(session.get("at",model.data.total_time)),"age":world.group_visit.replay_age,"before_done":model.data.five_day.done.has("camera")})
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
	func finish_task(event: String,task: String,who: Dictionary):
		if not group_visit.guard(event,task,who).is_empty(): return
		var response=Rules.act(c.model,event,task,who)
		if response.ok and task=="camera": c.finished_at=float(c.model.data.total_time)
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
func reset_case(count: int=6):
	for node in c.panel_body.get_children(): node.free()
	c.model.begin_five_day(7412); Rules.enter(c.model,"D4-01")
	c.model.data.total_time=1094.466666666
	c.model.data.five_day.done={"ask":true,"callback":true}
	var image=Image.create_empty(4,4,false,Image.FORMAT_RGB8); image.fill(Color(.2,.4,.6))
	var jpeg=Marshalls.raw_to_base64(image.save_jpg_to_buffer(.72)); var frames=[]
	for i in count: frames.append({"at":1000+i*1.3,"jpeg":jpeg})
	c.model.data.five_day.world={"actors":{},"preparation":{"boarding":{"east":true}},"group_visit":{"frames":frames,"slit_progress":0}}
	c.public=c.model.public_view(); c.paused=false; c.failure=false; c.Reach.reachable=true
	c.requests=[]; c.pending=[]; c.async_confirm=false; c.publish_after=-1; c.finished_at=-1
	w.group_visit.replay_sessions.clear(); c.panel.show()
	check(w.group_visit.panel("five_group_replay") and w.group_visit.textures.size()==count,"production panel decodes captured JPEGs")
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
	reset_case(); ordered_step(469)
	check(c.requests.size()==1 and not host_done(),"first ordinary visible submission reproduces host-before-clock rejection")
	if not c.requests.is_empty(): print("GROUP_FIRST_SUBMIT ",c.requests[0]," threshold=",maxf(6,1.3*6))
	check(w.group_visit.replay_age>=7.8 and float(c.requests[0].elapsed)<maxf(6,1.3*6),"visual age passes original threshold while host elapsed is still one tick short")
	check(not w.group_visit.replay_submitted,"rejected request is not marked publicly confirmed")
	ordered_step(35)
	check(host_done() and c.public.five_day.done.has("camera") and c.requests.size()==2,"ordinary visible playback retries and preserves actual production camera outcome")
	check(w.group_visit.replay_submitted,"submitted flag follows public done confirmation")
	var request_count=c.requests.size(); ordered_step(180)
	check(c.requests.size()==request_count,"confirmed playback sends no further requests")
	reset_case(); c.async_confirm=true; ordered_step(610)
	check(host_done() and c.public.five_day.done.has("camera") and w.group_visit.replay_submitted,"delayed client delivery and public acknowledgement eventually confirm")
	check(c.requests.size()>=3 and c.requests.size()<=5,"unacknowledged client requests remain bounded during delayed public state")
	var spaced=true
	for i in range(1,c.requests.size()): spaced=spaced and float(c.requests[i].at)-float(c.requests[i-1].at)>=.5-.000001
	check(spaced,"asynchronous confirmation retries are spaced at least half a second")
	request_count=c.requests.size(); ordered_step(120)
	check(c.requests.size()==request_count,"client stops retries after public acknowledgement")
	reset_case(); ordered_step(120); var age=w.group_visit.replay_age
	c.panel.hide(); ordered_step(600)
	check(w.group_visit.replay_age==age and c.requests.is_empty() and not host_done(),"hidden panel does not count host elapsed as visible watching")
	c.panel.show(); ordered_step(120); c.paused=true; age=w.group_visit.replay_age; var host_time=float(c.model.data.total_time)
	ordered_step(600)
	check(w.group_visit.replay_age==age and float(c.model.data.total_time)==host_time and not host_done(),"normal Chapter pause stops both clocks before incomplete watching can finish")
	c.paused=false; ordered_step(120)
	check(c.requests.is_empty() and not host_done(),"six seconds of actual visible watching still falls below six-frame threshold")
	ordered_step(145)
	check(host_done(),"resumed visible watching completes only after original threshold")
	reset_case(); w.group_visit.replay_feed.hide(); ordered_step(600)
	check(w.group_visit.replay_age==0 and c.requests.is_empty() and not host_done(),"invisible optical feed never accrues watching or submits")
	reset_case(); c.Reach.reachable=false; ordered_step(550)
	check(not host_done() and not w.group_visit.replay_submitted,"production request context still rejects lost computer reach")
	c.Reach.reachable=true; ordered_step(35)
	check(host_done(),"restored reach permits next ordinary automatic retry")
	reset_case(); w.group_visit.replay_sessions[1].token="b".repeat(64); ordered_step(550)
	check(not host_done() and not w.group_visit.replay_submitted,"unchanged host guard rejects mismatched identity token")
	w.group_visit.replay_sessions[1].token=c.member_tokens[1]; ordered_step(35)
	check(host_done(),"matching original identity permits retry")
	reset_case(); w.group_visit.replay_sessions[1].station="phone"; ordered_step(550)
	check(not host_done(),"unchanged host guard rejects mismatched replay station")
	w.group_visit.replay_sessions[1].station="computer"; ordered_step(35)
	check(host_done(),"matching original station permits retry")
	reset_case()
	var deck=w.group_visit.replay_deck
	deck.toggle(); ordered_step(550)
	check(not host_done() and w.group_visit.replay_age==0,"pausing the deck alone does not earn evidence")
	deck.select(5); deck.toggle(); ordered_step(80)
	check(not host_done(),"jumping to the end is not a full playback")
	deck.restart(); ordered_step(512)
	check(host_done(),"a full pass still works on old JPEGs without motion marks")
	reset_case()
	var rows=c.model.data.five_day.world.group_visit.frames
	rows[0].subjects=[[58,90],[74,93],[86,88]]
	rows[2].subjects=[[150,110],[165,115],[180,111]]
	for bad in ["0:74:90:2:300:80","0:74:90:0:58:90","0:74:90:1:165:115","0:74:90:9:165:115","0:74:90:2:165:nan"]:
		c.request("five_group_confirm","D4-01/camera/"+bad,"computer")
		check(not host_done(),"reject wrong position, duplicate, missing metadata or malformed pair: "+bad)
	var answer="D4-01/camera/2:165:115:0:74:90"
	w.group_visit.replay_sessions[1].token="old"
	c.request("five_group_confirm",answer,"computer")
	check(not host_done(),"a valid pair still needs the original viewer")
	w.group_visit.replay_sessions[1].token=c.member_tokens[1]
	c.Reach.reachable=false
	c.request("five_group_confirm",answer,"computer")
	check(not host_done(),"cannot file the pair away from the original computer")
	c.Reach.reachable=true
	c.request("five_group_confirm",answer,"computer")
	check(host_done(),"two actual subjects at different positions can be filed in reverse order")
	deck=w.group_visit.replay_deck
	deck.set_frames(rows,w.group_visit.textures)
	ordered_step(2)
	var original_count=c.requests.size()
	for code in [KEY_RIGHT,KEY_RIGHT,KEY_A,KEY_A,KEY_ENTER]:
		tap(deck,code)
	check(deck.credited and deck.marks.size()==1 and not deck.playing,"keyboard can still inspect after credit")
	for code in [KEY_LEFT,KEY_LEFT,KEY_A,KEY_A,KEY_A,KEY_A,KEY_A,KEY_A,KEY_A,KEY_A,KEY_W,KEY_ENTER]:
		tap(deck,code)
	check(deck.comparing and deck.marks[0][0]==0 and c.requests.size()==original_count,"archived inspection sorts without rewriting a filed result")
	reset_case()
	rows=c.model.data.five_day.world.group_visit.frames
	rows[0].subjects=[[58,90],[114,93],[156,88]]
	rows[0].boxes=[[36,51,44,98],[99,60,30,70],[146,55,20,66]]
	deck=w.group_visit.replay_deck
	deck.set_frames(rows,w.group_visit.textures)
	deck.mark(Vector2(300,60))
	check(not host_done() and c.requests.is_empty(),"empty pixels cannot identify the trio")
	for bad in ["person:0:3","person:1:0","person:-1:1","person:0:bad"]:
		c.request("five_group_confirm","D4-01/camera/"+bad,"computer")
		check(not host_done(),"reject an absent frame or person: "+bad)
	deck.mark(Vector2(38,53))
	check(host_done() and deck.watched==0 and deck.recognized.has(Vector2i(0,0)),"one click inside the box, away from the torso, confirms three people together")
	check(not c.model.data.five_day.world.group_visit.has("pair"),"recognition alone does not invent a comparison")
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
	reset_case(1)
	ordered_step(410)
	check(not host_done() and w.group_visit.replay_sessions.is_empty(),"a phone opened on one early image is not a complete recording")
	var growing=c.model.data.five_day.world.group_visit.frames
	for i in range(1,6): growing.append({"at":1000+i*1.3,"jpeg":growing[0].jpeg})
	c.public=c.model.public_view()
	ordered_step(2)
	check(w.group_visit.textures.size()==6 and w.group_visit.replay_age<.1 and w.group_visit.replay_sessions.has(1),"while open, late frames start a fresh full session")
	ordered_step(505)
	check(host_done(),"early viewer can file the complete footage without closing and reopening")
	c.panel.free(); c.targets.computer.free(); p.free()
	w.group_visit.restore(); w.group_visit.c=null; w.c=null; c.world=null
	print("GROUP_REPLAY_TIMING ",checks," checks ",failures.size()," failures; actual production replay/session guards, injected reach/JPEGs and delayed transport")
	quit(0 if failures.is_empty() else 1)
