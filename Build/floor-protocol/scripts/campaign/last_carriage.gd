extends "res://scripts/campaign/field_hardware.gd"
## A small independent set: the facility and every peer can unload normally.
## The clue comes only from the completed receipt, never the live shift.
const INK_BLEED=preload("res://scripts/campaign/second_circle.gdshader")
const LEATHER=Color("69402b")
const PIPING=Color("b78347")
const BRASS=Color("b09160")
const GLAZE=Color("d6c9aa")
const NAME_FONT=preload("res://scripts/horror_typography.gd").FONT
var kind=""
var prop: Node3D
var other: Node3D
var wake: Label3D
var wet_ink: ShaderMaterial
var fabric: NoiseTexture2D
var lean=0.
var examining=false
var elapsed=0.
var view: SubViewport

func install(parent: Control,receipt: Dictionary):
	view=SubViewport.new()
	view.size=Vector2i(1440,900); view.own_world_3d=true
	view.msaa_3d=Viewport.MSAA_2X
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	parent.add_child(view); view.add_child(self)
	var camera=Camera3D.new(); add_child(camera); camera.fov=52.; camera.current=true
	var env=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("0b1418")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("8fa2b0"); env.ambient_light_energy=.26
	camera.environment=env
	kind=receipt.get("keepsake","")
	build_compartment()
	fabric=NoiseTexture2D.new()
	var grain=FastNoiseLite.new(); grain.frequency=.21
	fabric.noise=grain; fabric.width=320; fabric.height=192
	fabric.seamless=true
	var fade=Gradient.new()
	fade.colors=PackedColorArray([Color(.48,.48,.48),Color(.99,.99,.99)])
	fabric.color_ramp=fade
	build_bag()
	prop=mount(self,Vector3.ZERO)
	match kind:
		"bowl": build_bowl()
		"stub": build_ticket(str(receipt.get("serial","")))
		"window": build_name()
		"seam": build_seam()
		"voicemail","office": build_phone()
	place()

func rail(base: Node3D,at: Vector3,r: float,length: float,color: Color,across=false):
	var rod=MeshInstance3D.new()
	var tube=CylinderMesh.new(); tube.top_radius=r; tube.bottom_radius=r; tube.height=length
	rod.mesh=tube; rod.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat=StandardMaterial3D.new()
	mat.albedo_color=color; mat.roughness=.34; mat.metallic=.42
	rod.material_override=mat; base.add_child(rod); rod.position=at
	if across: rod.rotation.z=PI*.5

func build_compartment():
	plate(self,Vector3(0,0,-4.02),Vector3(7.6,4.4,.13),Color("334645"))
	var frame=mount(self,Vector3(1.19,.76,-3.78))
	for f in [[3.36,2.57,-.09,CAST],[3.31,2.52,-.07,TRIM],[3.26,2.47,-.05,INK],[3.17,2.38,-.03,BRASS],[3.15,2.36,-.01,INK]]:
		plate(frame,Vector3(0,0,f[2]),Vector3(f[0],f[1],.035),f[3])
	var glass=MeshInstance3D.new(); var pane=QuadMesh.new()
	pane.size=Vector2(3.05,2.26); glass.mesh=pane
	var rain=ShaderMaterial.new(); rain.shader=preload("res://scripts/campaign/carriage_glass.gdshader")
	glass.material_override=rain; glass.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	frame.add_child(glass); glass.position.z=.02
	for y in [-1.237,.791]:
		plate(frame,Vector3(0,y,.035),Vector3(3.41,.085,.15),TRIM)
		plate(frame,Vector3(0,y+.034,.115),Vector3(3.39,.012,.012),BRASS)
	rail(self,Vector3(2.51,0,-3.44),.046,4.2,TRIM)
	for y in [-.57,1.42]: rail(self,Vector3(2.51,y,-3.44),.069,.15,BRASS)
	var post=mount(self,Vector3(-.83,.54,-3.54))
	plate(post,Vector3.ZERO,Vector3(.54,2.96,.22),Color("486363"))
	rail(post,Vector3(.14,0,.18),.042,3.18,BRASS)
	var bench=mount(self,Vector3(0,-.96,-2.56))
	plate(bench,Vector3(0,-.36,.22),Vector3(6.,.32,1.56),TEAL)
	for i in range(-4,5):
		var x=i*.63
		plate(bench,Vector3(x,0,0),Vector3(.616,.71,.24),Color("296065"))
		plate(bench,Vector3(x,.333,.113),Vector3(.616,.012,.029),Color("678888"))
	rail(bench,Vector3(0,.36,.013),.065,6.,TEAL,true)
	rail(bench,Vector3(0,.465,0),.022,6.,BRASS,true)
	light(self,Vector3(1.42,.53,-2.95),Color("81ddff"),.94,3.4)
	light(self,Vector3(.05,.47,-.88),Color("ffd099"),.78,3.25)
	light(self,Vector3(1.5,.17,-1.31),Color("f9b975"),.31,1.32)

