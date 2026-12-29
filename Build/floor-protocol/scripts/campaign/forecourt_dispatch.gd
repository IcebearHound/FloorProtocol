extends "res://scripts/campaign/field_hardware.gd"
## Pump 02: a failed price repeater, a paper work order and two mechanical
## line keys. Replicate contacts, not animations; the receipt is readable
## again after a load without playing the printer again.
const Sheet=preload("res://scripts/campaign/forecourt_shift.gd")
const Livery=preload("res://scripts/campaign/petrol_eaves.gd")
const NUMBERS=preload("res://assets/fonts/Oswald-Variable.ttf")
var digits: MeshInstance3D
var led: StandardMaterial3D
var lamp: StandardMaterial3D
var slip: Node3D
var paper: Node3D
var extension: Label3D
var keys=[]
var status: Label3D
var click: AudioStreamPlayer3D
var previous=-1.
var last_word=""

class Phone extends "res://scripts/campaign/casting_surface.gd":
	func body():
		# The foot sits on top of the island, not down on the roadway.
		soft(Vector3(0,.169,0),Vector3(1.226,.102,.429),.038,Color.WHITE,IRON)
		for side in [-1,1]:
			var x=side*.412
			soft(Vector3(x,.484,0),Vector3(.144,.731,.217),.023,Color.WHITE,ZINC)
			soft(Vector3(x,.248,0),Vector3(.223,.077,.286),.024,Livery.OXIDE)
			for y in [.355,.46,.565]:
				box(Vector3(x,y,0),Vector3(.145,.048,.219),BELT)
			rod(Vector3(x,1.96,0),Vector3(x,2.23,0),.044,Color.WHITE,ZINC)
		casting(Vector3(0,1.409,-.021),Vector3(1.418,1.382,.33),.095,IRON)
		casting(Vector3(0,1.422,.141),Vector3(1.372,1.299,.028),.068,ZINC)
		casting(Vector3(0,1.422,.162),Vector3(1.343,1.27,.027),.059,PAINT,Livery.PLATE)
		# Two identical key wells. Neither colour nor position reveals the answer.
		for side in [-1,1]:
			var x=.324*side
			casting(Vector3(x,1.23,.181),Vector3(.607,.362,.052),.04,RUBBER)
			for y in [.851,1.993]: stud(Vector3(.624*side,y,.176),1.18)
			for j in 5:
				box(Vector3(.713*side,1.582+j*.053,-.037),Vector3(.012,.022,.207),Color.WHITE,RUBBER)
		# The amber copy under the steel spring is quite separate from the LED.
		casting(Vector3(-.182,1.72,.183),Vector3(.878,.433,.015),.018,IRON)
		box(Vector3(-.181,1.709,.195),Vector3(.821,.416,.012),Color("d3b372"))
		box(Vector3(-.191,1.714,.205),Vector3(.82,.411,.011),LIGHT)
		casting(Vector3(-.191,1.923,.216),Vector3(.316,.066,.029),.017,ZINC)
		rod(Vector3(-.321,1.94,.233),Vector3(-.061,1.94,.233),.012,Color.WHITE,IRON)
		box(Vector3(-.191,1.728,.212),Vector3(.728,.006,.002),Color("79694e"))
		# Speaker grille and the thermal printer's cut-off edge.
		for j in 6:
			casting(Vector3(.451,1.533+.034*j,.179),Vector3(.268,.016,.013),.007,RUBBER)
		casting(Vector3(0,.956,.184),Vector3(.965,.102,.054),.022,IRON)
		casting(Vector3(0,.957,.214),Vector3(.892,.038,.012),.012,RUBBER)
		for i in 24:
			box(Vector3((i-11.5)*.035,.974,.227),Vector3(.019,.013,.012),Color.WHITE,ZINC)
		# Folded shade and price window on a separate bracket.
		casting(Vector3(0,2.445,0),Vector3(1.59,.55,.199),.048,IRON)
		casting(Vector3(0,2.445,.102),Vector3(1.518,.465,.021),.026,RUBBER)
		soft(Vector3(0,2.743,.053),Vector3(1.65,.048,.366),.042,Livery.RED)
		for x in [-.755,.755]:
			for y in [2.214,2.675]: stud(Vector3(x,y,.104),.9)

	func paddle():
		casting(Vector3.ZERO,Vector3(.546,.304,.063),.032,ORANGE)
		casting(Vector3(0,0,.031),Vector3(.491,.253,.021),.027,PAINT,LIGHT)
		for side in [-1,1]:
			for i in 3:
				box(Vector3((.185+i*.018)*side,0,.043),Vector3(.006,.145,.006),SHADE)

	func price():
		# The same three figures as the plates above bay three; no decimal.
		for j in 3:
			var x=.17+(j-1)*.298
			for y in [2.354,2.536]:
				box(Vector3(x+.101,y,.121),Vector3(.037,.157,.009),Color.WHITE)
				if j==1: box(Vector3(x-.101,y,.121),Vector3(.037,.157,.009),Color.WHITE)
			if j==1:
				for y in [2.265,2.625]: box(Vector3(x,y,.121),Vector3(.188,.037,.009),Color.WHITE)

