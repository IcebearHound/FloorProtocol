extends SceneTree
## Asset-free, deterministic route and hazard probes. Full network and
## camera coverage lives in the station relay.
const Line=preload("res://scripts/campaign/night_junction.gd")
const Trial=preload("res://scripts/campaign/night_trial.gd")
const Capsize=Line.Capsize
const Signals=Line.Signals
var failed=[]
var count=0

func check(ok: bool,reason: String):
	count+=1
	if not ok and not reason in failed: failed.append(reason); push_error(reason)

func _initialize():
	var variants={}
	var slots={}
	for seed_value in range(1,3000,11):
		var plan=Line.make(seed_value)
		check(Line.displacement(plan)<-40. and Line.aperture(plan)==0.,"no train before arrival")
		var cars={}
		var decoys=2 if seed_value%4==0 else 3
		for index in range(decoys+1):
			var kind=Line.train(plan)
			check(not cars.has(kind),"no duplicate service in one circuit")
			cars[kind]=true
			if kind==Line.SAFE: slots[index]=true
			plan.delay=0.
			plan.dwell=Line.OPEN
			check(Line.displacement(plan)==0. and Line.aperture(plan)==1.,"every train opens")
			plan.dwell=Line.DWELL
			check(Line.aperture(plan)==1.,"full aperture at the beam")
			plan.dwell+=Line.CLOSE
			check(is_zero_approx(Line.aperture(plan)),"paired doors close before motion")
			Line.roll(plan)
			check(Line.aperture(plan)==0. and plan.delay==Line.CHANGE,"automatic exchange")
		check(cars.has(Line.SAFE) and cars.size()==decoys+1,"one reception train per circuit")
		var ticket=Line.sign_at(plan)
		var kinds={}
		for i in 6:
			var stop=Line.stop(plan,i)
			kinds[stop]=true
			if stop==Line.SAFE:
				variants[i]=true
				check(i>=3,"at least three decoys before the ticket can match")
			check((Line.sign_at(plan,stop,i)==ticket)==(stop==Line.SAFE),"one matching platform with visible clues")
		check(kinds.size()==6,"five different traps, one exit")
	check(slots.size()==4,"neither first nor last is a guaranteed safe choice")
	check(variants.size()==3,"the true station is not a fixed ordinal")
	carriage_save()
	second_look()
	legacy_rooms()
	var saved=Line.make(165)
	saved.erase("timetable")
	saved.erase("dwell")
	saved.wave=3
	check(Line.train(saved)==Line.SAFE,"legacy reception train keeps its old slot")
	for kind in Line.CARS+Line.STATIONS:
		exercise(kind)
		for n in 6:
			for rate in [30.,60.,90.]:
				var run=Line.make(n)
				Line.open_room(run,"A",kind,-1 if kind in Line.CARS else 0)
				var failure=preload("res://dev/qa_night_walk.gd").new().complete(run,1./rate)
				check(failure=="","walk "+kind+" layout "+str(n)+" "+failure)
	for size in range(1,9):
		for seed_value in [0,13,26,71,173,1091,1804]: turnback(size,seed_value)
	interrupted()
	crew()
	print("NIGHT_JUNCTION checks=",count," failures=",failed)
	quit(0 if failed.is_empty() else 1)

