extends "res://scripts/campaign/linen_grip.gd"
## The nurse's check band and the single counterfoil live in the same spring
## clip. No pulse trace, comparison, or private identity reaches this rig.
const INDEX=preload("res://assets/fonts/Oswald-Variable.ttf")
const INK=Color("14294e")
const TEAL=Color("1c438c")
const RED=Color("a33828")
const PANEL=Transform3D(Basis(Vector3.RIGHT,-.132)*Basis(Vector3.BACK,-PI*.5),Vector3(0,-.049,.036))
var sleeve: Node3D
var ticket: Node3D
var lamp: OmniLight3D
var head=-1
var spine=-1
var phase=0.
var lifted=0.
var near_coat=0.
var received=INF
var selected=false
var initialized=false
var waiting=true
var press=0.
var raising=0.
var index=-1

class Cuff extends "res://scripts/campaign/residential_mesh.gd":
	const FACE=Basis(Vector3.RIGHT,PI/2)
	const STEEL=Color("cbc7ad")
	const CARD=Color("f7eacb")

	func surface(finish: int) -> StandardMaterial3D:
		var m=super.surface(finish)
		if finish==PAINT:
			# Retain ink contrast when the player stands between platform lamps.
			m.emission_enabled=true
			m.emission_operator=BaseMaterial3D.EMISSION_OP_MULTIPLY
			m.emission=Color("fdf0de")
			m.emission_energy_multiplier=.095
		return m

	func band():
		# Taper with the doctor's sleeve rather than fitting a flat ring.
		turn(Vector3.ZERO,[Vector2(.032,-.08),Vector2(.039,-.08),Vector2(.04,-.079),
			Vector2(.032,-.019),Vector2(.031,-.018),Vector2(.025,-.018)],TEAL)
		for y in [-.075,-.026]:
			var r=.030-y*.134
			turn(Vector3.ZERO,[Vector2(r+.0004,y-.001),Vector2(r+.0002,y+.001)],CARD)
		pose=PANEL
		soft(Vector3(0,0,-.003),Vector3(.059,.011,.065),.008,TEAL,PAINT,FACE)
		soft(Vector3(0,0,.003),Vector3(.056,.002,.060),.006,CARD,PAINT,FACE)
		box(Vector3(-.0185,0,.0043),Vector3(.016,.055,.0006),TEAL)
		# Stamped clip. The free jaw is in front of the paper.
		soft(Vector3(.029,0,.002),Vector3(.016,.004,.037),.003,STEEL,METAL,FACE)
		box(Vector3(.026,0,.005),Vector3(.004,.032,.006),STEEL,METAL)
		soft(Vector3(.033,0,.0066),Vector3(.018,.002,.034),.003,STEEL,METAL,FACE)
		for y in [-.012,.012]: rod(Vector3(.025,y,.008),Vector3(.025,y,.0095),.0028,BRASS)

	func stub():
		# The left edge stays behind the jaw even before it seats.
		soft(Vector3.ZERO,Vector3(.103,.0018,.067),.002,CARD,PAINT,FACE)
		box(Vector3(.006,.024,.001),Vector3(.089,.011,.0005),RED)
		for i in 9:
			box(Vector3(.047,(i-4)*.007,.001),Vector3(.0012,.003,.0005),TEAL)
		for i in 13:
			box(Vector3(-.029+.0045*i,-.024,.001),Vector3(.001 if i%3 else .002,.008,.0005),TEAL)
		rod(Vector3(.036,-.024,.0008),Vector3(.036,-.024,.0013),.0035,INK,PAINT)

func imprint(parent,at: Transform3D,text: String,em: float,ink: Color):
	var label=Label3D.new()
	label.name="Ink"+text.replace(" ","")
	label.text=text; label.font=INDEX; label.font_size=80; label.pixel_size=em/80.
	label.outline_size=0; label.modulate=ink; label.double_sided=false
	label.transform=at; parent.add_child(label)

func attach(view,seat: String):
	bind(view); name="PulseSleeve"
	for i in rig.get_bone_count():
		if "LeftHandIndex2" in rig.get_bone_name(i): index=i
		match actor.Motion.tag(rig.get_bone_name(i)):
			"head": head=i
			"spine": spine=i
	phase="ABCD".find(seat)*2.16
	var strap=Cuff.new(); strap.band()
	sleeve=strap.mount(view,"Wrist102",1,0.)
	imprint(sleeve,PANEL.translated_local(Vector3(.006,0,.005)),seat,.057,INK)
	imprint(sleeve,PANEL.translated_local(Vector3(-.018,0,.005))*Transform3D(Basis(Vector3.BACK,PI*.5),Vector3.ZERO),"102",.017,Cuff.CARD)
	var stub=Cuff.new(); stub.stub()
	ticket=stub.mount(view,"TransferStub",1,0.)
	imprint(ticket,Transform3D(Basis.IDENTITY,Vector3(.004,-.001,.0017)),"07 "+seat,.039,INK)
	ticket.hide()
	lamp=OmniLight3D.new(); view.add_child(lamp); lamp.name="GateLight"
	lamp.position=Vector3(0,1.83,.83); lamp.omni_range=1.95
	lamp.light_color=Color("b8d2ff"); lamp.light_energy=.42

