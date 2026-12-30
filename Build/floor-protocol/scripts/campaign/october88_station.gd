extends "res://scripts/campaign/october88_cast.gd"
## Each machine has an original on the surveyed floor and a second
## impression across from the signing desk. Both respond to the same
## host-recorded time. No projected UI, pickup, quest flag or extra timer.
const Case=preload("res://scripts/campaign/october88_case.gd")
const REPLY=preload("res://assets/late_desk/ninth.wav")
const CREW=preload("res://assets/october88/crew.png")
const CARD=preload("res://assets/october88/clock.png")
const CLEAN=preload("res://assets/late_desk/arrival.png")
const STUB=preload("res://assets/last_service/check_carbonstub.png")
const PATCH=preload("res://assets/last_service/check_patchlog.png")
const ORIGINAL=[
	Vector3(-6.26,1.49,-9.342), # public face of the observation window
	Vector3(-14.012,-2.71,-35.72), # east side of the personnel blinds
	Vector3(-21.235,-6.91,-62.91) # north jamb of the west end-stop
]
const RETURN=Vector3(-31.102,-11.11,-34.499)
const STEP=2.144
const FOCUS=Vector3(0.,-.04,.164)
const Cues=preload("res://scripts/campaign/safe07_imprints.gd")
var key: String
var minute_hand: MeshInstance3D
var hour_hand: MeshInstance3D
var counter: Label3D
var last_count=-1
var index: int
var root: Node3D
var lens: StandardMaterial3D
var contacts=[]
var slips=[]
var returned: MeshInstance3D
var carriage: MeshInstance3D
var settled=[]

static func assemble(map: Node3D,world) -> Array:
	var upper=pivot(map,"October88",Vector3.ZERO)
	var lower=map.get_node("Counterfoils")
	var machines=[]
	for i in Case.TAGS.size():
		for duplicate in [false,true]:
			var at=RETURN+Vector3.RIGHT*(i*STEP) if duplicate else ORIGINAL[i]
			var machine=new()
			machine.index=i
			machine.root=pivot(lower if duplicate else upper,Case.TAGS[i],at,.0 if duplicate or i==0 else PI*.5)
			machine.frame()
			var id=Case.COPIES[i] if duplicate else Case.TAGS[i]
			machine.key=id
			var box_size=Vector3(1.51,1.28,.166) if duplicate or i==0 else Vector3(.166,1.28,1.51)
			world.target(id,machine.root.transform*FOCUS,Case.ACTIONS[i],box_size)
			world.targets[id]["reach"]=Case.REACH
			world.targets[id]["front"]=machine.root.basis.z
			machines.append(machine)
	# North-facing travellers see west on their left. No suspended geometry
	# projects down into the player's height or into the sliding offices.
	var rail=pivot(upper,"WestMain",Vector3(-12.92,-5.828,-64.169))
	var bracket=preload("res://scripts/campaign/october88_cast.gd").new()
	bracket.casting(Vector3.ZERO,Vector3(1.664,.44,.069),.04,bracket.ZINC)
	for x in [-.601,.601]:
		bracket.rod(Vector3(x,.2,0),Vector3(x,.31,0),.016,Color.WHITE,bracket.COPPER)
	bracket.attach(rail,"Flange")
	sign_at(rail,Vector3(0,0,.036),1.61,1)
	return machines

func frame():
	# Raised cobalt shell, talon clips and a little brass reveal around
	# the paper. All parts project less than the standing capsule radius.
	casting(Vector3(0,0,.032),Vector3(1.698,1.558,.089),.092,IRON,BLUE)
	casting(Vector3(0,0,.08),Vector3(1.63,1.51,.026),.072,COPPER)
	casting(Vector3(0,0,.096),Vector3(1.604,1.484,.019),.063,IRON,NIGHT)
	for x in [-.758,.758]:
		for y in [-.679,.679]: stud(Vector3(x,y,.107),1.29)
	seal(root,Vector3(-.498,.486,.123),index,.196)
	letters(root,Vector3(.109,.525,.112),Case.DOORS[index],.135)
	rod(Vector3(-.223,.35,.115),Vector3(.449,.35,.115),.006,Color.WHITE,COPPER)
	lens=jewel(root,Vector3(.615,.532,.114),.059,GOLD)
	# The sight glass is separate from the inked captions. It counts even
	# with the sound off, including the missing beat after eight.
	counter=letters(root,Vector3(.112,.403,.125),"",.061,GOLD)
	match index:
		0: roll()
		1: cards()
		2: switchboard()
	attach(root,"Casting").visibility_range_end=14.
	pool(root,Vector3(0,.84,.54),.51)

