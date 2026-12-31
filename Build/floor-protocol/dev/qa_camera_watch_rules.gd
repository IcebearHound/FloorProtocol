extends SceneTree
## Deterministic host-side exercise; no graphics, saves or player profiles.
const Posts=preload("res://scripts/campaign/camera_watch_posts.gd")
const Relay=preload("res://scripts/campaign/camera_watch_relay.gd")
const Shift=preload("res://scripts/campaign/camera_watch_shift.gd")
const Optics=preload("res://scripts/campaign/five_day_surveillance.gd")
const Evidence=preload("res://scripts/campaign/optical_evidence.gd")
const Flow=preload("res://scripts/campaign/camera_watch_flow.gd")
const State=preload("res://scripts/campaign/campaign_state.gd")
const Rules=preload("res://scripts/campaign/five_day_rules.gd")
var checks=0
var failures=0
var line=Relay.new()
var now=0.
var people={}
var posts={}

func check(ok: bool,title: String):
	checks+=1
	if not ok:
		failures+=1; print("FAIL ",title)

func _initialize():
	test_phone_entry()
	test_lure_recovery()
	test_lure_identity()
	test_night_faults()
	line.rng.seed=1157
	var ids=[4273,14,81,5221,7,9,133,72]
	var housing={}
	for i in ids.size(): housing[str(ids[i])]={"slot":i,"room":i%3}
	var totals=[0,3,5,6,7,7,8,8,9]
	for n in range(1,9):
		var mounts=Posts.required(range(mini(3,n)),n)
		check(mounts.size()==totals[n] and mounts.has("garage") and mounts.has("yard"),"required seats for %d"%n)
		var surviving=mounts.duplicate()
		surviving.erase("garage")
		check(surviving.size()>=n,"distinct survivors for %d"%n)
		# Every combination of disconnects after a night's beds were frozen.
		for mask in range(1,1<<n):
			var present=[]
			for i in n:
				if mask&(1<<i): present.push_front(ids[i])
			var assigned=Posts.assign(housing,present)
			check(assigned.size()==present.size(),"full party")
			var taken=[]
			for seat in assigned.values():
				check(seat not in taken and seat in surviving,"distinct installed online feed")
				taken.append(seat)
			if present.size()>1: check(taken.has("post"),"outdoor post never drops off the watch")
			present.reverse()
			check(assigned.keys()==Posts.assign(housing,present).keys(),"order follows bed slots, not arrival")
		if n<2: continue
		posts=Posts.assign(housing,ids.slice(0,n))
		people={}
		for peer in posts: people[peer]="resident"+peer
		for event in Relay.TITLES:
			test_shift(event,n)
			var sites=mounts if event=="D4-02" else mounts.filter(func(k):return k.begins_with("room"))
			var seen=posts.values()
			for peer in posts:
				for key in Flow.distribute(event,posts,peer,sites):
					check(key not in seen,"no duplicate handoffs")
					seen.append(key)
			check(sites.all(func(site):return site in seen),"sweep leaves no blind spot "+event+str(n))
	var f={"event":"D4-02","world":{"preparation":{}}}
	check(not Shift.pending(f,1) and Shift.pending(f,2),"single resident never needs simultaneous feeds")
	f.event="D4-03"
	check(not Shift.pending(f,2),"old night without street mounts keeps its prior objective")
	f.done={}
	f.world.intrusion={"shutter_broken":false,"inner_broken":false,"rooms":[0],"viewed":[]}
	var home={"public":{"five_day":f},"game":{"players":{1:{}}}}
	check(Flow.destination(home).is_empty(),"nightmare is not an invitation to open the monitor")
	f.done.wake=true
	check(Flow.destination(home)=="yard","one resident can watch the shutter from the side yard")
	f.world.intrusion.shutter_broken=true
	check(Flow.destination(home)=="garage","broken shutter moves the shortcut inside")
	var s=f.world.intrusion
	s.frames=[{"camera":"garage","phase":"release","jpeg":"outside","at":9.,"subjects":[[179,93]]}]
	check(not Evidence.recordable(s),"a person still outside the lifting shutter does not count")
	s.frames.append({"camera":"garage","phase":"garage","jpeg":"inside","at":10.,"subjects":[[204,108]]})
	s.crossing_until=11.2
	check(Evidence.entry_index(s.frames)==1 and Evidence.recordable(s),"the actual entry works before the inner door breaks, without a frame quota")
	check(Evidence.entry_sample(s,10.) and Evidence.entry_sample(s,11.2) and not Evidence.entry_sample(s,9.99) and not Evidence.entry_sample(s,11.21),"only DVR exposures during the crossing count")
	var later={"entered_at":10.8,"crossed_exit":true,"crossed_at":29.}
	check(not Evidence.inside(s,later,10.) and Evidence.inside(s,later,11.4) and not Evidence.inside(s,{},10.),"a manual hit can catch the second visitor inside but not credit them outside")
	check(not Evidence.exited(later,28.) and Evidence.exited(later,29.),"only a frame after the correct person's exit can count for the yard")
	later.crossed_exit=false
	check(not Evidence.exited(later,30.),"recalling the alarm invalidates a previous exit")
	s.frames[1].subjects=[]
	check(not Evidence.recordable(s),"an empty garage shot is not a sighting")
	s.frames[1].erase("subjects")
	check(Evidence.recordable(s),"a pre-mark archive still has its entry phase")
	s.frames.append({"camera":"garage","phase":"inner","jpeg":"empty","at":14.,"subjects":[]})
	check(Evidence.entry_index(s.frames)==1 and not Evidence.entry_sample(s,14.),"the last still is not the crossing")
	f.world.intrusion.inner_broken=true
	check(Flow.destination(home)=="garage" and Shift.objective(home).contains("录像"),"solo reload offers the saved garage clip even though the lens is offline")
	home.game.players[2]={}
	check(Flow.destination(home)=="garage","a second player without street lenses can still see the recording")
	f.done.record=true
	check(Flow.destination(home)=="room0" and not Shift.needs_record(f),"unwatched door follows the recording without a relay award")
	for phase in ["garage","inner","stairs","bedrooms"]:
		s.phase=phase
		var sound=Shift.approach_sound(f)
		var brief=preload("res://scripts/campaign/field_brief.gd").story(f,"live")
		check((sound.is_empty() if phase=="bedrooms" else not sound.is_empty() and brief[0]==sound) and Flow.destination(home)=="room0" and s.viewed.is_empty(),"sound tracks "+phase+" without awarding a sighting or changing the Tab camera")
	f.world.preparation.watch={"D4-02":2}
	check(Shift.pending(f,2) and Shift.unchecked(home).is_empty(),"new night still needs the team relay before the door sweep")
	check(is_equal_approx(Optics.monitor_load(f.world.preparation,9),.84) and is_equal_approx(Optics.monitor_load({},9),1.02),"per-device 25 percent power saving")
	f.event="D4-02"
	check(not Shift.pending(f,2) and Shift.pending(f,3),"new day arrival may also take a shift")
	var joined={"public":{"five_day":f},"game":{"players":{1:{},2:{},3:{}}}}
	check(Shift.unchecked(joined).is_empty(),"an old award cannot direct the bigger party to inspect unfitted lenses")
	line.bind("D4-03",posts,people)
	line.board.approaching=true
	pulse(2.)
	check(line.board.phase=="waiting" and line.board.live.size()==8,"the diversion cannot be spent while visitors are on the stairs")
	line.board.approaching=false; pulse(.6)
	check(line.board.phase=="read","last arrival arms the watch")
	var last=line.board.nonce
	people[posts.keys()[0]]="replacement"
	line.bind("D4-03",posts,people)
	check(line.board.phase=="waiting" and line.beats.is_empty(),"a reused network id does not inherit a live pulse")
	pulse(1.6)
	check(line.board.nonce!=last,"a roster change also invalidates in-flight answers")
	pulse(14.)
	check(line.board.phase=="fault","doing nothing triggers the host deadline")
	print("WATCH RELAY ",checks," assertions, ",failures," failures")
	quit(1 if failures else 0)

