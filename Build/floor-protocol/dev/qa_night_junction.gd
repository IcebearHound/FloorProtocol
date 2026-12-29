extends SceneTree
## Asset-free, deterministic route and hazard probes. Full network and
## camera coverage lives in the station relay.
const Line=preload("res://scripts/campaign/night_junction.gd")
const Trial=preload("res://scripts/campaign/night_trial.gd")
var failed=[]
var count=0

func check(ok: bool,reason: String):
	count+=1
	if not ok and not reason in failed: failed.append(reason); push_error(reason)

func _initialize():
	var variants={}
	for seed_value in range(1,3000,11):
		var plan=Line.make(seed_value)
		var cars=[]
		for cycle in 6:
			var kind=Line.train(plan)
			if kind==Line.SAFE: break
			cars.append(kind)
			Line.roll(plan,Line.rejection(kind))
		check(cars.size() in [2,3] and cars[0]!=cars[1] and Line.train(plan)==Line.SAFE,"distinct cars before transfer")
		Line.roll(plan,"")
		check(Line.train(plan)!=Line.SAFE,"refused a real train")
		var ticket=Line.sign_at(plan)
		var kinds={}
		for i in 4:
			var stop=Line.stop(plan,i)
			kinds[stop]=true
			if stop==Line.SAFE: variants[i]=true
			check((Line.sign_at(plan,stop)==ticket)==(stop==Line.SAFE),"one matching platform with visible clues")
		check(kinds.size()==4,"three different traps, one exit")
	check(variants.size()==3,"the true station is not a fixed ordinal")
	for kind in Line.CARS+Line.STATIONS:
		exercise(kind)
		for n in 6:
			for rate in [30.,60.,90.]:
				var run=Line.make(n)
				Line.open_room(run,"A",kind,-1 if kind in Line.CARS else 0)
				var failure=preload("res://dev/qa_night_walk.gd").new().complete(run,1./rate)
				check(failure=="","walk "+kind+" layout "+str(n)+" "+failure)
	crew()
	print("NIGHT_JUNCTION checks=",count," failures=",failed)
	quit(0 if failed.is_empty() else 1)

func exercise(kind: String):
	var j=Line.make(29)
	Line.register(j,["A","B"])
	var car=kind in Line.CARS
	Line.open_room(j,"A",kind,-1 if car else 1)
	var a=j.people.A
	var r=j.rooms[a.room]
	if not car: Line.start(j,"B",0,"stop")
	var s={"boarded":not car,"ride_seconds":0. if car else 35.,"manifest":{} if car else j.crew,"arrived":false,"junction":j}
	check(Line.valid(s) and Line.valid(JSON.parse_string(JSON.stringify(s))),"save "+kind)
	match kind:
		"hooks":
			a.d=3.95; a.x=-Trial.gap(r,0) if Trial.gap(r,0)!=0. else 1.
			check(Trial.move(a,r,Vector2.UP,false,.05),"blocked lane")
			a.x=Trial.gap(r,0)
			check(not Trial.move(a,r,Vector2.UP,false,.05) and a.d>4.,"gap clears")
		"veil":
			r.t=4.; check(Trial.threat(a,r,true,false,.26),"bride hears walking")
			check(not Trial.threat(a,r,false,false,.2),"freeze in time")
		"flood":
			r.t=10.
			check(Trial.threat(a,r,false,false,.1) and not Trial.valve(a,r),"drowning, valve out of range")
			Trial.place(a,Trial.VALVES[0]); check(Trial.valve(a,r),"first valve reached")
			r.marks=1; check(not Trial.open(r) and not Trial.threat(a,r,false,false,.05),"air pocket")
			r.marks=2; check(Trial.depth(r)<=.12 and not Trial.threat(a,r,false,false,.05),"last valve cannot inflict a hit")
		"kiln":
			r.t=3.8; check(Trial.threat(a,r,false,false,.05),"blast in the open")
			a.d=Trial.COVERS[0]; a.x=Trial.shade(r,0)
			check(Trial.shelter(a,r) and not Trial.threat(a,r,false,false,.05),"actual acoustic shadow")
		"ward":
			r.t=2.; var before=r.d
			Trial.chase([a],r,.1); check(r.d>before,"unseen stalker advances")
			a.yaw=PI; before=r.d
			Trial.chase([a],r,.1); check(r.d==before,"gaze holds stalker")
		"claim":
			check(not Trial.open(r) and Trial.wall(r,Vector2(0,4)),"baggage blocks shortcut")
			r.marks=1; check(Trial.open(r),"ticket opens gate")
	Trial.repel(a,r)
	var recoil=Trial.point(a)
	check(Trial.caught(a) and a.guard>Trial.BRUISE,"repel begins one hold "+kind)
	check(not Trial.move(a,r,Vector2.UP,true,.12) and Trial.point(a)==recoil,"no movement during contact "+kind)
	if kind=="flood":
		var valve_user=a.duplicate()
		Trial.place(valve_user,Trial.VALVES[0])
		check(not Trial.valve(valve_user,{"kind":kind,"marks":0}),"no valve through the bite")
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