func roll():
	var center=Vector3(-.17,-.04,.134)
	casting(center,Vector3(1.012,.696,.05),.017,COPPER)
	paper(root,center+Vector3.BACK*.027,Vector2(.969,.646),CREW,.45)
	for side in [-1,1]:
		# Angled photo corners, separate from the picture itself.
		for edge in [-1,1]:
			box(center+Vector3(.461*edge,.303*side,.031),Vector3(.111,.032,.006),CREAM,
				PAINT,Basis(Vector3.BACK,-.785*edge*side))
	sign_at(root,Vector3(-.168,-.535,.123),.986,0)
	for i in 9:
		var at=Vector3(.466+.174*(i%2),.232-.165*floori(i/2.),.127)
		if i<8:
			casting(at,Vector3(.113,.133,.026),.015,ZINC)
			casting(at+Vector3.BACK*.015,Vector3(.088,.111,.009),.007,PAINT,CREAM)
			box(at+Vector3(.0,.036,.021),Vector3(.061,.011,.005),VARNISH)
		else: at.x=.55
		at.y-=.014; at.z+=.019
		contacts.append(jewel(root,at,.026 if i<8 else .045,GOLD if i<8 else SILK))

func cards():
	# Left hand twin confiscation slot. The solitary replacement card
	# comes back only as far as the operator's name, above the stamp line.
	casting(Vector3(-.394,-.133,.128),Vector3(.613,.912,.053),.069,IRON,BLUE)
	clockface(Vector3(-.56,.12,.161),17)
	clockface(Vector3(-.231,.12,.161),29)
	for x in [-.535,-.255]:
		var p=Vector3(x,-.269,.158)
		casting(p,Vector3(.249,.392,.019),.013,RUBBER)
		var slip=paper(root,p+Vector3.BACK*(.013+.004*slips.size()),Vector2(.233,.35),CLEAN,.44)
		slips.append(slip)
	returned=paper(root,Vector3(-.394,-.236,.176),Vector2(.377,.28),CARD,.45)
	returned.material_override.uv1_scale=Vector3(1.,.495,1.)
	casting(Vector3(-.394,-.48,.169),Vector3(.568,.044,.037),.011,COPPER)
	casting(Vector3(.366,.025,.123),Vector3(.686,.467,.039),.026,ZINC)
	paper(root,Vector3(.366,.025,.145),Vector2(.648,.432),STUB,.44)
	for i in 3:
		var y=-.306-.148*i
		letters(root,Vector3(.362,y,.119),["签收   23:17","到场   23:29","注销   23:31"][i],.086,CREAM if i==1 else GOLD)
	returned.hide()

