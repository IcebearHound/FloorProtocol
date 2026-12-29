extends "res://scripts/campaign/night_cast.gd"
## The last name. Three continuous shots over the same set as the walk.
## Nothing in this film issues a wristband or completes intake paperwork.
const FIRST=3.56
const SECOND=7.46
var hinges=[]
var booth: Node3D
var slab: Node3D
var stamp: Node3D
var dye: Node3D
var bulbs=[]
var ticket: Node3D
var doors=[]
var sky: Node3D
var dawn: OmniLight3D
var doctor: Node3D
var previous=-1.

func setup(stage,j: Dictionary):
	for s in [-1,1]:
		var hinge=mount(self,Vector3(s*1.052,.874,-7.072))
		hinges.append(hinge)
		piece("reader_wing",hinge,Vector3(-s*.5,0,0))
		print_on(hinge,Vector3(-s*.501,-.047,.098),"接 应" if s<0 else "专 用",.161)
	booth=mount(self,Vector3(0.,1.43,-9.864))
	print_on(booth,Vector3(0,.238,.061),"市 政 转 运     /     乘 员 回 执",.061)
	var n=j.crew.size()
	for i in n:
		var at=Vector3((i-(n-1)*.5)*.108,.144,.083)
		plate(booth,at,Vector3(.096,.058,.013),INK)
		bulbs.append(lit(plate(booth,at+Vector3.BACK*.015,Vector3(.077,.043,.012),PAPER),GREEN))
	light(booth,Vector3(-.488,.125,.593),Color("ffdbc4"),.681,2.391)
	light(booth,Vector3(.49,-.22,.536),Color("afffef"),.391,1.772)
	slab=mount(booth,Vector3(0,-.152,.118))
	ticket=mount(slab,Vector3.ZERO)
	plate(ticket,Vector3.ZERO,Vector3(1.124,.281,.009),Color("ebd6a1"))
	plate(ticket,Vector3(-.52,0,.007),Vector3(.024,.267,.006),NIGHT_COLOR)
	print_on(ticket,Vector3(-.256,.069,.012),Line.sign_at(j).name+"   →   SAFE-07",.044,INK)
	print_on(ticket,Vector3(-.269,-.036,.013),"车厢 01   /   实到 %02d 人"%n,.04,INK)
	plate(ticket,Vector3(.025,0,.011),Vector3(.004,.236,.003),INK)
	for i in 58:
		plate(ticket,Vector3(.064+i*.00349,-.049,.012),Vector3(.001+posmod(i*37,3)*.00065,.082,.005),INK)
	print_on(ticket,Vector3(.166,.047,.014),"HY - 07",.046,INK)
	stamp=mount(slab,Vector3(.401,.008,.411))
	piece("stamp",stamp)
	dye=mount(ticket,Vector3(.413,.012,.019))
	dye.rotation.z=.131
	print_on(dye,Vector3.ZERO,"到  站",.079,WIRE)
	for s in [-1,1]:
		plate(dye,Vector3(s*.111,0,0),Vector3(.009,.121,.004),WIRE)
		plate(dye,Vector3(0,s*.061,0),Vector3(.228,.009,.004),WIRE)
	# A second pair of leaves opens onto the dawn outside reception.
	sky=mount(self,Vector3(-19.,0,0))
	piece("portal",sky)
	piece("sunrise",sky)
	print_on(sky,Vector3(0,2.503,-12.592),"SAFE-07   /   接 应",.284)
	for s in [-1,1]:
		var sign=print_on(sky,Vector3(2.774*s,2.528,-6.076),"01   /   分 诊" if s<0 else "02   /   登 记",.19)
		sign.rotation.y=-s*.114
		light(sky,Vector3(3.211*s,2.35,-6.735),Color("ffefbe"),1.989,4.59)
		var leaf=piece("airlock",sky,Vector3(s*.8,1.46,-3.563))
		doors.append(leaf)
		print_on(leaf,Vector3(0,-.22,.198),"接 应" if s<0 else "七 站",.146,INK)
	print_on(sky,Vector3(0,3.475,-2.839),"SAFE-07",.498,Color("fff5cd"))
	light(sky,Vector3(-.571,2.618,-1.247),Color("fff6cd"),2.11,6.7)
	dawn=light(sky,Vector3(.813,2.613,-7.27),Color("ffcc9c"),5.,10.27)
	Masks.cone(sky,Vector3(1.433,5.843,-10.541),Vector3(-1.07,.251,-6.441),Color("ffdea9"),7.836,13.281,56.)
	light(sky,Vector3(0,2.124,-11.807),Color("ffd190"),2.184,5.47)
	Masks.drift(sky,Vector3(0,1.896,-6.614),Vector3(5.6,3.78,7.61),123,Color("ffc690a8"),.064,.021)
	doctor=stage.attendant(Vector3.ZERO,"cast/psx/Character_24_Female_Doctor",3,true)
	doctor.reparent(sky,false)
	doctor.position=Vector3(-1.15,0,-6.148)
	doctor.rotation.y=.358
	contact(doctor)
	var clerk=stage.attendant(Vector3.ZERO,"cast/psx/Character_17_Police",1,true)
	clerk.reparent(sky,false)
	clerk.position=Vector3(2.682,0,-7.84)
	clerk.rotation.y=-.64
	clerk.play_action("inspect",12.)
	contact(clerk)

