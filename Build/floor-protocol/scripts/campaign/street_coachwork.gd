extends RefCounted
## Scene-only Diligence. +Z is the nose on the old street sheet; keep the
## authored collision bodies, hands, service points and wheel clearances.
## Optional game-only coachwork must never be baked into a public prefab.
const Print=preload("res://scripts/campaign/forecourt_print.gd")
const Street=preload("res://scripts/campaign/street_visibility.gd")
const Cars=preload("res://scripts/campaign/road_models.gd")
const Paint=preload("res://scripts/campaign/ride_paint.gd")
const TAXI="bwcdiligence"
const SIZE=Vector3(.943,.858,.925)
const OFFSET=Vector3(0,0,.106*SIZE.z)
const NOSE=Vector3(0,.425*SIZE.y,.106*SIZE.z+2.195*SIZE.z)
const BOOT=Vector3(0,.615*SIZE.y,.106*SIZE.z-2.359*SIZE.z)
const HUB=Vector3(.733*SIZE.x,.314*SIZE.y,(1.318+.106)*SIZE.z)
const WHEELS=["RR","FR","RL","FL"]
var scene: PackedScene
var model: String
var fit=SIZE
var origin=OFFSET

func _init(key:=TAXI):
	model=key
	var path=Cars.path_for(model)
	if path.is_empty(): return
	scene=load(path)
	if model!=TAXI:
		# The whole painted sheet (including mirrors) must fit the
		# existing walk, rather than reserving another navigation strip.
		var size=Cars.size_for(model)
		fit=Vector3(minf(1.75/size.x,1.61/Cars.MODELS[model].hull.x),1.22/size.y,4.24/size.z)
		origin=Vector3.BACK*Cars.MODELS[model].hull.y*fit.z

# Track and axle offsets after flipping the factory's -Z nose. The
# centred chassis is not centred on its wheelbase.
func footprint() -> Vector3:
	var axles: Vector4=Cars.MODELS[model].axles
	return Vector3(axles.x*fit.x,origin.z-axles.w*fit.z,origin.z-axles.z*fit.z)

func mount(parent: Node3D,colour: Color,layer:=1,puncture:=false,ghost:=false) -> Node3D:
	if not scene: return null
	var body=scene.instantiate() as Node3D
	body.name="Saloon"
	body.transform=Transform3D(Basis(Vector3.UP,PI).scaled(fit),origin)
	if ghost: body.set_meta(&"optical_only",true)
	body.set_meta(&"stock",model)
	Paint.apply(model,body,{"body":colour.to_html(false),"finish":"metallic"})
	for piece in body.find_children("*","MeshInstance3D",true,false):
		piece.layers=layer
		# The city budget must not reset a vehicle's per-camera HLOD.
		piece.set_meta(Street.MANAGED,true)
		# Thermal capture mirrors the actual opaque body and wheels. Its
		# proxies have no visibility_parent, so never mirror the HLOD too.
		if piece.name==&"Distant": piece.set_meta(&"optical_only",true)
		if puncture:
			piece.visibility_parent=NodePath("")
			piece.visibility_range_end=88.
			piece.visibility_range_end_margin=2.
		if ghost:
			piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			piece.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
		if piece.name==&"Glass":
			if ghost:
				# The lake reads opaque geometry only. Do not draw clear
				# factory glass on top of its displaced reflection.
				var pane=StandardMaterial3D.new()
				pane.albedo_color=Color("1c3341")
				pane.metallic=.44; pane.roughness=.18
				pane.cull_mode=BaseMaterial3D.CULL_DISABLED
				piece.material_override=pane
			continue
	if puncture:
		body.get_node("FL").free()
		body.get_node("Distant").free()
	parent.add_child(body)
	return body

static func lamps(body: Node3D,light: Vector2):
	body.get_node("Hull/Shell").set_instance_shader_parameter("lamps",light)
	var distant=body.get_node_or_null("Distant")
	if distant: distant.set_instance_shader_parameter("lamps",light)

static func registration(frame: Node3D,number: String,modern: bool,layer:=1):
	if modern and frame.get_node("Saloon").get_meta(&"stock")!=TAXI:
		Print.registration(frame,number,Vector3(0,.412,2.125),Vector3(0,.49,-2.125),layer)
		return
	var old=Vector3(0,.286,2.166)
	Print.registration(frame,number,NOSE if modern else old,BOOT if modern else old*Vector3(1.,1.,-1.),layer)

static func meter(parent: Node3D,modern: bool,inverted: bool):
	for end in [-1,1]:
		var yaw=PI if end<0 else 0.
		Print.mount(parent,Vector3(0,1.35,-.14+.138*end),Vector2(.496,.165),Print.BAYS,Print.TAXI,yaw,.78)
		if inverted:
			var at=(NOSE if end==1 else BOOT) if modern else Vector3(0,.286,2.167*end)
			var plate=Print.mount(parent,at,Vector2(.423,.162),Print.BAYS,Print.DECOY,yaw,.43)
			plate.rotate_object_local(Vector3.BACK,PI)
