extends SceneTree
## Bounded optical/rules fixture. Visibility count is injected; this does not
## render or certify the real aperture, crowd placement, or full story.
const State=preload("res://scripts/campaign/campaign_state.gd")
const Rules=preload("res://scripts/campaign/five_day_rules.gd")
class FixturePlayer extends Node3D:
	var downed=false
	var hidden=false
	var traversing=false
class FixtureGame extends RefCounted:
	var authority=true
	var players={}
class Handset extends RefCounted:
	var powered=true
	var held=true
	func voice_online(_id: int) -> bool: return powered
	func carried(_id: int) -> bool: return held
class Residence extends RefCounted:
	func inside_home(_c,at: Vector3) -> bool: return at.x<0.
class FixtureContext extends RefCounted:
	var game=FixtureGame.new()
	var phone_power=Handset.new()
	var residential_space=Residence.new()
	var model=State.new()
	var public={}
	var member_tokens={1:"a".repeat(64),2:"b".repeat(64)}
	var targets={}
	var map: Node3D
	var map_kind="home"
	var ORIGIN=Vector3.ZERO
	var messages=[]
	func send_message(_id: int,line: String,_kind: String=""): messages.append(line)
class FixtureSiege extends "res://scripts/campaign/five_day_siege.gd":
	var count=3
	func visible_count() -> int: return count
class FixtureWorld extends "res://scripts/campaign/five_day_world.gd":
	var effects=0
	var transitions=0
	func apply_world_effect(_event: String,_task: String,_who: Dictionary): effects+=1
	func dialogue(_event: String,_task: String) -> String: return ""
	func initialize_event(): transitions+=1
	func commit(): c.public=c.model.data.duplicate(true)
var c=FixtureContext.new()
var w=FixtureWorld.new()
var s=FixtureSiege.new()
var p=FixturePlayer.new()
var checks=0
var failures=[]
func _initialize(): call_deferred("run")
func check(ok: bool,label: String):
	checks+=1; print("PASS " if ok else "FAIL ",label)
	if not ok: failures.append(label)
func reset_fixture():
	c.model.begin_five_day(412); Rules.enter(c.model,"D5-01")
	c.model.data.total_time=10.0
	c.model.data.five_day.world={}
	c.model.data.five_day.world.siege={"deployed":true,"observed":{}}
	c.model.data.five_day.world.broadcast={"elapsed":0.0,"finished":false,"receipts":{}}
	p.position=Vector3(-8.75,.57,-17.6); p.downed=false; p.hidden=false; p.traversing=false
	c.game.players={1:p}; c.game.authority=true; c.map_kind="home"
	w.effects=0; w.transitions=0; c.messages=[]
	s.sessions={}; s.count=3; w.tv.cinema_sessions={}; w.tv.sessions={}; w.interaction.reset(); w.commit()
func pulse(token: String=""):
	s.sessions[1]={"token":c.member_tokens[1] if token.is_empty() else token,"at":float(c.model.data.total_time)}

func handset_checks():
	reset_fixture()
	var tv=w.tv
	tv.state().elapsed=tv.LEAD+1.
	p.position=Vector3(4,.5,1)
	tv.request(1,"cinema","")
	check(not tv.receiving(1),"outdoors cannot claim a television")
	c.phone_power.held=false
	tv.request(1,"cinema","phone")
	check(not tv.receiving(1),"a docked or dropped handset cannot start a session")
	c.phone_power.held=true
	tv.request(1,"cinema","phone")
	tv.request(1,"cinema_pulse","window")
	tv.tick(.2); s.tick(.2)
	check(tv.receiving(1) and not tv.cinematic_viewer(1) and not tv.observing_street(1),"mobile reception outside confers neither shelter nor a watch at home")
	check(tv.receipt(1).seconds.size()==1 and tv.receipt(1).seen.is_empty() and s.state().observed.is_empty(),"only the time actually aired reaches this member")
	var heard=tv.receipt(1).seconds.duplicate()
	c.phone_power.powered=false
	tv.request(1,"cinema_pulse",""); tv.tick(.2)
	check(not tv.receiving(1) and tv.receipt(1).seconds==heard,"loss of power or signal ends listening")
	c.phone_power.powered=true
	tv.request(1,"cinema_pulse","window")
	check(not tv.receiving(1),"a stale pulse cannot resume reception")
	p.position=Vector3(-3,.5,1)
	tv.request(1,"cinema","phone")
	tv.request(1,"cinema_pulse","")
	check(tv.cinematic_viewer(1) and not tv.observing_street(1),"indoor security feeds do not count as the aperture")
	tv.request(1,"cinema_stop","")
	check(not tv.receiving(1),"closing a phone releases the session")

