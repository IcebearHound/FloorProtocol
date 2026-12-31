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
var witness=Line.Tells.new()
var draw={}
var grips_pair=MultiMesh.new()
var other_end=MeshInstance3D.new()
var spare=MeshInstance3D.new()
var windows
var active_trim=""
var arrival=-1
var bell=-1
var wave=-1
var service_seed=-1

func install(e):
	name="NightExpress"
	position=e.entry
	windows=e.windows
	windows.cloth.set_shader_parameter("seam",Vector3.ZERO)
	windows.glass.set_shader_parameter("false_pane",Vector3.ZERO)
	var grips=MultiMeshInstance3D.new()
	var pair=grips_pair
	pair.transform_format=MultiMesh.TRANSFORM_3D
	pair.use_custom_data=true
	pair.mesh=preload("res://assets/after_hours/car_grip.res")
	pair.instance_count=3
	pair.visible_instance_count=2
	pair.set_instance_transform(2,Transform3D(Basis.IDENTITY,Vector3(0,LEFT.y,LEFT.z)))
	pair.set_instance_custom_data(2,Color(1.,0.,.32,1.))
	for i in 2:
		set_grip(i,Basis.IDENTITY)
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
	other_end.material_override=dye
	other_end.mesh=silk
	add_child(other_end)
	# The original umbrella stays on its hook. Only its twin moves in
	# and out of this preview, never into the seated ride or private car.
	spare.mesh=e.keepsake.umbrella.mesh
	spare.position=e.keepsake.umbrella.position-e.entry
	spare.position.x=2.*(windows.loops.position.x-e.entry.x)-spare.position.x
	add_child(spare)
	drops=Masks.drift(self,Vector3(.355,1.032,-.812),Vector3(.123,1.832,.105),16,Color("cceaffdf"),.41,.018,2.57)

# A loose end of wedding silk. It curls up instead of falling.
func curl(t: float,tied: bool):
	silk.clear_surfaces()
	silk.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in 21:
		var u=i*.05
		var a=3.72*u-t*2.46
		var tip=Vector3(.058*sin(a)*u,-.535*u+.168*pow(u,5.)*(1.+sin(t*2.46)),.062*cos(a)*u)
		if tied:
			tip=Vector3(-2.*LEFT.x*u,-.23*sin(PI*u)+.031*sin(4.*PI*u)*sin(t*2.),.044*sin(PI*u))
		var edge=Vector3(.13,1.,.25)*.008 if tied else Vector3(cos(a),.17,sin(a))*.009
		silk.surface_add_vertex(tip-edge)
		silk.surface_add_vertex(tip+edge)
	silk.surface_end()

func set_grip(i: int,pose: Basis):
	grips_pair.set_instance_transform(i,Transform3D(pose,Vector3(LEFT.x*(1-2*i),LEFT.y,LEFT.z)))

func reset_trim():
	if active_trim=="" or not is_instance_valid(windows): return
	if active_trim=="reel" and is_instance_valid(windows.crossing):
		windows.crossing.set_roll(Vector3.ZERO)
	windows.cloth.set_shader_parameter("seam",Vector3.ZERO)
	windows.glass.set_shader_parameter("false_pane",Vector3.ZERO)
	active_trim=""

func trim_detail(code: String,t: float,side: int):
	if active_trim!=code:
		reset_trim()
		active_trim=code
		if code=="reel":
			# One cassette repeats its neighbour's print, with the same
			# paper, frame, lighting and correct printed orientation.
			windows.crossing.set_roll(Vector3(.5,2.,0.) if side<0 else Vector3(1.,1.,0.))
		elif code in ["stitch","brocade","wet"]:
			windows.cloth.set_shader_parameter("seam_origin",windows.loops.global_position)
	spare.visible=code=="umbrella"
	match code:
		"stitch","brocade","wet":
			windows.cloth.set_shader_parameter("seam",Vector3({"stitch":1,"brocade":2,"wet":3}[code],side*1.76,t))
		"rail","mist","waterline":
			windows.glass.set_shader_parameter("false_pane",Vector3({"rail":1,"mist":2,"waterline":3}[code],side,t))

func fittings(code: String,t: float,side: int):
	var selected=0 if side<0 else 1
	var pull=0.
	var beat=fmod(t,3.1)
	var tug=smoothstep(1.36,1.83,beat)*(1.-smoothstep(2.17,2.84,beat))
	if code=="tug": pull=tug
	grips_pair.visible_instance_count=3 if code=="third" else 2
	for i in 2:
		var pose=Basis.IDENTITY
		if code=="lift":
			pose=pose.scaled(Vector3(1.,1.-.38*tug,1.))
		elif i==selected:
			if code=="short": pose=pose.scaled(Vector3(1.,.54,1.))
			elif code=="twist": pose=Basis(Vector3.UP,1.24+.34*sin(2.4*t))
		set_grip(i,pose)
	leather.set_shader_parameter("catch_at",Vector3(.5*selected,pull,0))
	thread.visible=code in ["thread","twins","knot"]
	other_end.visible=code=="twins"
	if thread.visible:
		thread.position.x=LEFT.x if code=="knot" else absf(LEFT.x)*side
		other_end.position=thread.position
		other_end.position.x*=-1.
		other_end.scale.x=-1.
		if last_curl!=t:
			last_curl=t
			curl(t,code=="knot")
	drops.visible=code in ["rain","drip","ceiling"]
	if drops.visible:
		drops.rotation.z=side*PI*.5 if code=="ceiling" else 0.
		drops.scale=Vector3(.32,.71,1.) if code!="rain" else Vector3.ONE
		drops.position=Vector3(0,1.875,-.827) if code=="ceiling" else Vector3(side*(.49 if code=="drip" else .355),1.032,-.812)

func sync(e,j: Dictionary,platform: bool,camera: Camera3D):
	var t=float(j.get("dwell",0.))
	visible=t>=0.
	if not visible: return
	var docked=platform and j.delay<=0.
	if platform:
		var at=e.props.to_global(e.entry)
		var sound=e.c.game.sound
		if j.wave!=wave or j.seed!=service_seed:
			if wave!=-1 and j.wave!=wave: sound.spatial("metro_depart",at,-16)
			wave=int(j.wave)
			service_seed=int(j.seed)
			witness=Line.Tells.new()
			draw=Line.car_tell(j)
			last_curl=-1.
		if j.delay<=Line.CHANGE*.5 and j.people.is_empty() and arrival!=wave:
			sound.spatial("metro_arrival",at,-15)
			arrival=wave
		if docked and t>=Line.DWELL-Line.WARNING and bell!=wave:
			sound.spatial("metro_chime",at,-14)
			bell=wave
	var settle=.23*sin(t*6.5)*exp(-t*1.52)
	leather.set_shader_parameter("travel",Vector3(settle,0,0))
	var near=""
	var trim=""
	var side=int(draw.get("side",1))
	if docked and not draw.is_empty() and t>=.58:
		if camera and camera.current:
			var eye=to_local(camera.global_position)
			var target=Vector3(0,1.52,-1.31)-eye
			if target.length_squared()<42.:
				witness.watch(global_basis.inverse()*(-camera.global_basis.z),target,eye.x)
		if witness.furthest>=draw.look:
			near=draw.near
			# The upholstery is a second read, never a second answer.
			if witness.furthest>=Line.Tells.SIDE: trim=draw.trim
	fittings(near,t,side)
	trim_detail(trim,t,side)
