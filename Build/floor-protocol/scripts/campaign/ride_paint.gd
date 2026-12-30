extends RefCounted
## Paint is per registration, never per mesh, model or player. The compact
## request contains the previous finish as a compare-and-swap token.
const Cars=preload("res://scripts/campaign/road_models.gd")
const FINISHES=["pearl","metallic","matte","satin","flip","carbon"]
const NAMES=["珠光","金属","哑光","缎面","变色","碳纤维"]
const BARE=Vector4(0.,0.,0.,-1.)
static var substrates={}

static func valid(value) -> bool:
	if not value is Dictionary or value.size()>4: return false
	for key in value:
		if key not in ["body","finish","rim","rim_finish"]: return false
		if not value[key] is String: return false
	for pair in [["body","finish"],["rim","rim_finish"]]:
		if value.has(pair[0])!=value.has(pair[1]): return false
		if not value.has(pair[0]): continue
		var code=value[pair[0]]
		if code.length()!=6 or code.to_lower()!=code or not code.is_valid_hex_number(false) or code.begins_with("-") or code.begins_with("+"): return false
		if value[pair[1]] not in FINISHES: return false
	return true

static func encode(paint: Dictionary) -> String:
	return "%s.%s.%s.%s"%[paint.get("body",""),paint.get("finish",""),paint.get("rim",""),paint.get("rim_finish","")]

static func decode(code: String):
	var fields=code.split(".")
	if fields.size()!=4: return null
	var value={}
	if fields[0]!="" or fields[1]!="": value.merge({"body":fields[0],"finish":fields[1]})
	if fields[2]!="" or fields[3]!="": value.merge({"rim":fields[2],"rim_finish":fields[3]})
	return value if valid(value) else null

static func pigment(paint: Dictionary,rim: bool) -> Vector4:
	var key="rim" if rim else "body"
	if not paint.has(key): return BARE
	var color=Color(paint[key])
	return Vector4(color.r,color.g,color.b,FINISHES.find(paint.rim_finish if rim else paint.finish))

static func apply(model: String,car: Node3D,paint: Dictionary) -> void:
	if car==null or not valid(paint): return
	var shell=pigment(paint,false)
	var rim=pigment(paint,true)
	if model=="elva" and shell.w<0.: shell=Vector4(1.,.509804,.078431,0.)
	for piece in car.find_children("*","MeshInstance3D",true,false):
		if Cars.MODELS.has(model):
			if not piece.mesh or piece.mesh.get_surface_count()<1 or not piece.get_active_material(0) is ShaderMaterial: continue
			piece.set_instance_shader_parameter("body_coat",shell)
			piece.set_instance_shader_parameter("rim_coat",rim)
		elif model in ["board","motorcycle"]:
			var wheel=piece.name in ["Left","Right","Front","Rear"]
			if not wheel and piece.name not in ["Deck","Heritage","Bars"]: continue
			var coat=rim if wheel else shell
			for i in piece.mesh.get_surface_count():
				var stock=piece.mesh.surface_get_material(i)
				if coat.w<0.:
					piece.set_surface_override_material(i,null)
					continue
				var spec=Vector2(stock.metallic,stock.roughness)
				if not substrates.has(spec):
					var layer=ShaderMaterial.new()
					layer.shader=load("res://shaders/two_wheel_paint.gdshader")
					layer.set_shader_parameter("substrate",spec)
					substrates[spec]=layer
				piece.set_surface_override_material(i,substrates[spec])
			if coat.w>=0.:
				piece.set_instance_shader_parameter("tint",coat)
				piece.set_instance_shader_parameter("wheel",float(wheel))
