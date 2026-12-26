extends RefCounted
## Millimetres on the face of the HY-07, +Z toward the viewer. The glass,
## scale and nose heights matter: the tuner is off-axis at the desk camera.
const AXES=[Vector2(246,317),Vector2(246,194)]
const SCALE_Z=235.
const CAP_Z=250.
const ARC=2.0943951
const FONT=preload("res://scripts/registry_skin.gd")
enum Coat { INK, STEEL, OXIDE, PAINT, BRASS, GRILLE, AMBER, INDEX, IVORY, NICKEL, COLLAR, CASE }

var material=ShaderMaterial.new()
var mould=SurfaceTool.new()
var print_plate=SurfaceTool.new()
var count=0
var rotors: Array[MeshInstance3D]=[]

func install(tv: Node3D):
	material.shader=preload("res://shaders/menu_receiver.gdshader")
	material.set_shader_parameter(&"zinc",preload("res://assets/fieldwork/old_zinc.png"))
	material.set_shader_parameter(&"bronze",preload("res://assets/fieldwork/old_brass.png"))
	material.set_shader_parameter(&"paint",preload("res://assets/fieldwork/hammertone.png"))
	material.set_shader_parameter(&"ebonite",preload("res://assets/fieldwork/vulcanite.png"))
	mould.begin(Mesh.PRIMITIVE_TRIANGLES)
	print_plate.begin(Mesh.PRIMITIVE_TRIANGLES)
	cabinet()
	for i in AXES.size(): scale_plate(AXES[i],i==0)
	var body=fit(tv,"ReceiverPlate")
	var ink=StandardMaterial3D.new()
	ink.albedo_color=Color("ffdfae"); ink.roughness=.71
	ink.emission_enabled=true; ink.emission=Color("e6ce99"); ink.emission_energy_multiplier=.57
	print_plate.set_material(ink)
	print_plate.commit(body.mesh)
	for i in AXES.size():
		mould=SurfaceTool.new(); mould.begin(Mesh.PRIMITIVE_TRIANGLES); count=0
		knob(i==0)
		var rotor=fit(tv,"ChannelSelector" if i==0 else "CueWheel")
		rotor.position=Vector3(AXES[i].x,AXES[i].y,SCALE_Z)*.001
		rotor.rotation.z=ARC
		rotors.append(rotor)
	# Local return from the glass: a grazing highlight on the teeth and
	# rounded bezel, not an extra shadow map or an always-on screen pass.
	var glint=SpotLight3D.new()
	glint.name="TubeReflection"; glint.position=Vector3(.085,.415,.513)
	glint.spot_range=.77; glint.spot_angle=42.; glint.spot_attenuation=.64
	glint.light_energy=.46; glint.light_color=Color("daeada")
	tv.add_child(glint); glint.look_at(tv.to_global(Vector3(.232,.25,.225)))

func fit(parent: Node3D,key: String) -> MeshInstance3D:
	var piece=MeshInstance3D.new()
	piece.name=key; piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mould.set_material(material); piece.mesh=mould.commit()
	parent.add_child(piece)
	return piece

func cabinet():
	var shell=Vector2(0,230)
	rim(shell,Vector2(642,462),11,[[189,0],[196,0],[199,2],[201,6]],Coat.CASE,true)
	rim(shell,Vector2(619,438),8,[[201,0],[202,.65],[202.4,1.8],[201,2.5]],Coat.OXIDE)
	# Rolled brass edge, black gasket and a recess for the convex tube.
	var glass=Vector2(-52,232)
	rim(glass,Vector2(472,371),12,[[198,0],[215,0],[220,3],[223,7],[223,16],[220,20]],Coat.OXIDE)
	rim(glass,Vector2(463,362),10,[[221,0],[223.4,1],[223.6,2.4],[222,3.7]],Coat.BRASS)
	rim(glass,Vector2(443,337),6,[[223.2,0],[224,1],[224,2.4],[222,4.6]],Coat.INK)
	var rack=Vector2(246,230)
	rim(rack,Vector2(125,370),7,[[193,0],[213,0],[217,2],[219,5]],Coat.OXIDE,true)
	rim(rack,Vector2(120,365),6,[[216,0],[220,1.5],[220.5,3],[220,4]],Coat.STEEL,true)
	rim(rack,Vector2(112,357),4,[[220,0],[221,1],[222,3]],Coat.PAINT,true)
	for x in [196,296]:
		for y in [60,400]:
			var screw=Vector3(x,y,222)
			lathe(screw,[[4.7,0],[4.7,.5],[0,.5]],Coat.INK,16)
			lathe(screw,[[3.9,.4],[3.8,1.1],[2.9,1.9],[0,2.2]],Coat.STEEL,20)
			stripe(screw+Vector3.BACK*2.3,Vector2(6.4,1.12),sin(x+y)*2.,Coat.INK)
	var speaker=Vector2(246,94)
	rim(speaker,Vector2(89,70),7,[[221,0],[223,0],[225,1.5],[225,3],[224,4]],Coat.BRASS,true)
	rim(speaker,Vector2(82,64),4,[[224,0],[225,1]],Coat.GRILLE,true)
	for i in 4:
		rim(speaker+Vector2(0,18-12*i),Vector2(83,1.8),.85,[[225,0],[226.3,0],[227,.5]],Coat.STEEL,true)
	var lamp=Vector3(277,391,222)
	lathe(lamp,[[11,0],[10.7,2],[9,3],[0,3]],Coat.OXIDE)
	lathe(lamp,[[9.6,2],[9.6,4],[8.8,4.6],[7.5,4.6],[7.1,3.5]],Coat.BRASS)
	lathe(lamp,[[7.3,3],[7,6],[5.8,7.2],[3.5,8.6],[0,9]],Coat.AMBER)
	rim(Vector2(234,391),Vector2(56,17),2,[[222,0],[223,0],[224,1]],Coat.INK,true)
	engrave("HY - 07",Vector2(234,391),224.4,10.)
	for side in [-1,1]: stripe(Vector3(234+side*21,391,224.5),Vector2(4,1),0.,Coat.BRASS)

