extends "res://scripts/campaign/breath_lens.gd"
## The part of the laundry the player falls through. All geometry lives
## inside this one person's optical stage. No world relocation or save warp.
const PRESS=preload("res://assets/inhale/sublevel.res")
const Resident=preload("res://scripts/campaign/airless.gd")
const Glance=preload("res://scripts/campaign/drum_glance.gd")
const RETURN_Z=-4.85
const WIDTH=2.62
const Intake=preload("res://scripts/campaign/drum_intake.gd")
const INTAKE=Intake.TIME
const DROP=2.05
const FLOOD=17.5
const FALL=INTAKE+DROP
const LIMIT=INTAKE+FLOOD
const THROUGH=1.16
const ICE=Color("b1e7d5")
const AMBER=Color("f39057")
const PULSE=Color("c43a21")
var intake: Intake
var dry=0
var aim=1.
var arms=[]
var windows=[]
var ballasts=[]
var hatches=[]
var returnees=[]
var well=[]
var crane=[]
var chains=[]
var tag: Node3D
var hall: MeshInstance3D
var glass: Glance
var surge: OmniLight3D
var glimmer: OmniLight3D
var water: MeshInstance3D
var foam: ShaderMaterial
var hint: Label
var keys: Label
var last=-INTAKE-1.
var knocks=[-1,-1,-1]
var bulb_materials=[]

static func position_of(slot: int) -> Vector3:
	return Vector3((slot-1)*WIDTH,0,RETURN_Z)

func part(parent: Node3D,key: String,at: Vector3) -> MeshInstance3D:
	var member=MeshInstance3D.new()
	member.mesh=PRESS.get_item_mesh(PRESS.find_item_by_name(key))
	member.position=at
	member.name=key.capitalize()
	member.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(member)
	return member

func light_strip(parent: Node3D,at: Vector3,size: Vector3,color: Color) -> StandardMaterial3D:
	var strip=MeshInstance3D.new()
	strip.mesh=BoxMesh.new()
	strip.mesh.size=size
	var lit=StandardMaterial3D.new()
	lit.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	lit.albedo_color=color
	strip.material_override=lit
	strip.position=at
	parent.add_child(strip)
	return lit

func caption(y: float,size: int,color: Color) -> Label:
	var line=Label.new()
	add_child(line)
	line.set_anchors_preset(Control.PRESET_CENTER)
	line.anchor_top=y
	line.anchor_bottom=y
	line.offset_left=-600
	line.offset_right=600
	line.offset_top=-25
	line.offset_bottom=25
	line.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	line.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	line.mouse_filter=Control.MOUSE_FILTER_IGNORE
	line.add_theme_font_size_override("font_size",size)
	line.add_theme_color_override("font_color",color)
	line.add_theme_color_override("font_outline_color",Color("050a0ae6"))
	line.add_theme_constant_override("outline_size",5)
	return line

func flood():
	water=MeshInstance3D.new()
	water.mesh=PlaneMesh.new()
	water.mesh.size=Vector2(16,16)
	water.mesh.subdivide_width=86
	water.mesh.subdivide_depth=86
	foam=ShaderMaterial.new()
	foam.shader=preload("res://shaders/return_water.gdshader")
	foam.set_shader_parameter("dry",float(dry))
	water.material_override=foam
	water.position.z=-1.4
	set_root.add_child(water)

