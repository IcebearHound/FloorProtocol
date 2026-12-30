extends RefCounted
## The inspection room is physically behind the numbered roller. The two
## faces of every stack still show a full bank of tied paper cases.
const Cues=preload("res://scripts/campaign/safe07_imprints.gd")
const Press=preload("res://scripts/campaign/safe07_print.gd")
const Mount=preload("res://scripts/campaign/safe07_mount.gd")
const Avatar=preload("res://scripts/staff_avatar.gd")
const AISLE=Rect2(-24.46,-52.28,13.53,2.56)
const PITCH=.134
const CENTRE=Vector3(0,1.48,1.119)
const WINDOW=Vector3(0,1.25,.981)
var cases=[]
var model: Node3D
var clerk
var active=false

static func cut(index: int) -> Rect2i:
	return Press.tile([0,313,626,941,1254],[0,293,604,916,1254],index)

func install(map: Node3D,world):
	var stock=world.checkpoint.stock
	var room=map.get_node("FacilityJoinery/Stacks")
	Mount.retire(map,"dense",["haunted/rack"])
	for z in [-53.,-49.]:
		stock.piece("check_track",room,Vector3(-20.67,.0,z)).scale.x=7.995
		stock.piece("check_track",room,Vector3(-13.386,.0,z)).scale.x=5.554
	for x in [-14.,-18.,-22.]:
		for j in 2:
			var body=carriage(stock,room,Vector3(x,0,-53.+j*4.),PI*j,cases.size())
			cases.append(body)
		Mount.light(room,Vector3(x,2.72,-51.117),Color("ffecd0"),3.13,1.173)
	model=stock.piece("check_model_room",room)
	stock.piece("check_window",model)
	model.name="StoredRoom"
	# Attach in room space, not inside the moving roll, so the inset
	# and its two practical lights keep their proportions at every stop.
	Mount.light(model,Vector3(-.12,2.44,-1.621),Color("fff4d2"),.57,.763)
	Mount.light(model,Vector3(.69,2.54,-4.014),Color("e1ecff"),.493,.615)
	model.hide()

func upstairs(map: Node3D,world):
	var stock=world.checkpoint.stock
	var room=map.get_node("FacilityJoinery/Records")
	for key in ["supply","security","archive"]: Mount.retire(map,key,["haunted/rack"])
	carriage(stock,room,Vector3(-22.,0,-16.),0.,6)
	carriage(stock,room,Vector3(-22.,0,-11.),PI,7)
	carriage(stock,room,Vector3(-16.,0,-17.8),-PI*.5,12)
	for z in [1.,4.]:
		stock.piece("check_bins",map.get_node("FacilityJoinery/Stores"),Vector3(24,0,z)).rotation.y=-PI*.5
	stock.piece("check_bins",map.get_node("FacilityJoinery/Guard"),Vector3(13.,0,6.6),.949)
	var cot=stock.piece("check_patient_bed",room,Vector3(-33.5,0,-5.))
	cot.rotation.y=PI*.5
	stock.piece("check_quilt",cot)
	Mount.retire(map,"holding",["haunted/bed","haunted/mattress"])
	Press.face(cot,Vector3(.088,.644,1.038),Vector2(.278,.1853),"folio",cut(14))

func carriage(stock,parent: Node3D,at: Vector3,yaw: float,index: int) -> Dictionary:
	var body=stock.piece("check_carriage",parent,at)
	body.rotation.y=yaw
	var crank=stock.piece("check_crank",body,Vector3(0,.853,1.18))
	crank.rotation.z=.739*index
	var blind=stock.piece("check_roller",body,Vector3(0,1.684,1.039))
	var sign=Press.face(blind,Vector3(0,-.203,.042),Vector2(.376,.368),"folio",cut(index),Basis.IDENTITY,.31)
	return {"body":body,"crank":crank,"blind":blind,"sign":sign,"ink":index}

func tick(game):
	var s=game.state
	var book=s.imprints
	var job=book.get("call_slip",{})
	if job.has("sealed") or s.elapsed<book.get("until",0.) or s.get("elevator_called",false): return
	var watching=false
	for p in game.players.values():
		if not Cues.awake(s,p) or not AISLE.has_point(Vector2(p.position.x,p.position.z)): continue
		for i in cases.size():
			if not job.is_empty() and i!=job.index: continue
			var frame=cases[i].body
			var front=frame.to_global(CENTRE)
			var toward=p.position-front
			if toward.dot(frame.global_basis.z)<.027 or toward.length_squared()>7.41: continue
			if not game.director.observing(p,front-Vector3.UP*1.55): continue
			if job.is_empty():
				if not Cues.calm(s,p): continue
				book.call_slip={"at":s.elapsed,"index":i}
				Cues.enter(s,p,"unroll",3.28)
				return
			watching=true
			if not job.has("seen") and absf(toward.dot(frame.global_basis.x))<.827:
				job.seen=s.elapsed
	if not job.has("seen"): return
	if watching: job.erase("last")
	elif not job.has("last"): job.last=s.elapsed
	elif s.elapsed-job.last>=.582 and s.elapsed-job.seen>2.93: job.sealed=s.elapsed

func present(game,book: Dictionary):
	var job=book.get("call_slip",{})
	if not active and job.is_empty(): return
	active=not job.is_empty()
	var now=game.state.elapsed
	var start=job.get("at",INF)
	var stop=job.get("sealed",INF)
	var i0=job.get("index",-1)
	var t=now-start
	var close=now-stop
	model.visible=t>.77 and close<.557
	for i in cases.size():
		var unit=cases[i]
		var lead=i==i0
		var spin=smoothstep(.12,1.737,t-absf(i-i0)*.181)
		var rewind=smoothstep(.06,.719,close)
		unit.crank.rotation.z=.739*i+TAU*(2.25 if lead else -.71)*(spin-rewind)
		var reveal=(smoothstep(.86,2.46,t)-smoothstep(0.,.544,close)) if lead else .0
		unit.blind.scale.y=1.-.958*reveal
		var next=i
		if lead and close>=.0: next=15
		elif spin>.346 and rewind<.627: next=3
		if unit.ink!=next:
			unit.ink=next
			Press.change(unit.sign,"folio",cut(next),.31)
		if not lead: continue
		var at=unit.blind.global_position
		game.world.imprint.play(game,start+.126,"drawer_slide",at,-6.)
		game.world.imprint.play(game,start+.882,"switch",at,-7.)
		game.world.imprint.play(game,start+2.338,"case_clasp",at,-9.)
		game.world.imprint.play(game,job.get("seen",INF)+1.771,"desk_knock",at,-6.)
		game.world.imprint.play(game,stop+.412,"foil_press",at,-7.)
		if model.visible:
			model.transform=unit.body.transform*Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*PITCH),WINDOW)
	if model.visible: tiny(game,now-job.get("seen",INF))

func tiny(game,age: float):
	# Even through the miniature window there is only one second admission.
	if not game.local_player or DisplayServer.get_name()=="headless": return
	var look=preload("res://scripts/campaign/replacement.gd").likeness(game.state,game.local_player.avatar.appearance)
	if not is_instance_valid(clerk):
		clerk=Avatar.new()
		model.add_child(clerk)
		clerk.build(false,0,look,true)
	elif clerk.appearance!=look: clerk.change_appearance(look)
	var rise=smoothstep(.03,.67,age)
	var walk=smoothstep(.25,1.8,age)
	clerk.position=Vector3(.566,.049+.039*(1.-walk)*sin(walk*PI*5.),-3.99+3.51*walk)
	clerk.rotation.y=PI*rise
