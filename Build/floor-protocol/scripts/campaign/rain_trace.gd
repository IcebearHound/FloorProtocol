extends MeshInstance3D
## Water belongs to the struck surface, even when a co-op player moves it.
## Callers own the clock, so pause, save restoration and late join stay in step.
const PAPER=preload("res://shaders/rain_trace.gdshader")
const MARK=preload("res://assets/ui/registry/rain/palm.png")
var dry_at=9.

func _init():
	name="WetPalm"
	var square=QuadMesh.new()
	square.size=Vector2(.164,.319)
	mesh=square
	layers=1<<16
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	set_meta("optical_only",true)
	var wet=ShaderMaterial.new()
	wet.shader=PAPER
	wet.set_shader_parameter("palm",MARK)
	material_override=wet
	hide()

func press(surface: Node3D,frame: Transform3D,side: float,duration: float):
	if get_parent()!=surface:
		if get_parent(): reparent(surface,false)
		else: surface.add_child(self)
	global_transform=frame
	dry_at=duration
	material_override.set_shader_parameter("side",side)
	material_override.set_shader_parameter("dry_at",dry_at)
	advance(0.)

func advance(seconds: float):
	visible=seconds>=0. and seconds<dry_at
	if visible: material_override.set_shader_parameter("elapsed",seconds)