func clockface(at: Vector3,minute: int):
	turn(at,[Vector2(.134,0),Vector2(.134,.015),Vector2(.128,.023),Vector2(.119,.024),
		Vector2(.117,.018),Vector2(0,.017)],Color.WHITE,COPPER,32,FACE)
	rod(at+Vector3.BACK*.017,at+Vector3.BACK*.019,.116,CREAM,PAINT,32)
	for h in 12:
		var a=Basis(Vector3.FORWARD,TAU*h/12.)
		box(at+a*Vector3(0,.10,.02),Vector3(.006,.018,.002),NIGHT,PAINT,a)
	var hour=Basis(Vector3.FORWARD,TAU*(11.+minute/60.)/12.)
	var hand=Basis(Vector3.FORWARD,TAU*minute/60.)
	if minute==29:
		var short_arm=preload("res://scripts/campaign/october88_cast.gd").new()
		short_arm.box(Vector3(0,.03,.022),Vector3(.012,.079,.004),NIGHT,PAINT)
		hour_hand=short_arm.attach(root,"ArrivalHour")
		hour_hand.position=at
		hour_hand.basis=hour
		var needle=preload("res://scripts/campaign/october88_cast.gd").new()
		needle.box(Vector3(0,.04,.026),Vector3(.009,.097,.004),VARNISH,PAINT)
		minute_hand=needle.attach(root,"ArrivalHand")
		minute_hand.position=at
		minute_hand.basis=hand
	else:
		box(at+hour*Vector3(0,.03,.022),Vector3(.012,.079,.004),NIGHT,PAINT,hour)
		box(at+hand*Vector3(0,.04,.026),Vector3(.009,.097,.004),VARNISH,PAINT,hand)
	stud(at+Vector3.BACK*.027,.67)

func switchboard():
	# Two gongs, a striker, ten rotary finger holes, a brass home stop
	# and an insulated cord. The carrier physically drops one floor.
	for x in [-.58,-.296]:
		var at=Vector3(x,.135,.125)
		turn(at,[Vector2(.134,0),Vector2(.135,.024),Vector2(.114,.059),Vector2(.057,.083),
			Vector2(.018,.085),Vector2(.0,.081)],Color.WHITE,COPPER,28,FACE)
		stud(at+Vector3.BACK*.083,1.18)
	rod(Vector3(-.437,-.056,.158),Vector3(-.437,.047,.158),.009,NIGHT,IRON)
	rod(Vector3(-.437,.047,.15),Vector3(-.437,.047,.175),.029,NIGHT,RUBBER,16)
	var dial=Vector3(-.439,-.254,.122)
	rod(dial,dial+Vector3.BACK*.045,.221,NIGHT,RUBBER,36)
	rod(dial+Vector3.BACK*.045,dial+Vector3.BACK*.052,.188,Color.WHITE,COPPER,36)
	for i in 10:
		var v=dial+Basis(Vector3.BACK,.54*i)*Vector3(.14,0,.053)
		rod(v,v+Vector3.BACK*.005,.034,NIGHT,RUBBER,12)
	rod(dial+Vector3.BACK*.053,dial+Vector3.BACK*.058,.087,CREAM,PAINT,24)
	letters(root,dial+Vector3.BACK*.062,"07",.091,NIGHT)
	box(dial+Vector3(.162,-.096,.064),Vector3(.121,.026,.021),Color.WHITE,ZINC,Basis(Vector3.BACK,-.44))
	sweep(PackedVector3Array([Vector3(-.48,-.46,.125),Vector3(-.467,-.566,.132),Vector3(-.339,-.599,.146),
		Vector3(-.187,-.581,.168),Vector3(-.124,-.51,.156),Vector3(-.093,-.279,.126)]),.015,SILK,IRON)
	casting(Vector3(.304,.035,.129),Vector3(.821,.53,.041),.022,ZINC)
	paper(root,Vector3(.304,.035,.153),Vector2(.776,.485),PATCH,.48)
	for i in 2:
		letters(root,Vector3(.366,-.321-.227*i,.114),["图底  −14.70 m","来电  −18.90 m"][i],.088,CREAM if i==0 else GOLD)
	rod(Vector3(-.029,-.592,.132),Vector3(-.029,-.276,.132),.013,Color.WHITE,COPPER)
	var slider=preload("res://scripts/campaign/october88_cast.gd").new()
	slider.casting(Vector3.ZERO,Vector3(.11,.063,.046),.016,IRON,SILK)
	slider.stud(Vector3(0,0,.024),1.18)
	carriage=slider.attach(root,"Caller")
	carriage.position=Vector3(-.029,-.321,.145)
	# Six contacts, one measured interval per hop, only on the relay.
	for i in 6:
		contacts.append(jewel(root,Vector3(.117+.066*i,-.435,.113),.018,GOLD))
	letters(root,Vector3(.606,-.435,.116),"−120 s",.057,GOLD)

