extends Node3D
## The low cloud is pinned to a world bearing; each paper and its passenger
## is in the street. Neither the funnel nor the bodies turn with the camera.
const Keeper=preload("res://scripts/campaign/rain_keeper.gd")
const Tenant=preload("res://scripts/campaign/airless.gd")
const Rags=preload("res://assets/inhale/sublevel.res")
const Quality=preload("res://scripts/render_quality.gd")
const Lift=preload("res://scripts/campaign/wind_lift.gd")
const SPINDRIFT=preload("res://shaders/rain_column.gdshader")
var streams: MultiMesh
var columns={}
var pressure: ShaderMaterial
var drops: ShaderMaterial
var heading: Vector3
var launch: Vector3
var papers=[]
var chits=[]
var previous=-1.
var shelter=0.

static func veil(node: GeometryInstance3D,shader: Shader,layer: int) -> ShaderMaterial:
	node.ignore_occlusion_culling=true
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	node.set_meta("optical_only",true)
	var mat=ShaderMaterial.new()
	mat.shader=shader
	mat.render_priority=Quality.STREET_AIR_PRIORITY+layer
	node.material_override=mat
	return mat

func mount(c,row: Dictionary):
	name="UpwardRain"
	heading=row.bearing
	launch=row.eye
	global_position=launch
	var screen=MeshInstance3D.new()
	var card=QuadMesh.new()
	card.size=Vector2(2,2)
	screen.mesh=card
	screen.extra_cull_margin=1000.
	add_child(screen)
	pressure=veil(screen,preload("res://shaders/siphon.gdshader"),1)
	pressure.set_shader_parameter("bearing",heading)
	var env=c.neighborhood_environment
	var noise=env.day_sky.get_shader_parameter("cloud_tex_01") if env.day_sky else env.noise(17,.008,512)
	pressure.set_shader_parameter("billows",noise)
	var fall=MultiMeshInstance3D.new()
	var batch=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.use_custom_data=true
	batch.mesh=card
	batch.instance_count=4376
	var rng=RandomNumberGenerator.new()
	rng.seed=41101
	for i in batch.instance_count:
		batch.set_instance_transform(i,Transform3D.IDENTITY)
		batch.set_instance_custom_data(i,Color(rng.randf(),rng.randf(),rng.randf(),rng.randf()))
	batch.custom_aabb=AABB(Vector3(-260,-5,-210),Vector3(520,48,420))
	fall.multimesh=batch
	add_child(fall)
	drops=veil(fall,preload("res://shaders/reverse_fall.gdshader"),3)
	drops.set_shader_parameter("bearing",heading)
	drops.set_shader_parameter("origin",c.ORIGIN)
	if is_instance_valid(env.weather) and env.weather.surface:
		drops.set_shader_parameter("exposed",env.weather.surface)
		drops.set_shader_parameter("roof_mask",true)
	loose_paper(c,rng)
	# Bent strips rather than a solid cone: the street and the other
	# players remain visible from inside. Share the geometry across peers.
	var strip=QuadMesh.new()
	strip.size=Vector2(2,2)
	strip.subdivide_width=6
	streams=MultiMesh.new()
	streams.transform_format=MultiMesh.TRANSFORM_3D
	streams.use_custom_data=true
	streams.mesh=strip
	streams.instance_count=256
	streams.visible_instance_count=[112,192,256][clampi(c.game.graphics_quality,0,2)]
	streams.custom_aabb=AABB(Vector3(-4,-.3,-4),Vector3(8,9,8))
	rng.seed=41102
	for i in streams.instance_count:
		streams.set_instance_transform(i,Transform3D.IDENTITY)
		streams.set_instance_custom_data(i,Color(rng.randf(),rng.randf(),rng.randf(),rng.randf()))

func vortices(c,row: Dictionary,age: float):
	for id in row.lifts:
		var path=row.lifts[id]
		var t=age-path.at
		if t<0. or t>Lift.END+.52: continue
		if not columns.has(id):
			var spray=MultiMeshInstance3D.new()
			spray.name="RainColumn_%s"%id
			spray.multimesh=streams
			add_child(spray)
			spray.global_position=path.foot
			var mat=veil(spray,SPINDRIFT,2)
			mat.set_shader_parameter("height",path.height)
			columns[id]=spray
			if t<.28 and id==c.game.local_player.peer_id:
				c.game.sound.effect("strike_vacuum",-14.,.84)
		var landing=t-Lift.END if id in row.taken else -1.
		columns[id].material_override.set_shader_parameter("phase",Vector3(t,t-Lift.RELEASE,landing))
	for id in columns.keys():
		if row.lifts.has(id) and age-row.lifts[id].at<=Lift.END+.52: continue
		columns[id].queue_free()
		columns.erase(id)

func cut(label: String,parent: Node3D) -> MeshInstance3D:
	var piece=MeshInstance3D.new()
	piece.name=label
	piece.mesh=Keeper.CUTS.get_item_mesh(Keeper.CUTS.find_item_by_name(label))
	piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	piece.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	piece.set_meta("optical_only",true)
	parent.add_child(piece)
	return piece