func present(chosen: bool,reading: bool,mode: String,stage: String,dt: float):
	waiting=mode=="waiting"
	if not initialized:
		# A restored or late boarding already has the paper seated.
		near_coat=float(chosen); lifted=float(reading)
		initialized=true
	elif chosen!=selected:
		received=0. if chosen and waiting else INF
	received+=dt
	selected=chosen
	lifted=move_toward(lifted,float(reading),dt/.41)
	near_coat=move_toward(near_coat,float(selected),dt/.44)
	# A rapid reissue removes the paper immediately; never snap the
	# previous holder's real arm back to the idle track.
	var accepting=received>=.13 and received<.58
	var pinning=received>=.045 and received<.62
	raising=move_toward(raising,float(accepting),dt/(.28 if accepting else .56))
	press=move_toward(press,float(pinning),dt/(.375 if pinning else .43))
	ticket.visible=chosen
	lamp.light_energy=lerpf(lamp.light_energy,.66 if chosen else .42,1.-exp(-dt*4.))
	lamp.light_color=Color("fc503c") if stage=="ambush" else Color("b8d2ff")

func _process_modification_with_delta(_delta: float):
	var axes=actor.global_basis.orthonormalized()
	var time=actor.clock
	var breath=sin(phase+time*1.33)
	var shift=cos(phase+time*.91)
	var show=smoothstep(0.,1.,lifted)
	var secure=smoothstep(0.,1.,near_coat)
	var reach=smoothstep(.0,1.,raising)
	var look=.092*show+.11*reach+.043*shift
	if waiting:
		orient(spine,Basis(axes.z,.025*shift)*world_pose(spine).basis.orthonormalized())
		orient(head,axes*Basis.from_euler(Vector3(look,.067*breath,-.056*shift))*axes.inverse()*world_pose(head).basis.orthonormalized())
	var left=chains.left
	var low=Vector3(.169+.065*shift,1.066+.050*breath,.137+.039*breath)
	var high=Vector3(-.027,1.356,.221)
	var brief=Vector3(-.026,1.245+.009*breath,.197)
	var point=low.lerp(brief,secure).lerp(high,maxf(show,reach))
	bend(left.arm,left.forearm,left.hand,actor.to_global(point),axes*Vector3(1.,-.43,.52))
	var elbow=world_pose(left.forearm)
	var wrist=world_pose(left.hand)
	var axis=(wrist.origin-elbow.origin).normalized()
	var front=axes.z.slide(axis).normalized()
	var across=axis.cross(front)
	orient(left.forearm,Basis(-front,axis,across))
	var palm=world_pose(left.hand).basis.orthonormalized()
	# At rest the fingers hang loosely, not in a permanent invitation.
	var droop=axes*Vector3(-.36+.14*shift,-.94,.04).normalized()
	var release=(1.-maxf(show,reach))*(1.-secure)
	var offered=palm*Basis(Vector3.UP,.43-.56*show+.25*release)
	var relaxed=Basis(Quaternion(palm.y,droop))*offered
	orient(left.hand,offered.slerp(relaxed,.81*release))
	if index>=0: orient(index,world_pose(index).basis.orthonormalized()*Basis(Vector3.RIGHT,.33-.19*show))
	sleeve.global_transform=Transform3D(Basis(across,axis,front),wrist.origin)
	var slip=.004*(1.-smoothstep(.32,.59,received))
	ticket.global_transform=sleeve.global_transform*PANEL.translated_local(Vector3(.080+slip,0,.0048))
	hand_error=actor.to_local(wrist.origin).distance_to(point)
	if press>0.: seat_paper(axes,smoothstep(0.,1.,press))

# Secure the leading edge under the spring jaw before lowering the arm.
func seat_paper(axes: Basis,amount: float):
	var right=chains.right
	var jaw=sleeve.global_transform*PANEL
	var start=world_pose(right.hand)
	var end=jaw.basis*Basis(Vector3.BACK,.29)*Basis(Vector3.UP,Vector3.RIGHT,Vector3.FORWARD)
	var contact=jaw*Vector3(.033,0,.0076)
	var target=contact-end*Vector3(-.01496,.12653,.06460)
	var wrist=start.origin.lerp(target,amount)+axes*Vector3(-.037,0,.095)*sin(PI*amount)
	var pose=start.basis.orthonormalized().slerp(end,amount)
	reach_with_clavicle(right,wrist)
	bend(right.arm,right.forearm,right.hand,wrist,axes*Vector3(-.64,-1.,-.23))
	orient(right.hand,pose)
	hand_error=maxf(hand_error,world_pose(right.hand).origin.distance_to(wrist))
