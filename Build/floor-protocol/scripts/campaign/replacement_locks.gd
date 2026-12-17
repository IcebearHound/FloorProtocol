extends RefCounted
## The keeper and the brass key barrel survive the overnight damage. Only
## the sliding bolt and the corroded hood move. Pose from the saved stroke
## rather than a Tween: a released tool or a late peer can see it mid-travel.
const Die=preload("res://scripts/campaign/workshop_metal.gd")
const Sound=preload("res://scripts/world_interaction_audio.gd")
const Layers=preload("res://scripts/render_layers.gd")
const JADE=Color("398878")
const SAFETY=Color("ffb148")
const HANDLE=Vector3(.142,-.116,.062)
const BAR_END=Vector3(.111,.075,.019)
var barrel: MeshInstance3D
var hood: MeshInstance3D
var cap: MeshInstance3D
var pawl: MeshInstance3D
var rear=-1.
var front=-1.

func rear_bolt(keeper: MeshInstance3D,layer: int):
	# Through-bored guides on the original inside face. When the pin is
	# home its left end is behind the strike plate rather than beside it.
	var bed=Die.new()
	bed.soft(Vector3(0,.025,.008),Vector3(.193,.013,.09),.006,bed.ALLOY,bed.METAL,bed.FACE)
	for x in [-.066,.066]:
		bed.soft(Vector3(x,.025,.033),Vector3(.033,.039,.064),.005,JADE,bed.PAINT,bed.FACE)
		bed.turn(Vector3(x,.025,.055),[Vector2(.013,-.018),Vector2(.021,-.018),Vector2(.022,-.015),Vector2(.022,.015),Vector2(.021,.018),Vector2(.013,.018),Vector2(.013,-.018)],bed.BRASS,bed.METAL,20,Basis(Vector3.FORWARD,PI/2))
	bed.box(Vector3(0,.025,.016),Vector3(.081,.021,.004),bed.INK)
	for x in [-.024,0,.024]:
		for sign_y in [-1.,1.]:
			bed.box(Vector3(x,.025+sign_y*.004,.019),Vector3(.016,.004,.002),SAFETY,bed.PAINT,Basis(Vector3.BACK,sign_y*.55))
	bed.mount(keeper,"PinGuides")
	var bar=Die.new()
	bar.turn(Vector3.ZERO,[Vector2(0,-.126),Vector2(.008,-.126),Vector2(.011,-.122),Vector2(.011,.114),Vector2(.016,.115),Vector2(.016,.121),Vector2(0,.121)],bar.ALLOY,bar.METAL,24,Basis(Vector3.FORWARD,PI/2))
	bar.rod(Vector3(0,0,0),Vector3(0,.075,.019),.008,bar.BRASS,bar.METAL,16)
	bar.rod(Vector3(-.007,.075,.019),Vector3(.133,.075,.019),.011,bar.DARK,bar.METAL,16)
	bar.rod(Vector3(.042,.075,.019),Vector3(.128,.075,.019),.016,SAFETY,bar.PAINT,16)
	for x in [.052,.06,.068,.076,.084]:
		bar.rod(Vector3(x,.075,.019),Vector3(x+.003,.075,.019),.0166,bar.BOOT,bar.PAINT,16)
	barrel=bar.mount(keeper,"QuarterTurnBolt")
	for part in [keeper,keeper.get_node("PinGuides"),barrel]: Layers.set_mask(part,layer)
	rear=-1.
	pose_bolt(0.)