func setup(stage):
	name="Island02Dispatch"
	position=Sheet.CALL; rotation.y=PI
	var handset=Phone.new(); handset.body(); handset.attach(self,"WorkOrder")
	var signboard=Phone.new(); signboard.price(); digits=signboard.attach(self,"DamagedRepeater")
	led=StandardMaterial3D.new()
	led.albedo_color=Color("fc7a33"); led.emission_enabled=true; led.emission=Color("ff5621")
	digits.material_override=led
	print_on(self,Vector3(-.475,2.446,.12),"油 价",.168,Color("d4c6a6"))
	print_on(self,Vector3(.454,1.87,.18),"值守",.088)
	print_on(self,Vector3(.454,1.773,.18),"内线",.088)
	lamp=lit(plate(self,Vector3(0,2.027,.176),Vector3(.928,.038,.021),INK),GOLD)
	paper=mount(self,Vector3(-.191,1.727,.217))
	print_on(paper,Vector3(0,.079,0),"派工单  /  03 补胎组  2人",.061,INK)
	extension=print_on(paper,Vector3(0,-.113,0),"",.118,Color("923e25"))
	var action=Phone.new(); action.paddle()
	var mesh=action.bake()
	for i in 2:
		var cap=MeshInstance3D.new(); cap.mesh=mesh
		cap.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(cap); cap.position=Vector3(-.324 if i==0 else .324,1.23,.232)
		var number=print_on(cap,Vector3(0,.006,.049),"",.229,INK)
		number.font=NUMBERS
		keys.append({"cap":cap,"number":number})
	slip=mount(self,Vector3(0,.957,.228)); slip.rotation.x=-.23
	plate(slip,Vector3(0,-.192,0),Vector3(.831,.386,.008),PAPER)
	print_on(slip,Vector3(0,-.096,.006),"03    补 胎 签 退",.084,INK)
	print_on(slip,Vector3(0,-.245,.006),"13:40    2 / 2 人",.112,Color("913221"))
	status=print_on(self,Vector3(0,.843,.184),"",.053)
	slip.hide(); paper.hide(); digits.hide()
	click=stage.emitter(self,Vector3(0,1.23,.255),"contact",-16.)

func refresh(fuel,state: Dictionary,now: float):
	var f=fuel.c.public.five_day
	var on_duty=f.event=="D2-03" and not state.is_empty()
	var locked=float(state.get("gate",0.))>=.99
	digits.visible=on_duty and not locked
	paper.visible=on_duty
	if not on_duty:
		if previous>=0.:
			for key in keys: key.number.text=""; key.cap.position.z=.232
			previous=-1.; last_word=""; status.text=""
		lamp.emission_energy_multiplier=0.; slip.hide()
		return
	var crew_key=Sheet.crew_key(f)
	var word=Sheet.crew(f)+"/"+str(crew_key)
	if last_word!=word:
		last_word=word
		extension.text="内线   "+Sheet.crew(f)
		for i in 2: keys[i].number.text=Sheet.dial(f,i)
	var age=now-float(state.get("receipt_at",-INF))
	var wrong=now-float(state.get("echo_at",-INF))
	var signed_out=state.has("receipt_at")
	var cleared=f.done.has("rollcall")
	var event_at=float(state.get("receipt_at",state.get("echo_at",-INF)))
	if previous>=0. and previous<event_at and event_at<=now and now-event_at<.65:
		click.play()
		if signed_out: fuel.c.game.sound.spatial("drawer_slide",slip.global_position,-18.)
	previous=now
	led.emission_energy_multiplier=.95+.24*sin(16.*now)+(.79 if wrong<2.3 else 0.)
	lamp.emission=GREEN if cleared else WIRE if wrong<2.3 else GOLD
	lamp.emission_energy_multiplier=1.36 if cleared or Sheet.calling(f) else .0
	keys[crew_key].cap.position.z=.203 if signed_out else .232
	keys[1-crew_key].cap.position.z=.205 if wrong<.26 and not signed_out else .232
	status.text="101  ·  未登记" if state.has("echo_at") and not cleared else ""
	slip.visible=signed_out
	if signed_out: slip.scale.y=maxf(.02,smoothstep(.06,.69,age))
