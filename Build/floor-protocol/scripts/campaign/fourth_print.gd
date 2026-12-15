extends MeshInstance3D
## The three visitors leave damp prints on this side of a newly closed
## shutter. Only the handset records the heat of the inverted fourth one.
const SKIN=preload("res://scripts/campaign/fourth_print.gdshader")
const PALM=preload("res://assets/ui/registry/rain/palm.png")
# Centre relative to the slats, signed width (mirror), roll.
const MARKS=[
	Vector4(-.48,-.145,.251,.16),
	Vector4(-.232,-.411,-.212,-.19),
	Vector4(.427,-.346,.248,-.17),
	Vector4(.168,-.104,-.226,PI+.11)
]
var infrared: ShaderMaterial

func place(screen,index: int):
	var mark=MARKS[index]
	name="Palm"+str(index+1)
	var paper=QuadMesh.new()
	paper.size=Vector2(1.,1.5)*absf(mark.z)
	mesh=paper
	position=Vector3(mark.x,mark.y,.038)
	rotation.z=mark.w
	cast_shadow=SHADOW_CASTING_SETTING_OFF
	var ink=ShaderMaterial.new()
	ink.shader=SKIN
	ink.set_shader_parameter("palm",PALM)
	ink.set_shader_parameter("mirror",mark.z<0.)
	ink.set_shader_parameter("inverted",index==3)
	ink.set_shader_parameter("centre_y",screen.global_position.y)
	ink.set_shader_parameter("pitch",screen.step)
	material_override=ink
	infrared=ink.duplicate()
	infrared.set_shader_parameter("thermal",true)
	screen.add_child(self)
