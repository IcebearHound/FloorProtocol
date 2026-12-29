extends "res://scripts/campaign/guest_stage.gd"
## One maintenance cage, one authorized hand on the wheel. The pressure
## line inflates around the real bench. It gives two different readings.
const INDEX=Vector3(.182,1.957,-.064)
const CAST=Color("27423f")
const RED=Color("a53628")
const BONE=Color("e0cc9b")
const VOID=Color("171618")
const COPPER=Color("ae6137")
const PIPE=Color("564737")
const TEETH=preload("res://shaders/clock_lung.gdshader")
var mountings
var needle
var needle2
var pillars=[]
var cylinder
var heads=[]
var folds=[]
var membrane
var motor
var mouth
var gear
var lamp
var inspect=-1.
var last=-1.
var order=0.
var rolling=false
var sounded=false
var seen=false

static func active(f) -> bool:
	return f.done.has("cage") and f.world.get("well_repair",{}).get("inserted",false) and not f.done.has("rubbing")

func tick(w,_dt: float):
	var c=w.c
	var u=w.underground
	var r=u.repair
	var f=c.model.data.five_day
	var id=int(u.lift.state().get("owner",0))
	if not r.operator(id):
		shared={}
		inspect=-1.
		return
	var now=f.event_seconds
	if shared.is_empty(): shared={"at":now,"catch":-1.,"read":-1.}
	if not r.state().latched or shared.read>=0.: return
	if shared.catch<0.: shared.catch=now
	if now-shared.catch<.41 or not sees(c,c.game.players[id],c.ORIGIN+r.BENCH+INDEX,2.83,.943):
		inspect=-1.
		return
	if inspect<0.: inspect=now
	if now-inspect>.67:
		shared.read=now
		remember(w,"load","检修井 · 载重","这只笼子只容得下我。地下的秤说两个人，回程那栏却已经销掉了一个。")

func guide(c,s: Dictionary) -> Array:
	if s.catch<0. or s.read>=0. or c.public.five_day.event_seconds-s.catch>6.5 or c.public.five_day.world.well_lift.owner!=c.game.local_player.peer_id: return []
	return ["单人检修笼","手轮停了，还有一根指针在转。","抬头看秤盘，或照常取走拓印"]

static func wheel(root: Node3D,radius: float,count: int) -> Node3D:
	var rotor=branch(root,Vector3.ZERO)
	var b=Meshwork.new()
	b.turn(Vector3.ZERO,[Vector2(radius*.78,0.),Vector2(radius*.91,.004),Vector2(radius*.91,.023),Vector2(radius*.76,.023),Vector2(radius*.78,.0)],COPPER,b.METAL,count*2,Basis(Vector3.RIGHT,PI*.5))
	for i in count:
		var a=Basis(Vector3.BACK,TAU*i/count)
		b.box(a*Vector3.UP*radius*.925,Vector3(radius*2.44/count,radius*.163,.024),BONE,b.METAL,a)
	for i in 7:
		var a=Basis(Vector3.BACK,TAU*i/7.)
		b.rod(a*Vector3(0.,.02,.011),a*Vector3(0.,radius*.82,.011),.013,RED,b.METAL)
	prop(b,rotor,"DrivenGear")
	return rotor

