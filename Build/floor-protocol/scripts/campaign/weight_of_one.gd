extends "res://scripts/campaign/guest_stage.gd"
## One maintenance cage, one authorized hand on the wheel. The pressure
## line inflates around the real bench. It gives two different readings.
const INDEX=Vector3(.182,1.957,-.064)
const Die=preload("res://scripts/campaign/pressure_die.gd")
const Batch=preload("res://scripts/campaign/fixture_batch.gd")
const CAST=Color("365852")
const RED=Color("a53628")
const BONE=Color("dacba9")
const VOID=Color("171618")
const COPPER=Color("be8953")
const TEETH=preload("res://shaders/clock_lung.gdshader")
var mountings
var needle
var needle2
var pillars: MultiMesh
var ribs: MultiMesh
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
	var b=Die.new()
	var axis=Die.FACE
	b.turn(Vector3.ZERO,[Vector2(radius*.78,0.),Vector2(radius*.91,.004),Vector2(radius*.91,.023),
		Vector2(radius*.76,.023),Vector2(radius*.78,.0)],Color.WHITE,b.COPPER,count*2,axis)
	for i in count:
		var a=Basis(Vector3.BACK,TAU*i/count)
		b.box(a*Vector3.UP*radius*.925,Vector3(radius*2.44/count,radius*.163,.024),Color("e1c18e"),b.COPPER,a)
	for i in 7:
		var a=Basis(Vector3.BACK,TAU*i/7.)
		b.rod(a*Vector3(0.,.012,.011),a*Vector3(0.,radius*.82,.011),minf(.013,.084*radius),Color("92574a"),b.COPPER,8)
	b.rod(Vector3.ZERO,Vector3.BACK*.026,radius*.192,Die.SHADE,b.COPPER,16)
	prop(b,rotor,"DrivenGear")
	return rotor

func scale_face(root: Node3D,fit: Node3D):
	var b=Die.new()
	gear=wheel(root,.398,49)
	gear.position.z=-.064
	var az=Die.FACE
	b.turn(Vector3.ZERO,[Vector2(.22,-.052),Vector2(.325,-.035),Vector2(.331,-.017),
		Vector2(.326,.007),Vector2(.309,.023),Vector2(.308,.037),Vector2(.262,.038),
		Vector2(.251,.026),Vector2(.25,-.013)],CAST,b.ZINC,56,az)
	b.turn(Vector3.ZERO,[Vector2(.317,.017),Vector2(.318,.022),Vector2(.31,.03),
		Vector2(.304,.043),Vector2(.301,.043),Vector2(.3,.034)],Color.WHITE,b.COPPER,56,az)
	b.turn(Vector3.ZERO,[Vector2(.27,.032),Vector2(.267,.043),Vector2(.258,.043),Vector2(.25,.023)],
		Color("ffe5af"),b.COPPER,56,az)
	b.turn(Vector3.ZERO,[Vector2(0.,.014),Vector2(.253,.014),Vector2(.256,.026),
		Vector2(.2,.026),Vector2(.189,.023),Vector2(0.,.023)],BONE,b.PAPER_DIAL,56,az)
	b.turn(Vector3(0.,.015,.031),[Vector2(.137,-.01),Vector2(.148,-.005),Vector2(.149,.002),
		Vector2(.146,.009),Vector2(.142,.009),Vector2(.139,-.002)],Color("d3bc95"),b.COPPER,48,az)
	for j in 12:
		var rot=Basis(Vector3.BACK,TAU*j/12.)
		var bolt=rot*Vector3(.0,.284,.037)
		b.rod(bolt,bolt+Vector3.BACK*.008,.009,Color.WHITE,b.COPPER,8)
		b.box(bolt+Vector3.BACK*.008,Vector3(.012,.002,.001),VOID,b.PAINT,rot*Basis(Vector3.BACK,.43*j))
	for j in 49:
		var rot=Basis(Vector3.BACK,(j-24)*.075)
		var out=j<16
		var big=j%4==0
		b.box(rot*Vector3(0.,.234,.027),Vector3(.0042 if big else .002,.029 if big else .014,.001),RED if out else VOID,b.PAINT,rot)
		if j<15:
			b.box(rot*Vector3(0.,.249,.028),Vector3(.018,.005,.001),RED,b.PAINT,rot)
	for i in 3:
		var p=Vector3(0.,.181,.031).rotated(Vector3.BACK,(1-i)*1.5)
		var label=fit.print_on(root,p,["零","壹","贰"][i],.042,VOID if i<2 else RED)
		label.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.casting(Vector3(0.,-.154,.035),Vector3(.298,.05,.018),.011,b.ZINC,CAST)
	for k in [-1,1]:
		var pin=Vector3(k*.132,-.154,.044)
		b.rod(pin,pin+Vector3.BACK*.003,.005,Color.WHITE,b.COPPER,7)
	var badge=fit.print_on(root,Vector3(0.,-.154,.046),"单 人 井 笼",.031,BONE)
	badge.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	prop(b,root,"PressureManifold")
	for i in 2:
		var pointer=MeshInstance3D.new()
		pointer.name="Reading"+str(i)
		pointer.mesh=Die.hand(i!=0)
		pointer.position=Vector3(0.,0.,.054+i*.023)
		pointer.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pointer.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
		pointer.set_meta("optical_only",true)
		root.add_child(pointer)
		if i==0: needle=pointer
		else: needle2=pointer
	membrane=MeshInstance3D.new()
	membrane.mesh=QuadMesh.new()
	membrane.mesh.size=Vector2(.291,.291)
	membrane.set_meta("optical_only",true)
	membrane.material_override=ShaderMaterial.new()
	membrane.material_override.shader=TEETH
	membrane.material_override.set_shader_parameter("mist",preload("res://assets/fieldwork/carriage_condensation.png"))
	membrane.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	membrane.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(membrane)
	membrane.position=Vector3(0.,.015,.031)

