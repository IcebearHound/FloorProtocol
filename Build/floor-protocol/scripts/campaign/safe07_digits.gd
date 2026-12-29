extends MeshInstance3D
## A real changing number, struck from the same dies on every copy. One
## small mesh for the line, not a font or a separate object for each digit.
const STOCK=preload("res://assets/safe07/printing/dies.png")
const INK=preload("res://shaders/safe07_ink.gdshader")
const TYPE="0123456789S-/:床×"
const COLUMN=[173.,478.,778.,1085.]
const ROW=[185.,498.,804.,1102.]
const CORNERS=[Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.ZERO,Vector2.ONE,Vector2.DOWN]
var height: float
var limit: float
var text: String="":
	set(value):
		if text==value: return
		text=value
		impress()
var modulate: Color=Color.WHITE:
	set(value):
		if value==modulate: return
		modulate=value
		(material_override as ShaderMaterial).set_shader_parameter("ink",value)

static func put(host: Node3D,at: Vector3,value: String,cap: float,color: Color,max_width: float=0.):
	var line=new()
	line.material_override=material(color)
	line.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	line.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	line.position=at
	line.height=cap
	line.limit=max_width
	line.modulate=color
	line.text=value
	host.add_child(line)
	return line

static func material(color: Color) -> ShaderMaterial:
	var dye=ShaderMaterial.new()
	dye.shader=INK
	dye.set_shader_parameter("dies",STOCK)
	dye.set_shader_parameter("ink",color)
	return dye

# The narrow 1, colon and full-width bed mark need their own advances.
static func advance(letter: String) -> float:
	match letter:
		"床": return 1.1
		"1": return .684
		":": return .433
	return .89

func impress():
	var run=text.replace(" ","").replace("─","-")
	if run.is_empty():
		mesh=null
		return
	var art=SurfaceTool.new()
	art.begin(Mesh.PRIMITIVE_TRIANGLES)
	typeset(art,run,height,limit)
	mesh=art.commit()

static func typeset(art: SurfaceTool,run: String,letter_height: float,max_width: float,bend:=Callable()):
	var width=0.
	for letter in run: width+=advance(letter)
	var cap=letter_height if max_width<=0. else minf(letter_height,max_width/width)
	var x=-width*.5
	for letter in run:
		var i=TYPE.find(letter)
		assert(i>=0,"Unknown numeral on a SAFE-07 counterfoil: "+letter)
		var center=Vector2(COLUMN[i%4],ROW[i>>2])
		var stride=advance(letter)
		var extent=Vector2(stride*242.,273.)
		for corner in CORNERS:
			var local=corner-Vector2(.5,.5)
			art.set_uv((center+local*extent)/STOCK.get_size())
			var point=Vector3(x+corner.x*stride,-local.y*1.12,0.)*cap
			art.add_vertex(bend.call(point) if bend.is_valid() else point)
		x+=stride