func test_night_faults():
	var s={"phase":"approach","inner_broken":false,"frames":[]}
	var prep={"backup_connected":true,"backup_seconds":300.,"alarm_energy":100.}
	var f={"event":"D4-03","world":{"intrusion":s,"preparation":prep,"reserve":{"goods":{"battery":1}}},"done":{},"items":{"portable_power":true}}
	var view={"stage":"home","day":4,"seed":41,"power":0.,"five_day":f,"supplies":{"battery":0}}
	var equipment=preload("res://scripts/campaign/five_day_preparation.gd").new()
	var chapter={"public":view,"game":{"local_player":null},"five_day":{"preparation":equipment},"failure":false,"paused":false}
	equipment.c=chapter
	var phone=preload("res://scripts/campaign/five_day_phone.gd").new()
	var entry=view.duplicate(true)
	view.checkpoint=entry
	prep.backup_seconds=0.
	check(Shift.night_fault(view).is_empty(),"do not interrupt the nightmare")
	f.done.wake=true
	check(Shift.night_fault(view)=="backup" and Shift.usable_entry(view,"backup") and "储备箱" in Shift.objective(chapter),"a flat supply leads to the real cell and a charged checkpoint")
	check(phone.entry_page({"c":chapter})=="tasks","an unpowered lens cannot be the phone entry page")
	view.supplies.battery=1
	check(equipment.night_service("backup").key=="pantry" and "厨房" in Shift.objective(chapter),"carrying a spare reveals the kitchen connection")
	view.power=20.
	check(Shift.night_fault(view).is_empty(),"a live alternate route still powers the monitors")
	prep.backup_connected=false
	check(Shift.night_fault(view)=="unplugged" and equipment.night_service("unplugged").key=="five_lower_stock","a removed unit needs its cable, not a new cell")
	prep.backup_connected=true; view.power=0.
	s.inner_broken=true; s.phase="bedrooms"
	check(Shift.night_fault(view)=="clip" and Shift.usable_entry(view,"clip") and "录像" in Shift.objective(chapter),"after the break no battery can recreate missing evidence")
	s.frames.append({"phase":"garage","camera":"garage","jpeg":"saved"})
	check(Shift.night_fault(view).is_empty(),"a real crossing can still be reviewed offline")
	f.done.record=true
	check(Shift.night_fault(view)=="backup","only now is live power required again")
	f.event="D4-04"; f.done={"clear":true,"handoff":true,"outside":true}
	view.spiderbot={"packed":false,"battery":0.}
	check(Shift.night_fault(view)=="robot" and not Shift.usable_entry(view,"robot"),"no trip back to the kitchen after the last exit or rollback into the wrong scene")
	f.done.close=true
	check(Shift.night_fault(view)=="robot","a second resident can seal the doors before the drive ends")
	entry.five_day.event=f.event; entry.spiderbot={"packed":false,"battery":72.}
	check(Shift.usable_entry(view,"robot"),"working robot in same scene")
	f.done.distance=true
	check(Shift.night_fault(view)=="robot" and "Esc" in Shift.objective(chapter),"a flat battery at the last bend still matters until the actual loss")
	view.spiderbot.destroyed=true
	check(Shift.night_fault(view).is_empty(),"no recovery prompt appears during the scripted signal cut")
	view.spiderbot.destroyed=false
	entry.spiderbot.battery=0.
	check(not Shift.usable_entry(view,"robot"),"do not send a player back to the same dead battery")
	f.done.signal=true
	check(Shift.night_fault(view).is_empty(),"the planned loss of signal is not a fault")
	entry.seed=43
	check(not Shift.usable_entry(view,"backup"),"a foreign checkpoint is not an option")

