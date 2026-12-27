extends "res://scripts/campaign/shift_fittings.gd"
## Reverse shot through the actual 1.9 m opening. Only geometry and material
## resources can outlive a take: never borrow a live room, person or ticket.
const Counter=preload("res://scripts/campaign/safe07_counter_service.gd")
const HotPlate=preload("res://scripts/campaign/pass_rail.gd")
const Paint=preload("res://scripts/campaign/isolation_ward.gd")
const Signs=preload("res://scripts/campaign/scene_wayfinding.gd")
const SERVER="cast/psx/Character_Female_03"
static var dressing: ArrayMesh
static var cooker: ArrayMesh
static var pan: ArrayMesh
static var stand: ArrayMesh
var server
var pose_driver
var linen=preload("res://scripts/campaign/canteen_linen.gd").new()
var steam: ShaderMaterial

func fixture(room: Node3D,key: String,form: Mesh,at:=Vector3.ZERO):
	var piece=MeshInstance3D.new()
	piece.name=key
	piece.mesh=form
	room.add_child(piece)
	piece.position=at

func threshold():
	# The inlaid lane stops at the service desk, past the steel transition
	# strip and the two rubber-faced door guards.
	for i in range(-7,8):
		box(Vector3(i*.602,.0003,-4),Vector3(.005,.001,9),Color("5a544b"))
		box(Vector3(0,.0003,i*.602-4),Vector3(9,.001,.005),Color("5a544b"))
	for side in [-1,1]:
		box(Vector3(side*1.03,.487,-1.86),Vector3(.144,.617,.013),RUBBER)
		for j in 5:
			box(Vector3(side*(.986+.023*j),.487,-1.851),Vector3(.008,.603,.009),STEEL,METAL)
		for y in [.227,.735,1.348,2.01]:
			rod(Vector3(side*.993,y,-1.846),Vector3(side*.993,y,-1.839),.009,RUBBER,PAINT)
		for x in [1.08,1.72,2.36]:
			rod(Vector3(side*x,.913,-1.9),Vector3(side*x,.913,-1.798),.019,STEEL)
		rod(Vector3(side*1.064,.913,-1.795),Vector3(side*2.57,.913,-1.795),.037,PAPER,GLAZE)
		rod(Vector3(side*1.1,.913,-1.795),Vector3(side*1.809,.913,-1.795),.038,JADE,PAINT)
	box(Vector3(0,.003,-2),Vector3(1.9,.005,.142),STEEL,METAL)
	for z in [-2.047,-2.024,-1.976,-1.953]:
		box(Vector3(0,.006,z),Vector3(1.9,.002,.012),RUBBER)
	# Pressure reducers just clear of the enamel board on the opposite
	# wall; the two copper feeds disappear behind the cold end of the hob.
	for i in 2:
		var x=2.142+i*.216
		conduit(Vector3(x,0,-7.704),Vector3(x,3.2,-7.704),.045,CLAY if i else JADE)
		conduit(Vector3(1.195,.414+i*.148,-7.704),Vector3(x,.414+i*.148,-7.704),.032,STEEL)
		for y in [.773,1.187,2.312]:
			box(Vector3(x,y,-7.827),Vector3(.093,.066,.163),STEEL,METAL)
			rod(Vector3(x,y-.026,-7.704),Vector3(x,y+.026,-7.704),.061,STEEL)
	dial(Vector3(2.142,1.728,-7.649),.154,.781)

