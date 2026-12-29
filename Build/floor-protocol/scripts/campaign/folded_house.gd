extends Node3D
## A paper theatre. From the reader's side the roof is missing. From
## across the hall it's the outside of 101, with someone in the doorway.
const Stage=preload("res://scripts/campaign/guest_stage.gd")
const M=Stage.Meshwork
const Lace=preload("res://assets/plus_one/hitcher.res")
const BLUE=Color("164671")
const BLUE2=Color("113550")
const PENCIL=Color("9dcaca")
const TRIM=Color("f4ddad")
const YELLOW=Color("ebad4a")
const GLASS=Color("3b666e")
const BURNT=Color("813932")
const BARK=Color("592c22")
const WALL=Color("9c9d73")
const DARK=Color("110f16")
const STAIN=Color("562321")
var tray
var house
var porch
var latch
var bulb
var lives=[]
var hinges=[]
var stairs=[]

func front(fit):
	porch=Stage.branch(house,Vector3(0.,0.,-.126))
	var b=M.new()
	# Frame and visible thickness of the aperture. Door swings out
	# of the reader's room and towards the second player's face.
	for side in [-1,1]:
		var post=.064*side
		var x=.169*side
		b.box(Vector3(post,.111,0.),Vector3(.013,.222,.022),BARK)
		b.box(Vector3(x,.051,0.),Vector3(.199,.102,.012),WALL)
		for j in 5:
			b.box(Vector3(x,.021*j+.009,-.007),Vector3(.197,.002,.002),Color("83744f"))
		for col in [-1.,1.]:
			b.box(Vector3(x+col*.084,.159,0.),Vector3(.031,.12,.012),WALL)
		b.box(Vector3(x,.162,.0),Vector3(.137,.11,.005),GLASS,M.GLAZE)
		for j in 6:
			b.box(Vector3(x+(j-2.5)*.026,.161,.0),Vector3(.003,.116,.019),BARK)
		b.box(Vector3(x,.14,.0),Vector3(.145,.006,.02),M.IVORY)
		b.box(Vector3(x,.102,.0),Vector3(.16,.005,.03),TRIM)
		b.box(Vector3(x,.212,.0),Vector3(.153,.011,.022),BARK)
		for j in 8:
			var at=x+(j-3.5)*.014
			var height=.017+.007*cos(j*4.+side*2.)
			b.box(Vector3(at,.208-height*.5,-.009),Vector3(.0143,height,.008),STAIN)
	b.box(Vector3(0.,.232,.0),Vector3(.541,.039,.024),BARK)
	b.box(Vector3(0.,.25,.0),Vector3(.553,.007,.044),M.IVORY)
	for s in [-1.,1.]:
		b.soft(Vector3(.0,.233,.015*s),Vector3(.107,.032,.005),.0009,BLUE2)
		fit.print_on(porch,Vector3(.0,.233,.0182*s),"1 0 1",.026,TRIM).rotation.y=PI if s<0 else .0
	b.box(Vector3(.0,.004,-.035),Vector3(.145,.009,.055),Color("704238"))
	for j in 6:
		b.box(Vector3(.0,.009,-.015-j*.009),Vector3(.134,.001,.002),BARK)
	# Weather vane and crooked TV aerial
	var pole=Vector3(-.203,.228,.0)
	b.rod(pole,pole+Vector3(.02,.105,.0),.002,BLUE2)
	for j in 3:
		var here=pole+Vector3(.014+.002*j,.069+.013*j,0.)
		b.rod(here+Vector3(-.047,.006,.0),here+Vector3(.047,-.006,.0),.0012,BLUE2)
	Stage.prop(b,porch,"Residence")
	latch=Stage.branch(porch,Vector3(.058,.006,-.014))
	var door=M.new()
	door.box(Vector3(-.058,.102,.0),Vector3(.116,.204,.008),BURNT)
	for s in [-1,1]:
		for y in [.052,.15]:
			door.box(Vector3(-.058,y,s*.004),Vector3(.096,.086,.004),BARK)
			door.box(Vector3(-.058,y,s*.006),Vector3(.09,.08,.004),BURNT)
		door.box(Vector3(-.098,.095,s*.01),Vector3(.011,.042,.008),YELLOW,M.METAL)
		door.rod(Vector3(-.098,.101,s*.011),Vector3(-.098,.101,s*.019),.006,YELLOW)
		door.box(Vector3(-.058,.152,s*.0083),Vector3(.038,.038,.001),Color("d2291b"),M.PAINT,Basis(Vector3.BACK,.785))
		fit.print_on(latch,Vector3(-.058,.152,.0094*s),"回",.025,TRIM).rotation.y=PI if s<0 else .0
	Stage.prop(door,latch,"PaperHinge")

