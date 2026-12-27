extends "res://scripts/campaign/casting_surface.gd"
## One paperboard negative box, 382 × 246 × 192 mm. The lid, six wraps,
## wax, label and loose ends stay together in the bag, on the desk and in hand.
const KRAFT=preload("res://assets/fieldwork/carton.png")
const Lettering=preload("res://scripts/campaign/field_hardware.gd")
const STRING=Color("b23322")
const PAPER=Color("f9ead2")
const TWILL=Color("56726e")
const TRIM=Color("ecd19e")
const LEAD=Color("284343")
const BINDING=Color("225954")
static var volume: ArrayMesh
static var stamp: Texture2D

static func icon() -> Texture2D:
	if stamp: return stamp
	var stock=Image.new()
	stock.load_svg_from_string("""<svg xmlns="http://www.w3.org/2000/svg" width="120" height="112" viewBox="0 0 120 112">
<path fill="#142524" stroke="#11221d" stroke-width="2" d="m7 35 65-24 42 16-5 52-60 24L9 86Z"/>
<path fill="#456259" d="m10 39 38 12v49L11 84Z"/>
<path fill="#71978b" d="M48 52 110 29l-3 48-59 23Z"/>
<path fill="#24463c" stroke="#183b32" d="M6 35 48 48l67-21-2 13-65 23L6 48Z"/>
<path fill="#86b5a8" stroke="#d3deba" stroke-width="1.35" d="M6 35 71 10l44 17-67 24Z"/>
<path fill="#ebd4a1" d="m10 45 11 4v7l-11-4zm35 8 11-3v7l-11 4zm53-19 13-5v7l-13 5Z"/>
<path fill="#1e3230" d="m18 59 20 7v7l-20-7Z"/>
<path stroke="#913924" stroke-width="2" fill="#f8ecd1" d="M66 64 92 54v22L65 87Z"/>
<path stroke="#44372d" stroke-width="2" fill="none" d="M71 68 87 62m-16 11 13-5m-13 10 7-3"/>
<path stroke="#ab3326" fill="none" stroke-width="3.5" d="m58 95 2-47L20 30m80 48 1-44-42-19M26 91l-1-49 64-25"/>
<circle cx="41" cy="35" r="7" fill="#772722" stroke="#f77849" stroke-width="2"/>
</svg>""",1.5)
	stamp=ImageTexture.create_from_image(stock)
	return stamp

static func make() -> Node3D:
	var body=Lettering.new()
	body.name="Roll07"
	var case_mesh=MeshInstance3D.new()
	body.add_child(case_mesh)
	if not volume: volume=new().carton()
	case_mesh.mesh=volume
	case_mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.print_on(body,Vector3(.0,-.021,.122),"影像室   /   07\nA  0  2",.022,LEAD)
	var title=body.print_on(body,Vector3(.004,.099,.004),"封 存    ·    勿 启",.015,Color("892a1e"))
	title.rotation.x=-PI/2.
	return body

func surface(finish: int) -> StandardMaterial3D:
	var mat=super.surface(finish)
	if finish==PAINT:
		mat.albedo_texture=KRAFT
		mat.uv1_triplanar=true; mat.uv1_scale=Vector3.ONE*3.3
		mat.albedo_color=Color(1.12,1.13,1.16)
		mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		mat.roughness=.85
	return mat

func carton() -> ArrayMesh:
	soft(Vector3(0,-.012,0),Vector3(.372,.16,.238),.009,TWILL,PAINT)
	soft(Vector3(0,-.085,0),Vector3(.375,.017,.24),.007,BINDING,PAINT)
	soft(Vector3(0,.069,0),Vector3(.382,.054,.246),.009,BINDING,PAINT)
	soft(Vector3(0,.089,0),Vector3(.379,.016,.244),.007,Color("749487"),PAINT)
	box(Vector3(0,.098,0),Vector3(.172,.0008,.044),PAPER)
	for k in [-1,1]:
		box(Vector3(0,.0986,k*.0185),Vector3(.161,.0001,.0012),STRING)
		box(Vector3(k*.19,-.017,0),Vector3(.012,.04,.102),TRIM,COPPER)
		box(Vector3(k*.196,-.017,0),Vector3(.002,.027,.081),INK)
		box(Vector3(0,.076,k*.123),Vector3(.378,.002,.0012),TRIM)
		box(Vector3(0,-.045,k*.119),Vector3(.35,.002,.0012),BINDING)
		for z in [-1,1]:
			box(Vector3(k*.17,.064,z*.124),Vector3(.039,.037,.002),TRIM,COPPER)
			box(Vector3(k*.191,.064,z*.106),Vector3(.002,.037,.034),TRIM,COPPER)
			box(Vector3(k*.17,.097,z*.106),Vector3(.04,.002,.035),TRIM,COPPER)
			for t in [.16,.181]:
				rod(Vector3(k*t,.064,z*.125),Vector3(k*t,.064,z*.127),.0022,INK,METAL)
		tie(k)
	box(Vector3(0,-.021,.1193),Vector3(.155,.09,.002),TRIM,COPPER)
	box(Vector3(0,-.021,.1204),Vector3(.145,.08,.0013),PAPER)
	for k in [-1,1]:
		rod(Vector3(k*.084,-.013,.119),Vector3(k*.084,-.013,.121),.0034,TRIM,COPPER)
	sweep(PackedVector3Array([Vector3(-.186,-.093,-.054),Vector3(-.193,.05,-.054),Vector3(-.192,.1,-.054),Vector3(-.113,.104,-.055),Vector3(.116,.105,-.05),Vector3(.192,.10,-.05),Vector3(.193,.045,-.05),Vector3(.186,-.093,-.05),Vector3(-.186,-.093,-.054)]),.0026,STRING,PAINT)
	var wax=Vector3(.116,.103,-.05)
	turn(wax,[Vector2(0,0),Vector2(.016,0),Vector2(.018,.003),Vector2(.016,.008),Vector2(.012,.008),Vector2(.011,.006),Vector2(0,.006)],Color("9c2919"),PAINT)
	tube([wax+Vector3(-.004,.007,.005),wax+Vector3(.006,.007,-.007),wax+Vector3(-.006,.007,-.007)],.0013,TRIM,PAINT)
	return bake()

func tie(side: int):
	for t in range(2):
		var x=side*.116+t*.0037
		var run=PackedVector3Array([Vector3(x,-.095,.116),Vector3(x,.039,.122),Vector3(x,.045,.126),Vector3(x,.094,.126),Vector3(x,.100,.121),Vector3(x,.1,-.116),Vector3(x,.094,-.126),Vector3(x,.042,-.126),Vector3(x,-.092,-.12),Vector3(x,-.095,.116)])
		sweep(run,.00195,STRING.lightened(.07*t),PAINT,7)
	var origin=Vector3(side*.116,.102,-.05)
	for k in [-1.,1.]:
		var bow=PackedVector3Array()
		for i in 13:
			var arc=i*TAU/12.
			bow.append(origin+Vector3(.016*sin(arc),.011*(1.-cos(arc)),k*.031*(1.-cos(arc))))
		sweep(bow,.0021,STRING,PAINT,7)
	if side<0:
		sweep(PackedVector3Array([origin,origin+Vector3(-.041,.004,-.002),origin+Vector3(-.056,.001,.039)]),.0022,STRING,PAINT,7)