func uninterrupted_programme():
	reset_fixture()
	var tv=w.tv
	tv.initialize("D5-01")
	tv.request(1,"cinema","")
	check(tv.state().elapsed==tv.LEAD and absf(tv.remaining(tv.state())-147.564)<.001,"start directly on the 1.3x programme")
	for frame in 590:
		c.model.data.total_time+=.25
		tv.request(1,"cinema_pulse","")
		tv.tick(.25)
	check(not tv.state().finished and tv.remaining(tv.state())<.07,"still on air after 147.5 seconds")
	c.model.data.total_time+=.1
	tv.request(1,"cinema_pulse","")
	tv.tick(.1)
	check(tv.state().finished and tv.qualified(1) and c.model.data.five_day.done.has("broadcast"),"an uninterrupted single feed earns the broadcast without inspecting incidents")
	check(s.state().observed.is_empty() and c.model.data.five_day.event=="D5-01","no fabricated street observation")

func observe(seconds: float):
	for i in ceili(seconds/.25):
		c.model.data.total_time+=.25; pulse(); s.tick(.25)
func captions():
	var speech=""
	var last=0.
	var aligned=true
	var cues=w.tv.Media.manifest().clips.main.cues
	for cue in cues:
		aligned=aligned and cue[0]>=last and cue[1]>cue[0] and cue[2].count("\n")<=1
		aligned=aligned and w.tv.Media.caption(cue[0])==cue[2]
		last=cue[1]
		speech+=cue[2].replace("\n","")
	check(aligned and cues.size()==36 and last<=w.tv.duration(),"36 cue boundaries match speech onsets with no overlap or three-line blocks")
	check(speech==w.tv.Film.text("day",c.model.data.five_day.codes).replace("\n",""),"complete live transcript including SAFE-07 survives the supplied edit")
	check(w.tv.Media.caption(6.).is_empty() and w.tv.Media.caption(6.1)=="这里是国家应急广播。" and w.tv.Media.caption(12.835).is_empty(),"intro and actual pauses hide subtitles")
	var codes=w.tv.Media.codes()
	codes.notice="TEST-OLD"
	var retained=true
	for shot in w.tv.Film.shots(codes):
		var original=w.tv.Film.format_text(shot.narration,codes)
		var previous=""
		var rebuilt=""
		for i in original.length():
			var fragment=w.tv.cinema.legacy_phrase({"subtitle":original,"progress":(i+.5)/original.length()})
			if fragment!=previous: rebuilt+=fragment
			previous=fragment
		retained=retained and rebuilt==original
	check(retained and w.tv.Film.duration(codes)==191.,"legacy cuts retain their own transcript and clock")