func second_look():
	var gaze=Line.Tells.new()
	gaze.watch(Vector3.BACK,Vector3.FORWARD,0.)
	gaze.watch(Vector3.FORWARD,Vector3.FORWARD,0.)
	gaze.watch(Vector3.UP,Vector3.FORWARD,0.)
	check(gaze.furthest==Line.Tells.OPEN,"arriving backwards or looking up isn't a recheck")
	gaze.watch(Vector3.RIGHT,Vector3.FORWARD,0.)
	gaze.watch(Vector3.FORWARD,Vector3.FORWARD,0.)
	check(gaze.furthest==Line.Tells.SIDE,"side glance survives looking back but isn't a full turn")
	gaze.watch(Vector3.BACK,Vector3.FORWARD,0.)
	gaze.watch(Vector3.FORWARD,Vector3.FORWARD,0.)
	check(gaze.furthest==Line.Tells.BACK,"turn and see the second state")
	var step=Line.Tells.new()
	step.watch(Vector3.FORWARD,Vector3.FORWARD,0.)
	step.watch(Vector3.FORWARD,Vector3.FORWARD,.94)
	check(step.furthest==Line.Tells.SIDE,"sidestep without turning")
	var j=Line.make(157)
	var variants={}
	for wave in 20:
		j.wave=wave
		var car=Line.train(j)
		var pick=Line.car_tell(j)
		check(pick==Line.car_tell(JSON.parse_string(JSON.stringify(j))),"same fittings on resume")
		if car==Line.SAFE:
			check(pick.is_empty(),"real train has no false fittings")
			continue
		if not variants.has(car): variants[car]=[]
		var pair=pick.near+"/"+pick.trim
		check(pair not in variants[car],"no repeated fitting pair: "+car)
		variants[car].append(pair)
	for car in Line.CARS: check(variants.get(car,[]).size()==5,"five service variants: "+car)
	var ticket=Line.sign_at(j)
	for kind in Line.STATIONS:
		var defects={}
		for lap in 5:
			var cursor=lap*6
			var clue=Line.stop_tell(j,kind,cursor)
			defects[clue.defect]=true
			var initial=Line.sign_at(j,kind,cursor,true)
			var verified=Line.sign_at(j,kind,cursor)
			check((initial==ticket)==(clue.defect==4),"only the delayed lamp starts as a match")
			check((initial!=verified)==(clue.defect>=3) and verified!=ticket,"after the turn the decoy never matches")
			check(verified.odd==-1 if verified.round else verified.odd in [0,verified.count-1],"one readable wrong lamp")
		check(defects.size()==5,"five distinct stop variants: "+kind)
	check(Line.stop_tell(j,Line.SAFE,0).is_empty() and Line.sign_at(j,Line.SAFE,0,true)==ticket,"the right stop never changes")

func carriage_save():
	for side in [-1,1]:
		var j=Line.make(0)
		var s={"boarded":true,"ride_seconds":35.,"manifest":{"A":true,"B":true},"arrived":false,"junction":j}
		Line.first_stops(j,s.manifest)
		var b=j.people.B
		b.x=side*11.1; b.d=-.74; b.yaw=side*1.54
		check(Line.valid(JSON.parse_string(JSON.stringify(s))),"save at either end of B10")
		b.phase="leaving"; b.age=Line.LEAVE
		check(Line.valid(s),"save while the doors are closing")
		check(Line.advance_car(j,"B") and j.people.B.phase=="stop","ordinary next stop")
		check(Trial.point(j.people.B)==Trial.point(b) and j.people.B.yaw==b.yaw,"no snap to the middle door")
		j.people.B.x=side*12.1
		check(not Line.valid(s),"reject a position beyond the car")

func legacy_rooms():
	var ward={"kind":"ward","marks":0}
	Signals.prepare(ward,9.33)
	Signals.prepare(ward,0.)
	check(ward.marks==1 and ward.round_time==0.,"an entering helper cannot lower a cleared screen")
	var kiln={"kind":"kiln","marks":0}
	Signals.prepare(kiln,18.17)
	check(kiln.chimes==3,"keep passed shelters when loading an old car")
	var porter={"kind":"claim","marks":1}
	Signals.prepare(porter,14.)
	check(Trial.open(porter),"a previously unlocked luggage gate stays unlocked")

