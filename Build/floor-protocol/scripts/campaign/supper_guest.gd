extends Node3D
## The chair is real. Its occupant only exists on the wall for the local
## diner and never becomes a reward, a target or another visible player.
const SEAT=Vector3(.025,-.914,-1.415)
var chair: Node3D
var shadow: MeshInstance3D
var pigment: ShaderMaterial
var light: SpotLight3D

func install():
	name="UnclaimedSeat"
	chair=preload("res://scripts/asset_library.gd").new().instantiate("office/conference_chair_black")
	add_child(chair)
	chair.position=SEAT; chair.rotation.y=PI
	chair.scale*=.93
	# Keep the shared, walkable boundary fixed while the seat shifts.
	var body=StaticBody3D.new()
	add_child(body)
	body.position=SEAT+Vector3(0,.4,-.075)
	body.collision_mask=0
	var bounds=CollisionShape3D.new(); var box=BoxShape3D.new()
	box.size=Vector3(.517,.8,.427); bounds.shape=box
	body.add_child(bounds)
	light=SpotLight3D.new()
	add_child(light)
	light.position=Vector3(-.135,.78,-1.19)
	light.light_color=Color("ffdfae")
	light.spot_angle=39.; light.spot_range=2.78; light.light_energy=1.56
	light.rotation.x=-.17
	shadow=MeshInstance3D.new()
	add_child(shadow)
	shadow.position=Vector3(.024,.49,-2.733)
	var sheet=QuadMesh.new()
	sheet.size=Vector2(2.5,2.25)
	shadow.mesh=sheet
	pigment=ShaderMaterial.new()
	pigment.shader=preload("res://shaders/seat_thirteen.gdshader")
	shadow.material_override=pigment
	shadow.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shadow.hide()

func pose(t: float,strokes: Array,delay: float,withdraw: float):
	var fade=1.-smoothstep(.0,.86,withdraw)
	var weight=smoothstep(strokes[0],strokes[0]+delay,t)*fade
	var turn=smoothstep(strokes.back()+delay-.05,1.,t)
	chair.position=SEAT+Vector3.BACK*(.066*weight+.133*turn*fade)
	chair.rotation.y=PI-.158*turn*fade
	shadow.visible=weight>.001
	if not shadow.visible: return
	var lift=0.
	for stroke in strokes:
		var age=t-(stroke+delay)
		lift+=smoothstep(-.112,.004,age)*(1.-smoothstep(.034,.155,age))
	pigment.set_shader_parameter("density",weight*.73)
	pigment.set_shader_parameter("turn",turn)
	pigment.set_shader_parameter("lift",lift)
