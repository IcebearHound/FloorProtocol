extends RefCounted
## One original paper survives hospital demonstration, storage, bedside record
## and the train handoff. Presentation never spends or changes medical state.
const SIZE=Vector2(.26,.19)
const STEPS=["1  洁净 / 污染分开","2  拆开密封敷料","3  记下受伤时间"]
const DIAGRAM="""<svg xmlns="http://www.w3.org/2000/svg" width="900" height="600" viewBox="0 0 900 600">
<rect width="900" height="600" fill="#e4decd"/>
<path d="M16 8H884V592H16Z" stroke="#788b81" stroke-width="3" fill="none"/>
<path d="M56 20V76M28 48H84" stroke="#983a29" stroke-width="21"/>
<path d="M750 29H869M750 51H834M750 71H809" stroke="#536960" stroke-width="9"/>
<path d="M20 420H880V581H20Z" fill="#c5d3c6"/><path d="M45 500H855" stroke="#96a69f" stroke-width="2"/><g stroke="#263c43" stroke-width="10" fill="none" stroke-linecap="round" stroke-linejoin="round">
<path d="M20 90H880M300 100V390M600 100V390M20 410H880"/>
<path d="M40 275H265M55 275V330M250 275V330"/><path d="M45 165H145V255H45Z" fill="#d8ede5"/><path d="M175 175L240 160L260 220L195 240Z" fill="#dec6be"/>
<path d="M68 203L90 226L127 183" stroke="#397565"/><path d="M188 185L240 223M235 179L194 229" stroke="#aa4b39"/>
<path d="M335 185H420V300H335Z" fill="#d8ede5"/><path d="M342 197H413M342 285H413"/><path d="M427 250H477M462 235L478 250L462 265"/>
<path d="M492 190L550 165L575 195L520 220Z" fill="#f8f4e8"/><path d="M497 236H565V300H497Z" fill="#fffdf8"/><path d="M513 249H550M513 265H550M513 281H550" stroke-width="5"/>
<circle cx="675" cy="210" r="48"/><path d="M675 177V210L696 226"/><path d="M742 165H862V310H742Z" fill="#fffdf8"/><path d="M755 205H844M755 240H823M755 275H844" stroke-width="5"/><path d="M803 293L846 245L858 257L815 305L800 309Z" fill="#d8ede5"/>
</g></svg>"""
var paper: Node3D
var face: MeshInstance3D
var texture: ImageTexture
var labels=[]
var record_label: Label3D
var owner="clinic"
var content_key=""
var record={}
var demo_written=false
static var diagram_texture: ImageTexture
static func prepare_diagram() -> ImageTexture:
	if diagram_texture==null:
		var image=Image.new(); var error=image.load_svg_from_string(DIAGRAM)
		if error!=OK: push_error("Cannot prepare original medical diagram"); return null
		diagram_texture=ImageTexture.create_from_image(image)
	return diagram_texture
func setup(parent: Node3D):
	paper=Node3D.new(); paper.name="HospitalIllustratedMedicalCard"; parent.add_child(paper); paper.set_meta("asset_source","office/paper_single_sheet")
	var library=preload("res://scripts/asset_library.gd").new(); var source=library.instantiate("office/paper_single_sheet"); paper.add_child(source)
	# The imported sheet has an angled root. Fit its original geometry to an
	# actual thin paper footprint; every following holder uses this origin.
	var b=library.bounds(source); var fit=Node3D.new(); paper.add_child(fit); source.reparent(fit,false)
	fit.scale=Vector3(SIZE.x/maxf(.001,b.size.x),.001/maxf(.001,b.size.y),SIZE.y/maxf(.001,b.size.z)); source.position-=b.get_center()
	texture=prepare_diagram()
	face=MeshInstance3D.new(); face.name="PrintedEmergencyDiagrams"; paper.add_child(face); var plane=PlaneMesh.new(); plane.size=SIZE; face.mesh=plane; face.position.y=.0012
	var mat=StandardMaterial3D.new(); mat.albedo_texture=texture; mat.roughness=1; mat.cull_mode=BaseMaterial3D.CULL_DISABLED; face.material_override=mat
	labels.append(print_line("医院图示卡 · 留给接诊人员",Vector3(0,.002,-.080),.00043))
	for i in 3: labels.append(print_line(STEPS[i],Vector3((i-1)*SIZE.x/3.0,.002,.025),.00015))
	record_label=print_line("受伤：____ : ____\n部位：________  已用：________",Vector3(0,.002,.064),.000345)
	content_key="blank"
func print_line(text: String,at: Vector3,pixel: float) -> Label3D:
	var label=Label3D.new(); paper.add_child(label); label.text=text; label.font=load("res://assets/fonts/NotoSansCJKsc-Regular.otf"); label.font_size=28; label.pixel_size=pixel; label.outline_size=0; label.modulate=Color("263c43"); label.no_depth_test=false; label.billboard=BaseMaterial3D.BILLBOARD_DISABLED; label.position=at; label.rotation.x=-PI/2
	return label
func place(custody: String,parent: Node3D,at: Vector3,visible: bool=true):
	if not is_instance_valid(paper) or not is_instance_valid(parent): return
	owner=custody
	if paper.get_parent()!=parent: paper.reparent(parent,false)
	paper.transform=Transform3D(Basis.IDENTITY,at); paper.visible=visible
func demo_record(written: bool):
	if not record.is_empty(): return
	demo_written=written
	var key="demo" if written else "blank"
	if key==content_key: return
	content_key=key; record_label.text="示范受伤：10 : 00\n部位：前臂  已用：未使用" if written else "受伤：____ : ____\n部位：________  已用：________"
func update_record(value: Dictionary):
	if value.is_empty(): return
	var key=JSON.stringify(value)
	if key==content_key: return
	record=value.duplicate(true); content_key=key
	record_label.text="受伤：%02d : %02d · %s\n已用：%s"%[int(value.get("time",0))/60,int(value.get("time",0))%60,str(value.get("part","")),"、".join(value.get("used",[]))]
func render_readonly(parent: Control):
	var image=TextureRect.new(); image.name="MedicalCardDiagrams"; parent.add_child(image); image.texture=texture; image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE; image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED; image.custom_minimum_size=Vector2(0,250)
	var text=Label.new(); parent.add_child(text); text.text="  ·  ".join(STEPS)+"\n"+record_label.text; text.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
func restore():
	paper=null; face=null; texture=null; labels=[]; record_label=null; owner="clinic"; content_key=""; record={}; demo_written=false
