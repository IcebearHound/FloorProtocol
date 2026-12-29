extends "res://scripts/campaign/field_hardware.gd"
## The analogue alternative at 01. Pull down the two brass shutters in
## either order. One player's inspection stays open for the next player.
const Sheet=preload("res://scripts/campaign/forecourt_shift.gd")
const Livery=preload("res://scripts/campaign/petrol_eaves.gd")
var pockets=[]
var minute_hand: Node3D
var hour_hand: Node3D
var previous=-1.

class Press extends "res://scripts/campaign/casting_surface.gd":
	func housing():
		soft(Vector3(0,.157,0),Vector3(1.326,.078,.432),.044,Color.WHITE,IRON)
		for side in [-1,1]:
			var x=side*.49
			box(Vector3(x,.426,0),Vector3(.096,.571,.146),Color.WHITE,ZINC)
			box(Vector3(x,.217,0),Vector3(.218,.089,.305),Livery.OXIDE)
			for y in [.386,.482]:
				box(Vector3(x,y,0),Vector3(.098,.043,.15),BELT)
		casting(Vector3(0,1.327,-.024),Vector3(1.428,1.503,.333),.074,PAINT,Livery.RED)
		casting(Vector3(0,1.341,.139),Vector3(1.375,1.258,.048),.041,IRON)
		casting(Vector3(0,1.844,.165),Vector3(1.254,.181,.024),.022,RUBBER)
		soft(Vector3(0,2.097,.029),Vector3(1.542,.04,.496),.035,Color.WHITE,ZINC)
		for side in [-1,1]:
			var x=side*.324
			casting(Vector3(x,1.215,.168),Vector3(.618,.998,.021),.036,ZINC)
			casting(Vector3(x,1.217,.182),Vector3(.572,.955,.014),.028,RUBBER)
			box(Vector3(x,1.563,.199),Vector3(.479,.146,.016),Color("c3a76b"))
			for dx in [-.249,.249]:
				rod(Vector3(x+dx,.814,.205),Vector3(x+dx,1.479,.205),.014,Color.WHITE,ZINC)
			for y in [.656,2.014]: stud(Vector3(side*.602,y,.148),1.1)
		# Mechanical clock; its hands are separate and follow story time.
		rod(Vector3(0,1.91,0),Vector3(0,2.386,0),.074,Color.WHITE,IRON)
		rod(Vector3(0,2.536,-.09),Vector3(0,2.536,.089),.397,Color.WHITE,IRON,40)
		rod(Vector3(0,2.536,.09),Vector3(0,2.536,.112),.368,Color.WHITE,ZINC,40)
		rod(Vector3(0,2.536,.112),Vector3(0,2.536,.131),.351,LIGHT,PAINT,40)
		for i in 60:
			var axis=Basis(Vector3.BACK,i*TAU/60.)
			var mark=Vector3(0,2.536,.134)+axis.y*(.292 if i%5==0 else .31)
			box(mark,Vector3(.027,.078,.005) if i%5==0 else Vector3(.007,.027,.005),INK,PAINT,axis)
		rod(Vector3(0,2.536,.133),Vector3(0,2.536,.169),.037,Color.WHITE,COPPER,14)

	func shutter():
		casting(Vector3.ZERO,Vector3(.536,.363,.033),.026,PAINT,Livery.OXIDE)
		casting(Vector3(0,0,.021),Vector3(.472,.29,.017),.019,IRON)
		for dx in [-.148,.148]:
			rod(Vector3(dx,-.017,.031),Vector3(dx,-.017,.117),.028,Color.WHITE,COPPER,12)
			stud(Vector3(dx,-.017,.14),1.26)
		rod(Vector3(-.176,-.017,.117),Vector3(.176,-.017,.117),.026,Color.WHITE,COPPER,16)
		rod(Vector3(-.108,-.017,.117),Vector3(.108,-.017,.117),.031,BELT,PAINT,16)
		for side in [-1,1]:
			box(Vector3(side*.039,-.096,.034),Vector3(.116,.024,.005),LIGHT,PAINT,Basis(Vector3.BACK,side*.58))

func setup(stage):
	name="Island01Clock"
	position=Sheet.CLOCK; rotation.y=PI
	var frame=Press.new(); frame.housing(); frame.attach(self,"PunchClock")
	print_on(self,Vector3(0,1.842,.181),"03   检修班   /   签退卡",.092)
	hour_hand=mount(self,Vector3(0,2.536,.146))
	minute_hand=mount(self,Vector3(0,2.536,.157))
	plate(hour_hand,Vector3(0,.078,0),Vector3(.047,.219,.01),INK)
	plate(minute_hand,Vector3(0,.119,0),Vector3(.027,.317,.009),WIRE)
	var slide=Press.new(); slide.shutter()
	var die=slide.bake()
	for i in 2:
		var x=-.324 if i==0 else .324
		var ticket=mount(self,Vector3(x,1.267,.199))
		plate(ticket,Vector3.ZERO,Vector3(.461,.417,.017),PAPER)
		var stamp=mount(ticket,Vector3(0,-.032,.014))
		stamp.rotation.z=.041 if i==0 else -.059
		print_on(stamp,Vector3(0,.052,0),"13:40",.123,Color("972d1d"))
		print_on(stamp,Vector3(0,-.064,0),"签  退",.067,Color("972d1d"))
		for y in [-.118,.118]: plate(stamp,Vector3(0,y,0),Vector3(.383,.006,.001),WIRE)
		print_on(self,Vector3(x,1.565,.212),Sheet.BADGES[i]+" 号",.108,INK)
		var cover=MeshInstance3D.new(); cover.mesh=die; add_child(cover)
		cover.position=Vector3(x,1.23,.232)
		cover.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var click=stage.emitter(cover,Vector3.ZERO,"contact",-17.)
		pockets.append({"cover":cover,"ticket":ticket,"click":click})

func refresh(fuel,state: Dictionary,now: float):
	if not fuel.w.Rules.active(fuel.c.public): return
	var f=fuel.c.public.five_day
	var minutes=fuel.w.Rules.minute(fuel.c.public)
	hour_hand.rotation.z=-TAU*(minutes%720)/720.
	minute_hand.rotation.z=-TAU*(minutes%60)/60.
	var checked=state.get("checked",{})
	for i in pockets.size():
		var slot=pockets[i]
		var at=float(checked.get(Sheet.BADGES[i],-INF))
		slot.ticket.visible=f.event=="D2-03"
		slot.cover.position.y=1.23-.343*smoothstep(.0,.38,now-at) if slot.ticket.visible and is_finite(at) else 1.23
		if previous>=0. and previous<at and at<=now and now-at<.65: slot.click.play()
	previous=now
