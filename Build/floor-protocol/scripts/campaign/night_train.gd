extends Node3D
## All services carry the same pair of grips under the luggage rack.
## Let both settle after braking. Only then can the passenger tell.
const Line=preload("res://scripts/campaign/night_junction.gd")
const Masks=preload("res://scripts/campaign/night_masks.gd")
const LEFT=Vector3(-.414,2.032,-.926)
var leather=ShaderMaterial.new()
var silk=ImmediateMesh.new()
var last_curl=-1.
var thread=MeshInstance3D.new()
var drops: MultiMeshInstance3D
var arrival=-1
var bell=-1
var wave=-1

func install(e):
	name="NightExpress"
	position=e.entry
	var grips=MultiMeshInstance3D.new()
	var pair=MultiMesh.new()
	pair.transform_format=MultiMesh.TRANSFORM_3D
	pair.use_custom_data=true
	pair.mesh=preload("res://assets/after_hours/car_grip.res")
	pair.instance_count=2
	for i in 2:
		pair.set_instance_transform(i,Transform3D(Basis.IDENTITY,Vector3(LEFT.x*(1-2*i),LEFT.y,LEFT.z)))
		pair.set_instance_custom_data(i,Color(1.,0.,.32,.5*i))
	grips.multimesh=pair
	leather.shader=preload("res://shaders/grab_loop.gdshader")
	grips.material_override=leather
	grips.extra_cull_margin=.27
	add_child(grips)
	var dye=StandardMaterial3D.new()
	dye.cull_mode=BaseMaterial3D.CULL_DISABLED
	dye.albedo_color=Color("ba3331")
	dye.emission_enabled=true
	dye.emission=Color("6b1618")
	thread.material_override=dye
	thread.mesh=silk
	thread.position=LEFT+Vector3(0,-.086,.035)
	add_child(thread)
	drops=Masks.drift(self,Vector3(.355,1.032,-.812),Vector3(.123,1.832,.105),16,Color("cceaffdf"),.41,.018,2.57)

# A loose end of wedding silk. It curls up instead of falling.
func curl(t: float):
	silk.clear_surfaces()
	silk.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in 21:
		var u=i*.05
		var a=3.72*u-t*2.46
		var tip=Vector3(.058*sin(a)*u,-.535*u+.168*pow(u,5.)*(1.+sin(t*2.46)),.062*cos(a)*u)
		var edge=Vector3(cos(a),.17,sin(a))*.009
		silk.surface_add_vertex(tip-edge)
		silk.surface_add_vertex(tip+edge)
	silk.surface_end()

func sync(e,j: Dictionary,platform: bool):
	var t=float(j.get("dwell",0.))
	visible=t>=0.
	if not visible: return
	var kind=Line.train(j)
	var docked=platform and j.delay<=0.
	if platform:
		var at=e.props.to_global(e.entry)
		var sound=e.c.game.sound
		if wave!=-1 and j.wave!=wave: sound.spatial("metro_depart",at,-16)
		wave=int(j.wave)
		if j.delay<=Line.CHANGE*.5 and j.people.is_empty() and arrival!=wave:
			sound.spatial("metro_arrival",at,-15)
			arrival=wave
		if docked and t>=Line.DWELL-Line.WARNING and bell!=wave:
			sound.spatial("metro_chime",at,-14)
			bell=wave
	var settle=.23*sin(t*6.5)*exp(-t*1.52)
	leather.set_shader_parameter("travel",Vector3(settle,0,0))
	var pull=0.
	if docked and kind=="hooks":
		var beat=fmod(t,3.1)
		pull=smoothstep(1.36,1.83,beat)*(1.-smoothstep(2.17,2.84,beat))
	leather.set_shader_parameter("catch_at",Vector3(.5,pull,0))
	thread.visible=docked and kind=="veil"
	if thread.visible and t!=last_curl:
		last_curl=t
		curl(t)
	drops.visible=docked and kind=="flood"
