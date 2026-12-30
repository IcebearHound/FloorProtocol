extends RefCounted
## Six understudies, one set of positions in metres. The resident can
## stop to let the last shadow catch up, or cut the cord and chase them home.
const Rite=preload("res://scripts/campaign/seventh_rite.gd")
const Paper=preload("res://scripts/campaign/seventh_paper.gd")
const FILM=preload("res://shaders/seventh_wings.gdshader")
const PLACES=Vector3(2.53,4.96,7.71)
const HOME=Vector3(1.38,3.45,6.06)
const RUN=7.37+Rite.GATE
var strips: Array[ShaderMaterial]=[]
var shadows: MultiMesh
var company=PLACES
var stride=0.
var pull=0.
var bow=0.
var retreat=0.
var sent=false
var called=false
var knock=false

func fit(stage):
	for side in [-1.,1.]:
		for run in [Vector3(1.518,-(Rite.GATE+Rite.MOUTH)*.5,Rite.GATE-Rite.MOUTH),Vector3(3.174,6.97,6.48)]:
			var film=ShaderMaterial.new()
			film.shader=FILM
			film.set_shader_parameter("puppet",Paper.player)
			film.set_shader_parameter("side",side)
			film.set_shader_parameter("run",Vector2(run.y,run.z))
			var panel=Paper.quad(stage,Vector2(run.z,1.52),Vector3(side*run.x,1.56,-run.y),film,"Footlights")
			panel.rotation.y=-side*PI*.5
			strips.append(film)
	# One transparent pass on the boards. The feet use the very same
	# coordinates as the actors behind the lattice.
	var ink=StandardMaterial3D.new()
	ink.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.albedo_texture=Paper.player
	ink.albedo_color=Color(.04,.012,.026,.85)
	ink.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	ink.depth_draw_mode=BaseMaterial3D.DEPTH_DRAW_DISABLED
	var cut=QuadMesh.new()
	cut.size=Vector2.ONE
	cut.material=ink
	shadows=MultiMesh.new()
	shadows.transform_format=MultiMesh.TRANSFORM_3D
	shadows.mesh=cut
	shadows.instance_count=6
	shadows.visible_instance_count=0
	shadows.custom_aabb=AABB(Vector3(-3.3,0.,-11.2),Vector3(6.6,.06,11.4+Rite.GATE))
	var spill=MultiMeshInstance3D.new()
	spill.name="EscapedShadows"
	spill.multimesh=shadows
	spill.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spill.set_meta("optical_only",true)
	stage.add_child(spill)

func resume(released: bool):
	called=true
	if released:
		knock=true
		sent=true
		retreat=1.
		company=HOME-Vector3.ONE*RUN

func across_floor(stage,stretch: float):
	var count=0
	for i in 3:
		var depth=company[i]
		var reach=stretch*smoothstep(.09,.89,depth+Rite.GATE)
		if reach<.01: continue
		var width=lerpf(1.46,3.1,smoothstep(3.74,4.18,depth))
		for side in [-1.,1.]:
			var phase=i*1.85+side*.52
			var step=stride*sin(depth*9.7+phase)
			var base=Vector3(width*side,.023,-depth)
			var length=width-.07+.09*step
			var along=Vector3(-side*length,0.,-.79-.53*stride+.19*sin(stage.time*2.4+phase))*reach
			var across=along.normalized().cross(Vector3.UP)*(1.13+.13*step)
			var pose=Transform3D(Basis(across,along,Vector3.UP),base+along*.5)
			shadows.set_instance_transform(count,pose)
			count+=1
	shadows.visible_instance_count=count

func follow(stage,at: Vector3,eye: Camera3D,dt: float):
	var pinned=stage.beat==Rite.CLAIM
	var free=stage.beat==Rite.RELEASED
	var depth=-at.z
	var before=company
	var target=PLACES+Vector3(.47,1.13,1.44)*smoothstep(1.,7.6,depth)
	target+=Vector3.ONE*minf(depth,0.)
	if free:
		# Wait for the resident to turn, or back away, before racing.
		if depth<7.53 or stage.global_basis.z.dot(-eye.global_basis.z)>.11: sent=true
		if sent:
			retreat=maxf(retreat,smoothstep(-8.43,Rite.GATE-1.8,at.z))
			target=HOME-Vector3.ONE*(RUN*retreat)
	for i in 3:
		# The furthest one copies the visitor's step last.
		var pace=3.64+retreat*3.2-i*.4 if free else 4.45-i*1.18
		company[i]=lerpf(company[i],target[i],1.-exp(-dt*pace))
	if free and not knock and company.z<.15-Rite.GATE:
		knock=true
		stage.cue("door_knock",Vector3(-.23,1.28,Rite.GATE-.22),-15.)
	var speed=(company-before).length()/maxf(.001,dt)
	stride=lerpf(stride,smoothstep(.18,1.13,speed),1.-exp(-dt*8.))
	pull=move_toward(pull,1. if pinned else .73*smoothstep(2.2,6.84,depth),dt*1.36)
	bow=move_toward(bow,1. if pinned else .0,dt*1.6)
	var snap=smoothstep(.0,.41,stage.since) if free else 0.
	if pinned or free: across_floor(stage,lerpf(.59*bow,.985,snap))
	for film in strips:
		film.set_shader_parameter("company",company)
		film.set_shader_parameter("seconds",stage.time)
		film.set_shader_parameter("stride",stride)
		film.set_shader_parameter("player_depth",depth)
		film.set_shader_parameter("bow",bow)
		film.set_shader_parameter("escape",snap)
	stage.screen.set_shader_parameter("pull",pull)
	stage.cord.position.y=Rite.CORD.y+1.97*snap
	stage.cord.rotation.z=.013*sin(stage.time*2.3)+.18*sin(snap*PI)
	stage.cord.visible=snap<1.
	if not called and pull>.36 and not free:
		called=true
		stage.cue("strike_guywire",Vector3(-2.66,1.84,-6.88),-15.)
