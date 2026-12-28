extends "res://scripts/campaign/casting_surface.gd"
## Park furniture. The surveyed seats, bins and trunk bodies are part of
## navigation: refit the metalwork without replacing any of those nodes.
const SLEEPER=30
const STRAP=Color("a5aaa3")
const TUBE=Color("d0d2ca")
const Quarry=preload("res://assets/fieldwork/rain_limewash.png")

static func finish_paving(path: MeshInstance3D):
	var tile=path.material_override as ShaderMaterial
	tile.set_shader_parameter("aggregate",preload("res://assets/forecourt/concrete.png"))
	tile.set_shader_parameter("windfall",preload("res://assets/forecourt/sophora.png"))

static func fit(garden: Node3D,shade: Texture2D,region: Vector4):
	var stones=ShaderMaterial.new()
	stones.shader=preload("res://shaders/courtyard_curb.gdshader")
	stones.set_shader_parameter("lime",preload("res://assets/forecourt/concrete.png"))
	stones.set_shader_parameter("marks",preload("res://assets/fieldwork/old_zinc.png"))
	garden.get_node("GardenConcreteEdging").material_override=stones
	var path=garden.get_node("LevelPaving")
	var tile=ShaderMaterial.new()
	tile.shader=preload("res://shaders/courtyard_slab.gdshader")
	tile.set_shader_parameter("source_texture",path.material_override.get_shader_parameter("source_texture"))
	tile.set_shader_parameter("quarry",Quarry)
	tile.set_shader_parameter("shade",shade)
	tile.set_shader_parameter("region",region)
	path.material_override=tile
	finish_paving(path)
	var humus=StandardMaterial3D.new()
	humus.albedo_texture=preload("res://huaiyin_v6/assets/house/Grass.jpg")
	humus.albedo_color=Color("60463c")
	humus.uv1_scale=Vector3.ONE*2.4
	humus.roughness=.96
	var seat=make_seat()
	var bin=make_bin()
	for frame in garden.get_children():
		# Subsequent beds in the authored scene have generated names.
		if frame is MeshInstance3D and frame.mesh is BoxMesh and Vector2(frame.position.x,frame.position.z) in preload("res://scripts/campaign/garden_plan.gd").ACCENTS:
			frame.material_override=humus
			continue
		var bench=str(frame.name).begins_with("Bench_")
		if not bench and not str(frame.name).begins_with("SmallBin_"): continue
		for part in frame.get_children():
			if part is MeshInstance3D: part.hide()
		var assembly=MeshInstance3D.new()
		assembly.name="Casting"
		assembly.mesh=seat if bench else bin
		frame.add_child(assembly)

func surface(finish: int) -> StandardMaterial3D:
	if finish!=SLEEPER: return super.surface(finish)
	var m=super.surface(WOOD)
	m.albedo_texture=preload("res://assets/fieldwork/ash.png")
	m.uv1_scale=Vector3(.44,1.44,1.44)
	m.albedo_color=Color(1.65,1.67,1.73)
	m.roughness=.68
	return m

static func make_seat() -> ArrayMesh:
	var maker=new()
	for x in [-.80,.80]:
		# Bolted feet, swept steel arm and the rail behind the slats.
		for z in [-.188,.19]:
			maker.soft(Vector3(x,.016,z),Vector3(.142,.032,.11),.016,STRAP,JADE)
			for side in [-1,1]:
				maker.stud(Vector3(x+.048*side,.032,z),1.05,Basis.IDENTITY)
			maker.rod(Vector3(x,.023,z),Vector3(x,.42,z*.68),.034,TUBE,JADE)
		maker.tube([Vector3(x,.45,-.21),Vector3(x,.602,-.21),Vector3(x,.642,-.182),Vector3(x,.652,-.146),Vector3(x,.652,.196),Vector3(x,.616,.248),Vector3(x,.44,.248)],.023,TUBE,JADE)
		maker.soft(Vector3(x,.674,.018),Vector3(.08,.028,.362),.024,Color("dfd2bd"),SLEEPER)
		maker.soft(Vector3(x,.414,0),Vector3(.076,.058,.56),.014,STRAP,JADE)
		maker.rod(Vector3(x,.396,.27),Vector3(x,.949,.329),.024,STRAP,JADE)
		for z in [-.143,.172]:
			maker.stud(Vector3(x,.688,z),.67,Basis.IDENTITY)
	maker.rod(Vector3(-.8,.342,.096),Vector3(.8,.342,.096),.029,STRAP,JADE)
	for i in 9:
		var is_back=i>=5
		var at=Vector3(0,.63+(i-5)*.099,.232+(i-5)*.011) if is_back else Vector3(0,.47,-.24+i*.115)
		var plane=Basis(Vector3.RIGHT,-PI*.5+.104) if is_back else Basis.IDENTITY
		var tone=Color("e7e0d5") if i in [2,5,7] else Color("fff0dd")
		maker.soft(at,Vector3(2.,.055,.087 if is_back else .099),.017,tone,SLEEPER,plane,.007)
		for x in [-.8,.8]:
			if i==0: continue # Front riser passes through this slat.
			maker.stud(at+Vector3.RIGHT*x+plane.y*.0275,.97,plane)
	return maker.bake()

static func make_bin() -> ArrayMesh:
	var maker=new()
	maker.turn(Vector3.ZERO,[Vector2(.18,.0),Vector2(.22,.034),Vector2(.22,.069),Vector2(.207,.086),Vector2(.207,.462),Vector2(.228,.494),Vector2(.228,.514),Vector2(.195,.514),Vector2(.181,.49),Vector2(.18,.034),Vector2(0,.034)],TUBE,JADE,28)
	for i in 24:
		var ray=Vector3.FORWARD.rotated(Vector3.UP,i*TAU/24.)
		maker.rod(ray*.208+Vector3.UP*.081,ray*.208+Vector3.UP*.463,.009,STRAP,JADE,6)
	maker.rod(Vector3.UP*.38,Vector3.UP*.46,.188,Color("766c69"),JADE,28)
	for side in [-1,1]:
		maker.rod(Vector3(side*.206,.45,0),Vector3(side*.206,.703,0),.022,TUBE,JADE)
		maker.rod(Vector3(side*.177,.464,0),Vector3(side*.241,.464,0),.018,STRAP,ZINC)
	maker.turn(Vector3.ZERO,[Vector2(0,.687),Vector2(.25,.682),Vector2(.254,.693),Vector2(.235,.724),Vector2(.12,.771),Vector2(0,.774)],TUBE,JADE,32)
	maker.turn(Vector3.ZERO,[Vector2(.254,.693),Vector2(.252,.705),Vector2(.24,.716)],Color.WHITE,ZINC,32)
	return maker.bake()
