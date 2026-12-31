extends "res://scripts/campaign/casting_surface.gd"
## Fixed to the survey sheet, never to a pump or the rolling gate.
## The original ceiling underside is at 6.532 m. Only four existing
## columns touch an island; the lowest new suspension is above 6 m.
const Sheet=preload("res://scripts/campaign/forecourt_shift.gd")
const Street=preload("res://scripts/campaign/street_visibility.gd")
const CENTRE=Vector3(-113.275,0,33.75)
const TUBE=24
const WASH=Color("c1c1b4")
const JOINT=Color("515050")
const BAND=Color("a6281f")
const ROWS=[-8.12,-3.61,3.61,8.12]

func surface(finish: int) -> StandardMaterial3D:
	if finish!=TUBE: return super.surface(finish)
	var mat=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.vertex_color_is_srgb=true
	mat.emission_enabled=true; mat.emission=Color("ffefce")
	mat.emission_energy_multiplier=1.43; mat.roughness=.31
	return mat

func raceways():
	# Narrow cassette joints, drop channels and the drip at the return.
	# Leave the old ceiling visible between the seams.
	for i in range(-13,14):
		box(Vector3(i*.772,6.524,0),Vector3(.024,.026,16.48),JOINT)
	for end in [-1,1]:
		for x in [-10.657,10.657]:
			box(Vector3(x,6.464,end*4.08),Vector3(.208,.151,8.16),WASH,ZINC)
			box(Vector3(x,6.375,end*4.08),Vector3(.038,.046,8.16),BAND)
		for z in [end*8.207,end*4.997]:
			box(Vector3(0,6.463,z),Vector3(21.45,.144,.205),WASH,ZINC)
			box(Vector3(0,6.389,z),Vector3(21.42,.038,.16),JOINT)
		for x in [Sheet.ISLAND_01-CENTRE.x,Sheet.ISLAND_02-CENTRE.x]:
			var collar=Vector3(x,6.367,end*5.)
			soft(collar,Vector3(1.126,.229,1.437),.093,Color.WHITE,IRON)
			soft(collar-Vector3.UP*.136,Vector3(.992,.061,1.312),.041,BAND)
			for side in [-1,1]:
				var knuckle=collar+Vector3(.39*side,-.48,0)
				rod(knuckle,collar+Vector3(1.039*side,.017,0),.046,SHADE,ZINC)
	# Four parallel cable trays carry pairs of warm, caged battens.
	for x in ROWS:
		box(Vector3(x,6.408,0),Vector3(.145,.235,15.96),JOINT,IRON)
		for z in [-5.,0.,5.]:
			var joint=Vector3(x,6.291,z)
			box(joint,Vector3(.428,.113,2.21),JOINT)
			box(joint-Vector3.UP*.065,Vector3(.391,.061,2.176),WASH,IRON)
			for side in [-1,1]:
				box(joint+Vector3(.088*side,-.11,0),Vector3(.127,.035,2.04),LIGHT,TUBE)
				for end in [-1,1]:
					box(joint+Vector3(.195*side,-.084,end*.952),Vector3(.044,.116,.063),SHADE,ZINC)
			for i in 5:
				box(joint+Vector3(0,-.13,(i-2)*.504),Vector3(.398,.015,.017),SHADE,ZINC)
	for x in [Sheet.ISLAND_01-CENTRE.x,Sheet.ISLAND_02-CENTRE.x]:
		for end in [-1,1]:
			var column=Vector3(x,0,end*5.)
			for y in [3.253,3.388]:
				box(column+Vector3.UP*y,Vector3(.727,.078 if y<3.3 else .019,1.143),BAND)
			var spine=column+Vector3(0,0,-end*.581)
			rod(spine+Vector3.UP*.223,spine+Vector3.UP*6.313,.034,SHADE,ZINC)
			for i in 4:
				box(spine+Vector3.UP*(.549+1.64*i),Vector3(.143,.046,.099),WASH,IRON)

func drains():
	# Flush catchpits downstream of the return, between the paint and
	# the footway. No solid, no extra floor ray and no protruding kerb.
	for row in [-1,1]:
		for side in [-1,1]:
			var at=Vector3(6.77*side,.009,10.94*row)
			box(at,Vector3(3.774,.011,.228),JOINT,IRON)
			for end in [-1,1]:
				box(at+Vector3(0,.008,end*.102),Vector3(3.737,.009,.015),SHADE,ZINC)
			for i in 39:
				box(at+Vector3((i-19)*.096,.008,0),Vector3(.052,.009,.187),WASH,IRON)
			for i in 3:
				var cluster=at+Vector3((i-1)*.707,.002,row*.77)
				turn(cluster,[Vector2(0,.0),Vector2(.281,.0),Vector2(.269,.011),Vector2(0,.011)],JOINT,IRON,28)
				turn(cluster,[Vector2(.234,.012),Vector2(.246,.012)],BAND if i==0 else BELT,PAINT,28)
				for j in 5:
					box(cluster+Vector3(0,.013,(j-2)*.062),Vector3(.282,.004,.016),SHADE,ZINC)

static func fit(parent: Node3D):
	var trim=new()
	trim.raceways(); trim.drains()
	var parts=trim.attach(parent,"CanopyAndCatchpits")
	parts.position=CENTRE
	Street.detail(parts,69.)
	for side in [-1,1]:
		var lamp=SpotLight3D.new()
		lamp.position=CENTRE+Vector3(side*3.61,6.064,0)
		lamp.rotation.x=-PI*.5
		lamp.light_color=Color("ffedcd")
		lamp.spot_angle=55.; lamp.spot_range=10.2
		lamp.light_energy=2.65; lamp.spot_attenuation=.78
		lamp.distance_fade_enabled=true
		lamp.distance_fade_begin=27.; lamp.distance_fade_length=16.
		lamp.shadow_enabled=false
		parent.add_child(lamp)
	var wet=MeshInstance3D.new()
	wet.name="ApronRunoff"; wet.mesh=PlaneMesh.new()
	# Retain the shop-side edge at z=20.55. Carry the same pass through
	# the street entry up to (but not onto) the bevel at z=48.934.
	wet.mesh.size=Vector2(29.2,28.32)
	wet.mesh.center_offset=Vector3.BACK*.96
	wet.position=CENTRE+Vector3.UP*.003
	var coat=ShaderMaterial.new()
	coat.shader=preload("res://shaders/forecourt_runoff.gdshader")
	coat.set_shader_parameter("grit",preload("res://assets/forecourt/concrete.png"))
	coat.set_shader_parameter("oil",preload("res://assets/fieldwork/old_zinc.png"))
	preload("res://scripts/campaign/forecourt_islands.gd").fit(parent,coat,CENTRE)
	wet.material_override=coat
	wet.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wet.set_meta(&"optical_only",true)
	parent.add_child(wet)