func exercise(kind: String):
	var j=Line.make(29)
	Line.register(j,["A","B"])
	var car=kind in Line.CARS
	if not car: Line.first_stops(j,j.crew)
	Line.open_room(j,"A",kind,-1 if car else 0)
	var a=j.people.A
	var r=j.rooms[a.room]
	var s={"boarded":not car,"ride_seconds":0. if car else 35.,"manifest":{} if car else j.crew,"arrived":false,"junction":j}
	check(Line.valid(s) and Line.valid(JSON.parse_string(JSON.stringify(s))),"save "+kind)
	match kind:
		"switch":
			r.t=3.
			a.d=Trial.train_front(r); a.x=0.
			check(Trial.threat(a,r,true,false,.03),"the front hits the centre line")
			var safe=-Trial.rail_side(r)
			a.x=safe
			check(not Trial.threat(a,r,true,false,.03),"opposite lane is clear")
			r.t+=Trial.CROSSING
			a.d=Trial.train_front(r)
			check(Trial.rail_side(r)==safe and Trial.threat(a,r,true,false,.03),"train reverses and switches sides")
			a.d+=1.
			check(not Trial.threat(a,r,true,false,.03),"no phantom tail in front of the reversing train")
			r.t=Trial.CROSSING*2.+2.36
			a.d=Trial.train_front(r)
			for side in [-1,1]:
				a.x=side*1.27
				check(Trial.threat(a,r,true,false,.03),"both rails live at once")
			a.x=0.
			check(not Trial.threat(a,r,true,false,.03) and not Trial.open(r),"narrow centre strip between the trains")
			a.d=Signals.SIGNAL_GATE-.49
			Trial.move(a,r,Vector2.UP,true,.11)
			check(a.d<Signals.SIGNAL_GATE,"no sprint through the lowered arm")
			r.t=Trial.CROSSING*3.
			check(Trial.open(r) and not Trial.threat(a,r,true,false,.03),"the fourth train never comes")
		"print":
			r.t=2.4; a.d=19.
			check(Trial.threat(a,r,true,false,1.21) and not Trial.open(r),"hiding at the dark exit is not a solution")
			var projector_time=r.t
			Trial.repel(a,r)
			check(Trial.inside_light(a,r) and r.t==projector_time,"a miss never rewinds somebody else's light")
			for start in Signals.EXPOSURES:
				r.t=start+.331
				var lit=Trial.pool(r); var vacant=Signals.second_pool(r)
				check(Signals.lit(lit,r) and Signals.lit(vacant,r),"both circles are live during a handoff")
				check(vacant.y>lit.y+2. and lit.distance_to(vacant)<Trial.WALK*Signals.SHUTTER,"the next light is ahead and reachable on foot")
				r.t=start+Signals.SHUTTER+.031
				check(Signals.flash(lit,r) and not Signals.lit(lit,r) and Signals.lit(vacant,r),"only the occupied pool burns")
				check(Signals.flash(lit.lerp(vacant,.5),r) and not Signals.flash(vacant,r),"the space between enlargers offers no cover")
				r.t=start+Signals.DEVELOP+.001
				check(Trial.pool(r).distance_to(vacant)<.04,"the spare takes over without a jump")
			r.t=12.; check(not Trial.open(r),"two real stops delay opening")
			r.t=15.; check(Trial.open(r),"exit follows the projector")
		"hooks":
			var old=r.duplicate()
			for key in ["act","beat","focus"]: old.erase(key)
			a.d=9.4
			Trial.chase([a],old,.033)
			check(old.act=="perch","legacy passenger keeps both completed arches")
			a.d=2.8; a.x=Trial.gap(r,0)
			r.beat=Capsize.SNAP
			check(Trial.threat(a,r,false,false,.03),"stationary passenger in the blue gap can be snatched")
			Trial.move(a,r,Vector2.UP,true,.35)
			check(a.d<4.,"spawn protection cannot cross a closed rack")
			a.d=1.32
			check(not Trial.threat(a,r,false,false,.03),"step back from the outstretched arm")
			r.beat=Capsize.RELEASE
			a.d=3.95; a.x=-Trial.gap(r,0) if Trial.gap(r,0)!=0. else 1.
			check(Trial.move(a,r,Vector2.UP,false,.05),"blocked lane")
			a.x=Trial.gap(r,0)
			check(not Trial.move(a,r,Vector2.UP,false,.05) and a.d>4.,"gap clears")
			for n in 132:
				Trial.chase([a],r,.033)
				Trial.move(a,r,Vector2.UP,true,.033)
			check(a.d<8. and Trial.threat(a,r,false,false,.033),"straight sprint ends in a rear grab")
			a.yaw=PI
			for n in 60: Trial.chase([a],r,.033)
			check(Capsize.inversion(r)==1. and not Capsize.sealed(r),"look back turns the carriage")
			a.d=9.7; a.x=Trial.gap(r,2); a.yaw=0.
			for n in 18: Trial.chase([a],r,.033)
			check(r.act=="perch" and Capsize.sealed(r),"level gaze cannot clear the high mask")
			a.pitch=.51
			for n in 18: Trial.chase([a],r,.033)
			check(r.act=="shriek" and Line.valid(JSON.parse_string(JSON.stringify(s))),"the mask commits; the warning survives a save")
			for n in 65: Trial.chase([a],r,.033)
			check(Trial.threat(a,r,false,false,.033),"staring through the shriek gets grabbed")
			a.pitch=0.
			Capsize.change(r,"flight")
			a.d=Capsize.LAST_RACK-.04; a.x=Trial.gap(r,2)
			check(Trial.move(a,r,Vector2.UP,true,.04),"the sky hook closes the previous lane")
			a.x=Capsize.escape_lane(r,Trial.gap(r,2))
			check(not Trial.move(a,r,Vector2.UP,true,.04) and a.d>Capsize.LAST_RACK,"the neighbouring lane stays open")
		"veil":
			r.t=4.; check(Trial.threat(a,r,true,false,.26),"bride hears walking")
			check(not Trial.threat(a,r,false,false,.2),"freeze in time")
			a.d=Signals.procession(r)
			check(Trial.threat(a,r,false,false,.03),"the shafts reach even a stationary head")
			a.pitch=Signals.BOW-.01
			check(not Trial.threat(a,r,false,false,.03),"bow under the poles")
		"flood":
			var old=r.duplicate()
			for key in ["act","beat","focus"]: old.erase(key)
			old.marks=1
			Trial.chase([a],old,.033)
			check(old.act=="lure" and Capsize.from_roof(old)==1.,"legacy car resumes after its first drain")
			r.t=12.
			check(Trial.threat(a,r,false,false,.1),"drowning outside the valve")
			r.t=1.
			Trial.place(a,Trial.VALVES[0])
			for n in 14: Trial.chase([a],r,.033)
			check(r.act=="ram" and not Trial.open(r) and not Trial.threat(a,r,false,false,.033),"bait telegraphs before impact")
			var frozen=JSON.parse_string(JSON.stringify(s))
			check(Line.valid(frozen),"locked strike survives a save")
			frozen.junction.rooms[a.room].act="flight"
			check(not Line.valid(frozen),"cannot load a hook chase into a flooded car")
			r.beat=Capsize.WIND+.36
			check(Trial.depth(r)<1. and Trial.threat(a,r,false,false,.033),"mouth bites long before drowning")
			var victim=a.duplicate(); var missed=r.duplicate()
			Trial.repel(victim,missed)
			check(missed.act=="lure" and missed.marks==0,"body blocks the bite, drain still closed")
			var aim=Trial.point(r)
			a.x=0.
			Trial.chase([a],r,.033)
			check(Trial.point(r)==aim and not Trial.threat(a,r,false,false,.033),"sidestep the fixed line")
			for n in 70: Trial.chase([a],r,.033)
			check(r.marks==1 and Capsize.from_roof(r)==1. and not Trial.open(r),"water reaches the ceiling, not the exit")
			Trial.place(a,Trial.VALVES[1])
			for n in 19: Trial.chase([a],r,.033)
			check(r.act=="lure" and r.focus==0.,"standing at the second wheel is not enough")
			a.yaw=PI; a.pitch=.32
			for n in 19: Trial.chase([a],r,.033)
			check(r.act=="ram" and Capsize.mouth(r).y<a.d,"rear attack confirmed by overhead gaze")
			a.yaw=0.; a.pitch=0.; a.x=0.
			for n in 76: Trial.chase([a],r,.033)
			check(not Trial.open(r) and r.act=="last" and Trial.depth(r)<=.12,"the adult remains after both drains open")
			a.d=14.
			Trial.chase([a],r,.033)
			r.beat=Capsize.wind(r)+.31
			Trial.place(a,Capsize.mouth(r))
			check(Trial.threat(a,r,false,false,.033),"one last lunge in the drained aisle")
			a.x=0.
			check(Trial.threat(a,r,false,false,.033),"straddling the centre cannot dodge the adult")
			a.x=-signf(r.x)*1.21
			check(not Trial.threat(a,r,false,false,.033),"other half of the aisle is clear")
			r.beat=Capsize.wind(r)+Capsize.DASH+.01
			check(not Trial.open(r),"the door cannot open underwater")
			r.beat+=Capsize.RESURFACE
			check(Trial.open(r),"the gate has risen behind the tail")
		"kiln":
			r.variant=2
			r.t=Signals.POUR+23./Signals.SOUND_SPEED+.1
			check(Trial.threat(a,r,false,false,.05),"blast in the open")
			a.d=Trial.COVERS[0]; a.x=Trial.shade(r,0)
			check(Trial.shelter(a,r) and not Trial.threat(a,r,false,false,.05),"actual acoustic shadow")
			check(Signals.double_bell(r) and not Trial.collect(a,r),"the first blow cannot ring a double")
			r.t+=Signals.ECHO
			check(Trial.collect(a,r) and not Trial.collect(a,r) and r.chimes==1 and not Trial.open(r),"one bell per shelter, in order")
			var invalid=s.duplicate(true)
			invalid.junction.rooms[a.room].chimes=5
			check(not Line.valid(invalid),"reject impossible foundry progress")
		"ward":
			r.t=2.; var before=r.d
			Trial.chase([a],r,.1); check(r.d>before,"unseen stalker advances")
			a.yaw=PI; before=r.d
			Trial.chase([a],r,.1); check(r.d==before,"gaze holds stalker")
			a.d=Signals.ROUNDS[0]
			for i in 12: Trial.chase([a],r,.033)
			check(r.round_time>Signals.LOOK and not Signals.rolling(a,r),"gaze starts the warning before any trolley can hit")
			r.round_time=Signals.LOOK+Signals.SIREN+Signals.RUSH*.409
			a.d=Signals.bed_depth(r,0); a.x=Signals.round_side(r)
			check(Trial.threat(a,r,false,false,.033),"the visible trolley hits its own lane")
			a.x=-a.x
			check(not Trial.threat(a,r,false,false,.033),"blue half is clear")
			for n in 32: Trial.chase([a],r,.033)
			check(r.marks==1 and Signals.round_side(r)==a.x and not Trial.open(r),"second convoy changes sides")
		"claim":
			check(not Trial.open(r) and Trial.wall(r,Vector2(0,4)),"baggage blocks shortcut")
			Trial.place(a,Trial.key_point(r))
			check(Trial.collect(a,r) and not Trial.open(r),"the tag arms the press, not the exit")
			Trial.place(a,Signals.PRESS)
			check(Trial.collect(a,r) and not Signals.pressing(r),"a real step starts the scale")
			a.d-=1.17
			Trial.chase([a],r,.033)
			check(not Signals.weighing(r),"running across the plate cannot open the door")
			Trial.place(a,Signals.PRESS)
			Trial.collect(a,r)
			for n in 22: Trial.chase([a],r,.033)
			check(Signals.pressing(r) and not Trial.threat(a,r,false,false,.033),"a red ring gives time to get out")
			for n in 38: Trial.chase([a],r,.033)
			check(Trial.point(r).distance_to(Signals.PRESS)<.05,"the press takes the porter")
			check(Trial.threat(a,r,false,false,.033) and Line.valid(JSON.parse_string(JSON.stringify(s))),"impact survives a save")
			var missed=r.duplicate()
			Trial.repel(a.duplicate(),missed)
			check(not Trial.open(missed) and not Signals.pressing(missed),"a crushed passenger must bait again")
			a.d+=1.36
			check(not Trial.threat(a,r,false,false,.033),"clear the red ring")
			for n in 33: Trial.chase([a],r,.033)
			check(Trial.open(r),"an empty stamp releases the lock")
	Trial.repel(a,r)
	var recoil=Trial.point(a)
	check(Trial.caught(a) and a.guard>Trial.BRUISE,"repel begins one hold "+kind)
	check(not Trial.move(a,r,Vector2.UP,true,.12) and Trial.point(a)==recoil,"no movement during contact "+kind)
	if kind=="claim":
		var buyer=a.duplicate()
		Trial.place(buyer,Trial.key_point(r))
		var cargo=r.duplicate(); cargo.marks=0
		check(not Trial.collect(buyer,cargo) and cargo.marks==0,"no pickup through the ticket")
	check(Line.rendezvous(j,"B","A") and j.people.B.room==a.room,"same live rescue branch")
	var b=j.people.B; b.d=a.d-1.; b.x=a.x
	if kind=="claim" or kind=="kiln": b.d=0.; a.d=1.; b.x=0.; a.x=0.
	check(Trial.contact(b,a,r),"aid proximity "+kind)
	var helper=b.duplicate()
	helper.hurt=Trial.BRUISE
	check(not Trial.contact(helper,a,r),"only the free passenger can assist "+kind)
	helper.hurt=Trial.BRUISE-Trial.HOLD
	check(not Trial.caught(helper) and Trial.contact(helper,a,r),"steering returns before bruise clears "+kind)
	b.d=a.d+4.; check(not Trial.contact(b,a,r),"no seat-to-seat rescue")
	Line.escaped(j,"A"); check(j.rooms.size()==1,"room stays for helper")
	Line.escaped(j,"B"); check(j.rooms.is_empty() and not Line.cleared(j,"B"),"escape returns to decisions")