func install(slot: int,resident: String="",finish: ShaderMaterial=null):
	open("ReturnCounter",36)
	eye.reparent(room,false)
	intake=Intake.new()
	room.add_child(intake)
	intake.assemble(resident,finish)
	dry=slot
	eye.environment.ambient_light_color=Color("879895")
	eye.environment.ambient_light_energy=.21
	eye.environment.fog_enabled=true
	eye.environment.fog_density=.037
	eye.environment.fog_light_color=Color("294546")
	eye.environment.fog_light_energy=.39
	eye.environment.fog_sky_affect=.74
	part(set_root,"pump",Vector3(0,0,RETURN_Z))
	glass=Glance.new()
	set_root.add_child(glass)
	glass.install(3)
	for i in 3:
		var origin=position_of(i)
		part(set_root,"frame",origin)
		var door=part(set_root,"leaf",origin+Vector3(-.68,0,.16))
		hatches.append(door)
		bulb_materials.append(light_strip(set_root,origin+Vector3(0,2.792,.421),Vector3(.88,.046,.078),ICE))
		ballasts.append(lamp(origin+Vector3(0,2.46,.875),ICE,1.34,3.76))
		var gap=lamp(origin+Vector3(.29,1.68,-.21),PULSE,.47,1.98)
		windows.append(gap)
		if i==dry:
			tag=part(door,"tag",Vector3(.669,1.097,.126))
			hall=part(set_root,"ward",origin)
			light_strip(hall,Vector3(0,1.41,-1.98),Vector3(1.51,2.91,.128),ICE)
			returnees.append(null)
		else:
			var body=Resident.new()
			set_root.add_child(body)
			body.build(i+1)
			returnees.append(body)
		var ceiling=part(set_root,"well",Vector3.UP*(6.49+4.08*i))
		well.append(ceiling)
		chains.append(part(set_root,"chain",Vector3.UP*(10.69+4.05*i)))
		for j in 6:
			var angle=TAU*j/6.
			var fixture=Node3D.new()
			ceiling.add_child(fixture)
			fixture.rotation.y=angle
			light_strip(fixture,Vector3(0,-.8,2.267),Vector3(.49,.033,.041),PULSE if j%2 else ICE)
			if j%2: continue
			var hand=Resident.part(fixture,"wrist",Vector3(0,.22,2.41))
			hand.scale=Vector3.ONE*1.94
			arms.append(hand)
			Resident.part(hand,"claw",Vector3.DOWN*.422)
	for i in 2:
		var rack=part(set_root,"rack",Vector3((i*2-1)*4.95,0,-1.89))
		rack.rotation.y=(1-2*i)*PI/2.
		var pile=part(set_root,"rack",Vector3((i*2-1)*4.95,2.71,-1.89))
		pile.rotation.y=rack.rotation.y
	for i in 2:
		var strip=part(set_root,"chain",Vector3((i*2-1)*3.71,7.,-2.19))
		strip.scale=Vector3(.24,.81,.84)
		crane.append(strip)
	flood()
	surge=lamp(Vector3.UP*5.7,AMBER,1.06,6.9)
	glimmer=lamp(Vector3.UP*2.35,ICE,1.,6.47)
	hint=caption(.798,25,Color("fff2dd"))
	keys=caption(.878,18,Color("cddedb"))

static func beat(age: float,index: int) -> float:
	return age-2.49-.39*index

func sound_cues(sound,elapsed: float,answer_age: float,answer: int):
	var age=elapsed-INTAKE
	if last<.61-INTAKE and elapsed>=.61 and elapsed<1.: sound.effect("lung_drag",-14.,1.31)
	if last<1.09-INTAKE and elapsed>=1.09 and elapsed<1.42: sound.effect("lung_shutter",-13.,.72)
	if last<1.49-INTAKE and elapsed>=1.49 and elapsed<1.8: sound.effect("lung_draw",-12.,.71)
	if last<0. and age>=0. and age<.69: sound.effect("lung_wash",-12.,.83)
	if last<1.37 and age>=1.37 and age<1.93: sound.effect("lung_spit",-13.,.7)
	if last<2.15 and age>=2.15 and age<2.73: sound.effect("lung_draw",-21.,.79)
	for i in 3:
		if i==dry or answer>=0: continue
		var at=beat(age,i)
		if at<0.: continue
		var n=floori(at/3.13)
		if n>knocks[i]:
			knocks[i]=n
			if at-n*3.13<.31:
				sound.effect("lung_shutter",-14.,.86+i*.095)
	if last<9.4 and age>=9.4 and answer<0: sound.effect("lung_tangle",-19.,.78)
	if answer>=0 and last<age-answer_age and answer_age<.58:
		sound.effect("lung_draw" if answer==dry else "lung_drag",-12.,1.37 if answer==dry else .79)
	last=age

func animate_well(t: float,fall: float,motion: bool):
	for j in well.size():
		well[j].visible=fall<.98
		well[j].rotation.y=(1. if j%2 else -1.)*(.52*fall if motion else .0)+j*1.7
		chains[j].rotation.y=sin(t*1.1+j)*.14
		chains[j].rotation.z=.031*sin(t*1.7+j)
		chains[j].visible=fall<.94
	for j in arms.size():
		arms[j].rotation.x=1.23+.58*sin(t*5.4+j*.81)
		arms[j].rotation.z=.21*sin(t*6.+j)
	for j in crane.size(): crane[j].rotation.z=.054*sin(t*1.83+j)
	surge.position.y=lerpf(12.3,1.3,fall)
	surge.light_energy=2.64*(1.-fall)+.29+.085*sin(t*9.7)
	surge.light_color=PULSE if fall>.36 and fall<.89 else ICE