func room_slice(scene: Node3D,f):
	var stone=StandardMaterial3D.new()
	stone.albedo_texture=preload("res://assets/library/residential_surfaces/Concrete033_2K_Color.jpg")
	stone.roughness_texture=preload("res://assets/library/residential_surfaces/Concrete033_2K_Roughness.jpg")
	stone.albedo_color=Color("dfd3b9")
	stone.roughness=.72
	stone.uv1_triplanar=true
	stone.uv1_scale=Vector3.ONE*.285
	stone.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	Surfaces.relief(stone,Surfaces.PLASTER,.29)
	f.slab(scene,Vector3(0,-.09,-4),Vector3(9,.18,9),"998d76").material_override=stone
	var plaster=Paint.plaster(StandardMaterial3D.new(),false)
	var enamel=Paint.trim(StandardMaterial3D.new())
	for section in [[0.,-8.,8.],[-2.475,-2.,3.05],[2.475,-2.,3.05]]:
		var at=Vector3(section[0],0,section[1])
		var span=section[2]
		var wall=f.slab(scene,at+Vector3.UP*1.6,Vector3(span,3.2,.18),"526365")
		wall.material_override=plaster
		wall.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		f.slab(scene,at+Vector3.UP*.54,Vector3(span+.012,.77,.192),"465957").material_override=enamel
		f.slab(scene,at+Vector3.UP*.967,Vector3(span+.052,.069,.232),"263939")
		f.slab(scene,at+Vector3.UP*1.003,Vector3(span+.047,.009,.227),"a69c7e")
		f.slab(scene,at+Vector3.UP*.075,Vector3(span+.04,.15,.22),"273333")
	if not dressing:
		var joinery=get_script().new()
		joinery.intake_hall()
		joinery.pose=Transform3D.IDENTITY
		joinery.threshold()
		dressing=joinery.bake()
	fixture(scene,"IntakeJoinery",dressing)

func breakfast(scene: Node3D,f,bowl: bool,number: String):
	var board=f.group(scene,Vector3(0,2.255,-7.81))
	Signs.enamel(board,Vector3.ZERO,Vector3(3.7,.872,.038),Color("603526"))
	Signs.enamel(board,Vector3(0,.39,.023),Vector3(3.69,.04,.005),Color("e7b376"))
	f.ink(board,Vector3(0,.155,.031),"03       /       集 中 配 餐",.167)
	f.ink(board,Vector3(0,-.163,.031),"早餐     ·     本批 13 份" if bowl else "早餐     ·     12 份    撤 1 份",.15,"ffb586")
	if not cooker:
		var hot=HotPlate.new()
		hot.stove()
		cooker=hot.bake()
		hot=HotPlate.new()
		hot.scale_pan()
		pan=hot.bake()
		var easel=preload("res://scripts/campaign/folding_place.gd").new()
		easel.docket()
		stand=easel.bake()
	fixture(scene,"BainMarie",cooker,Vector3(0,0,-5))
	fixture(scene,"Thirteen",pan,HotPlate.EXTRA-Vector3.UP*(HotPlate.FOOT+.014))
	f.ink(scene,Vector3(0,.56,-4.39),"03  /  配餐台",.097,"f2e2b8")
	var holder=f.group(scene,Vector3(.319,1.142,-4.764),-.12)
	holder.rotation.x=-.32
	fixture(holder,"SpringHinge",stand)
	f.slab(holder,Vector3(0,.012,.023),Vector3(.492,.358,.01),"e8dec0")
	f.ink(holder,Vector3(0,.105,.03),"早餐签领     /    07",.042,"203435")
	f.slab(holder,Vector3(0,.064,.03),Vector3(.448,.005,.002),"203435")
	f.ink(holder,Vector3(0,.02,.03),"12    S-"+number+"     已领",.044,"203435")
	if bowl:
		var ticket=f.group(holder,Vector3(.014,-.086,.048))
		ticket.rotation.z=.061
		f.slab(ticket,Vector3.ZERO,Vector3(.494,.117,.007),"d6ab77")
		f.ink(ticket,Vector3(0,0,.007),"13    S-"+number+"     餐票",.049,"75291b")
		after_heat(scene)