static func feed(leaf: MeshInstance3D,edge: float,height: float,amount: float,crop:=1.):
	leaf.visible=amount>.001
	if not leaf.visible: return
	leaf.scale.y=amount
	leaf.position.y=edge+height*amount*.5
	leaf.material_override.uv1_scale=Vector3(1.,amount*crop,1.)

func present(game,marked: Dictionary):
	var s=game.state
	var row=Case.reel(s,index)
	var age=s.elapsed-row.get("finish",INF)
	var stroke=.0
	if row.is_empty():
		for p in game.players.values():
			if p.hold_key==key and not p.station_latched and Cues.awake(s,p):
				stroke=maxf(stroke,p.hold_progress/Case.HOLD[index])
	var done=marked.has(Case.TAGS[index]) and row.is_empty() and stroke<=0.
	if done: age=INF
	var set_up=row.has("armed") or age>=0.
	if set_up: stroke=1.
	var state=[set_up,done,stroke]
	if age<0. or done:
		if settled==state: return
		settled=state
	else: settled=[]
	var audio=game.world.imprint
	var where=root.transform*FOCUS
	var progress=clampf(stroke,.0,1.)
	lens.emission_energy_multiplier=1.87 if done else 1.22 if set_up else .21+progress
	var clicks=0
	match index:
		0:
			clicks=9 if age>=.32 else clampi(floori(progress*8.),0,8)
			for i in 9: contacts[i].emission_energy_multiplier=1.81 if i<clicks else .0
			counter.text="09   /   08   到" if clicks==9 else "应答  %02d   /   08"%clicks
			if age>=.0 and not done:
				var answer=row.finish+.27
				var chair=where+root.basis.x*1.32
				if audio.previous<answer and answer<=s.elapsed and s.elapsed-audio.previous<.47 and game.phase=="playing":
					game.sound.play_point("october_answer",chair,-3.,REPLY,1.,null,false,2)
				audio.play(game,row.finish+.69,"desk_chair",chair,-7.)
		1:
			var across=smoothstep(.0,1.,progress)
			var stock_card=CARD if age>=.34 else CLEAN
			var minute=29.-12.*across
			minute_hand.rotation.z=-TAU*minute/60.
			hour_hand.rotation.z=-TAU*(11.+minute/60.)/12.
			# Seat both sets of punches on the same pins. The return fork
			# fans them out for a beat so the two red strikes are legible.
			var separation=.14*(1.-across+smoothstep(.04,.37,age))
			for i in 2:
				slips[i].material_override.albedo_texture=stock_card
				slips[i].material_override.emission_texture=stock_card
				slips[i].position.x=-.394+(i*2.-1.)*separation
				feed(slips[i],-.445,.35,1.-smoothstep(.79,1.26,age))
			feed(returned,-.456,.28,smoothstep(1.74,2.37,age),.495)
			counter.text="赵建新   本人" if age>2.1 else "注销   02" if age>=.0 else "同号   S-07" if set_up else "相差  %02d  分"%roundi(12.*(1.-across))
			if age>=0. and not done:
				audio.play(game,row.finish+.34,"drawer_catch",where,-7.)
				audio.play(game,row.finish+1.74,"desk_paper",where,-5.)
		2:
			clicks=clampi(floori(progress*6.),0,6)
			counter.text="%02d   /   06     23:%02d"%[clicks,29-clicks*2]
			carriage.position.y=-.321-.227*progress
			for i in contacts.size():
				contacts[i].emission_energy_multiplier=1.87 if i<clicks else .01
			if age>=.0 and not done: audio.play(game,row.finish+.11,"spindle_return",where,-5.)
	if not done and clicks>last_count and clicks>0 and last_count>=0 and (index==2 or clicks<=8):
		audio.play(game,s.elapsed,"case_clasp" if index==0 else "b3_burr",where,-9.)
	last_count=clicks