func run():
	root.add_child(p); w.c=c; w.siege=s; s.c=c; s._world=weakref(w)
	w.tv.c=c; w.tv.w=w; w.interaction.setup(w)
	handset_checks()
	uninterrupted_programme()
	reset_fixture()
	captions()
	var task=Rules.find_task(c.model.data,"siege")
	check(w.interaction.automatic("D5-01",task),"siege is an automatic optical fact")
	check(w.interaction.primary("five_siege_window").is_empty(),"no manual siege registration remains primary")
	check(not s.guard(1).is_empty(),"unobserved deployed crowd remains guarded")
	s.state().deployed=false
	check(not s.guard(1).is_empty(),"undeployed crowd cannot be accepted")
	s.state().deployed=true; s.count=2; pulse(); s.tick(.25)
	check(s.state().observed.is_empty(),"fewer than three visible actors grants no observation")
	s.count=3; pulse("wrong-identity"); s.tick(.25)
	check(s.state().observed.is_empty(),"wrong token grants no observation")
	pulse(); c.model.data.total_time+=.7; s.tick(.25)
	check(s.state().observed.is_empty(),"stale heartbeat grants no observation")
	p.position+=Vector3(3,0,0); pulse(); s.tick(.25)
	check(s.state().observed.is_empty(),"gap observation still requires surveyed two-metre position")
	p.position=Vector3(-8.75,.57,-17.6)
	for property in ["downed","hidden","traversing"]:
		p.set(property,true); pulse(); s.tick(.25)
		check(s.state().observed.is_empty(),property+" player grants no observation")
		p.set(property,false)
	observe(1.75)
	check(not s.guard(1).is_empty(),"1.75 seconds cannot complete two-second observation")
	observe(.25)
	check(s.guard(1).is_empty(),"real pulse accumulation reaches two-second guard")
	w.interaction.tick(.1)
	check(c.model.data.five_day.event=="D5-01" and w.effects==0,"optical evidence alone cannot bypass broadcast prerequisite")
	var who={"id":1,"online":[1],"station":"living_window","token":c.member_tokens[1]}
	w.finish_task("D5-01","siege",who)
	check(c.model.data.five_day.event=="D5-01" and w.effects==0,"real finish_task also rejects missing narrative prerequisite")
	c.model.data.five_day.done.broadcast=true; w.commit(); p.downed=true
	w.interaction.tick(.1)
	check(w.effects==0,"automatic acceptance still rejects downed observer with prior evidence")
	p.downed=false; c.game.players[2]=p
	s.state().observed[c.member_tokens[2]]=2.0
	w.interaction.tick(.1)
	check(c.model.data.five_day.event=="D5-02","broadcast plus actual observation naturally advances to D5-02")
	check(w.effects==1 and w.transitions==1,"two qualified identities cannot apply outcome twice in one tick")
	check(c.model.data.five_day.history.count("D5-01")==1,"narrative transition is recorded exactly once")
	check(c.model.wallet_actor.is_empty(),"automatic transaction releases its wallet ownership")
	w.finish_task("D5-01","siege",who)
	check(w.effects==1,"stale event completion cannot repeat production effects")
	reset_fixture(); p.position=Vector3.ZERO
	w.tv.state().elapsed=w.tv.LEAD+1
	w.tv.request(1,"cinema_pulse","window"); s.tick(.25)
	check(s.state().observed.is_empty(),"window pulse cannot create a viewing session")
	w.tv.cinema_sessions[1]={"token":c.member_tokens[1],"at":float(c.model.data.total_time),"origin":p.position}
	w.tv.request(1,"cinema_pulse","window"); s.count=2; s.tick(.25)
	check(s.state().observed.is_empty(),"inset and blocked view cannot credit observation")
	s.count=3; s.tick(.25)
	w.tv.request(1,"cinema_pulse",""); s.tick(.25)
	check(s.state().observed[c.member_tokens[1]]==.25,"only time at the live aperture counts")
	w.tv.request(1,"cinema_pulse","window"); c.model.data.total_time+=.7
	w.tv.request(1,"cinema_pulse","window"); s.tick(.25)
	check(s.state().observed[c.member_tokens[1]]==.25 and not w.tv.cinematic_viewer(1),"an expired pulse cannot reopen the port")
	reset_fixture(); p.position=Vector3.ZERO
	w.tv.cinema_sessions[1]={"token":c.member_tokens[1],"at":float(c.model.data.total_time),"origin":p.position}
	w.tv.state().elapsed=w.tv.LEAD+w.tv.duration()-.2
	w.tv.request(1,"cinema_pulse","window")
	w.tv.state().elapsed+=.25; w.tv.request(1,"cinema_pulse","window")
	check(w.tv.observing_street(1),"eye stays at the port through the end of the programme")
	w.tv.request(1,"cinema_pulse","")
	w.tv.request(1,"cinema_pulse","window")
	check(not w.tv.observing_street(1),"cannot open a new port during the closing shot")
	w.tv.state().elapsed=w.tv.LEAD+w.tv.duration()+w.tv.TAIL
	check(not w.tv.observing_street(1),"observation stops at the last frame")
	reset_fixture(); s.sessions={}; p.position=Vector3.ZERO
	w.tv.state().elapsed=w.tv.LEAD+w.tv.duration()+3
	w.tv.cinema_sessions[1]={"token":c.member_tokens[1],"at":float(c.model.data.total_time),"origin":p.position}
	s.tick(.25)
	check(float(s.state().observed.get(c.member_tokens[1],0))==.25,"official cinematic window shot observes away from avatar gap position")
	w.tv.cinema_sessions[1].token="wrong-identity"; s.tick(.25)
	check(float(s.state().observed[c.member_tokens[1]])==.25,"cinematic identity mismatch cannot add observation")
	w.tv.cinema_sessions[1]={"token":c.member_tokens[1],"at":float(c.model.data.total_time)-.7,"origin":p.position}; s.tick(.25)
	check(float(s.state().observed[c.member_tokens[1]])==.25,"stale official cinematic heartbeat cannot add observation")
	w.tv.cinema_sessions[1]={"token":c.member_tokens[1],"at":float(c.model.data.total_time),"origin":p.position}
	w.tv.state().elapsed=w.tv.LEAD+w.tv.duration()+2.9; s.tick(.25)
	check(float(s.state().observed[c.member_tokens[1]])==.25,"cinematic travel before fixed window shot grants no observation")
	w.tv.state().elapsed=w.tv.LEAD+w.tv.duration()+3; s.count=2; s.tick(.25)
	check(float(s.state().observed[c.member_tokens[1]])==.25,"cinematic also requires three visible actors")
	s.count=3
	for i in 7:
		c.model.data.total_time+=.25; w.tv.cinema_sessions[1].at=float(c.model.data.total_time); s.tick(.25)
	c.model.data.five_day.done.broadcast=true; w.commit(); w.interaction.tick(.1)
	check(c.model.data.five_day.event=="D5-02" and w.effects==1,"complete official optical shot advances without return-to-window or E")
	check(preload("res://scripts/campaign/five_day_siege.gd").valid(s.state()),"existing siege save schema remains valid")
	reset_fixture()
	var shot_ids=[]
	for shot in w.tv.programme_shots(): shot_ids.append(int(shot.id))
	check(shot_ids.size()==12,"bounded broadcast fixture uses current twelve-section official programme")
	w.tv.receipt(1).seen=shot_ids.duplicate()
	w.tv.state().elapsed=w.tv.LEAD+w.tv.duration()-1
	w.tv.tick(.1)
	check(not c.model.data.five_day.done.has("broadcast") and not c.model.data.five_day.holds.has("broadcast"),"all sections cannot bypass unfinished full programme")
	w.tv.state().elapsed=w.tv.LEAD+w.tv.duration()
	w.tv.receipt(1).seen=shot_ids.slice(1); w.tv.tick(.1)
	check(not c.model.data.five_day.done.has("broadcast") and w.effects==0,"finished film with eleven sections remains guarded")
	check(w.tv.receipt(1).seen==shot_ids.slice(1),"automatic guard does not fill missing receipt sections")
	w.tv.receipt(1).seen=shot_ids.duplicate(); c.game.players[2]=p; w.tv.tick(.1)
	check(not c.model.data.five_day.done.has("broadcast"),"new online member without programme receipt blocks team completion")
	w.tv.receipt(2).seen=shot_ids.slice(1); w.tv.tick(.1)
	check(not c.model.data.five_day.done.has("broadcast"),"missing section in another online identity also blocks completion")
	w.tv.receipt(2).seen=shot_ids.duplicate(); w.tv.tick(.1)
	check(c.model.data.five_day.done.has("broadcast") and w.effects==1,"finished full film and both complete receipts automatically submit once")
	check(c.model.data.five_day.event=="D5-01","automatic broadcast alone still waits for actual outdoor observation")
	w.tv.tick(.1); w.tv.request(1,"confirm","")
	check(w.effects==1 and w.transitions==1,"repeated programme ticks and legacy confirm cannot repeat completed broadcast")
	s.state().observed[c.member_tokens[1]]=2.0; w.interaction.tick(.1)
	check(c.model.data.five_day.event=="D5-02" and w.effects==2,"automatic broadcast then qualified optical fact naturally advances once")
	w.tv.tick(.1); w.tv.request(1,"confirm","")
	check(w.effects==2,"old broadcast state cannot submit after narrative transition")
	reset_fixture(); w.tv.state().elapsed=w.tv.LEAD+w.tv.duration()
	w.tv.receipt(1).seen=shot_ids.duplicate(); p.hidden=true; w.tv.tick(.1)
	check(not c.model.data.five_day.done.has("broadcast"),"no incapacitated identity is used for automatic broadcast submission")
	p.hidden=false; w.tv.receipt(1).seen=shot_ids.slice(1)
	w.tv.request(1,"read","0")
	var read_seconds=maxf(4,str(w.tv.programme_shots()[0].narration).length()/12.0)
	for i in ceili(read_seconds/.25)+1:
		c.model.data.total_time+=.25; w.tv.request(1,"pulse",""); w.tv.tick(.25)
	check(w.tv.receipt(1).seen.size()==12 and c.model.data.five_day.done.has("broadcast") and w.effects==1,"real timed missing-page session completes receipt and auto-submits without registration")
	p.free()
	print("SIEGE_OPTICAL_OUTCOME ",checks," checks ",failures.size()," failures; injected visibility, no rendered-world claim")
	quit(0 if failures.is_empty() else 1)