# Unlike the live kettle this wisp only advances when the head advances.
# On the approach it draws back into the empty scale, even on a still print.
func after_heat(scene: Node3D):
	steam=ShaderMaterial.new()
	steam.shader=Shader.new()
	steam.shader.code="""shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform float tick;
void fragment(){
	float y=1.-UV.y;
	float alpha=0.;
	for(int i=0;i<3;i++){
		float k=float(i)-1.;
		float wave=y*9.-tick*3.+k*3.9;
		float x=UV.x-.5-.16*k-.089*sin(wave)-.067*y*cos(wave*1.53);
		float mist=(.59+.41*cos(wave*1.67))*exp(-x*x/(.001+.014*y));
		alpha+=mist;
	}
	ALBEDO=vec3(.92,.91,.84);
	ALPHA=.47*alpha*smoothstep(.0,.15,y)*(1.-smoothstep(.29,1.,y));
}"""
	var wisp=MeshInstance3D.new()
	var film=QuadMesh.new()
	film.size=Vector2(.327,.412)
	wisp.mesh=film
	wisp.material_override=steam
	wisp.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	scene.add_child(wisp)
	wisp.position=HotPlate.EXTRA+Vector3.UP*.172

func photograph(scene: Node3D):
	var lens=Camera3D.new()
	scene.add_child(lens)
	lens.fov=46.5
	lens.near=.06
	lens.far=12.
	lens.position=Vector3(.5,2.11,.49)
	lens.look_at(Vector3(.19,1.277,-1.85))
	var env=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("132d31")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("c1d8d9")
	env.ambient_light_energy=.277
	lens.environment=env
	lens.current=true
	var beam=SpotLight3D.new()
	scene.add_child(beam)
	beam.position=Vector3(-.924,2.955,.325)
	beam.look_at(Vector3(.437,.73,-1.843))
	beam.spot_angle=52.
	beam.spot_range=6.3
	beam.light_energy=3.39
	beam.light_color=Color("ffe5c4")
	beam.light_specular=.38
	beam.shadow_enabled=true
	beam.shadow_normal_bias=.56
	beam.shadow_blur=1.37
	var top=SpotLight3D.new()
	scene.add_child(top)
	top.position=Vector3(.773,3.052,-3.273)
	top.look_at(Vector3(-.188,.984,-5.318))
	top.light_color=Color("ffe5bc")
	top.spot_angle=56.
	top.spot_range=6.54
	top.light_energy=4.263
	top.light_specular=.24
	top.shadow_enabled=true
	top.shadow_normal_bias=.51
	top.shadow_blur=1.21
	var rim=OmniLight3D.new()
	scene.add_child(rim)
	rim.position=Vector3(1.497,2.536,-2.613)
	rim.light_energy=1.723
	rim.light_color=Color("b3e1ff")
	rim.omni_range=3.286

func prepare(scene: Node3D,f,bowl: bool,number: String):
	room_slice(scene,f)
	preload("res://scripts/campaign/twelve_cups.gd").install(scene,bowl)
	breakfast(scene,f,bowl,number)
	photograph(scene)
	server=preload("res://scripts/staff_avatar.gd").new()
	scene.add_child(server)
	server.remove_from_group("dialogue_actors")
	server.build(false,2,SERVER)
	server.set_process(false)
	server.animation.pause()
	server.position=Vector3(.054,0,-5.747)
	if is_instance_valid(server.skeleton):
		pose_driver=Counter.CounterPose.new()
		pose_driver.bind(server,server.skeleton)
		linen.fit(pose_driver)

# The server, not the subject, spots the observer first. Her right hand
# stops reaching for the missing bowl and returns to the edge of the hob.
func expose(frame: int):
	if steam:
		var breath=(frame-2.*clampf(frame-22.,0.,12.))/8.
		steam.set_shader_parameter("tick",breath)
	server.animation.seek(fmod(frame*.108,2.8),true)
	var check_lens=smoothstep(6.,13.,frame)
	var release=smoothstep(1.,10.,frame)
	if is_instance_valid(pose_driver):
		pose_driver.show_hands({
			"left":Vector3(.263,1.056,-5.469),
			"right":Vector3(-.174+.038*release,1.083+.063*sin(PI*release),-5.387-.086*release)
		},lerpf(.021,-.558,check_lens),lerpf(-.527,.064,check_lens))
		pose_driver.lean=.474-.047*check_lens
	if is_instance_valid(server.detailed_face):
		server.detailed_face.set_instance_shader_parameter("blink",1. if frame==5 else 0.)
		server.detailed_face.set_instance_shader_parameter("glance",Vector2(-.88,.5)*(1.-check_lens))
