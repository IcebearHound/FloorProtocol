extends "res://scripts/campaign/night_cast.gd"
## Place the authored sets using the same metre coordinates as NightTrial.
## Each scene is local to its passenger or to the current spectator.
var root: Node3D
var bulbs=[]
var cabin
var locked: Node3D
var finder: SpotLight3D
var stack_tags=[]
var curtains=[]
var room_glint: OmniLight3D
var spray: MultiMeshInstance3D

func aisle(code: String,room: Dictionary):
	var end=Trial.LENGTH[code]
	piece("exit",root,Vector3(0,0,-end))
	exit_sign(root,Vector3(0,2.783,-end+.194))
	light(root,Vector3(0,1.815,-end-.996),Color("70d2e3"),3.47,4.3)
	light(root,Vector3(-.188,1.749,-end+.617),Color("68d5ef"),2.47,5.1)
	if code in ["claim","flood","print"]:
		locked=piece("barricade",root,Vector3(0,1.145,-end+.261))
	if code!="ward":
		piece("rear",root,Vector3(0,0,1.876)).rotation.y=PI
	if code in Line.CARS:
		rolling(code,end)
	elif code=="ward":
		infirmary(end)
	elif code=="kiln":
		foundry(room,end)
	elif code=="claim":
		depot(end)

func rolling(code: String,end: float):
	piece("car_end",root,Vector3(0,0,-end))
	for i in ceili((end+2.)/4.):
		var z=-4.*i
		piece("car",root,Vector3(0,0,z))
		for side in [-1,1]:
			var at=Vector3(side*2.415,0,z)
			var pod="doors" if (i+int(side>0))%3==0 else "bench"
			piece(pod,root,at).rotation.y=-side*PI*.5
			if code=="flood" and pod=="bench":
				piece("broken",root,at).rotation.y=-side*PI*.5
		if code=="veil": piece("wedding",root,Vector3(0,0,z))
		var shade="94c6d3" if code=="flood" else "b1d5bc"
		bulbs.append(light(root,Vector3(.518 if i%2 else -.518,2.583,z-.719),Color(shade),1.671,5.06))
	if code=="flood":
		spray=Masks.drift(root,Vector3(.068,1.711,-8.4),Vector3(4.4,-3.48,20.),247,Color("97d7ec7d"),.637,.012,11.)
	else:
		Masks.drift(root,Vector3(0,1.57,-end*.5),Vector3(3.6,-2.9,end),141,Color("d4c38794"),.069,.019)
	finder=Masks.cone(root,Vector3(.291,2.793,-1.23),Vector3(0,.54,-4.33),Color("a2c9ce"),2.69,6.72,48.)
	if code=="veil": finder.light_color=Color("ffbf8b")

func infirmary(end: float):
	piece("car_end",root,Vector3(0,0,-end))
	piece("ward_end",root,Vector3(0,0,6.37)).rotation.y=PI
	# One bed has rolled onto the other side of the corridor.
	piece("inverted",root,Vector3(-.397,3.393,-7.63)).rotation=Vector3(.01,.216,PI)
	var sequence=["treatment","isolation","xray","treatment","isolation","xray","isolation","treatment"]
	for i in 8:
		var z=4.92-i*3.2
		piece("ward_bay",root,Vector3(0,0,z))
		if i not in [1,5]:
			piece("strip",root,Vector3(0,0,z))
			bulbs.append(light(root,Vector3(0,2.859,z),Color("a9dac6"),1.955,5.38))
		for side in [-1,1]:
			var bay=sequence[(i+2*int(side>0))%8]
			var unit=piece(bay,root,Vector3(2.453*side,0,z))
			unit.rotation.y=-side*PI*.5
			var number=8-i if side>0 else i+1
			if bay=="isolation":
				Print.Press.number(unit,Vector3(.894,2.247,-.079),Vector2(.543,.207),11+number,Basis.IDENTITY,.38)
			elif bay=="xray":
				light(root,Vector3(1.972*side,1.87,z-.319*side),Color("8ed6dd"),.674,2.91)
			else:
				Print.bed(unit,Vector3(0,2.913,.161),number)
				light(root,Vector3(3.242*side,1.787,z),Color("ec6940"),.994,2.41)
		if i%3!=1:
			piece("papers",root,Vector3(0,0,z)).rotation.y=PI if i%2 else 0.
	finder=Masks.cone(root,Vector3(.624,3.087,.76),Vector3(0,1.216,3.262),Color("d5e7cc"),2.714,5.88,48.)
	room_glint=light(root,Vector3(1.306,2.481,5.527),Color("d43521"),1.798,3.741)
	Masks.drift(root,Vector3(0,1.673,-6.34),Vector3(4.418,-3.372,24.),198,Color("93cebe96"),.057,.023)

