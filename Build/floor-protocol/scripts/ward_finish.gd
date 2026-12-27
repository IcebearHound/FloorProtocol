extends RefCounted
## Refinish only the architectural skins of the bound Floor07. The actors,
## the puzzle, cabinets, plot lights and their shared materials are untouched.
const Wash=preload("res://shaders/ward_wash.gdshader")
const Terrazzo=preload("res://shaders/ward_floor.gdshader")
const WICK=preload("res://assets/cast_detail/night_ward/wick.res")
const CEMENT=preload("res://assets/library/residential_surfaces/Concrete033_2K_Normal.jpg")
const METAL=preload("res://assets/fieldwork/old_zinc.png")
const AREAS={
	# glaze, whitewash, primary and second lamp, exposure
	"elevator":["537675","ddd5bc","ffdda2","adede9",1.82],
	"reception":["466d60","d9cda2","ffd5a3","bfd9c9",2.09],
	"security":["527574","ccc9ac","cef6de","fabf82",2.84],
	"lounge":["826050","e2cca4","ffb873","a1cfc4",2.65],
	"supply":["667060","c9b794","ffd9a0","b4cfc5",2.67],
	"hub":["51625f","bfbba7","d8f0e8","ffbc77",3.18],
	"archive":["5e756b","d0c4a3","edcd9a","9fcacf",2.86],
	"holding":["6a6759","b6ac92","fa8967","abdeeb",2.92],
	"power":["636458","c0b99d","fad69d","91cde1",2.74],
	"medical":["447575","d0d8c8","cde9f8","a6dce0",2.54],
	"office":["705d4f","d2c5a4","bbe7de","e7a55d",2.53],
	"ward":["456872","c4c6b1","aed0eb","a5dbcc",3.23],
	"dense":["635858","bfb5a4","ffba78","84b9c1",3.],
	"pump":["475e5b","a9ae9e","a3e6ef","ffd191",3.32],
	"corridor":["48716b","c7c3a3","bddfdd","eab075",3.47],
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
	m.set_shader_parameter("pigment",Color("453b32") if finish==5 else Color(colors[0]))
	m.set_shader_parameter("lime",Color("ada895") if finish==4 else Color(colors[1]))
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
	var room=map.get_node("Atmosphere").environment
	room.ambient_light_color=Color("91a2aa")
	room.ambient_light_energy=.154 if gl else .143
	room.tonemap_exposure=1.135
	room.fog_light_color=Color("314956")
	room.fog_light_energy=.636
	room.fog_density=.015
	room.volumetric_fog_density=.017
	room.volumetric_fog_albedo=Color("a6b1b5")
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