# Pairs emerge in depth order. All twelve arches share one casting and
# all twelve shoes another. Turning the left part around (not mirroring
# its scale) keeps the winding and highlights consistent across the batch.
func accordion():
	for j in 6:
		for side in [-1,1]:
			folds.append([Vector3(side*1.044,0.,.08-j*.329),side,j,Basis(Vector3.UP,PI if side<0 else 0.)])
	var box=AABB(Vector3(-1.37,-.1,-1.91),Vector3(2.74,2.97,2.31))
	pillars=Batch.fit(self,"Sockets",Die.foot(),folds.size(),box,13.)
	ribs=Batch.fit(self,"PorcelainRibs",Die.rib(),folds.size(),box,13.)

func breathe(surge: float,blink: float):
	var raised=0
	for part in folds:
		var base: Vector3=part[0]
		var side=part[1]
		var index=part[2]
		var alive=smoothstep(.0,.31,surge-index*.115)
		if alive<.003: break
		var size=maxf(.002,smoothstep(.0,.44,alive))
		var post: Basis=part[3]
		pillars.set_instance_transform(raised,Transform3D(post.scaled(Vector3.ONE*size),base))
		var open=side*((1.-alive)*.32+.032*sin(time*3.9-index*.44)-.071*blink)
		var turn=.037*cos(time*3.7+side*index)
		var strain=Vector3(1.-.021*index,.982+.014*sin(index*3.1+side),1.)
		var rot=Basis.from_euler(Vector3(turn,0.,open))*post.scaled(strain*alive)
		ribs.set_instance_transform(raised,Transform3D(rot,base+Vector3.UP*(.98*size)))
		raised+=1
	if raised!=pillars.visible_instance_count:
		pillars.visible_instance_count=raised
		ribs.visible_instance_count=raised