func foundry(room: Dictionary,end: float):
	piece("furnace_end",root,Vector3(0,0,-end))
	for i in ceili((end+2.)/4.):
		var z=-4.*i
		piece("foundry",root,Vector3(0,0,z))
		bulbs.append(light(root,Vector3(0,3.372,z-.314),Color("ff9655"),2.347,7.227))
		if i%2:
			light(root,Vector3(0,-.717,z),Color("ff491c"),1.432,4.13)
	for i in Trial.COVERS.size():
		var x=Trial.shade(room,i)
		var z=-Trial.COVERS[i]
		var shelter=piece("shelter",root,Vector3(signf(x)*.76,0,z))
		shelter.scale.x=signf(x)
		Print.Press.number(root,Vector3(shelter.position.x,1.531,z+1.397),Vector2(.431,.241),i)
		light(root,Vector3(x,1.397,z),Color("47d5ff"),3.85,3.57)
		Print.Press.number(root,Vector3(x,2.536,z-.885),Vector2(1.08,.577),i,Basis.IDENTITY,.55)
		Masks.drift(root,Vector3(-signf(x)*3.38,1.717,z-.444),Vector3(.594,4.275,2.732),65,Color("ff874ab3"),.144,.021,3.52)
	Masks.drift(root,Vector3(0,1.372,-10.441),Vector3(2.401,3.16,22.),249,Color("ffbb67bb"),.301,.017,3.465)
	Masks.cone(root,Vector3(.035,5.047,-19.178),Vector3(0,.041,-14.37),Color("ff6f35"),6.87,10.827,51.)

func depot(end: float):
	piece("archive_end",root,Vector3(0,0,-end))
	for j in ceili((end+2.)/4.):
		var z=-j*4.
		piece("archive",root,Vector3(0,0,z))
		for s in [-1,1]:
			var which="cage" if (j+int(s>0))%3==1 else "pigeon"
			piece(which,root,Vector3(s*3.911,0,z)).rotation.y=-s*PI*.5
			if j%2==int(s>0):
				stack_tags.append(piece("bunch",root,Vector3(s*1.17,4.681,z)))
		bulbs.append(light(root,Vector3(0,3.427,z),Color("ffbb70"),2.682,6.67))
	for i in Trial.STACKS.size():
		var footprint=Trial.STACKS[i]
		var p=footprint.get_center()
		var cases=piece("belt" if i in [0,3] else "freight",root,Vector3(p.x,0,-p.y))
		cases.scale=Vector3(footprint.size.x,1.,footprint.size.y)
	for side in [-1,1]:
		Print.board(root,Vector3(side*2.88,2.242,-end+.134),Vector2(3.235,.448),Print.Board.LUGGAGE)
	Masks.drift(root,Vector3(0,2.123,-8.713),Vector3(7.3,-4.51,20.),261,Color("e7b064af"),.044,.022)
	finder=Masks.cone(root,Vector3(-1.72,3.571,.162),Vector3(0,1.1,-2.78),Color("ffc481"),3.219,8.08,53.)

var incident={}
var onlooker=Line.Tells.new()
var first_bank: Node3D
var changed_bank: Node3D
var platform_seat: Node3D
var paper_stack: Node3D
var concealed: Node3D
var reveal_at=-1.

func lamp_bank(sign: Dictionary) -> Node3D:
	var bank=mount(root,Vector3.ZERO)
	Print.destination(bank,Vector3(0,2.072,-6.215),sign.name)
	for i in int(sign.count):
		var x=(float(i)-float(sign.count-1)*.5)*.731
		piece("delta" if i==sign.odd else "roundel",bank,Vector3(x,1.226,-6.166))
	return bank

