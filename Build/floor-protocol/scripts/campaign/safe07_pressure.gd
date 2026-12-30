extends RefCounted
## The first valve closes the intake. The water goes back UP, and reflects
## the waiting room instead of the pumps. Venting the pipe drains both skins.
const Mount=preload("res://scripts/campaign/safe07_mount.gd")
const Cues=preload("res://scripts/campaign/safe07_imprints.gd")
const HERE=Rect2(18.,-16.,10.5,12.)
const CATCH=Vector3(23.109,-8.4,-10.)
const HALO=Vector3(0,3.347,0)
const Water=preload("res://scripts/campaign/safe07_water.gd")
var patch: Node3D
var ground: ShaderMaterial
var roof: ShaderMaterial
var fall: ShaderMaterial
var glint: OmniLight3D
var drives=preload("res://scripts/campaign/section_drives.gd").new()

func install(_map: Node3D,world):
	# Wet side of the intake only. Gravity reverses here, not in the dry
	# electrical plant, the adjacent return line or the ward one slab above.
	drives.install(world)
	var pump=world.layout.frames.water_inlet
	patch=Node3D.new()
	patch.name="WrongReflection"
	pump.add_child(patch)
	patch.position=Vector3(0,0,.616)
	ground=skin(false)
	roof=skin(true)
	fall=rain()
	glint=Mount.light(patch,Vector3(.0,3.184,.144),Color("accfff"),3.155,.0)
	patch.hide()

func skin(inverted: bool) -> ShaderMaterial:
	var mirror=MeshInstance3D.new()
	var plane=PlaneMesh.new()
	plane.size=Vector2(5.57,4.46)
	mirror.mesh=plane
	mirror.position=HALO if inverted else Vector3.UP*.024
	var mat=Water.film(inverted)
	attach(mirror,mat)
	return mat

func rain() -> ShaderMaterial:
	var points=MultiMesh.new()
	points.mesh=Water.drop()
	# The first four emitters disturb both surfaces at their actual
	# coordinates. The shader receives metres, phase and cycles/second.
	var impacts=PackedVector4Array()
	points.transform_format=MultiMesh.TRANSFORM_3D
	points.use_custom_data=true
	points.instance_count=197
	var rng=RandomNumberGenerator.new()
	rng.seed=71903
	for i in points.instance_count:
		var radius=sqrt(rng.randf())*(.42 if i<4 else 1.)
		var x=cos(i*2.39996)*1.979*radius
		var z=sin(i*2.39996)*1.627*radius
		points.set_instance_transform(i,Transform3D(Basis.IDENTITY,Vector3(x,0,z)))
		var phase=rng.randf()
		var pace=rng.randf_range(.462,.779)
		points.set_instance_custom_data(i,Color(phase,pace,.97 if i<4 else rng.randf(),1. if i<4 else .0))
		if i<4: impacts.append(Vector4(x,z,phase,pace))
	for skin_mat in [ground,roof]: skin_mat.set_shader_parameter("impacts",impacts)
	var spray=MultiMeshInstance3D.new()
	spray.multimesh=points
	spray.custom_aabb=AABB(Vector3(-2.28,-.17,-1.85),Vector3(4.56,4.11,3.7))
	var mat=Water.lens(Water.SPRAY)
	attach(spray,mat)
	return mat

func attach(obj: GeometryInstance3D,mat: ShaderMaterial):
	obj.material_override=mat
	obj.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	obj.visibility_range_end=19.
	patch.add_child(obj)

func tick(game):
	var s=game.state
	var book=s.imprints
	var done=s.get("facility_done",{})
	if not done.get("facility_inlet",false) or book.has("discharge"): return
	if done.get("facility_outlet",false):
		if book.has("inversion"): book.discharge=s.elapsed
		return
	if book.has("inversion"): return
	for p in game.players.values():
		if Cues.awake(s,p) and absf(p.position.y-CATCH.y)<.71 and HERE.has_point(Vector2(p.position.x,p.position.z)):
			book.inversion=s.elapsed
			return

func present(game,book: Dictionary):
	if not book.has("inversion"):
		if patch.visible: patch.hide()
		return
	var show=game.world.imprint
	var at=book.inversion
	var stop=book.get("discharge",INF)
	var t=game.state.elapsed-at
	var v=game.state.elapsed-stop
	patch.visible=t>=0. and v<4.44
	if not patch.visible: return
	var time=t-maxf(.0,v)
	var bleed=smoothstep(.021,.63,v)*(1.-smoothstep(.85,2.74,v))
	var drain=1.-smoothstep(1.17,3.86,v)
	var flow=smoothstep(.19,1.873,t)*(1.-smoothstep(.44,1.964,v))
	ground.set_shader_parameter("tide",smoothstep(0.,1.221,t)*(1.-smoothstep(2.,8.,t)*.53)*(1.-smoothstep(2.26,4.42,v)))
	roof.set_shader_parameter("tide",smoothstep(1.11,4.71,t)*drain)
	for mat in [roof,ground]:
		mat.set_shader_parameter("bleed",maxf(.0,v))
		mat.set_shader_parameter("clock",t)
	fall.set_shader_parameter("clock",time)
	fall.set_shader_parameter("discharge",maxf(.0,v))
	fall.set_shader_parameter("flow",flow)
	glint.light_energy=(.846+.093*sin(t*4.21)+bleed*.795)*flow
	var bottom=patch.global_position
	show.play(game,at+.31,"bed_drip",patch.to_global(Vector3(-2.01,.05,.326)),-7.)
	show.play(game,at+1.54,"lung_wash",bottom+HALO,-9.)
	var stride=maxi(0,floori((t-2.13)/1.18))
	var step=at+2.13+stride*1.18
	if stride<12 and step<stop: show.play(game,step,"step_wet",patch.to_global(HALO+Vector3((stride%5-2)*.601,0,.278*(stride%2))),maxf(-22.,-9.-stride*1.4))
	show.play(game,stop+.28,"lung_drip",bottom+HALO,-8.)
	show.play(game,stop+2.028,"lift_seal",bottom+HALO,-13.)