func furniture(fit):
	var b=M.new()
	b.box(Vector3(0.,.0,.006),Vector3(.541,.005,.273),BARK)
	for j in 18:
		b.box(Vector3((j-8.5)*.03,.002,.003),Vector3(.0296,.003,.263),TRIM.darkened(.37+cos(j*4.)*.055))
	b.box(Vector3(.0,.004,.038),Vector3(.224,.002,.148),BURNT)
	b.box(Vector3(.0,.005,.038),Vector3(.206,.001,.136),TRIM)
	b.box(Vector3(.0,.006,.038),Vector3(.202,.001,.134),STAIN)
	for j in 9:
		b.box(Vector3((j-4)*.0185,.0069,.028),Vector3(.012,.0006,.012),BURNT,M.PAINT,Basis(Vector3.UP,.785))
	for s in [-1,1]:
		var wall=Stage.branch(house,Vector3(.266*s,.002,-.003))
		var wing=M.new()
		wing.box(Vector3(0.,.09,.0),Vector3(.006,.18,.239),WALL)
		for j in 12:
			wing.box(Vector3(-s*.0025,.101,j*.019-.112),Vector3(.002,.147,.006),TRIM)
		wing.box(Vector3(.0,.18,.0),Vector3(.016,.009,.247),BARK)
		wing.box(Vector3(.0,.019,.0),Vector3(.017,.037,.249),BLUE2)
		Stage.prop(wing,wall,"SideFold")
		hinges.append([wall,s])
	# Sofa, a lamp with an actual pool of light and a small sealed copy
	# of the carton, including the red stripe across the adhesive.
	b.soft(Vector3(-.23,.047,.006),Vector3(.035,.089,.185),.007,BLUE2)
	for j in 3:
		b.soft(Vector3(-.193,.027,j*.058-.05),Vector3(.077,.037,.055),.004,GLASS)
	for j in [-1.,1.]:
		b.soft(Vector3(-.198,.039,j*.095+.004),Vector3(.085,.057,.016),.003,BLUE2)
	b.turn(Vector3(-.127,.006,.014),[Vector2(.02,.0),Vector2(.02,.005),Vector2(.004,.012),Vector2(.004,.044),Vector2(.037,.045),Vector2(.037,.05),Vector2(.0,.05)],BARK)
	b.box(Vector3(-.126,.073,.014),Vector3(.046,.034,.038),Color("e0a566"))
	b.box(Vector3(-.126,.091,.014),Vector3(.009,.002,.038),STAIN)
	b.box(Vector3(-.126,.077,.033),Vector3(.034,.018,.002),M.IVORY)
	fit.print_on(house,Vector3(-.126,.077,.0343),"101",.015,DARK)
	var pos=Vector3(.137,.0,-.061)
	b.turn(pos,[Vector2(.018,.003),Vector2(.018,.009),Vector2(.003,.015),Vector2(.003,.111),Vector2(.034,.112),Vector2(.019,.149),Vector2(.014,.148)],YELLOW)
	bulb=fit.light(house,pos+Vector3(0.,.102,.019),Color("ffaf5a"),.073,.408)
	# Stairs disappear into the air, following the fold at the far corner.
	for j in 8:
		var stair=Stage.branch(house,Vector3(.216,.01,.114-.027*j))
		var piece=M.new()
		piece.box(Vector3.ZERO,Vector3(.08,.008,.03),BARK)
		piece.rod(Vector3(-.037,0.,0.),Vector3(-.037,.053,.0),.002,YELLOW)
		piece.rod(Vector3(-.037,.053,.0),Vector3(-.037,.075,-.027),.002,YELLOW)
		Stage.prop(piece,stair,"Step")
		stairs.append(stair)
	var foot=Stage.branch(house,Vector3(.04,.011,.161))
	foot.rotation.x=-PI*.5
	fit.print_on(foot,Vector3.ZERO,"101    ／    一户",.021,TRIM)
	Stage.prop(b,house,"DrawingRoom")

