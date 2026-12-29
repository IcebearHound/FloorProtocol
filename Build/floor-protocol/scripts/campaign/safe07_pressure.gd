extends RefCounted
## The first valve closes the intake. The water goes back UP, and reflects
## the waiting room instead of the pumps. Venting the pipe drains both skins.
const Mount=preload("res://scripts/campaign/safe07_mount.gd")
const Press=preload("res://scripts/campaign/safe07_print.gd")
const Cues=preload("res://scripts/campaign/safe07_imprints.gd")
const HERE=Rect2(1.27,-59.91,12.1,5.98)
const CATCH=Vector3(7.494,0,-56.295)
const HALO=Vector3(0,3.646,0)
const BEADS=preload("res://assets/fieldwork/carriage_condensation.png")
var patch: Node3D
var ground: ShaderMaterial
var roof: ShaderMaterial
var fall: ShaderMaterial
var glint: OmniLight3D

func install(map: Node3D,world):
	var stock=world.checkpoint.stock
	var engine=map.get_node("FacilityJoinery/Switchroom")
	var pump=map.get_node("FacilityJoinery/Waterworks")
	for key in ["power","pump"]: Mount.retire(map,key,["haunted/generator"])
	for x in [14.,17.,20.]:
		var set_body=stock.piece("check_standby",engine,Vector3(x,0,-18.6))
		Press.face(set_body,Vector3(.663,1.078,.756),Vector2(.537,.091),"lift/plant",Press.plant(9))
		Mount.light(set_body,Vector3(0,2.321,1.176),Color("fff2dc"),2.246,.655)
	stock.piece("check_overhead",pump,Vector3(7.5,0,-56.8))
	for i in 2:
		var skid=stock.piece("check_pump",pump,Vector3(4.+i*7.,0,-56.8))
		Mount.plate(skid,Vector3(.641,1.576,.903),1.08,4+i)
		Press.face(skid,Vector3(.684,1.361,.814),Vector2(.746,.123),"lift/plant",Press.plant(8))
		Mount.light(skid,Vector3(.537,1.511,.691),Color("ffe5b9"),1.214,.688)
		Mount.light(skid,Vector3(.099,2.558,-.386),Color("e7edff"),3.42,1.427)
	patch=Node3D.new()
	patch.name="WrongReflection"
	pump.add_child(patch)
	patch.position=CATCH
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
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://shaders/check_inversion.gdshader")
	mat.set_shader_parameter("queue",preload("res://assets/last_service/check_reflection.png"))
	mat.set_shader_parameter("beads",BEADS)
	mat.set_shader_parameter("overhead",inverted)
	attach(mirror,mat)
	return mat

func rain() -> ShaderMaterial:
	var points=MultiMesh.new()
	var head=SphereMesh.new()
	head.height=2.
	head.radius=1.
	head.radial_segments=7
	head.rings=4
	points.mesh=head
	points.transform_format=MultiMesh.TRANSFORM_3D
	points.use_custom_data=true
	points.instance_count=197
	var rng=RandomNumberGenerator.new()
	rng.seed=71903
	for i in points.instance_count:
		var radius=sqrt(rng.randf())
		var x=cos(i*2.39996)*1.979*radius
		var z=sin(i*2.39996)*1.627*radius
		points.set_instance_transform(i,Transform3D(Basis.IDENTITY,Vector3(x,0,z)))
		points.set_instance_custom_data(i,Color(rng.randf(),rng.randf_range(.462,.779),rng.randf(),.0))
	var spray=MultiMeshInstance3D.new()
	spray.multimesh=points
	spray.custom_aabb=AABB(Vector3(-2.28,-.17,-1.85),Vector3(4.56,4.11,3.7))
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://shaders/check_rain.gdshader")
	mat.render_priority=1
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
		if Cues.awake(s,p) and HERE.has_point(Vector2(p.position.x,p.position.z)):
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
	var time=t+.591*clampf(v,0.,2.6)
	var bleed=smoothstep(.021,.63,v)*(1.-smoothstep(.85,2.74,v))
	var drain=1.-smoothstep(1.17,3.86,v)
	var flow=smoothstep(.19,1.873,t)*(1.-smoothstep(.44,1.964,v))
	ground.set_shader_parameter("tide",smoothstep(0.,1.221,t)*(1.-smoothstep(2.,8.,t)*.53)*(1.-smoothstep(2.26,4.42,v)))
	roof.set_shader_parameter("tide",smoothstep(1.11,4.71,t)*drain)
	for mat in [roof,ground]:
		mat.set_shader_parameter("bleed",maxf(.0,v))
		mat.set_shader_parameter("clock",time)
	fall.set_shader_parameter("clock",time)
	fall.set_shader_parameter("bleed",bleed)
	fall.set_shader_parameter("flow",flow)
	glint.light_energy=(.846+.093*sin(t*4.21)+bleed*.795)*flow
	var bottom=patch.global_position
	show.play(game,at+.31,"bed_drip",bottom+Vector3(-2.01,.05,.326),-7.)
	show.play(game,at+1.54,"lung_wash",bottom+HALO,-9.)
	var stride=maxi(0,floori((t-2.13)/1.18))
	var step=at+2.13+stride*1.18
	if stride<12 and step<stop: show.play(game,step,"step_wet",bottom+HALO+Vector3((stride%5-2)*.601,0,.278*(stride%2)),maxf(-22.,-9.-stride*1.4))
	show.play(game,stop+.28,"lung_drip",bottom+HALO,-8.)
	show.play(game,stop+2.028,"lift_seal",bottom+HALO,-13.)