func crew():
	var j=Line.make(55); var manifest={"A":true,"B":true}
	var s={"boarded":true,"ride_seconds":35.,"manifest":manifest,"arrived":false,"junction":j}
	Line.register(j,manifest.keys()); Line.first_stops(j,manifest)
	var passenger=j.turnback.victim
	Line.resume_trip(j,passenger,j.turnback.cue)
	clear_branch(j,passenger)
	var helper="B" if passenger=="A" else "A"
	clear_branch(j,helper)
	j.people[helper].d=3.; j.people[helper].x=1.
	Line.pull(j,helper)
	Line.tick_lock(j,Line.LIFT)
	var cursor=0
	while Line.stop(j,cursor)!=Line.SAFE: cursor+=1
	Line.start(j,"A",cursor,"safe")
	check(not Line.gathered(j,manifest,["A","B"]),"no finish while a passenger is choosing")
	Line.start(j,"B",cursor,"safe")
	check(not Line.gathered(j,manifest,["A"]) and not Line.gathered(j,manifest,["A","C"]),"offline, dead or substituted member blocks assembly")
	check(Line.gathered(j,manifest,["B","A"]),"living original identities, any order")
	j.film={"t":Line.MOVIE,"serial":Line.next(j),"seen":{"B":true}}
	check(not Line.projected(j,manifest),"both cameras must finish")
	j.film.seen.A=true; s.arrived=true
	check(Line.projected(j,manifest) and Line.valid(s),"cutscene gates arrival")
	var saved=JSON.parse_string(JSON.stringify(s))
	check(Line.valid(saved),"save past ticket gate")
	saved.junction.people.A.cursor=0; check(not Line.valid(saved),"forged stop")
	j.people.A.x=NAN; check(not Line.valid(s),"non-finite movement")