func layout():
	tray=Stage.branch(self,Vector3.ZERO)
	var b=M.new()
	b.box(Vector3.ZERO,Vector3(.63,.009,.414),BLUE2)
	b.box(Vector3(0.,.005,0.),Vector3(.616,.002,.407),BLUE)
	for i in 31:
		var x=(i-15)*.02
		b.box(Vector3(x,.006,.002),Vector3(.0006,.0004,.387),PENCIL)
	for i in 20:
		b.box(Vector3(.0,.006,.19-i*.02),Vector3(.604,.0004,.0006),PENCIL)
	for s in [-1.,1.]:
		b.box(Vector3(.302*s,.006,.0),Vector3(.002,.001,.392),TRIM)
		b.box(Vector3(.0,.006,.195*s),Vector3(.602,.001,.002),TRIM)
		b.box(Vector3(.125*s,.006,.0),Vector3(.002,.001,.384),TRIM)
		for i in 7:
			b.rod(Vector3(s*.318,.004,-.141+i*.047),Vector3(s*.299,.004,-.141+i*.047),.005,TRIM,M.PAINT,6)
	Stage.prop(b,tray,"Survey")
	house=Stage.branch(tray,Vector3(0.,.007,.0))
	var fit=Stage.Fit.new()
	front(fit)
	furniture(fit)
	fit.free()
	for s in [-1,1]:
		var hand=Stage.Hand.new()
		tray.add_child(hand)
		hand.scale=Vector3(-.78*s,.81,.82)
		hand.position=Vector3(.254*s,-.051,.177)
		hand.rotation=Vector3(-1.34,.0,.18*s)
		hand.flesh.set_shader_parameter("cuff",-.126)
		hand.flesh.set_shader_parameter("ambient",.21)
		hand.reach(1.,.39,.57,.41)
	# The resident is doubled only in the open window, not in the party.
	for i in 2: lives.append(resident())

func resident() -> Dictionary:
	var figure=Stage.branch(house,Vector3.ZERO)
	var b=M.new()
	b.turn(Vector3.ZERO,[Vector2(.029,-.025),Vector2(.017,.007),Vector2(.028,.038),Vector2(.007,.043),Vector2(.007,.057)],DARK)
	b.box(Vector3(-.012,.024,.019),Vector3(.009,.014,.001),TRIM)
	Stage.prop(b,figure,"Coat")
	var neck=Stage.branch(figure,Vector3.UP*.067)
	neck.scale=Vector3.ONE*.21
	for name in ["mask","marble"]:
		var skin=MeshInstance3D.new()
		skin.mesh=Lace.get_item_mesh(Lace.find_item_by_name(name))
		if name=="marble": skin.position=Vector3(.0,-.071,.093)
		neck.add_child(skin)
		skin.set_meta("optical_only",true)
		skin.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		skin.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	var limbs=[]
	for s in [-1.,1.]:
		var knee=Stage.branch(figure,Vector3(.012*s,-.016,0.))
		var arm=Stage.branch(figure,Vector3(.02*s,.034,0.))
		var leg=M.new()
		leg.rod(Vector3.ZERO,Vector3(0.,-.05,.0),.007,DARK)
		leg.soft(Vector3(0.,-.05,.006),Vector3(.014,.009,.021),.004,BURNT)
		Stage.prop(leg,knee,"Stocking")
		var hand=Stage.Hand.new()
		arm.add_child(hand)
		hand.scale=Vector3(.19*s,.22,.21)
		hand.position=Vector3(.0,-.041,.0)
		hand.rotation.z=PI
		hand.flesh.set_shader_parameter("ambient",.23)
		hand.reach(1.,.15,.78,.26)
		limbs.append([knee,arm,s])
	return {"body":figure,"head":neck,"limbs":limbs}