# Build the prop once, behind the normal view. Rechecks do not spawn
# another copy or change the destination even if the passenger spins.
func waiting_room():
	var left=piece("seat",root,Vector3(-2.388,0,-5.091))
	var right=piece("seat",root,Vector3(2.581,0,-4.786))
	left.rotation.y=.394
	right.rotation.y=-.717
	paper_stack=piece("papers",root,Vector3(-1.733,0,-3.896))
	if incident.is_empty(): return
	var s=int(incident.side)
	platform_seat=left if s<0 else right
	concealed=mount(root,Vector3.ZERO)
	concealed.hide()
	match incident.prop:
		"lost","double":
			# Borrow only the actual umbrella mesh, never another car,
			# light, seat, sound source or collision body.
			var copy=MeshInstance3D.new()
			copy.mesh=cabin.get_node("RedUmbrella").mesh
			concealed.add_child(copy)
			copy.position=Vector3(1.73*s,.813,-4.46)
			copy.rotation.z=s*.1
			if incident.prop=="double":
				var twin=copy.duplicate()
				concealed.add_child(twin)
				twin.position.x+=s*.18
				twin.rotation.z=-s*.1
		"copies":
			piece("papers",concealed,paper_stack.position+Vector3(.38,.009,-.15))
		"parcel":
			piece("baggage",concealed,Vector3(s*1.71,0,-4.287),.34).rotation.y=-s*.29
		"embers","sparks","scorch":
			var falling=incident.prop=="scorch"
			var floor_ash=incident.prop=="embers"
			var at=Vector3(1.64*s,.43 if floor_ash else 1.44,-4.372)
			var colour=Color("bac7d3bc") if falling else Color("ffa762ce")
			Masks.drift(concealed,at,Vector3(.26,.87 if floor_ash else -2.61 if falling else 2.61,.21),13,colour,.26,.026,1.83)
		"pulse","breath":
			room_glint=light(concealed,Vector3(s*1.76,1.48,-5.76),Color("efba85") if incident.prop=="pulse" else Color("bedcff"),.39,1.93)

func recheck_stop(row: Dictionary,t: float):
	if incident.is_empty(): return
	if reveal_at<0.:
		var view=Basis.from_euler(Vector3(row.pitch,row.yaw,0.))
		onlooker.watch(-view.z,Vector3(-row.x,0.,row.d-6.2),row.x)
		if onlooker.furthest<incident.look: return
		reveal_at=t
		concealed.show()
		if changed_bank:
			first_bank.hide()
			changed_bank.show()
		match incident.prop:
			"turn": platform_seat.rotation.y+=incident.side*.77
			"reverse": paper_stack.position.x*=-1.
			"negative": paper_stack.rotation.y=PI
	var elapsed=t-reveal_at
	if incident.pane: cabin.glass.set_shader_parameter("false_pane",Vector3(incident.pane,incident.side,elapsed))
	match incident.prop:
		"lift": paper_stack.position.y=.156+.048*sin(elapsed*2.51)
		"fold": paper_stack.rotation.z=.143+.12*sin(elapsed*1.76); paper_stack.position.y=.104
		"slide": platform_seat.position.x=incident.side*(2.16+.17*cos(elapsed*1.41))
		"slide_papers": paper_stack.position.x=-1.733+.54*sin(elapsed*.98)
		"pulse": room_glint.light_energy=.29+1.64*pow(.5+.5*cos(elapsed*5.85),8.)
		"breath": room_glint.light_energy=.48+.45*sin(elapsed*2.11)