func scale_face(root: Node3D,fit: Node3D):
	var b=Meshwork.new()
	gear=wheel(root,.398,49)
	gear.position.z=-.064
	var az=Basis(Vector3.RIGHT,PI*.5)
	b.turn(Vector3.ZERO,[Vector2(.22,-.047),Vector2(.325,-.025),Vector2(.329,.0),Vector2(.303,.037),Vector2(.269,.038),Vector2(.251,.026),Vector2(.25,-.013)],CAST,b.METAL,64,az)
	b.turn(Vector3.ZERO,[Vector2(.31,.03),Vector2(.305,.04),Vector2(.301,.04),Vector2(.3,.03)],COPPER,b.METAL,64,az)
	b.turn(Vector3.ZERO,[Vector2(0.,.014),Vector2(.251,.014),Vector2(.259,.021),Vector2(.256,.026),Vector2(.2,.026),Vector2(.189,.023),Vector2(0.,.023)],BONE,b.PAINT,64,az)
	for j in 13:
		var bolt=Vector3(.0,.282,.037).rotated(Vector3.BACK,TAU*j/13.)
		b.rod(bolt,bolt+Vector3.BACK*.008,.009,COPPER,b.METAL,6)
	for j in 55:
		var rot=Basis(Vector3.BACK,(j-27)*.085)
		b.box(rot*Vector3(0.,.233,.027),Vector3(.004,.033 if j%9==0 else .016,.001),RED if j<24 else VOID,b.PAINT,rot)
	for i in 3:
		var p=Vector3(0.,.184,.029).rotated(Vector3.BACK,(1-i)*1.5)
		fit.print_on(root,p,["零","壹","贰"][i],.047,VOID if i<2 else RED)
	b.soft(Vector3(0.,-.14,.03),Vector3(.321,.053,.011),.01,CAST,b.PAINT)
	fit.print_on(root,Vector3(0.,-.14,.037),"单 人 井 笼",.032,BONE)
	prop(b,root,"PressureManifold")
	for i in 2:
		var pointer=branch(root,Vector3(0.,0.,.051+i*.023))
		b=Meshwork.new()
		var dye=VOID if i==0 else RED
		for side in [-1,1]:
			b.rod(Vector3(.014*side,-.043,0.),Vector3(0.,.202,0.),.004,dye,b.PAINT,6)
			b.rod(Vector3.ZERO,Vector3(.015*side,-.088,.002),.007,dye,b.PAINT)
		b.rod(Vector3(0.,0.,-.013),Vector3(0.,0.,.014),.027,COPPER)
		b.rod(Vector3(0.,0.,.012),Vector3(0.,0.,.017),.015,dye,b.PAINT)
		prop(b,pointer,"Pointer")
		if i==0: needle=pointer
		else: needle2=pointer
	membrane=MeshInstance3D.new()
	membrane.mesh=QuadMesh.new()
	membrane.mesh.size=Vector2(.291,.291)
	membrane.set_meta("optical_only",true)
	membrane.material_override=ShaderMaterial.new()
	membrane.material_override.shader=TEETH
	membrane.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(membrane)
	membrane.position=Vector3(0.,.015,.031)

func accordion(side: int,j: int):
	var pivot=branch(self,Vector3(side*1.044,.98,.08-j*.329))
	var foot=branch(self,Vector3(pivot.position.x,0.,pivot.position.z))
	var joint=Meshwork.new()
	joint.rod(Vector3.ZERO,Vector3.UP*.98,.044,BONE,joint.GLAZE)
	for i in 9:
		var at=Vector3.UP*(.109*i)
		joint.rod(at,at+Vector3.UP*.043,.067 if not i else .052,COPPER if i%2 else CAST,joint.METAL)
	prop(joint,foot,"Socket")
	pillars.append(foot)
	var b=Meshwork.new()
	var path=PackedVector3Array()
	for i in 15:
		var a=i/14.
		var point=Vector3(-side*(.027*sin(a*16.)+.91*pow(a,2.28)),1.44*sin(a*1.48),.049*sin(a*6.+j))
		path.append(point)
	b.sweep(path,.042,BONE,b.GLAZE,12)
	for i in range(1,14):
		var at=path[i]
		var along=at.direction_to(path[i+1])
		b.rod(at-along*.013,at+along*.013,.054,COPPER if i%3 else CAST,b.METAL)
		if i%3==0:
			b.rod(at-along*.025,at+along*.025,.049,RED,b.GLAZE)
	for k in [-1.,1.]:
		var tube=PackedVector3Array()
		for q in path: tube.append(q+Vector3(0.,.0,k*.042))
		b.sweep(tube,.008,RED,b.GLAZE,6)
	var cap=path[-1]
	b.rod(cap,cap+Vector3(-side*.051,0.,0.),.046,RED,b.GLAZE)
	for k in range(-3,4):
		var start=cap+Vector3(-side*.03,.03,.009*k)
		b.rod(start,start+Vector3(-side*(.064+.019*sin(k+j)),-.073,.01*k),.005,BONE,b.PAINT)
	prop(b,pivot,"PorcelainRib")
	folds.append([pivot,side,j])