func turn(t: float,lift: float,pace: float,back: float,inward: bool):
	tray.scale=Vector3.ONE*maxf(.005,smoothstep(.0,.36,lift))
	house.scale.y=maxf(.007,lift)
	porch.rotation.x=-1.48*(1.-smoothstep(.18,1.,lift))
	for side in hinges: side[0].rotation.z=-side[1]*1.49*(1.-lift)
	for i in stairs.size(): stairs[i].position.y=.01+.022*i*lift
	var awake=smoothstep(.0,.27,pace)
	var bolt=smoothstep(.0,.34,back)
	var swing=smoothstep(.25,.68,back)*(1.-smoothstep(2.11,2.31,back))
	latch.rotation.y=-1.75*swing-.06*sin(4.*t)*awake
	bulb.light_energy=lift*(.091+.005*sin(7.*t))*(1.-.96*bolt+.57*swing)
	bulb.light_color=Color("ffaf5a").lerp(Color("d73319"),bolt)
	for i in 2:
		var unit=lives[i]
		var doll=unit.body
		doll.visible=i==0 or (bolt>.01 and back<2.26)
		if not doll.visible: continue
		var stride=pace*14.+(5.7*back if back>0. else .0)
		var run=sin(stride)
		var lunge=smoothstep(.34,1.09,back)
		var outside=i==1
		var z=-.063+.091*pace+.123*lunge
		if outside: z=-.061-.17*lunge
		doll.position=Vector3(.009*sin(stride),.076+.008*absf(run),z)
		doll.rotation=Vector3(0.,(PI if outside else 0.)+.07*sin(stride),0.)
		doll.scale=Vector3.ONE*(maxf(.01,bolt) if outside else 1.)
		doll.scale.y*=1.+.16*swing
		unit.head.rotation=Vector3(-.55 if not outside and inward else -.14,-.31*sin(t*.82),-.35-.96*bolt+.15*sin(t*2.7))
		for limb in unit.limbs:
			limb[0].rotation.x=.51*run*limb[2]
			limb[1].rotation.x=-.44*run*limb[2]-.22-1.61*lunge
			limb[1].rotation.z=limb[2]*(.29+.47*swing)

## It steps off the drawing, all the way from 1:10 to the size of a
## passenger. Both observers see the same puppet leave the same door.
## Aim from the paper towards the face; don't move the player's camera.
func step_out(face: Vector3,outside: bool,back: float):
	var out=smoothstep(1.01,1.45,back)*(1.-smoothstep(1.89,2.17,back))
	if out<=0.: return
	var unit=lives[1 if outside else 0]
	var doll=unit.body
	var start=unit.head.global_position
	var ray=face-start
	if ray.length_squared()<.105 or ray.length_squared()>18.: return
	var direction=ray.normalized()
	if absf(direction.y)>.98: return
	var close=.27+.019*sin(31.*back)
	var stop=face-direction*close
	var scale_up=1.+out*(4.7 if outside else 2.63)
	var twist=Basis.looking_at(direction,Vector3.UP,true)
	doll.global_basis=doll.global_basis.orthonormalized().slerp(twist,out).scaled(Vector3.ONE*scale_up)
	unit.head.rotation=unit.head.rotation.lerp(Vector3(.06,.02,-.68+sin(16.*back)*.28),out)
	doll.global_position+=start.lerp(stop,out)-unit.head.global_position
	for limb in unit.limbs:
		limb[1].rotation.z=lerpf(limb[1].rotation.z,limb[2]*.85,out)
