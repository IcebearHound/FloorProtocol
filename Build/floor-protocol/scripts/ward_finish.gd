extends RefCounted
## Finishes at the three night-shift desks and their service runs.
## The legacy names below are also used as keys in the authored scene.
const FITTINGS={
	"green":"2d4d7f","trim":"74767d","black":"202430","ceiling":"d2d0ca",
	"door":"445a7a","emit":"fff7eb","ink":"152949","paper":"ebe3cf",
	"paper_dark":"aa9785","folder":"b88d59","wood":"73503b","floor":"bdb8b2"
}
const Wash=preload("res://shaders/ward_wash.gdshader")
const Terrazzo=preload("res://shaders/ward_floor.gdshader")
const WICK=preload("res://assets/cast_detail/night_ward/wick.res")
const CEMENT=preload("res://assets/library/residential_surfaces/Concrete033_2K_Normal.jpg")
const METAL=preload("res://assets/fieldwork/old_zinc.png")
const AREAS={
	# Lower wall, upper finish, both white points, output, service band.
	# Out-of-service offices keep their original nicotine-stained lining.
	"elevator":["babcc0","edeae3","fff1db","fffaf4",1.75,"25447a"],
	"reception":["c7c3bb","f2ece1","fff2df","f5f6ff",2.07,"234d89"],
	"security":["9ca8b6","e3e4e6","eff4ff","fff3df",2.64,"293e63"],
	"lounge":["aa7850","ece1ca","ffce96","ffe9d1",2.43,"794631"],
	"supply":["969599","d5d2ca","ffe0ad","fffbf3",2.61,"d7811a"],
	"hub":["979aa4","dedee0","eff3ff","ffe1b2",2.91,"354f82"],
	"archive":["b69068","eee3cf","ffdaba","fff3db",2.77,"7b4429"],
	"holding":["857978","d1c3b4","ff926e","edf0ff",2.94,"8e3327"],
	"power":["908e8d","cccac6","fff7ef","d4defc",2.86,"ffc53b"],
	"medical":["bfd5f0","f3f5f6","f4f8ff","d1dfff",2.31,"3369b5"],
	"office":["82604b","d4c3aa","fff4e3","ffbd80",2.57,"603d31"],
	"ward":["9eb8d7","e1e4ee","dbe6ff","f3f0ff",2.84,"345883"],
	"dense":["9d856c","d1c5b0","ffca86","e0e7ff",2.92,"9a482d"],
	"pump":["818186","c3c0bc","d9e6ff","ffc87a",3.22,"b53729"],
	"corridor":["afb0b2","e1deda","edf2ff","ffce93",3.11,"496197"],
}
const KIND={"plaster":0,"brick":1,"damp":2,"concrete":2,"wallpaper":3,"ceiling":4,"rust":5}
const GROUND={"tile":0,"floor":0,"concrete":1,"grating":2,"wood":3}
var palette={}

func wall(zone: String,stock: Texture2D,finish: int,ceiling: float) -> ShaderMaterial:
	var key=[zone,stock,ceiling,finish]
	if palette.has(key): return palette[key]
	var colors=AREAS[zone]
	var m=ShaderMaterial.new()
	m.shader=Wash
	m.set_shader_parameter("height",ceiling)
	m.set_shader_parameter("finish",finish)
	m.set_shader_parameter("rail",Color(colors[5]))
	m.set_shader_parameter("service",zone in ["power","supply","pump","corridor","dense"])
	m.set_shader_parameter("wear",.93 if zone in ["office","dense","holding","pump"] else .52 if zone in ["supply","power","corridor","ward"] else .26)
	m.set_shader_parameter("pigment",Color("4d4d50") if finish==5 else Color(colors[0]))
	m.set_shader_parameter("lime",Color("dbdad7") if finish==4 else Color(colors[1]))
	m.set_shader_parameter("substrate",preload("res://assets/cast_detail/registry/clay.res") if finish==1 else METAL if finish==5 else stock)
	m.set_shader_parameter("relief",preload("res://assets/cast_detail/registry/mortar.res") if finish==1 else CEMENT)
	m.set_shader_parameter("deposit",WICK)
	palette[key]=m
	return m

