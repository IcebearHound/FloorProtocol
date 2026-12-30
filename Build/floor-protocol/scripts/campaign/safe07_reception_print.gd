extends RefCounted
## Trim boxes in the unmodified sheets. The live room and its camera
## negative print the same physical slips, not two versions of the story.
const Press=preload("res://scripts/campaign/safe07_print.gd")
const BONE=preload("res://assets/second_name/rosette.png")
const CARBON=preload("res://assets/second_name/overprint.png")
const COBALT=Color("184892")
const VERMILION=Color("b33525")
const PLATES="reception/plates"
const TOKENS="reception/tokens"
const FORMS="reception/forms"
const STOCK="reception/stock"
const WEST=Rect2i(6,7,756,197)
const EAST=Rect2i(774,7,756,197)
const QUIET=Rect2i(33,232,700,151)
const LATCH=Rect2i(805,240,709,139)
const DELIVERY=Rect2i(37,440,691,128)
const READER=Rect2i(800,443,717,125)
const CALL=Rect2i(6,608,756,178)
const CHANNEL=Rect2i(774,608,756,178)
const AWAY=[Rect2i(6,798,756,216),Rect2i(774,798,756,216)]

const BADGE=Rect2i(77,1016,164,177)
const NUMBER=Rect2i(84,1060,150,133)
const BEDS=Rect2i(6,517,304,225)
const MEAL=Rect2i(322,517,301,225)
const TAP=Rect2i(691,550,180,164)
const REPLY=Rect2i(1019,550,164,164)
const SCRUB=Rect2i(337,1019,272,139)
const DINING=Rect2i(641,1025,285,142)
const CHECKED=Rect2i(957,1006,281,209)

const ROUTINE=Rect2i(6,7,617,408)
const TRANSFER=Rect2i(631,7,617,408)
const REGISTER=Rect2i(6,424,617,409)
const PUNCH=Rect2i(631,424,617,409)
const DOCKET=Rect2i(6,843,617,404)
const CUSTODY=Rect2i(645,862,589,361)

const SUPPER=Rect2i(8,8,612,313)
const BREAKFAST=Rect2i(635,8,612,313)
const TICKET=Rect2i(7,338,613,263)
const KITCHEN=Rect2i(636,338,610,262)
const SCREEN=Rect2i(8,615,612,298)
const BAND=Rect2i(635,615,612,298)
const BOOK=Rect2i(8,930,611,313)
const SPINE=Rect2i(136,1011,398,124)
const LEDGER=Rect2i(635,930,612,313)

static func bedside(index: int) -> Rect2i:
	return Rect2i(6+313*(index%4),9 if index<4 else 263,303,241)

static func keycap(index: int) -> Rect2i:
	return Rect2i(15+313*index,807,285,108)

static func display(host: Node3D,at: Vector3,size: Vector2) -> MeshInstance3D:
	return Press.face(host,at,size,STOCK,SCREEN,Basis.IDENTITY,.62)

static func pass_plate(host: Node3D):
	var plate=Node3D.new()
	host.add_child(plate)
	plate.position=Vector3(0,.558,-4.389)
	inset(plate,Vector3.ZERO,Vector2(.701,.201),true)
	var mark=preload("res://scripts/campaign/scene_wayfinding.gd")
	mark.emblem(plate,Vector3(-.192,0,.002),"meal",.105,COBALT)
	var nameplate=Label3D.new()
	nameplate.font=preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
	nameplate.font_size=64; nameplate.pixel_size=.094/64.
	nameplate.outline_size=0; nameplate.modulate=COBALT
	nameplate.text="配餐台"; nameplate.position=Vector3(.065,.002,.002)
	plate.add_child(nameplate)

static func abbreviate(signer: String) -> String:
	return signer if signer.length()<=5 else signer.left(4)+"…"

# A fired blue edge for the plastic band; the same double watermark as
# the folding railway ticket on all loose counterfoils.
static func inset(host: Node3D,at: Vector3,span: Vector2,enamel:=false) -> MeshInstance3D:
	var sheet=MeshInstance3D.new()
	sheet.mesh=QuadMesh.new()
	(sheet.mesh as QuadMesh).size=span
	var ink=StandardMaterial3D.new()
	ink.albedo_texture=BONE if enamel else CARBON
	ink.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	ink.texture_repeat=false
	ink.roughness=.38 if enamel else .78
	ink.metallic_specular=.28 if enamel else .1
	ink.emission_enabled=true
	ink.emission_texture=ink.albedo_texture
	ink.emission=Color.WHITE
	ink.emission_energy_multiplier=.31
	sheet.material_override=ink
	sheet.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sheet.position=at
	host.add_child(sheet)
	return sheet

static func refund(parent: Node3D,at: Vector3,em: float) -> Label3D:
	var dye=Label3D.new()
	dye.name="Refund0822"
	dye.font=preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
	dye.font_size=60
	dye.outline_size=0
	dye.pixel_size=em/60.
	dye.modulate=VERMILION
	dye.text="退 08:22"
	dye.double_sided=false
	dye.position=at
	dye.rotation.z=.148
	dye.shaded=false
	parent.add_child(dye)
	return dye