func mount(w):
	position=w.underground.repair.BENCH
	mountings=branch(self,Vector3(0.,1.386,0.))
	mountings.rotation.y=PI
	cylinder=branch(mountings,Vector3(-INDEX.x,INDEX.y-1.386,-INDEX.z))
	var fit=Fit.new()
	scale_face(cylinder,fit)
	lamp=fit.light(cylinder,Vector3(-.171,.149,.39),Color("ffcb91"),.18,1.29)
	lamp.shadow_enabled=false
	lamp.light_cull_mask=1
	accordion()
	var b=Die.new()
	for side in [-1,1]:
		var x=side*.59
		var stalk=PackedVector3Array([Vector3(x,-.51,0.),Vector3(x,.23,0.),Vector3(x,.461,0.),
			Vector3(x*.95,.539,0.),Vector3(x*.84,.586,0.),Vector3(x*.62,.59,0.),Vector3(-INDEX.x,.59,.0)])
		b.sweep(stalk,.042,Color.WHITE,b.COPPER,12)
		for y in [-.227,-.073,.27,.394]:
			b.turn(Vector3(x,y,0.),[Vector2(.041,-.04),Vector2(.052,-.029),Vector2(.054,.018),
				Vector2(.059,.023),Vector2(.051,.033),Vector2(.041,.036)],CAST,b.ZINC,14)
		b.casting(Vector3(.09+side*.48,.067,.057),Vector3(.34,.181,.091),.037,b.ZINC,CAST)
		var pin=branch(mountings,Vector3(.09+side*.48,.067,.126))
		var port=Die.new()
		var az=Basis(Vector3.RIGHT,PI*.5)
		port.turn(Vector3.ZERO,[Vector2(0.,.0),Vector2(.105,0.),Vector2(.131,.03),Vector2(.122,.043),Vector2(.116,.043),Vector2(.105,.036),Vector2(.0,.036)],Color.WHITE,port.COPPER,28,az)
		port.rod(Vector3(0.,0.,.036),Vector3(0.,0.,.042),.108,VOID,port.PAINT,26)
		prop(port,pin,"Capstan")
		var spindle=wheel(pin,.099,19)
		spindle.position.z=.044
		heads.append([spindle,side])
	prop(b,mountings,"SteamRiser")
	motor=branch(cylinder,Vector3(0.,-.29,.075))
	var frame=Die.new()
	frame.casting(Vector3.ZERO,Vector3(.381,.153,.082),.021,frame.ZINC,CAST)
	frame.casting(Vector3(0.,0.,.042),Vector3(.352,.126,.016),.011,frame.COPPER)
	frame.casting(Vector3(0.,0.,.052),Vector3(.33,.109,.014),.009,frame.PAINT,VOID)
	for j in 16:
		var at=Vector3(j*.019-.1425,-.045,.06)
		frame.box(at,Vector3(.008,.006,.004),COPPER,frame.ZINC)
		frame.box(at+Vector3.UP*.09,Vector3(.008,.006,.004),COPPER,frame.ZINC)
	for k in [-1,1]:
		var pin=Vector3(k*.178,0.,.047)
		frame.rod(pin,pin+Vector3.BACK*.007,.008,Color.WHITE,frame.COPPER,7)
	prop(frame,motor,"Mouth")
	mouth=fit.print_on(motor,Vector3(0.,0.,.062),"井下  壹人",.052,BONE)
	mouth.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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
	breathe(surge,blink)
	gear.rotation.z=order*TAU*1.6+time*.13
	for pair in heads: pair[0].rotation.z=order*pair[1]*TAU*2.+time*.273
	needle.rotation.z=(1.-wound)*1.42+inhale*.28
	needle2.rotation.z=needle.rotation.z-1.5*smoothstep(0.,.74,latched)-sin(order*PI)*1.88-.31*blink
	membrane.material_override.set_shader_parameter("state",Vector4(time,surge,blink,smoothstep(.06,1.24,read)))
	var words="井下  壹人" if latched<.48 else ("井下  贰人" if read<1.78 or posmod(int(read*.54),2)==0 else "出井  壹人")
	if mouth.text!=words: mouth.text=words
	mouth.modulate=Color("ffa767") if latched>.47 else BONE
	motor.rotation.x=.019*sin(time*12.)+.17*blink
	lamp.light_energy=maxf(.0,.091+.086*surge+inhale*.38-.102*blink)*wound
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