class Resident extends RefCounted:
	var downed=false
	var hidden=false
	var captured=false
	var traversing=false

func test_lure_identity():
	var resident=Resident.new()
	var s={"pilot":7,"pilot_token":"r","uncontrolled":0.}
	var lure=preload("res://scripts/campaign/five_day_lure.gd").new()
	var safety=lure.safety
	check(not safety.update_pilot(s,{7:"r"},{7:resident},16.) and s.uncontrolled==0.,"watching the yard cannot spend a disconnect grace period")
	check(safety.update_pilot(s,{7:"other"},{7:resident},.1) and is_equal_approx(s.uncontrolled,.1),"a new resident at the old number cannot keep the pilot slot")
	check(not safety.update_pilot(s,{84:"r"},{84:resident},.1) and s.pilot==84 and s.uncontrolled==0.,"the same pilot reconnects with a new number")
	resident.captured=true
	check(safety.update_pilot(s,{84:"r"},{84:resident},3.1) and s.uncontrolled>3.,"a captured operator cannot suppress the alarm fallback")
	check(lure.fresh({"at":3.,"pulse":5.8},6.) and not lure.fresh({"at":3.,"pulse":5.2},6.) and not lure.fresh({"pulse":8.},6.),"live observations cannot borrow expired or future heartbeats")
	var model=State.new(); model.begin_five_day(73)
	var world=model.data.five_day.world
	world.lure=s; world.actors={"intruder_0":{"human_target":84,"human_token":"r"}}
	for moving in [false,true]:
		for i in 4: world.actors["extra_"+str(i)]={"moving":moving}
		var snapshot=model.public_view().five_day.world
		check(snapshot.lure.pilot==84 and not snapshot.lure.has("pilot_token") and snapshot.actors.intruder_0.human_target==84 and not snapshot.actors.intruder_0.has("human_token"),"cached and moving projections carry peer numbers only")
		check(s.pilot_token=="r" and world.actors.intruder_0.human_token=="r","publishing cannot erase host identity")