func build_bag():
	var bag=mount(self,Vector3(.63,-.742,-1.87),-.19)
	plate(bag,Vector3.ZERO,Vector3(1.24,.49,.594),Color("382922"))
	plate(bag,Vector3(0,.228,0),Vector3(1.253,.109,.612),LEATHER)
	palette[LEATHER].albedo_texture=fabric
	palette[LEATHER].albedo_color=Color("906142")
	palette[Color("382922")].albedo_texture=fabric
	palette[Color("382922")].albedo_color=Color("65402e")
	for y in [.161,.28]:
		plate(bag,Vector3(0,y,.306),Vector3(1.251,.006,.006),PIPING)
	for x in [-.44,.44]:
		plate(bag,Vector3(x,.006,.308),Vector3(.103,.536,.016),Color("41271d"))
		plate(bag,Vector3(x,.139,.322),Vector3(.104,.109,.021),BRASS)
		plate(bag,Vector3(x,.138,.334),Vector3(.084,.072,.01),LEATHER)
		for side in [-1,1]:
			var seam=x+side*.038
			plate(bag,Vector3(seam,.018,.319),Vector3(.003,.101,.002),PIPING)
		plate(bag,Vector3(x,.287,0),Vector3(.102,.009,.613),Color("41271d"))
		plate(bag,Vector3(x,.165,.341),Vector3(.01,.065,.006),BRASS)
	plate(bag,Vector3(0,.121,.315),Vector3(.411,.112,.009),Color("211f1a"))
	for x in [-.167,.167]:
		plate(bag,Vector3(x,.118,.33),Vector3(.045,.07,.016),BRASS)
	plate(bag,Vector3(0,.116,.365),Vector3(.308,.044,.078),LEATHER)
	print_on(bag,Vector3(-.286,.123,.308),"07",.054,Color("c2a179"))

func ring(base: Node3D,radius: float,thick: float,y: float,color: Color):
	var mesh=TorusMesh.new()
	mesh.inner_radius=radius-thick; mesh.outer_radius=radius+thick
	var rim=MeshInstance3D.new(); rim.mesh=mesh
	var mat=StandardMaterial3D.new(); mat.albedo_color=color; mat.roughness=.27
	rim.material_override=mat; base.add_child(rim); rim.position.y=y

func build_bowl():
	# Same porcelain as the canteen, without the meal or a dependency on
	# the unloaded intake. Dull only this bowl, not the shared mesh glaze.
	var dish=preload("res://scripts/campaign/opposite_setting.gd").porcelain()
	prop.add_child(dish)
	dish.scale=Vector3.ONE*2.89
	dish.material_override=dish.get_active_material(0).duplicate()
	dish.material_override.roughness=.51
	ring(dish,.134,.002,.035,Color("1a4046"))
	ring(dish,.132,.0015,.022,Color("a63e23"))
	ring(dish,.125,.001,.009,Color("365451"))
	ring(dish,.052,.0035,-.036,GLAZE)
	# The outer stroke matches the permanent mark on the security print.
	# Only the second, still wet, stroke moves when the dish is turned.
	var bottom=QuadMesh.new(); bottom.size=Vector2(.128,.128)
	var writing=MeshInstance3D.new(); writing.mesh=bottom
	wet_ink=ShaderMaterial.new(); wet_ink.shader=INK_BLEED
	writing.material_override=wet_ink; writing.rotation.x=PI*.5
	dish.add_child(writing); writing.position.y=-.0355

func half_ticket(sign_x: int) -> Node3D:
	var half=mount(prop,Vector3.ZERO)
	# Both halves use the very same irregular tear, not two mirrored edges.
	var mesh=ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for j in 31:
		var y=.175-j*.35/30.
		var x=.009*sin(j*4.3)+.003*cos(j*7.1)+.066*y
		mesh.surface_set_normal(Vector3.BACK)
		var edges=[x+.0007*sign_x,.414*sign_x]
		if sign_x<0: edges.reverse()
		for edge in edges:
			mesh.surface_set_uv(Vector2(.5+edge/.828,float(j)/30.))
			mesh.surface_add_vertex(Vector3(edge,y,0))
	mesh.surface_end()
	var paper=MeshInstance3D.new(); paper.mesh=mesh
	var mat=StandardMaterial3D.new(); mat.albedo_color=Color("f1ce99"); mat.albedo_texture=fabric
	mat.emission_enabled=true; mat.emission=Color("9b7b4e"); mat.emission_energy_multiplier=.48
	paper.material_override=mat; half.add_child(paper)
	for y in [-.15,.15]:
		plate(half,Vector3(.214*sign_x,y,.002),Vector3(.36,.005,.002),WIRE)
	for i in 10:
		plate(half,Vector3(.035*sign_x,.137-i*.03,.002),Vector3(.006,.013,.002),LEATHER)
	return half