const NIGHT_COLOR=Color("134645")

func run(eye: Camera3D,t: float,sound) -> float:
	for pair in [[.35,"metro_depart",-21.],[.84,"lift_seal",-9.],[2.44,"step_metal",-15.],[3.61,"drawer_slide",-17.],[5.34,"case_clasp",-11.],[5.49,"desk_knock",-8.],[6.18,"desk_paper",-16.],[7.63,"lift_seal",-10.],[9.47,"metro_chime",-22.]]:
		if t>=pair[0] and previous<pair[0]: sound.effect(pair[1],pair[2])
	if t>=9.341 and previous<9.341: doctor.play_action("offer",2.59)
	previous=t
	var slide=smoothstep(.75,1.76,t)
	for i in 2: hinges[i].rotation.y=(1-2*i)*slide*1.51
	if t<FIRST:
		var drift=t/FIRST
		eye.fov=56.-drift*3.
		eye.position=Vector3(.441-.611*drift,1.377+.131*drift,-3.815-4.42*drift*drift)
		eye.look_at(Vector3(-.176*(1.-slide),1.435+.851*(1.-slide),-9.731))
		ticket.hide(); stamp.hide()
		for cell in bulbs: cell.emission_energy_multiplier=.09
		return maxf(1.-smoothstep(0.,.36,t),smoothstep(FIRST-.17,FIRST,t))
	if t<SECOND:
		var portion=(t-FIRST)/(SECOND-FIRST)
		ticket.show(); stamp.show()
		eye.fov=44.5
		eye.position=booth.position+Vector3(-.276+.509*portion,.001-.069*portion,1.299-.114*portion)
		eye.look_at(booth.position+Vector3(-.031+.062*portion,-.025,.042))
		for i in bulbs.size():
			var on=portion>(.092+.312*i/float(bulbs.size()))
			bulbs[i].emission=GREEN if on else GOLD
			bulbs[i].emission_energy_multiplier=1.27 if on else .13
		ticket.position.y=-.241*(1.-smoothstep(FIRST,FIRST+.53,t))
		stamp.position.z=.686-.641*(smoothstep(5.13,5.49,t)-smoothstep(5.61,5.94,t))
		stamp.position.y=.488*(1.-smoothstep(4.92,5.32,t)+smoothstep(5.72,6.093,t))
		dye.visible=t>=5.47
		return maxf(1.-smoothstep(FIRST,FIRST+.12,t),smoothstep(SECOND-.19,SECOND,t))
	var opening=smoothstep(7.798,9.896,t)
	for i in 2: doors[i].position.x=(2*i-1)*(.8+opening*1.568)
	var here=smoothstep(8.15,9.841,t)
	doctor.position=Vector3(-1.042+.29*here,.0,-7.539+1.327*here)
	doctor.moving=t>8.25 and t<9.72
	doctor.rotation.y=.39-.153*here
	eye.fov=61.-opening*6.
	eye.position=sky.position+Vector3(.062+.061*sin(t),1.494+.113*opening,.55-3.692*smoothstep(7.6,11.8,t))
	eye.look_at(sky.position+Vector3(0.,2.975-1.556*smoothstep(8.42,9.97,t),-5.11))
	dawn.light_energy=2.78+opening*3.84
	return maxf(1.-smoothstep(SECOND,SECOND+.18,t),smoothstep(10.89,Line.MOVIE,t))