func test_lure_recovery():
	var lure=preload("res://scripts/campaign/five_day_lure.gd").new()
	for room in 3:
		var lower=Vector3(4.4+room*.8,.57,-21.55)
		var route=lure.descent(room,lower)
		check(lure.descent_entry(route,Vector3(6.,3.85,-21.4))==0,"bedroom departure still uses the upper hall")
		var landing=lure.descent_entry(route,Vector3(4.,2.15,-19.3))
		check(route[landing]==Vector3(4.,2.15,-20.),"an interrupted chase rejoins the middle landing")
		check(lure.descent_entry(route,lower+Vector3(-1,0,0))==route.size()-1,"garage return goes to the speaker, never the upper floor")
	var exit_path=[Vector3(-13.6,.57,-25.6),Vector3(-15.6,.15,-25.6),Vector3(-16.5,.15,-22.8),Vector3(-16.5,.15,-17.2)]
	var actor={"phase":"lure_chase","crossed_exit":false,"position":[-16.5,.15,-18.]}
	lure.resume_exit(actor,exit_path,Vector3(-16.5,.15,-18.))
	check(actor.phase=="lure_exit" and actor.lure_leg==3 and not actor.crossed_exit and not actor.has("crossed_at"),"near the shutter a lost chase still owes a real crossing")
	lure.resume_exit(actor,exit_path,Vector3(-16.,.15,-24.))
	check(actor.phase=="lure_exit" and actor.lure_leg==2,"returning to the garage resumes the outbound leg without reversing across a wall")
	actor.crossed_exit=true; actor.crossed_at=11.
	lure.resume_exit(actor,exit_path,exit_path[-1])
	check(actor.phase=="lure_follow" and actor.crossed_at==11.,"a witnessed exit remains valid after a later chase")
	var course=preload("res://scripts/campaign/five_day_robot_practice.gd").new()
	var chase={"world":{"actors":{"intruder_0":actor,"lure_flank_0":{"phase":"flank_wait","position":[60,0,0]}}}}
	var origin=Vector3(-16.5,.15,-18.)
	check(course.tail_gap(chase,origin+Vector3.LEFT*16)==course.ALARM_RADIUS,"exactly at the hearing boundary the pilot must return, flankers do not count")
	var turns=[Vector3(-20,0,-17),Vector3(-28,0,-17),Vector3(-28,0,-5),Vector3(-44,0,-5)]
	check(course.rejoin_leg(Vector3(-28,0,-12),turns,3)==1 and course.rejoin_leg(Vector3(-24,0,-17),turns,3)==0,"manual retreat points to the next bend, not through buildings")
	check(course.rejoin_leg(turns[2],turns,0)==0,"the dial cannot invent recorded turns")
	check(course.back_to_yard(Vector3(-34,0,-5),turns)==[turns[2],turns[1],turns[0]],"an early drive keeps the bends on the way back")
	check(course.back_to_yard(turns[1],turns)==[turns[0]],"do not tell the driver to stop on the turn they have already reached")
	var s={"source":"fixed","epoch":7,"clear_views":["room0"],"heard_lower":true,"bot_sound_seconds":1.6,"pilot":9}
	var prep={"alarm_on":true,"bot_alarm":true,"alarm_energy":0.,"watch":{"D4-04":2}}
	var f={"event":"D4-04","failed":false,"world":{"lure":s,"preparation":prep},"done":{"fixed":true,"watch":true,"clear":true,"bot":true}}
	lure.c={"model":{"data":{"five_day":f}}}
	lure.sessions[9]={"epoch":7}; lure.hearing[9]={"seconds":2.}
	lure.reset_attempt("none")
	check(not prep.alarm_on and not prep.bot_alarm and s.source=="none" and s.clear_views.is_empty() and not s.heard_lower,"a spent cell suspends both cues and invalidates the old all-clear")
	check(f.done=={"fixed":true,"watch":true} and s.bot_sound_seconds==0. and not s.has("pilot") and lure.sessions.is_empty() and lure.hearing.is_empty(),"no stale driver, evidence or partial siren across the outage")
	var equipment=preload("res://scripts/campaign/five_day_preparation.gd").new()
	var view={"five_day":f,"supplies":{"battery":0}}
	var chapter={"public":view,"game":{"local_player":null},"five_day":{"preparation":equipment},"failure":false,"paused":false}
	equipment.c=chapter
	f.world.reserve={"goods":{"battery":1}}
	var job={"id":"clear","station":"bedroom_monitor"}
	var phone=preload("res://scripts/campaign/five_day_phone.gd").new()
	check(Rules.guide_station(f,job)=="fixed_alarm" and phone.entry_page({"c":chapter})=="tasks" and not Shift.alarm_shortcut(f),"an empty alarm cannot direct Tab to an inert switch")
	check(equipment.alarm_service().key=="five_lower_stock" and "储备箱" in Shift.objective(chapter),"unpack a stored cell before servicing the beacon")
	view.supplies.battery=1
	check(equipment.alarm_service().key=="five_fixed_alarm" and "左键" in Shift.objective(chapter),"carrying a cell restores the physical destination")
	view.supplies.battery=0; f.world.reserve.goods.battery=0
	check(equipment.alarm_service().key.is_empty() and "检查点" in Shift.objective(chapter),"no invented spare or useless marker")
	f.done.handoff=true
	check(not Rules.Work.alarm_empty(f) and Rules.guide_station(f,{"id":"outside"})=="phone","the intentional handoff never points back downstairs")
	f.done.erase("handoff")
	prep.alarm_energy=100.
	check(Shift.alarm_shortcut(f) and Rules.guide_station(f,job)=="bedroom_monitor" and "重启" in Rules.action_words(view,job),"replacement restores the remote start, not a fictitious live watch")
	lure.reset_attempt("fixed")
	check(Shift.ready(f) and s.epoch>7 and prep.watch["D4-04"]==2,"a new physical lure retains the earned watch")

