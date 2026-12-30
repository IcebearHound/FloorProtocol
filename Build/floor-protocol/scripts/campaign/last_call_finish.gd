extends RefCounted
## Two private surface overrides on the man at the till. Keep the fitted
## atlas, speech, shadow pass and skinned triangles; no second arm or face.
const CALL_EXPRESSION=preload("res://shaders/last_call_expression.gdshaderinc")
const CALL_SLEEVE=preload("res://shaders/last_call_sleeve.gdshaderinc")
var model: MeshInstance3D
var portrait: ShaderMaterial
var shirt: ShaderMaterial
var previous={}

# Specialise the two existing stages at scene assembly, never on pickup.
# Both cast shaders have a vertex entry and finish with the fragment stage.
func fitted(slot: int,detail: ShaderInclude,vertex: String,fragment: String="") -> ShaderMaterial:
	var original=model.get_active_material(slot) as ShaderMaterial
	var source=original.shader.code
	var entry="void vertex()"
	var start=source.find(entry)
	var opening=source.find("{",start)
	var pixel=source.find("void fragment()",opening)
	var ending=source.rfind("}")
	assert(start>=0 and opening>start and pixel>opening and ending>pixel)
	var shader=Shader.new()
	if fragment!="": source=source.insert(ending,fragment+"\n")
	source=source.insert(opening+1,"\n"+vertex+"\n")
	shader.code=source.insert(start,detail.code+"\n")
	var material=original.duplicate() as ShaderMaterial
	material.shader=shader
	previous[slot]=model.get_surface_override_material(slot)
	model.set_surface_override_material(slot,material)
	return material

func fit(body: MeshInstance3D):
	model=body
	var skin=body.mesh.surface_find_by_name("portrait")
	var cloth=body.mesh.surface_find_by_name("garment")
	portrait=fitted(skin,CALL_EXPRESSION,"VERTEX += mm * call_startle(UV2, CUSTOM0, COLOR.b);")
	shirt=fitted(cloth,CALL_SLEEVE,
		"call_cut(VERTEX, NORMAL, MODEL_MATRIX, UV2, COLOR);\ncall_point = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;",
		"call_finish(ALBEDO, NORMAL, ROUGHNESS, SPECULAR, VERTEX, UV, UV2, COLOR, call_point);")
	shirt.set_shader_parameter(&"call_plate",portrait.get_shader_parameter(&"plate"))
	shirt.set_shader_parameter(&"call_cheek",portrait.get_shader_parameter(&"cheek"))

func hold(pose: Transform3D,shoulder: Vector3,elbow: Vector3,wrist: Vector3,grip: float,fold: float,brace: float,ask: float):
	portrait.set_shader_parameter(&"call_tension",Vector2(brace+.72*ask,.48*brace+ask))
	shirt.set_shader_parameter(&"call_elbow",Vector4(elbow.x,elbow.y,elbow.z,grip))
	shirt.set_shader_parameter(&"call_fold",fold)
	shirt.set_shader_parameter(&"call_upper",(shoulder-elbow).normalized())
	shirt.set_shader_parameter(&"call_lower",(wrist-elbow).normalized())
	shirt.set_shader_parameter(&"call_receiver",pose.affine_inverse())

func reset():
	portrait.set_shader_parameter(&"call_tension",Vector2.ZERO)
	shirt.set_shader_parameter(&"call_elbow",Vector4.ZERO)
	shirt.set_shader_parameter(&"call_fold",0.)

func detach():
	if not is_instance_valid(model): return
	for slot in previous:
		if model.get_surface_override_material(slot) in [shirt,portrait]:
			model.set_surface_override_material(slot,previous[slot])