func scale_plate(at: Vector2,channel: bool):
	var p=Vector3(at.x,at.y,222)
	lathe(p,[[54,0],[53,3],[51,7],[49,9],[0,9]],Coat.OXIDE,64)
	lathe(p,[[52,5],[52,8.7],[50.7,10],[49.5,10],[49,9]],Coat.BRASS,64)
	lathe(p,[[50.9,10],[50.6,10.7],[49.5,10.7],[49.3,10]],Coat.COLLAR,64)
	lathe(p,[[49,8],[49.4,11],[48.6,12.4],[36,12.4],[33,10],[0,10]],Coat.INK,64)
	lathe(p,[[35,10.6],[34,13.1],[32.9,13.1],[32,10.5]],Coat.STEEL,64)
	var steps=16 if channel else 40
	for i in steps+1:
		var part=float(i)/steps
		var a=lerpf(-ARC,ARC,part)
		var radial=Vector2(sin(a),cos(a))
		var major=(i%(4 if channel else 5))==0
		var radius=37. if channel else 39.
		var tick=at+radial*radius
		var dim=Vector2(1.8 if major else .8,(5. if channel else 8.) if major else 2.6)
		stripe(Vector3(tick.x,tick.y,SCALE_Z),dim,a,Coat.INDEX,(1.+part)*(1. if channel else -1.))
		if channel and major:
			engrave(str(1+int(i*.25)),at+radial*44,SCALE_Z,8.4)
	if not channel:
		for side in [-1,1]:
			for k in 2:
				var x=side*(30+5*k)
				var mid=Vector3(at.x+x,at.y-32,SCALE_Z)
				triangle(mid+Vector3(-side*2,3,0),mid+Vector3(side*2,0,0),mid+Vector3(-side*2,-3,0),side<0)
	engrave("频道" if channel else "进度",at+Vector2(0,-41),SCALE_Z,9.3,true)

func knob(channel: bool):
	# The channel paddle and the cue wheel share a retaining ring but have
	# different silhouettes and grips. Both rotate about their real shaft.
	var base=Vector3.ZERO
	lathe(base,[[26,-4],[31,-1],[31,1],[29,2]],Coat.OXIDE,64)
	lathe(base,[[30,1],[29,3],[28,4],[28,10],[27,12],[24,13],[0,13]],Coat.OXIDE,128,32)
	lathe(base,[[27,11],[27,12.5],[26,13.4],[24,13.4],[23.4,13]],Coat.BRASS if channel else Coat.STEEL,64)
	if channel:
		lathe(base,[[24,12],[23,14],[0,14]],Coat.OXIDE,64)
		rim(Vector2(0,1),Vector2(14,45),5,[[13,0],[17,0],[20,2.4],[20.7,4]],Coat.STEEL,true)
		rim(Vector2(0,1),Vector2(8,41),3.5,[[19,0],[21,.6],[22,2]],Coat.OXIDE,true)
		rim(Vector2(0,13),Vector2(3.5,14),1.3,[[21,0],[22.3,.3]],Coat.INDEX,true,0.)
	else:
		lathe(base,[[24,13],[22,15],[19,14],[0,14]],Coat.NICKEL,64)
		var rest=Vector3(0,-11,14)
		lathe(rest,[[8,0],[7.1,1.1],[5.7,1],[4,.4],[0,.2]],Coat.OXIDE,36)
		rim(Vector2(0,14),Vector2(4.8,15),2,[[14,0],[15.1,.5]],Coat.INK,true)
		stripe(Vector3(0,14,15.4),Vector2(2.7,11),0.,Coat.INDEX,0.)
	triangle(Vector3(-3.7,24,13.8),Vector3(0,30,13.8),Vector3(3.7,24,13.8),false)