func test_phone_entry():
	var model=State.new()
	model.begin_five_day(72)
	var data=model.data; var f=data.five_day
	data.cameras={"garage":{},"yard":{},"room0":{},"room1":{}}
	data.housing={"1":{"slot":0,"room":0}}
	data.spiderbot={"paired":true,"packed":true,"inputs":{}}
	var chapter={"public":data,"paused":false,"failure":false,"channel":"yard",
		"game":{"players":{1:{}},"local_player":null,"multiplayer":OfflineMultiplayerPeer.new()},
		"handbook":{"tracked_place":"","tracked_event":""},
		"task_focus":preload("res://scripts/campaign/task_focus.gd").new()}
	var phone={"c":chapter}
	var story=preload("res://scripts/campaign/five_day_phone.gd").new()
	f.event="D4-02"
	f.world={"preparation":{}}
	check(story.entry_page(phone)=="tasks","the preparation starts on the illustrated checklist")
	for step in ["route","order","pickup","food","water","windows","board_west_front","board_south","board_west","board_north_room","cameras","power","alarm"]:
		f.done[step]=true
	check(story.entry_page(phone)=="home","a packed robot must be deployed in person")
	data.spiderbot.packed=false
	check(chapter.task_focus.current(chapter).id=="cache" and chapter.channel=="yard","no camera or battery detour for a deployed robot")
	check(story.entry_page(phone)=="home","packing the box is a physical job")
	f.event="D4-04"; f.done={"fixed":true}
	f.world={"preparation":{"alarm_on":true},"intrusion":{"rooms":[0,1]},"lure":{"clear_views":["room0"]}}
	check(story.entry_page(phone)=="monitor" and chapter.channel=="room1","solo alarm returns to the unchecked bedroom")
	f.done["clear"]=true
	check(story.entry_page(phone)=="spiderbot" and data.spiderbot.inputs.is_empty(),"opening the feed does not take control")
	f.done.bot=true
	check(story.entry_page(phone)=="monitor" and chapter.channel=="yard" and f.world.preparation.alarm_on,"handoff opens the yard without silencing the alarm")
	f.world.lure.merge({"source":"fixed","route_index":3})
	f.world.preparation.bot_alarm=false
	var job=Rules.find_task(data,"handoff")
	check(story.entry_page(phone)=="spiderbot" and "按 R" in Rules.action_words(data,job),"a silent robot needs a driver even after passing the yard test")
	f.world.preparation.bot_alarm=true; f.world.lure.route_index=2
	check(story.entry_page(phone)=="spiderbot" and "开回侧院" in Rules.action_words(data,job),"offsite handoff returns to the controls, not a blocked switch")
	f.world.lure.route_index=3; f.world.lure.source="bot"; f.world.preparation.alarm_on=false
	f.done.handoff=true; chapter.channel="garage"
	check(story.entry_page(phone)=="monitor" and chapter.channel=="yard","reopening follows the exit")
	f.world.lure.route_index=2
	check(story.entry_page(phone)=="spiderbot" and "回侧院" in Rules.action_words(data,Rules.find_task(data,"outside")),"leaving before a sighting requires driving back, not reopening an empty camera")
	f.world.lure.route_index=3
	f.world.preparation.bot_alarm=false
	check(story.entry_page(phone)=="spiderbot" and data.spiderbot.inputs.is_empty(),"missing outdoor sound takes priority without granting a pilot")
	f.world.preparation.bot_alarm=true
	f.done.outside=true; f.world.lure.route_index=2
	check(story.entry_page(phone)=="spiderbot" and Rules.Work.relay_recovery(f).is_empty(),"after the last sighting the pilot is free to leave for the north lane")
	f.world.lure.pilot=9; chapter.task_focus.reset()
	check(story.entry_page(phone)=="home","the free partner has doors to close")
	f.done.distance=true; f.done.close=true
	check(story.entry_page(phone)=="spiderbot","the last transmission still belongs on the console")
	f.world.preparation.bot_alarm=false
	check("按 R" in Rules.action_words(data,Rules.find_task(data,"signal")),"reaching the distance alone does not retire the siren")
	f.world.lure.source="wreck"
	check(Rules.Work.relay_recovery(f).is_empty(),"never ask the wreck to sound during the last transmission")
	f.done.signal=true
	check(story.entry_page(phone)=="home","repairs never reopen the lost feed")