func clear_branch(j: Dictionary,token: String):
	j.people[token].age=Line.GRAB
	Line.advance_car(j,token)
	if token!=j.turnback.victim:
		check(Line.turn_back(j,token),"helper boards the reverse train")
		j.people[token].age=Line.REVERSE
		Line.advance_car(j,token)
	Line.escaped(j,token)

func turnback(size: int,seed_value: int):
	var roster={}
	for i in size: roster["P"+str(i)]=true
	var j=Line.make(seed_value)
	var s={"junction":j,"boarded":true,"ride_seconds":35.,"manifest":roster,"arrived":false}
	Line.first_stops(j,roster)
	var t=j.turnback
	var lost=t.victim
	check(Line.valid(s) and t.spurs.size()==size and t.cue<Line.correct_at(j)-1,"armed before a wrong stop")
	for i in int(t.cue):
		var row=j.people[lost]
		row.phase="leaving"; row.age=Line.LEAVE
		Line.advance_car(j,lost)
	check(t.state=="locked" and j.people[lost].phase=="snatch","Q cannot skip the abduction")
	check(not Line.turn_back(j,lost) and not Line.advance_car(j,lost),"a prisoner cannot be a return rider")
	check(Line.valid(JSON.parse_string(JSON.stringify(s))),"caught mid-shot persists")
	var different={}
	for token in roster:
		# Advance only the assigned passenger, never everybody else's clock.
		j.people[token].age=Line.GRAB
		check(Line.advance_car(j,token),"complete both angles of the abduction")
		if token!=lost:
			check(j.people[token].phase=="call" and Line.needs_ride(j,token),"must take the reverse service")
			check(not Line.rendezvous(j,token,lost),"R cannot skip the assigned siding")
			check(Line.turn_back(j,token) and not Line.turn_back(j,token),"exactly one ride")
			j.people[token].age=Line.REVERSE-.01
			check(Line.valid(s) and not Line.advance_car(j,token),"doors stay shut until the train brakes")
			j.people[token].age=Line.REVERSE
			Line.advance_car(j,token)
		var row=j.people[token]
		var kind=j.rooms[row.room].kind
		check(row.duty and kind==t.spurs[token] and not different.has(kind),"exclusive rooms for up to eight")
		different[kind]=true
	check(Line.valid(JSON.parse_string(JSON.stringify(s))),"simultaneous trials survive a save")
	var broken=s.duplicate(true)
	broken.junction.people[lost].duty=false
	check(not Line.valid(broken),"prisoner cannot erase their duty")
	Line.escaped(j,lost)
	var held=j.people[lost]
	check(held.phase=="lock" and not Line.pull(j,lost),"cannot pull from the entrance")
	for i in 50: Trial.move(held,{},Vector2(1.,-1.),true,.04)
	check(held.x<0. and held.d<=3.31 and not Line.through_lock(j,lost),"solid divider and shutter")
	held.x=-1.13
	var rescuer=lost
	if size>1:
		check(Line.pull(j,lost) and Line.shielded(j) and t.state=="locked" and not Line.pull(j,lost),"prisoner rings for the other rooms but cannot open the gate")
		Line.tick_lock(j,Line.SHIELD+.01)
		check(not Line.shielded(j) and t.bell>0.,"protection is short and has a cooldown")
		rescuer=roster.keys().filter(func(who):return who!=lost)[0]
		Line.escaped(j,rescuer)
		Trial.place(j.people[rescuer],Vector2(1.13,2.891))
		var overlap=s.duplicate(true)
		overlap.junction.turnback.spurs[rescuer]=t.spurs[lost]
		check(not Line.valid(overlap),"reject duplicate assignments")
	check(Line.pull(j,rescuer) and t.state=="released","solo self-release or a live helper's hand")
	Line.tick_lock(j,Line.LIFT)
	for token in roster:
		if not t.passed.has(token): Line.escaped(j,token)
		j.people[token].d=Line.PASSAGE
		check(Line.through_lock(j,token) and j.people[token].phase=="stop" and j.people[token].cursor==t.cue+1,"walk through and still read the next station")
	check(Line.valid(s) and not Line.gathered(j,roster,roster.keys()),"a completed rescue never counts as arrival")
	Line.first_stops(j,roster)
	check(t==j.turnback and t.state=="released" and t.passed.size()==size,"do not draw any passenger a second time")

