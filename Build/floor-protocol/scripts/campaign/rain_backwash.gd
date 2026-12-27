extends MeshInstance3D
const Ground=preload("res://scripts/campaign/rain_ground.gd")
const ECHO=preload("res://assets/fieldwork/rain_echo.res")
const DUST=preload("res://assets/fieldwork/carriage_condensation.png")
var slick: ShaderMaterial
var grade=PackedFloat32Array()
var at=Vector3.INF
var yaw=0.
var depth=0.

func _init():
	name="UnclaimedShadow"
	set_meta("optical_only",true)
	layers=1<<16
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	# A volume, not a floating strip: wet ink belongs to the visible
	# paving stone, even when the runner is walking inside a gutter.
	var road=BoxMesh.new()
	road.size=Vector3(4.25,1.68,8.)
	mesh=road
	grade.resize(9)
	slick=ShaderMaterial.new()
	slick.shader=preload("res://shaders/rain_backwash.gdshader")
	slick.set_shader_parameter("silhouettes",ECHO)
	slick.set_shader_parameter("fogged",DUST)
	material_override=slick
	hide()

func settle(c,origin: Vector3,along: Vector3):
	var turn=atan2(-along.x,-along.z)
	if at.distance_squared_to(origin)<.032 and absf(angle_difference(turn,yaw))<.03: return
	at=origin; yaw=turn
	var floor_y=origin.y
	depth=0.
	for i in 9:
		var point=origin+along*i
		point.y=floor_y
		var ground=Ground.floor_at(c,point,.34,.37)
		if not ground.is_finite() or absf(ground.y-origin.y)>.62: break
		# Match the walker's step allowance. A street kerb shouldn't
		# swallow the warning; a wall or a parked car still stops it.
		if i>0 and (absf(floor_y-ground.y)>.32 or not c.game.clear_line(point+Vector3.UP*.39-along,ground+Vector3.UP*.39)): break
		grade[i]=ground.y-origin.y
		floor_y=ground.y
		depth=i
	global_transform=Transform3D(Basis(Vector3.UP,yaw),origin+along*4.)
	slick.set_shader_parameter("grade",grade)
	slick.set_shader_parameter("limit",depth)

func project(c,origin: Vector3,along: Vector3,white: bool,age: float,length_m: float,force: float,wet: float,wave: float):
	if wet<.005 or along.length_squared()<.001:
		hide(); return
	settle(c,origin,Ground.flat(along).normalized())
	visible=depth>1.
	if not visible: return
	slick.set_shader_parameter("white",white)
	slick.set_shader_parameter("age",age)
	slick.set_shader_parameter("pressure",force)
	slick.set_shader_parameter("reach",length_m)
	slick.set_shader_parameter("ink",wet)
	slick.set_shader_parameter("bell",wave)
