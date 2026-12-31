extends Node3D
## The transfer is fired onto the original bolted field. The section belongs
## to this run; the short strokes match the physical bays below the plate.
const Paper=preload("res://assets/night_round/bypass_badge.png")
const Index=preload("res://assets/fonts/Oswald-Variable.ttf")
const Plate=preload("res://scripts/campaign/five_day_bp_face.gd")
const Die=preload("res://scripts/campaign/residential_mesh.gd")
const Cream=Color("fff0c9")
const Dark=Color("0e3030")
const PRINT_Z=.00595
const ROW=.034
var section: Label3D
var bypass: Label3D
var strokes: MeshInstance3D
var count=0

func fit(plaque: Node3D):
	name="BankStamp"
	plaque.add_child(self)
	# Meet the existing rack casting at a local Z of 5 mm. The two
	# mounting feet, fasteners and optical target stay on the same axis.
	position=Vector3(0,.075,PRINT_Z)
	var surface=plaque.get_node("Plate")
	var face=QuadMesh.new()
	face.size=Vector2(.235,.145)
	surface.mesh=face
	surface.position.z=.00537
	var glaze=StandardMaterial3D.new()
	glaze.albedo_texture=Paper
	glaze.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	glaze.roughness=.62
	glaze.metallic_specular=.23
	surface.material_override=glaze
	# The four old plain discs are now part of the bank's pressed trim.
	for bolt in plaque.find_children("PlateBolt*","MeshInstance3D",false,false): bolt.free()
	section=plaque.get_node("PlateLegend")
	for i in 2:
		var caption=Label3D.new()
		caption.name="SectionName" if i==0 else "BypassName"
		add_child(caption)
		caption.text="维护段" if i==0 else "模  块"
		caption.font=section.font
		caption.position=Vector3(-.064,ROW if i==0 else -ROW,0.)
		Plate.mark_style(caption,72,.000293)
		caption.modulate=Cream if i==0 else Dark
	section.reparent(self,false)
	section.font=Index
	section.text=""
	section.position=Vector3(.023,ROW+.002,0.)
	Plate.mark_style(section,128,.00038)
	section.modulate=Cream
	bypass=Label3D.new()
	add_child(bypass)
	bypass.name="ModuleStamp"
	bypass.font=Index
	bypass.position=Vector3(.023,-ROW+.002,0.)
	Plate.mark_style(bypass,128,.00038)
	bypass.modulate=Dark
	strokes=MeshInstance3D.new()
	strokes.name="MatchTray"
	strokes.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(strokes)

func stamp(code: String,slot: int):
	if section.text!=code: section.text=code
	if slot==count: return
	count=slot
	bypass.text="BP-"+str(slot)
	var die=Die.new()
	for i in slot:
		var offset=(i-(slot-1)*.5)*.008
		die.box(Vector3(.085+offset,-ROW,0.),Vector3(.005,.018,.00032),Dark,die.PAINT,Basis(Vector3.BACK,-.46))
	strokes.mesh=die.bake()