func animate_doors(t: float,threat: float,step: float,selection: int):
	var pulses=Vector3.ZERO
	glass.coat.set_shader_parameter("clock",t)
	for j in 3:
		var wet=j!=dry
		var at=beat(t,j)
		var delta=fposmod(at,3.13)
		var rap=0.
		if wet and at>=0.:
			rap=maxf(exp(-delta*7.),exp(-absf(delta-.21)*24.))*(1.-step)
		pulses[j]=rap
		var breath=sin(t*1.7+j*.1)*.5+.5
		var push=threat*(.78+.22*breath) if wet else 0.
		var chosen=1.-smoothstep(.0,.79,absf(aim-j))
		var opening=step if j==selection else 0.
		var face=hatches[j]
		face.rotation.y=-.053*rap-.57*push-opening*1.53
		face.rotation.x=.012*rap
		var lit=ICE if j==dry else AMBER
		var lamp_age=1.-.086*sin(t*11.+j*17.)-.64*rap
		var watch=clampf(.43+.53*chosen+.09*breath,0.,1.)
		bulb_materials[j].albedo_color=lit.lerp(Color.WHITE,chosen*.76)*watch*lamp_age
		ballasts[j].light_color=lit.lerp(Color("ffb5a3"),.41 if wet else 0.)
		ballasts[j].light_energy=(1.01+1.4*chosen+rap)*lamp_age
		windows[j].light_color=PULSE if wet else ICE
		windows[j].light_energy=.45+2.72*opening+push+rap
		if wet:
			var focus=Vector2(.36*(aim-j),.16*sin(t*3.2))
			var frame=face.transform*Transform3D(Basis.IDENTITY,Vector3(.68,1.643,.136))
			glass.glass(j,frame,.269,focus,.51+.38*breath-.52*rap,.26+.54*rap)
			var body=returnees[j]
			body.visible=push>.005 or opening>.001
			body.position=position_of(j)+Vector3(.43-.47*opening,-.12+.2*push,-.47+.28*push+1.1*opening)
			body.rotation.y=atan2(eye.position.x-body.position.x,eye.position.z-body.position.z)
			body.pose(t,.47*push+.53*opening,.48*push+.52*opening,.21*t)
		else:
			tag.rotation=Vector3(-.19-.18*breath,.085*cos(2.*t),.04*sin(t*1.42))
			hall.visible=opening>0.
	foam.set_shader_parameter("intake",pulses)
	foam.set_shader_parameter("released",step if selection==dry else 0.)

func sample(elapsed: float,desired: int,selection: int,choice_age: float,dt: float,motion: bool,pad: bool):
	var t=elapsed-INTAKE
	intake.visible=t<0.
	set_root.visible=t>=0.
	hint.visible=t>=0.; keys.visible=t>=0.
	lens.set_shader_parameter("shut",smoothstep(-.16,-.024,t)*(1.-smoothstep(.0,.122,t)))
	if t<0.:
		intake.sample(elapsed,eye,motion)
		grade(elapsed,smoothstep(.79,1.39,elapsed) if motion else 0.,.17,smoothstep(.0,.085,elapsed))
		return
	var fall=smoothstep(0.,DROP-.17,t)
	var level=smoothstep(.975,DROP,t)
	var rise=smoothstep(3.,FLOOD,t)
	var threat=smoothstep(8.,FLOOD,t)
	var step=smoothstep(0.,THROUGH*.83,choice_age)
	aim=lerpf(aim,selection if selection>=0 else desired,1.-exp(-dt*10.))
	var x=(aim-1.)*WIDTH
	var surface=.138+.411*rise+.045*cos(t*1.5)
	water.position.y=surface
	foam.set_shader_parameter("clock",t)
	foam.set_shader_parameter("rise",rise)
	animate_well(t,fall,motion)
	var wet=selection>=0 and selection!=dry
	eye.position=Vector3(lerpf(x*.17,x,step),lerpf(14.51,1.38,fall)+.19*rise,.26-step*(2.99 if wet else 4.03))
	if wet: eye.position.y=lerpf(eye.position.y,1.81,step)
	if motion:
		eye.position.y-=.53*exp(-pow((t-1.76)/.138,2.))
		eye.position.y+=.038*sin(t*1.94)
	eye.fov=lerpf(86. if motion else 70.,56.,level)-6.*step
	var pitch=lerpf(-1.48 if motion else -1.23,.006+.051*step,level)
	var yaw=-atan2(x*.41*(1.-step),5.12)*level
	var roll=(.37*sin(fall*PI)+.014*sin(t*2.05)-.11*step) if motion else 0.
	eye.rotation=Vector3(pitch,yaw,roll)
	animate_doors(t,threat,step,selection)
	glimmer.position=eye.position+Vector3(0,.37,-.56)
	glimmer.light_energy=.57+step*.74
	glimmer.light_color=ICE if selection<0 or selection==dry else PULSE
	var alpha=(1.-smoothstep(THROUGH*.79,THROUGH,choice_age))
	grade(t,(1.-level+.19*threat+step*.43) if motion else 0.,.15+threat*.53,alpha)
	var show=smoothstep(1.97,2.6,t)*(1.-smoothstep(0.,.23,choice_age))
	hint.modulate.a=show
	keys.modulate.a=show
	hint.text="别给敲门的开门。" if t<7.2 else "只有一扇门，退回了我的衣服。" if t<13. else "水快淹上来了。找挂着白布的门！"
	var cursor=["◉   ○   ○","○   ◉   ○","○   ○   ◉"][desired]
	keys.text=("左摇杆   "+cursor+"   A 推门") if pad else ("A / D   "+cursor+"   E 推门")
