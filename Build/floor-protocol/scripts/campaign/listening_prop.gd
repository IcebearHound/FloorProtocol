extends SubViewportContainer
## Inspection light and equipment camera, independent of the player's view
## and of live cameras in the level. All units here are in decimetres.
var body: Node3D
var lens: Camera3D
var indicator: StandardMaterial3D
var volume: Node3D
var resting: Vector3
var studio: SubViewport
var grain=preload("res://shaders/listening_housing.gdshader")

func surface(hex: String,rough: float=.66,metal: float=.0) -> StandardMaterial3D:
	var mat=StandardMaterial3D.new()
	mat.albedo_color=Color(hex); mat.roughness=rough; mat.metallic=metal
	return mat

func put(parent: Node3D,mesh: Mesh,mat: Material,at: Vector3) -> MeshInstance3D:
	var item=MeshInstance3D.new(); item.mesh=mesh
	item.material_override=mat; parent.add_child(item); item.position=at
	return item

func rounded(at: Vector3,dimensions: Vector3,color: String,radius: float) -> MeshInstance3D:
	var mesh=BoxMesh.new(); mesh.size=dimensions
	mesh.subdivide_width=36; mesh.subdivide_height=36; mesh.subdivide_depth=22
	var mat=ShaderMaterial.new(); mat.shader=grain
	mat.set_shader_parameter("enamel",Color(color)); mat.set_shader_parameter("half_extent",dimensions*.5)
	mat.set_shader_parameter("rim",minf(radius,dimensions[dimensions.min_axis_index()]*.475))
	return put(body,mesh,mat,at)

func wheel(parent: Node3D,at: Vector3,radius: float,depth: float,mat: Material,top: float=-1.) -> MeshInstance3D:
	var mesh=CylinderMesh.new(); mesh.top_radius=top if top>=0 else radius
	mesh.bottom_radius=radius; mesh.height=depth; mesh.radial_segments=48; mesh.rings=1
	var item=put(parent,mesh,mat,at); item.rotation.x=PI*.5
	return item

func stencil(caption: String,at: Vector3,px: float,tone: Color,number: bool=false):
	var plate=Label3D.new(); body.add_child(plate); plate.position=at
	plate.text=caption; plate.modulate=tone; plate.font_size=56; plate.pixel_size=px/56.0
	plate.font=preload("res://scripts/registry_skin.gd").INDEX if number else preload("res://scripts/registry_skin.gd").BODY
	plate.outline_size=0; plate.double_sided=false; plate.shaded=true
	plate.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func lamp(at: Vector3):
	wheel(body,at,.042,.028,surface("281d12",.29,.42))
	indicator=surface("d45522",.24)
	indicator.emission_enabled=true; indicator.emission=Color("ff5929"); indicator.emission_energy_multiplier=2.
	wheel(body,at+Vector3.BACK*.021,.0275,.026,indicator,.023)
	var glow=OmniLight3D.new(); body.add_child(glow)
	glow.position=at+Vector3.BACK*.09; glow.light_color=Color("fe5727"); glow.omni_range=.235; glow.light_energy=.37