func engrave(words: String,center: Vector2,z: float,height: float,cjk=false):
	var type=TextMesh.new()
	type.font=FONT.BODY if cjk else FONT.INDEX
	type.font_size=64; type.pixel_size=.001; type.depth=0.; type.text=words
	var bounds=type.get_aabb()
	var basis=Basis.IDENTITY.scaled(Vector3.ONE*(.001*height/bounds.size.y))
	print_plate.append_from(type,0,Transform3D(basis,Vector3(center.x,center.y,z)*.001-basis*bounds.get_center()))

func point(position: Vector3,normal: Vector3):
	mould.set_normal(normal)
	mould.add_vertex(position*.001)
	count+=1

func tri(a: int,b: int,c: int):
	mould.add_index(a); mould.add_index(b); mould.add_index(c)

func triangle(a: Vector3,b: Vector3,c: Vector3,flip: bool):
	mould.set_uv(Vector2(Coat.IVORY,0))
	point(a,Vector3.BACK); point(c if flip else b,Vector3.BACK); point(b if flip else c,Vector3.BACK)
	tri(count-3,count-2,count-1)

func stripe(at: Vector3,size: Vector2,angle: float,finish: int,code=0.):
	mould.set_uv(Vector2(finish,code))
	var u=Vector3(cos(angle),-sin(angle),0)*size.x*.5
	var v=Vector3(sin(angle),cos(angle),0)*size.y*.5
	for p in [at-u-v,at-u+v,at+u+v,at+u-v]: point(p,Vector3.BACK)
	tri(count-4,count-3,count-2); tri(count-4,count-2,count-1)

func bridge(steps: int):
	for i in steps:
		var a=count-steps*2+i
		var b=count-steps*2+(i+1)%steps
		tri(a,b,b+steps); tri(a,b+steps,a+steps)

# Clockwise rounded-rectangle pressings. Each pair is [depth, inset].
func rim(at: Vector2,size: Vector2,r: float,profile: Array,finish: int,solid=false,code=0.):
	mould.set_uv(Vector2(finish,code))
	var core=size*.5-Vector2.ONE*r
	for j in profile.size():
		var here=Vector2(profile[j][0],profile[j][1])
		var slope=Vector2.ZERO
		if j+1<profile.size(): slope=Vector2(profile[j+1][0],profile[j+1][1])-here
		if j>0: slope+=here-Vector2(profile[j-1][0],profile[j-1][1])
		if j==profile.size()-1 and solid: slope=Vector2.DOWN
		for i in 20:
			var corner=Vector2(1 if i<10 else -1,1 if i<5 or i>=15 else -1)
			var angle=(floori(i/5.)+(i%5)*.25)*PI*.5
			var d=Vector2(sin(angle),cos(angle))
			var xy=at+corner*(core-Vector2.ONE*maxf(0.,here.y-r+.2))+d*maxf(.2,r-here.y)
			point(Vector3(xy.x,xy.y,here.x),Vector3(d.x*slope.x,d.y*slope.x,slope.y).normalized())
		if j: bridge(20)
	if solid:
		for i in range(1,19): tri(count-20,count-20+i,count-19+i)

# [radius,depth]. Fluting follows the turned shoulder rather than floating
# in front of it. Split the normals at every change of slope.
func lathe(at: Vector3,profile: Array,finish: int,steps=36,flutes=0):
	mould.set_uv(Vector2(finish,0))
	for j in range(1,profile.size()):
		var a=Vector2(profile[j-1][0],profile[j-1][1])
		var b=Vector2(profile[j][0],profile[j][1])
		var slope=(b-a).normalized()
		for p in [a,b]:
			for i in steps:
				var angle=TAU*i/steps
				var d=Vector3(sin(angle),cos(angle),0)
				var radius=p.x
				var n=d
				if flutes and radius>=27:
					radius+=.72*cos(angle*flutes)
					n=(d+Vector3(d.y,-d.x,0)*.87*sin(angle*flutes)).normalized()
				point(at+d*radius+Vector3.BACK*p.y,n*slope.y-Vector3.BACK*slope.x)
		bridge(steps)