func pulse(seconds: float,skip=""):
	for step in ceili(seconds/.2):
		now+=.2
		for peer in posts:
			if peer!=skip: line.heartbeat(peer,posts[peer],people[peer],now)
		line.advance(now)

func respond(peer: String,side: int):
	line.answer(peer,posts[peer],people[peer],line.board.nonce,side,now)

func test_shift(event: String,n: int):
	line.bind(event,posts,people)
	var first=posts.keys()[0]; var other=posts.keys()[1]
	pulse(1.4,first)
	line.heartbeat(first,posts[other],people[first],now)
	line.advance(now)
	check(line.board.phase=="waiting","cannot borrow a teammate's feed")
	pulse(1.5)
	var old=line.board.nonce
	check(line.board.phase=="read","all posts staffed "+event+str(n))
	line.answer(first,posts[first],"new occupant",old,1,now)
	check(line.board.answers.is_empty(),"identity bound")
	pulse(1.2,first)
	check(line.board.phase=="waiting","stale watch cannot complete")
	pulse(1.6)
	line.answer(first,posts[first],people[first],old,1,now)
	check(line.board.phase=="read" and line.board.answers.is_empty(),"stale round input rejected")
	respond(first,1 if event=="D4-04" else 1-line.board.clues[first])
	check(line.board.phase=="fault","wrong answer produces shared interruption")
	check(line.board.reason.begins_with(Posts.NAMES[posts[first]]),"the team can locate the failed station")
	pulse(3.4)
	check(line.board.phase=="read","retry without opening another phone")
	if event=="D4-04":
		pulse(3.)
		for peer in posts:
			respond(peer,1)
	else:
		for peer in posts:
			respond(peer,line.board.clues[peer])
			if peer==first:
				respond(peer,1-line.board.clues[peer])
				check(line.board.answers.size()==1 and line.board.phase=="read","one report per station")
		if event=="D4-03":
			check(line.board.phase=="shut" and line.board.incoming.size()==n,"report is only half the night watch")
			pulse(.6)
			for i in n:
				var peer=posts.keys()[i]
				var previous=posts.keys()[i-1]
				check(line.board.incoming[peer].from==posts[previous],"every post receives a different station's sighting")
				var from=line.board.clues[previous]
				respond(peer,1-from if peer in line.board.mirror else from)
	check(line.board.phase=="sealed","all human replies seal "+event+str(n))
	test_story(event,n)
	line.reset()

