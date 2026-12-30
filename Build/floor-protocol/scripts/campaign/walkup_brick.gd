extends RefCounted
## The three street-front models share intact glazing and frame geometry.
## Replace only solid rear masonry and the cards behind the actual glass.
const Stock=preload("res://scripts/campaign/walkup_shell.gd")
const SKIN=preload("res://shaders/walkup_brick.gdshader")
const SERIES={"Scenery_006":6,"Scenery_009":9,"Scenery_012":12}

static func clad(block: Node,original: StandardMaterial3D,proxy:=false) -> ShaderMaterial:
	var series=SERIES.get(str(block.name),0)
	if not series or not original.albedo_texture: return null
	var title=original.resource_name
	var rooms=title.begins_with("MI_FakeInterior_")
	var solid=title in ["MI_RedBrick","MI_RedBrick_Pale"] or (series==12 and title=="MI_Trim")
	if not (rooms or solid or proxy): return null
	var m=ShaderMaterial.new()
	m.shader=SKIN
	m.resource_name=title
	m.set_shader_parameter("family",series)
	m.set_shader_parameter("layer_kind",2 if proxy else (1 if rooms else 0))
	m.set_shader_parameter("sheet",Stock.BRICK)
	m.set_shader_parameter("brick",true)
	m.set_shader_parameter("undercoat",original.albedo_texture)
	m.set_shader_parameter("base_tint",original.albedo_color)
	m.set_shader_parameter("rough",original.roughness)
	m.set_shader_parameter("uv_scale",original.uv1_scale)
	m.set_shader_parameter("uv_offset",original.uv1_offset)
	if original.normal_texture:
		m.set_shader_parameter("bedding",original.normal_texture)
		m.set_shader_parameter("normal_depth",original.normal_scale if original.normal_enabled else 0.)
	return m