func weather_hood(frame: Node3D,old: MeshInstance3D):
	# Use the old inspection subject itself; the fixed emergency keyhole
	# stays on the wall when the shell comes off.
	hood=old
	var seat=Die.new()
	seat.soft(Vector3(0,.05,-.011),Vector3(.17,.009,.107),.01,seat.DARK,seat.METAL,seat.FACE)
	for x in [-.05,-.039,-.028,.028,.039,.05]:
		seat.box(Vector3(x,.041,-.006),Vector3(.004,.061,.006),seat.ALLOY,seat.METAL)
	seat.turn(Vector3(0,.05,-.01),[Vector2(.021,0),Vector2(.021,.043),Vector2(.019,.046),Vector2(0,.046)],seat.BRASS,seat.METAL,24,seat.FACE)
	seat.mount(frame,"CylinderSeat")
	var lid=Die.new()
	lid.soft(Vector3(0,-.055,.003),Vector3(.184,.043,.11),.012,JADE,lid.PAINT,lid.FACE)
	lid.soft(Vector3(0,-.055,.024),Vector3(.164,.007,.099),.008,lid.ALLOY,lid.METAL,lid.FACE)
	lid.soft(Vector3(0,-.055,.028),Vector3(.157,.006,.089),.007,JADE,lid.PAINT,lid.FACE)
	lid.soft(Vector3(0,-.055,.034),Vector3(.057,.008,.052),.009,lid.INK,lid.PAINT,lid.FACE)
	for side in [-1.,1.]:
		for j in 4:
			lid.box(Vector3(side*(.039+j*.009),-.055,.032),Vector3(.005,.03,.002),SAFETY,lid.PAINT,Basis(Vector3.BACK,-side*.41))
		var top=Vector3(side*.069,-.091,.034)
		lid.turn(top,[Vector2(.006,-.005),Vector2(.006,.002),Vector2(.005,.004),Vector2(0,.004)],lid.BRASS,lid.METAL,12,lid.FACE)
	lid.rod(Vector3(.055,-.096,.02),Vector3(.055,-.116,.062),.009,lid.ALLOY)
	lid.rod(Vector3(.055,-.116,.062),Vector3(.167,-.116,.062),.012,lid.BOOT)
	lid.rod(Vector3(.064,-.116,.062),Vector3(.162,-.116,.062),.014,SAFETY,lid.PAINT,16)
	for j in range(5):
		var grip=HANDLE-Vector3(.053+.007*j,0,0)
		lid.rod(grip,grip+Vector3(.003,0,0),.0144,lid.BOOT,lid.PAINT,16)
	cap=lid.mount(frame,"ReplacementHood")
	var lock=Die.new()
	lock.turn(Vector3.ZERO,[Vector2(.022,-.002),Vector2(.022,.004),Vector2(.019,.008),Vector2(0,.008)],lock.BRASS,lock.METAL,26,lock.FACE)
	lock.box(Vector3(0,0,.01),Vector3(.007,.034,.015),lock.IVORY,lock.METAL)
	lock.box(Vector3(0,.014,.018),Vector3(.006,.005,.002),lock.INK)
	pawl=lock.mount(cap,"Cam")
	pawl.position=Vector3(0,-.055,.04)
	front=-1.
	pose_hood(0.)

func pose_bolt(t: float):
	var lift=smoothstep(.04,.26,t)
	var slide=smoothstep(.22,.64,t)
	var lock=smoothstep(.6,.94,t)
	barrel.position=Vector3(.03-.051*slide,.025,.055)
	barrel.rotation=Vector3(.06+.96*lift+1.70*lock,0,0)

func pose_hood(t: float):
	# Lift off the old shell, hook the return over the hinge, press to
	# seat, turn the brass cam. All distances are in the frame's axes.
	var unhook=smoothstep(.055,.26,t)
	var drop=smoothstep(.19,.42,t)
	hood.visible=t<.42
	hood.position=Vector3(-.067*drop,.05-.42*drop,.085*unhook)
	hood.rotation=Vector3(-.56*unhook,0,.8*drop)
	cap.visible=t>.19
	var hook=smoothstep(.19,.49,t)
	var seat=smoothstep(.46,.87,t)
	cap.position=Vector3(.18*(1.-hook),.105-.196*(1.-hook),.018+.15*(1.-hook))
	cap.rotation.x=-1.21*(1.-seat)
	pawl.rotation.z=-PI*.5*smoothstep(.85,.99,t)

func follow(c,key: String,amount: float):
	var at_bar=key=="latch"
	var part=barrel if at_bar else cap
	if not is_instance_valid(part): return
	var last=rear if at_bar else front
	var t=clampf(amount,0.,1.)
	if is_equal_approx(t,last): return
	if last>=0.:
		if t>=1. and last>0.: Sound.play(c,part,"lock_cam")
		elif last<.26 and t>=.26 and t<1.: Sound.play(c,part,"lock_slide")
	if at_bar:
		rear=t
		pose_bolt(t)
	else:
		front=t
		pose_hood(t)

func contact(key: String) -> Vector3:
	if key=="latch": return barrel.to_global(BAR_END)
	if front<.19: return hood.to_global(Vector3(.07,-.041,.042))
	return cap.to_global(HANDLE)
