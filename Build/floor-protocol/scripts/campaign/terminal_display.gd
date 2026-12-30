extends Node3D
## Display layer only. Labels and the key legend stay live; the artwork is
## shared by every glass and carries no names, switches, counts or timers.
const Glass=preload("res://shaders/terminal_glass.gdshader")
const Spectra=preload("res://assets/fieldwork/terminal_spectra.png")
const Fascia=preload("res://assets/fieldwork/terminal_fascia.png")
const Actions=preload("res://assets/fieldwork/terminal_actions.png")
const Readings=preload("res://assets/fieldwork/terminal_readings.png")
const FontFace=preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
const IndexFace=preload("res://assets/fonts/Oswald-Variable.ttf")
const PAPER=Color("edf7ff")
const MUTED=Color("b3ccdf")
const ICE=Color("63dafa")
const MINT=Color("68eac1")
const AMBER=Color("ffbb64")
const ALERT=Color("ff806e")

# Register to the artwork's optical centres, not an even grid. Keep a
# black gutter around each crop, including the depressed key's halo.
enum Plate { KEY, DOWN, LOCK, DONE, WAIT, BADGE, WARNING, SCAN }
const ROWS=[Vector2(171,264),Vector2(442,270),Vector2(711,250),Vector2(966,250),
	Vector2(169,264),Vector2(438,260),Vector2(700,250),Vector2(965,250)]
const COL_X=[198,545,887,1240]
const ROW_Y=[186,525,875]
static var weight: FontVariation
var face: ShaderMaterial
var status: Label3D
var detail: Label3D
var action: Label3D
var keycap: Label3D
var compact=false
var accent=Color.TRANSPARENT
var progress=-1.
var engaged=false
var plate=-1

func build_display(spec: Array,at: Vector3,extent: Vector2):
	if not weight:
		weight=FontVariation.new()
		weight.base_font=FontFace
		weight.variation_embolden=.52
	var screen=MeshInstance3D.new()
	screen.name="Glass"
	screen.position=at
	screen.mesh=QuadMesh.new()
	screen.mesh.size=extent
	face=ShaderMaterial.new()
	face.shader=Glass
	var cell=int(spec[2])
	var center=Vector2(COL_X[cell%4],ROW_Y[floori(cell/4.)])
	face.set_shader_parameter("spectra",Spectra)
	face.set_shader_parameter("icon_center",center/Vector2(1448,1086))
	face.set_shader_parameter("fascia",Fascia)
	face.set_shader_parameter("compact",compact)
	screen.material_override=face
	screen.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(screen)
	if compact:
		line(screen,.167,.305,.041,HORIZONTAL_ALIGNMENT_LEFT,weight,spec[0])
		detail=line(screen,.167,.618,.033,HORIZONTAL_ALIGNMENT_LEFT)
		status=line(screen,.482,.455,.046,HORIZONTAL_ALIGNMENT_CENTER,weight)
		keycap=line(screen,.647,.454,.036,HORIZONTAL_ALIGNMENT_CENTER,IndexFace)
		action=line(screen,.806,.454,.035,HORIZONTAL_ALIGNMENT_CENTER,weight)
	else:
		line(screen,.111,.097,.055,HORIZONTAL_ALIGNMENT_LEFT,weight,spec[0])
		line(screen,.946,.097,.037,HORIZONTAL_ALIGNMENT_RIGHT,IndexFace,spec[1]).modulate=MUTED
		status=line(screen,.455,.346,.076,HORIZONTAL_ALIGNMENT_LEFT,weight)
		detail=line(screen,.459,.511,.043,HORIZONTAL_ALIGNMENT_LEFT)
		keycap=line(screen,.136,.82,.059,HORIZONTAL_ALIGNMENT_CENTER,IndexFace)
		action=line(screen,.529,.823,.054,HORIZONTAL_ALIGNMENT_CENTER,weight)
	detail.modulate=MUTED
	keycap.modulate=Color("081626")
	present("待机","07 号设施","等待接入",ICE,Plate.WAIT)

func line(screen: MeshInstance3D,u: float,v: float,height: float,align: int,font: Font=FontFace,words:="") -> Label3D:
	var label=Label3D.new()
	label.font=font
	label.font_size=64
	label.pixel_size=height/64.
	label.horizontal_alignment=align
	label.outline_size=0
	label.double_sided=false
	label.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	label.visibility_range_end=16.
	label.position=Vector3((u-.5)*screen.mesh.size.x,(.5-v)*screen.mesh.size.y,.0015)
	label.modulate=PAPER
	label.text=words
	screen.add_child(label)
	return label

# Fit the actual glyph advances, including proportional Latin player names.
# Only reshape when the text changes, never on each hold-progress update.
func fit(label: Label3D,words: String,height: float,span: float):
	if label.text==words: return
	var pixels=label.font.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,label.font_size).x
	label.pixel_size=minf(height/label.font_size,span/maxf(pixels,1.))
	label.text=words

func set_binding(token: String):
	fit(keycap,token,.036 if compact else .059,.037 if compact else .065)

func present(main: String,sub: String,hint: String,tint: Color,kind: Plate,value:=0.,busy:=false):
	if compact:
		fit(status,main,.046,.167)
		fit(detail,sub,.033,.182)
		fit(action,hint,.035,.208)
	else:
		fit(status,main,.076,.332)
		fit(detail,sub,.043,.329)
		fit(action,hint,.054,.403)
	var next=Plate.DOWN if kind==Plate.KEY and busy else kind
	if next!=plate:
		plate=next
		keycap.visible=plate in [Plate.KEY,Plate.DOWN]
		var art=Actions if plate<=Plate.DONE else Readings
		face.set_shader_parameter("strip_map",art)
		face.set_shader_parameter("strip_row",ROWS[plate]/1122.)
	if tint!=accent:
		accent=tint
		status.modulate=tint
		face.set_shader_parameter("signal_color",tint)
	var amount=clampf(value,0.,1.)
	if amount!=progress:
		progress=amount
		face.set_shader_parameter("fill",amount)
	if busy!=engaged:
		engaged=busy
		face.set_shader_parameter("engaging",busy)