func test_story(event: String,n: int):
	var model=State.new()
	model.begin_five_day(71)
	var data=model.data; var f=data.five_day
	f.world={"preparation":{}}
	Rules.enter(model,event)
	var prep=f.world.preparation
	var before={"D4-02":"power","D4-03":"record","D4-04":"fixed"}[event]
	var after={"D4-02":"alarm","D4-03":"live","D4-04":"clear"}[event]
	var watch=Rules.find_task(data,"watch"); var next=Rules.find_task(data,after)
	var first=posts.keys()[0]
	data.housing={first:{"slot":0}}
	if event=="D4-02": f.done.cameras=true
	if event=="D4-03": f.done.wake=true
	f.done[before]=true
	check(not Rules.available(data,watch) and Rules.available(data,next),"solo stays on the same story path "+event)
	for peer in posts: data.housing[peer]={"slot":posts.keys().find(peer)}
	if event!="D4-02":
		check(not Rules.available(data,watch) and Rules.available(data,next),"legacy night can continue "+event)
		prep.watch={"D4-02":n}
	f.done.erase(before)
	check(not Rules.available(data,watch),"no cut before "+before)
	f.done[before]=true
	if event=="D4-02":
		check(not watch.required and Rules.available(data,watch) and Rules.available(data,next),"the alarm does not wait for a voluntary shift")
		check(Rules.find_task(data,"fetch").is_empty() and Rules.available(data,Rules.find_task(data,"lure")),"the optional route has no fetch prerequisite")
	else:
		check(watch.required and Rules.available_rows(data)[0].id=="watch" and not Rules.available(data,next),"night objective between "+before+" and "+after)
	check(not Rules.act(model,event,"watch",{"id":int(first),"station":watch.station}).ok,"a plain handset tap is not evidence")
	model.watch_link=line.board.duplicate(true)
	model.watch_link.live.erase(first)
	check(not Rules.settle_watch(model) and not f.done.has("watch"),"a departing peer cannot finish")
	model.watch_link=line.board
	check(Rules.settle_watch(model) and f.done.has("watch") and prep.watch[event]==n,"sealed relay commits a story receipt")
	check(not Rules.settle_watch(model) and Rules.available(data,next) and not Rules.available(data,watch),"one receipt unlocks "+after)
	f.done.erase("watch")
	check(Rules.available(data,next) and not Rules.available(data,watch),"retained award works with a pre-catalog save")
	if event=="D4-02" and n<8:
		f.done.watch=true
		data.housing["7788"]={"slot":n}
		check(Rules.available(data,watch) and Rules.available(data,next),"a new seat reopens only the optional daylight shift")