func loose_paper(c,rng: RandomNumberGenerator):
	var side=heading.cross(Vector3.UP)
	# Work along the open avenue instead of planting props in a building.
	# The rows can be seen from both sides in co-op.
	for i in 12:
		var at=launch+heading*(6.3+(i%4)*3.74+floorf(i/4.)*2.37)+side*[-1.34,2.47,-4.36,6.63,1.57,-2.69,4.72,-6.86,0.,3.,-3.54,7.78][i]
		if not c.game.clear_line(at+Vector3.UP*.39,at+Vector3.UP*15.): continue
		var pole=cut("bamboo",self)
		var canopy=cut("canopy",pole)
		canopy.position.y=.904
		canopy.extra_cull_margin=.83
		var mat=canopy.mesh.surface_get_material(0).duplicate()
		mat.set_shader_parameter("fibre",Keeper.RAIN)
		mat.set_shader_parameter("pale",i%3==2)
		canopy.material_override=mat
		var body
		if i%4==0:
			body=Tenant.new()
			add_child(body)
			body.build(i/4)
		papers.append({"pole":pole,"canopy":canopy,"cloth":mat,"body":body,"start":at,"index":i})
	for i in 54:
		var at=heading*rng.randf_range(-8.,15.)+side*rng.randf_range(-10.,10.)
		if not c.game.clear_line(launch+at+Vector3.UP*.14,launch+at+Vector3.UP*9.): continue
		var piece=MeshInstance3D.new()
		piece.mesh=Rags.get_item_mesh(Rags.find_item_by_name("tag"))
		piece.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
		piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		piece.set_meta("optical_only",true)
		add_child(piece)
		chits.append({"piece":piece,"at":at,"spin":rng.randf_range(-1.,1.),"t":rng.randf(),"rate":rng.randf_range(.095,.239)})

func lift(age: float,gap: float,pull: float,ascent: float,power: float):
	var side=heading.cross(Vector3.UP)
	for paper in papers:
		var i=paper.index
		var left=age-(floorf(i/4.)*gap+.59+sin(i*1.75)*.62)
		var t=smoothstep(-.7,6.4,left)
		var size=smoothstep(-.9,.21,left)*(1.-smoothstep(.7,1.,t))*power
		var body=paper.body
		paper.pole.visible=size>.002
		if body: body.visible=paper.pole.visible
		if not paper.pole.visible: continue
		var sway=sin(i*5.+age*1.83)
		var drift=(paper.start-launch).dot(side)
		var pos=paper.start+heading*(31.*t*t)+Vector3.UP*(14.3*t+.29*sway*pull)
		pos+=side*(sway*(.37+t*1.57)-drift*t)
		var pole=paper.pole
		if body:
			body.pose(age,1.,pull,.22*age)
			body.global_basis=Basis(Vector3.UP,atan2(-heading.x,-heading.z)+.52*sway)*Basis(Vector3.BACK,.22*sway+.52*t)
			body.scale=Vector3.ONE*size
			body.global_position=pos
			# It is hanging by the knuckles. At the peak its free hand
			# still reaches down for the street.
			body.arms[1].upper.rotation.x=.47+1.04*t
			body.arms[0].upper.rotation.x=-2.87
			pole.global_position=body.arms[0].hand.global_position
		else: pole.global_position=pos+Vector3.UP*(.74+i%4*.42)
		pole.rotation=Vector3(-.42+.37*sway,age+i*3.,(.32*sway+.31*pull) if body else age*1.6+i)
		pole.scale=Vector3.ONE*size
		paper.canopy.rotation.y=age*3.13
		paper.cloth.set_shader_parameter("clock",age)
		paper.cloth.set_shader_parameter("spread",.24+.74*smoothstep(-.31,.73,left)-.34*pull)
		paper.cloth.set_shader_parameter("call",pull)
	for chit in chits:
		var t=fposmod(chit.t+ascent*chit.rate,1.)
		var wind=sin(age*3.4+chit.spin*7.)
		chit.piece.position=chit.at+Vector3.UP*(.23+11.*t*t)+heading*4.61*t*t+side*wind*(t+.18)
		chit.piece.rotation=Vector3(wind+.9,age*chit.spin*4.,chit.spin+wind)
		chit.piece.scale=Vector3.ONE*maxf(.001,power*(1.-smoothstep(.65,1.,t))*smoothstep(0.,.21,t)*(.53+.37*chit.spin))

func present(c,age: float,prelude: float,gap: float,cycles: int,last: float,row: Dictionary,dt: float):
	var outside=c.game.local_player.peer_id in row.open
	vortices(c,row,age)
	shelter=move_toward(shelter,1. if outside else 0.,dt*4.)
	var power=smoothstep(0.,1.17,age)*(1.-smoothstep(last-1.08,last,age))
	var pull=0.
	var flash=0.
	var ascent=age*.69
	for i in cycles:
		var start=prelude+i*gap
		var t=age-start
		if previous<start and t>=0. and t<.33:
			c.game.sound.effect("lung_squall",-25.+9.*shelter,1.)
		if previous<start+2.58 and t>=2.58 and t<2.94:
			if not c.game.local_player.wind_lift.is_empty(): c.game.sound.effect("lung_spit",-14.,.86)
			else: c.game.sound.spatial("lung_spit",launch+heading*3.+Vector3.UP*3.,-14.)
		pull+=smoothstep(-.24,2.57,t)*(1.-smoothstep(2.61,3.93,t))
		flash+=smoothstep(2.51,2.65,t)*(1.-smoothstep(2.68,3.19,t))
		ascent+=2.86*smoothstep(1.35,3.46,t)
	if previous<0. and age<.4: c.game.sound.effect("lung_draw",-22.,.74)
	previous=age
	pressure.set_shader_parameter("age",age)
	pressure.set_shader_parameter("strength",power)
	pressure.set_shader_parameter("flash",flash)
	pressure.set_shader_parameter("pull",pull)
	pressure.set_shader_parameter("outside",shelter)
	drops.set_shader_parameter("ascent",ascent)
	drops.set_shader_parameter("pull",pull)
	drops.set_shader_parameter("strength",power*(.32+.68*shelter))
	lift(age,gap,pull,ascent,power)

func retire():
	hide()
	queue_free()