func build_ticket(serial: String):
	var left=half_ticket(-1)
	plate(left,Vector3(-.305,0,.002),Vector3(.179,.289,.002),Color("ae3926"))
	print_on(left,Vector3(-.305,.02,.004),"13",.128)
	print_on(left,Vector3(-.133,.048,.005),"早",.077,INK)
	print_on(left,Vector3(-.133,-.05,.005),"餐",.077,INK)
	other=half_ticket(1)
	print_on(other,Vector3(.219,.069,.005),"SAFE · 07",.053,INK)
	print_on(other,Vector3(.219,-.027,.005),"S-"+serial if not serial.is_empty() else "13",.073,INK)
	for i in 31:
		plate(other,Vector3(.079+i*.009,-.105,.002),Vector3(.003+.002*(i%3),.034,.002),INK)

func build_seam():
	plate(prop,Vector3.ZERO,Vector3(.78,.45,.023),Color("99865c"))
	for i in 23:
		var stitch=plate(prop,Vector3(-.342+i*.031,.123+.005*sin(i),.017),Vector3(.023,.008,.005),WIRE)
		stitch.rotation.z=.1*sin(i)
	plate(prop,Vector3(0,.067,.024),Vector3(.78,.025,.017),LEATHER)
	other=mount(prop,Vector3.ZERO)
	plate(other,Vector3.ZERO,Vector3(.63,.19,.006),GLAZE)
	var note=print_on(other,Vector3(0,0,.006),"明天不用来接班了。",.058,INK)
	note.font=NAME_FONT

func build_phone():
	var device=preload("res://scripts/campaign/phone_device.gd")
	var body=mount(prop,Vector3.ZERO); body.scale=Vector3(.063,.075,.075)
	device.build_handset(body); device.set_display(body,device.Display.CALL)
	print_on(prop,Vector3(0,.123,.023),"一〇一" if kind=="office" else "本机号码",.054)
	other=mount(prop,Vector3(0,-.123,.023))
	for i in 20:
		var bar=plate(other,Vector3(-.114+i*.012,.0,0),Vector3(.006,.01+.087*absf(sin(i*7.2)*cos(i*3.)),.002),PAPER)
		lit(bar,Color("ea9c73"))
	wake=print_on(prop,Vector3(0,.05,.023),"来电",.032,Color("ffcc99"))

func build_name():
	wake=print_on(prop,Vector3.ZERO,"夏禾",.45,Color("c2ddd8"))
	wake.font=NAME_FONT; wake.rotation.z=.087

func _process(delta):
	elapsed+=delta
	lean=move_toward(lean,1. if examining else 0.,delta*1.26)
	place()

func place():
	var t=smoothstep(0.,1.,lean)
	var bob=.004*sin(elapsed*1.64)
	prop.position=Vector3(.621,-.237+bob,-1.825).lerp(Vector3(.486,-.03+bob,-1.36),t)
	prop.rotation=Vector3(-.35*(1.-t),-.092*(1.-t),-.091+.14*t)
	match kind:
		"bowl":
			prop.rotation.x=lerpf(.246,-1.59,t)
			wet_ink.set_shader_parameter("bleed",smoothstep(.69,1.,lean))
			prop.position.y-=.079*(1.-t)
		"stub":
			prop.position.x+=.196*(1.-t)
			prop.position.y-=.025*(1.-t)
			other.position=Vector3(.853*(1.-t),.39*(1.-t),-.107*(1.-t))
			other.rotation.z=-.37*(1.-t)
		"seam":
			other.position=Vector3(.025,-.057+.192*(1.-t),.019)
			other.rotation.z=.053
			other.visible=t>.15
		"window":
			prop.position=Vector3(1.259,.453,-3.63)
			wake.modulate=Color(.72,.89,.88,t)
		"voicemail","office":
			prop.rotation.z=-.41+.49*t
			prop.position.y+=.123*(1.-t)
			other.visible=t>.36
			other.scale.y=.71+.28*sin(elapsed*9.)
			wake.text="未接来电" if kind=="office" and examining else ("语音留言" if examining else "来电")