func platform(clinic: String,sign: Dictionary,returning:=false,initial: Dictionary={}):
	piece("platform",root)
	# The original car has a sloped return above each door. The long
	# bays between them already carry the Four Crossings advertisements.
	var header=Print.board(root,Vector3(0,2.755,-1.059),Vector2(2.087,.276),Print.Board.TURNBACK if returning else Print.Board.ARRIVAL,.83)
	header.rotation.x=PI*.25
	for side in [-1,1]:
		Print.board(root,Vector3(6.94*side,2.755,-1.059),Vector2(1.725,.171),Print.Board.GAP).rotation.x=PI*.25
		Print.Press.number(root,Vector3(side*3.51,2.014,-5.258),Vector2(.494,.292),6,Basis.IDENTITY,.45)
		var tint=Color(Masks.LIGHT[clinic]) if returning else Color("b4c3d2")
		light(root,Vector3(2.734*side,1.991,-3.452),tint.lightened(.22),1.471,4.375)
	Print.board(root,Vector3(0,2.637,-6.284),Vector2(1.505,.197),Print.Board.RAILWAY,.52)
	if returning:
		Print.siding(root,Vector3(0,2.072,-6.215),clinic)
		Print.board(root,Vector3(0,1.232,-6.209),Vector2(2.544,.32),Print.Board.TURNBACK,.94)
	else:
		if not initial.is_empty() and initial!=sign:
			first_bank=lamp_bank(initial)
			changed_bank=lamp_bank(sign)
			changed_bank.hide()
		else: first_bank=lamp_bank(sign)
	light(root,Vector3(0,2.549,-5.767),Color("cadbc5"),1.133,3.871)
	light(root,Vector3(.18,3.207,-10.121),Color("ffc779"),3.992,8.107)
	Masks.cone(root,Vector3(1.497,4.031,-4.276),Vector3(-.461,0,-4.841),Color("c2e6d5"),4.292,7.61,59.)
	Masks.drift(root,Vector3(.304,1.758,-4.416),Vector3(6.217,-3.721,3.641),97,Color("b2c2b896"),.089,.023)
	# The same benches, lighting and litter at every public stop. Only
	# the service siding, after the abduction, shows the real machinery.
	if not returning:
		waiting_room()
		return
	match clinic:
		"ward":
			piece("cot",root,Vector3(-2.187,0,-4.884)).rotation.y=.537
			piece("cot",root,Vector3(2.393,0,-5.067)).rotation.y=-.941
			for s in [-1,1]:
				curtains.append(piece("curtain",root,Vector3(2.863*s,0,-5.733)))
				curtains.back().rotation.y=-.369*s
			piece("papers",root,Vector3(-.153,0,-4.219))
			room_glint=light(root,Vector3(-2.201,1.843,-5.471),Color("c84531"),1.,3.254)
		"kiln":
			piece("bleeder",root,Vector3(-2.287,0,-5.229)).rotation.y=.321
			piece("bleeder",root,Vector3(2.497,-.269,-4.832)).rotation.y=-.492
			Masks.drift(root,Vector3(1.823,1.917,-4.463),Vector3(.559,3.44,1.368),69,Color("ff913dc8"),.371,.021,3.27)
			room_glint=light(root,Vector3(1.903,.417,-4.277),Color("ff7e3c"),1.,3.442)
		"claim":
			piece("baggage",root,Vector3(-2.263,0,-4.657)).rotation.y=.487
			piece("seat",root,Vector3(2.417,0,-5.119)).rotation.y=-.537
			stack_tags.append(piece("bunch",root,Vector3(2.677,3.953,-5.112)))
		"switch":
			for s in [-1,1]:
				piece("block_signal",root,Vector3(s*2.282,0,-4.517)).rotation.y=-s*.43
				light(root,Vector3(s*2.17,2.226,-4.117),Color("ff411f"),1.43,2.491)
		"print":
			for s in [-1,1]:
				piece("drying",root,Vector3(s*2.174,0,-4.961)).rotation.y=-s*.492
				light(root,Vector3(s*1.857,2.842,-4.341),Color("ff432f"),2.43,3.591)
		"veil":
			for s in [-1,1]:
				warmth(root,Vector3(s*2.076,2.182,-4.514),1.41)
				light(root,Vector3(s*2.092,2.24,-3.927),Color("fe5a25"),1.897,3.142)
		"hooks":
			for s in [-1,1]:
				piece("hooks",root,Vector3(s*2.286,3.709,-4.823),1.36)
		"flood":
			for s in [-1,1]:
				var drain=mount(root,Vector3(s*2.271,1.273,-4.966),-s*.37)
				piece("manifold",drain)
				piece("valve",drain)
				Print.label(drain,Vector3(0,.742,-.157),Vector2(.582,.15),Print.Plaque.DRAIN,.54)
		"safe":
			piece("seat",root,Vector3(-2.388,0,-5.091)).rotation.y=.394
			piece("seat",root,Vector3(2.581,0,-4.786)).rotation.y=-.717