func mount(w):
	position=w.underground.repair.BENCH
	mountings=branch(self,Vector3(0.,1.386,0.))
	mountings.rotation.y=PI
	cylinder=branch(mountings,Vector3(-INDEX.x,INDEX.y-1.386,-INDEX.z))
	var fit=Fit.new()
	scale_face(cylinder,fit)
	lamp=fit.light(cylinder,Vector3(-.161,.144,.32),Color("ffb263"),.37,1.41)
	var b=Meshwork.new()
	for side in [-1,1]:
		for j in 6: accordion(side,j)
		var x=side*.59
		var stalk=PackedVector3Array([Vector3(x,-.51,0.),Vector3(x,.23,0.),Vector3(x,.49,0.),Vector3(x*.87,.6,0.),Vector3(-INDEX.x,.59,.0)])
		b.sweep(stalk,.041,COPPER,b.METAL)
		for j in 16:
			var at=Vector3(x,.051*j-.252,0.)
			b.rod(at,at+Vector3.UP*.023,.056,CAST,b.METAL)
		b.soft(Vector3(.09+side*.48,.067,.057),Vector3(.34,.181,.091),.038,CAST,b.METAL)
		var pin=branch(mountings,Vector3(.09+side*.48,.067,.126))
		var port=Meshwork.new()
		var az=Basis(Vector3.RIGHT,PI*.5)
		port.turn(Vector3.ZERO,[Vector2(0.,.0),Vector2(.105,0.),Vector2(.131,.03),Vector2(.122,.043),Vector2(.116,.043),Vector2(.105,.036),Vector2(.0,.036)],COPPER,port.METAL,25,az)
		port.rod(Vector3(0.,0.,.036),Vector3(0.,0.,.042),.108,VOID,port.PAINT,26)
		prop(port,pin,"Capstan")
		var spindle=wheel(pin,.099,19)
		spindle.position.z=.044
		heads.append([spindle,side])
	prop(b,mountings,"SteamRiser")
	motor=branch(cylinder,Vector3(0.,-.29,.075))
	var frame=Meshwork.new()
	frame.soft(Vector3.ZERO,Vector3(.373,.15,.078),.026,CAST,frame.METAL)
	frame.soft(Vector3(0.,0.,.04),Vector3(.34,.093,.01),.01,VOID,frame.PAINT)
	for j in 18:
		var at=Vector3(j*.019-.16,-.039,.048)
		frame.box(at,Vector3(.009,.012,.006),RED,frame.GLAZE)
		frame.box(at+Vector3.UP*.078,Vector3(.009,.012,.006),RED,frame.GLAZE)
	prop(frame,motor,"Mouth")
	mouth=fit.print_on(motor,Vector3(0.,0.,.051),"井下  壹人",.049,BONE)
	fit.free()

func sample(w,s: Dictionary,dt: float):
	var c=w.c
	var repair=c.public.five_day.world.well_repair
	var age=time-s.at
	var t=float(repair.turn)
	order=lerpf(order,t,1.-exp(-dt*14.))
	var wound=smoothstep(.1,1.72,age)
	var latched=time-s.catch if s.catch>=0. else -1.
	var read=time-s.read if s.read>=0. else -1.
	var inhale=sin(time*3.)*.054+.042*sin(time*6.03)
	var blink=exp(-pow((read-.22)*5.6,2.))
	var surge=order*.9+wound*.09
	mountings.scale.y=maxf(.002,wound*(1.+.21*inhale))
	for part in folds:
		var hinge=part[0]
		var j=part[2]
		var alive=smoothstep(.0,.31,surge-j*.115)
		var foot=pillars[j+(6 if part[1]>0 else 0)]
		foot.scale=Vector3.ONE*maxf(.002,smoothstep(.0,.44,alive))
		hinge.position.y=.98*foot.scale.y
		hinge.scale=Vector3.ONE*maxf(.003,alive)
		hinge.rotation.z=part[1]*((1.-alive)*.32+.025*sin(time*3.9-j*.44)-.071*blink)
		hinge.rotation.x=.042*cos(time*3.7+part[1]*j)
	gear.rotation.z=order*TAU*1.6+time*.13
	for pair in heads: pair[0].rotation.z=order*pair[1]*TAU*2.+time*.273
	needle.rotation.z=(1.-wound)*1.42+inhale*.28
	needle2.rotation.z=needle.rotation.z-1.5*smoothstep(0.,.74,latched)-sin(order*PI)*1.88-.31*blink
	membrane.material_override.set_shader_parameter("state",Vector4(time,surge,blink,smoothstep(.06,1.24,read)))
	var words="井下  壹人" if latched<.48 else ("井下  贰人" if read<1.78 or posmod(int(read*.54),2)==0 else "出井  壹人")
	if mouth.text!=words: mouth.text=words
	mouth.modulate=Color("ffa767") if latched>.47 else BONE
	motor.rotation.x=.019*sin(time*12.)+.17*blink
	lamp.light_energy=(.145+.101*surge+inhale*.66-.17*blink)*wound
	var source=cylinder.global_position
	if last<0. and age<.71: c.game.sound.spatial("other_bellows",source,-19)
	if t>.027 and t<.98 and not rolling:
		rolling=true
		c.game.sound.spatial("other_ratchet",source,-19)
	if t<.005 and rolling:
		rolling=false
		c.game.sound.spatial("other_wire",source,-19)
	if latched>.21 and not sounded:
		if latched<.8: c.game.sound.spatial("other_inside",source,-14)
		sounded=true
	if read>.03 and not seen:
		if read<.64: c.game.sound.spatial("other_molt",source,-17)
		seen=true
	last=t