func wired():
	# The close-up of the off-white, single-driver intercom at the washer.
	var black=surface("171919"); var rubber=surface("272a2b",.72)
	var steel=surface("7f7e73",.41,.84)
	rounded(Vector3(0,0,-.09),Vector3(1.44,2.20,1.31),"847965",.118)
	rounded(Vector3(0,0,.508),Vector3(1.439,2.196,.15),"262722",.065)
	rounded(Vector3(0,0,.635),Vector3(1.46,2.22,.244),"bdb49e",.105)
	rounded(Vector3(0,.18,.766),Vector3(1.259,1.487,.07),"393730",.042)
	rounded(Vector3(0,.18,.803),Vector3(1.202,1.422,.025),"111315",.012)
	wheel(body,Vector3(0,.18,.825),.578,.018,black)
	wheel(body,Vector3(0,.18,.84),.535,.024,rubber)
	wheel(body,Vector3(0,.18,.861),.483,.025,surface("666052"),.45)
	wheel(body,Vector3(0,.18,.881),.426,.012,surface("34322f"),.407)
	wheel(body,Vector3(0,.18,.891),.164,.013,black,.148)
	var mesh=QuadMesh.new(); mesh.size=Vector2(1.20,1.424)
	var grille=ShaderMaterial.new(); grille.shader=preload("res://shaders/listening_grille.gdshader")
	put(body,mesh,grille,Vector3(0,.18,.903))
	for side in [-1,1]:
		for row in [-1,1]:
			var pos=Vector3(.58*side,.965*row,.765)
			wheel(body,pos,.031,.015,steel)
			var slot=BoxMesh.new(); slot.size=Vector3(.042,.006,.002)
			put(body,slot,black,pos+Vector3.BACK*.008).rotation.z=.34*side-row*.8
	# A worn inventory stencil and a physical volume control.
	rounded(Vector3(-.265,-.79,.769),Vector3(.62,.25,.022),"342e23",.013)
	stencil("A  /  02",Vector3(-.265,-.75,.783),.113,Color("eee4cc"),true)
	stencil("槐 荫  •  有 线",Vector3(-.265,-.853,.783),.052,Color("ece3d1"))
	lamp(Vector3(.161,-.802,.769))
	wheel(body,Vector3(.407,-.798,.778),.146,.029,steel)
	volume=Node3D.new(); body.add_child(volume); volume.position=Vector3(.407,-.798,.836)
	wheel(volume,Vector3.ZERO,.126,.117,rubber,.116)
	wheel(volume,Vector3.BACK*.063,.105,.015,black)
	var track=BoxMesh.new(); track.size=Vector3(.015,.078,.003)
	put(volume,track,surface("f0e5c3"),Vector3(0,.063,.073)); volume.rotation.z=-.55
	for i in 11:
		var angle=lerpf(-2.28,2.28,i/10.)
		var mark=BoxMesh.new(); mark.size=Vector3(.009,.029,.004)
		put(body,mark,black,Vector3(.407+sin(angle)*.17,-.798+cos(angle)*.17,.759)).rotation.z=-angle
	for i in 5:
		var slot=BoxMesh.new(); slot.size=Vector3(.008,.055,.65)
		put(body,slot,black,Vector3(-.721,-.44+i*.103,-.058))
	var cable=Curve3D.new()
	cable.add_point(Vector3(-.66,-.84,-.39),Vector3.ZERO,Vector3(-.73,0,0))
	cable.add_point(Vector3(-1.36,-1.18,-.57),Vector3(.16,.27,0),Vector3(-.14,-.3,.02))
	cable.add_point(Vector3(-2.7,-1.29,-.54),Vector3(.67,-.32,0))
	cable.bake_interval=.09
	var prev=cable.sample_baked(0)
	for v in cable.get_baked_points():
		if v.distance_to(prev)<.001: continue
		var wire=CylinderMesh.new(); wire.height=v.distance_to(prev)+.009; wire.top_radius=.024; wire.bottom_radius=.024
		wire.radial_segments=10; wire.rings=1
		var part=put(body,wire,black,(v+prev)*.5)
		part.quaternion=Quaternion(Vector3.UP,(v-prev).normalized()); prev=v

func radio():
	var set=preload("res://assets/library/portable_radio/radio.tscn").instantiate()
	body.add_child(set); set.scale=Vector3.ONE*12.7; set.position.y=-.67

func light(source: Vector3,hex: String,amount: float):
	var point=DirectionalLight3D.new(); studio.add_child(point)
	point.light_color=Color(hex); point.light_energy=amount
	point.position=source; point.look_at(Vector3.ZERO)

func prepare(battery: bool):
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	studio=SubViewport.new(); studio.size=Vector2i(736,790 if battery else 682); studio.own_world_3d=true
	studio.transparent_bg=true; studio.msaa_3d=Viewport.MSAA_4X
	studio.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	add_child(studio)
	body=Node3D.new(); studio.add_child(body)
	if battery: radio()
	else: wired()
	var env=Environment.new()
	env.background_mode=Environment.BG_COLOR; env.background_color=Color(0,0,0,0)
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color=Color("aab4bf"); env.ambient_light_energy=.24
	lens=Camera3D.new(); studio.add_child(lens); lens.environment=env
	lens.fov=30 if battery else 26; lens.position=Vector3(0,.13,7.52); lens.look_at(Vector3.ZERO)
	light(Vector3(-3,4,2.6),"ffdcb2",1.75)
	light(Vector3(4,3,-2),"91c5d7",1.38)
	light(Vector3(1,-1,2),"d2d9db",.27)
	resting=Vector3(.16,.38,-.04) if battery else Vector3(.152,.43,-.048)
	body.rotation=resting

func inspect(t: float,mouse: Vector2,signal_level: float):
	body.rotation=resting+Vector3(-mouse.y*.056+sin(t*.72)*.007,mouse.x*.104+.13*(1.-smoothstep(0,.52,t)),0)
	body.position.y=.015*sin(t*1.34)-.17*(1.-smoothstep(0,.44,t))
	if indicator: indicator.emission_energy_multiplier=1.6+signal_level*2.7