func walking(stock: Texture2D,family: int) -> ShaderMaterial:
	var key=[stock,family]
	if palette.has(key): return palette[key]
	var m=ShaderMaterial.new()
	m.shader=Terrazzo
	m.set_shader_parameter("family",family)
	m.set_shader_parameter("existing",stock)
	m.set_shader_parameter("deposit",WICK)
	m.set_shader_parameter("floorplate",preload("res://assets/cast_detail/night_ward/border.res"))
	m.set_shader_parameter("stone",preload("res://assets/cast_detail/night_ward/cabochon.res"))
	m.set_shader_parameter("bevel",preload("res://assets/cast_detail/night_ward/grout.res"))
	m.set_shader_parameter("normal_detail",preload("res://assets/library/residential_surfaces/Wood006_2K_Normal.jpg") if family==3 else CEMENT)
	palette[key]=m
	return m

func surfaces(map: Node3D):
	var tread=StandardMaterial3D.new()
	tread.albedo_texture=preload("res://assets/fieldwork/safety_orange.png")
	tread.uv1_triplanar=true
	tread.uv1_scale=Vector3.ONE*.92
	tread.emission_enabled=true
	tread.emission=Color("f3c874")
	tread.emission_energy_multiplier=.19
	for area in map.get_node("Areas").get_children():
		var region=str(area.name)
		if not AREAS.has(region): continue
		for role in ["Walls","Props"]:
			var group=area.get_node_or_null(role)
			if not group: continue
			for part in group.get_children():
				if not part is MeshInstance3D or not part.material_override is StandardMaterial3D: continue
				if region=="elevator" and part.position.y<.05 and part.get_aabb().size.is_equal_approx(Vector3(.075,.012,1.5)):
					part.position.y=.002
					part.material_override=tread
					continue
				var stock=part.material_override.albedo_texture
				if not stock or not stock.resource_path.begins_with("res://assets/library/haunted/surfaces/"): continue
				var base=stock.resource_path.get_file().get_basename()
				var bounds=part.global_transform*part.get_aabb()
				if role=="Walls":
					if not KIND.has(base): continue
					var height=.24 if base=="rust" else snappedf(bounds.end.y,.01)
					part.material_override=wall(region,stock,KIND[base],height)
				elif bounds.size.y<.001 and base=="ceiling":
					part.material_override=wall("corridor",stock,4,0.)
				elif bounds.size.y<.001 and absf(bounds.position.y)<.002 and GROUND.has(base):
					part.material_override=walking(stock,GROUND[base])
				elif bounds.position.y>2.65 and KIND.has(base) and base!="rust":
					part.material_override=wall(region,stock,KIND[base],snappedf(bounds.end.y,.01))

static func fit(map: Node3D,world):
	var gl=RenderingServer.get_current_rendering_method()=="gl_compatibility"
	# Sliders, old light housings, bins and worktops use these shared
	# resources, not the architectural surface shaders below.
	for key in FITTINGS:
		var enamel=world.mats.get(key) as StandardMaterial3D
		if not enamel: continue
		enamel.albedo_color=Color(FITTINGS[key])
		if key=="emit": enamel.emission=enamel.albedo_color
	var room=map.get_node("Atmosphere").environment
	room.ambient_light_color=Color("adb0bd")
	room.ambient_light_energy=.154 if gl else .143
	room.tonemap_exposure=1.135
	room.fog_light_color=Color("414756")
	room.fog_light_energy=.636
	room.fog_density=.015
	room.volumetric_fog_density=.013
	room.volumetric_fog_albedo=Color("aeb0b7")
	room.volumetric_fog_ambient_inject=.098
	var visited={}
	for entry in world.fixtures:
		var lamp=entry.light
		var zone=str(lamp.get_parent().get_parent().name)
		if not AREAS.has(zone): continue
		var colors=AREAS[zone]
		var index=int(visited.get(zone,0))
		visited[zone]=index+1
		var secondary=index%3==1 if zone=="corridor" else index%2==1
		entry.color=Color(colors[3 if secondary else 2])
		entry.base*=colors[4]*(1.05 if secondary else 1.)
		# Compatibility lights accumulate in sRGB before the output clips.
		# Protect the limewash beside the low side lamp (1.0 m standoff).
		if gl: entry.base*=.257 if zone=="elevator" and secondary else .563
		lamp.light_color=entry.color
		lamp.light_energy=entry.base
		lamp.light_volumetric_fog_energy=.397
		lamp.omni_attenuation=1.19
		lamp.omni_range=6.9 if zone=="corridor" else 8.2
		lamp.shadow_bias=.047
		lamp.shadow_normal_bias=.47
		if not gl: lamp.light_size=.128
	new().surfaces(map)
	preload("res://scripts/ward_ballast.gd").hang(map,world)
	preload("res://scripts/ward_press.gd").fit(world)