func interrupted():
	var roster={"A":true,"B":true,"C":true,"D":true}
	var j=Line.make(0)
	var s={"junction":j,"boarded":true,"ride_seconds":35.,"manifest":roster,"arrived":false}
	Line.first_stops(j,roster)
	Line.disembark(j,"C")
	var saved_room=j.people.C.room
	Line.start(j,"B",3,Line.SAFE)
	Line.disembark(j,"A")
	Line.escaped(j,"A")
	check(j.people.A.phase=="snatch" and Line.needs_ride(j,"B"),"walking off a previous wrong train still triggers the grab; an arrival must come back")
	check(j.people.C.room==saved_room and Line.valid(s),"keep existing casualty on their actual floor")
	Line.escaped(j,"C")
	check(Line.needs_ride(j,"C"),"return after clearing a previous trap")
	clear_branch(j,"A")
	clear_branch(j,"D")
	Line.turn_back(j,"B")
	j.people.B.age=Line.REVERSE
	Line.advance_car(j,"B")
	check(Line.rendezvous(j,"D","B") and j.people.D.to_lock and Line.valid(s),"a returned helper can reach another station")
	Line.escaped(j,"D")
	check(j.people.D.phase=="lock" and j.people.B.phase=="escape","abandoning a rescue never moves the patient")
	# Match restore_passenger(): a new dot key would be a StringName,
	# but member tokens in the manifest and live crew are Strings.
	var late: String="E"
	roster[late]=true
	var assignment=j.turnback.spurs.duplicate()
	Line.first_stops(j,roster)
	check(Line.valid(s),"late rider has a valid live manifest")
	check(j.people[late].phase=="call" and Line.needs_ride(j,late),"late rider must take the reverse train")
	check(j.turnback.spurs[late] not in assignment.values(),"late token gets an unused siding")
	check(assignment.keys().all(func(key): return j.turnback.spurs[key]==assignment[key]),"late rider leaves existing sidings unchanged")
	check(Line.valid(JSON.parse_string(JSON.stringify(s))),"save with a late rider stays valid")
	# Preserve the exact active ticket of a four-stop save.
	var legacy=Line.make(0)
	legacy.erase("turnback")
	Line.register(legacy,["A"])
	Line.start(legacy,"A",1,"gate")
	s.junction=legacy; s.manifest={"A":true}
	check(Line.valid(s) and Line.stop(legacy,1)==Line.SAFE and Line.stop(legacy,0)=="ward","do not change the active sign in a legacy save")
