extends ShaderMaterial
## On the first two days the print agrees with the bedside calendar.
## Thereafter the two approaches show different distances to the man.
const HANGING=preload("res://assets/last_landing/line_shirt.png")
const EMPTY=preload("res://assets/last_landing/line_bare.png")
const AT_DOOR=preload("res://assets/last_landing/line_door.png")
const CLOSE=preload("res://assets/last_landing/line_close.png")
const Frame=preload("res://scripts/campaign/landing_frame.gd")

func mount(room: Node3D,mask: int) -> MeshInstance3D:
	shader=preload("res://shaders/clothesline.gdshader")
	expose(1,false)
	return Frame.hang(room,mask,self)

func expose(day: int,answered: bool):
	var distant=EMPTY if answered or day==2 else HANGING if day==1 else AT_DOOR
	set_shader_parameter(&"left_print",distant)
	set_shader_parameter(&"right_print",CLOSE if distant==AT_DOOR else distant)
	set_shader_parameter(&"split",distant==AT_DOOR)
