extends "res://scripts/campaign/residential_mesh.gd"
## Physical parcels in metres. +Z faces the person reading the 101 slip.
## The grey order uses the old dispatch and doorstep origins; its folded
## waybill faces -Z, towards the front door / pickup approach.
var grey_liner=false
const FOAM=preload("res://assets/fieldwork/polyfoam.png")
const KRAFT=preload("res://assets/fieldwork/carton.png")
const Print=preload("res://scripts/campaign/parcel_print.gd")
const SCALE_CENTER=Vector3(.7,.10,0) # dispatch desk target to steel tray
const HEIGHT=.15

static func aunt(width:=.50) -> Node3D:
	var parcel=new().build(false,width)
	Print.new().address(parcel,width)
	return parcel

static func order(width: float) -> Node3D:
	return new().build(true,width)

func surface(finish: int) -> StandardMaterial3D:
	var m=super.surface(finish)
	if finish==CLOTH:
		m.cull_mode=BaseMaterial3D.CULL_BACK
		m.albedo_texture=FOAM; m.uv1_scale=Vector3.ONE*3.45; m.albedo_color=Color.WHITE
	elif finish==METAL:
		m.metallic=0.; m.roughness=.45
	elif finish==PAINT or finish==GLAZE:
		if grey_liner and finish==PAINT: m.albedo_color=Color(.62,.93,1.48)
		m.albedo_texture=KRAFT
		m.uv1_triplanar=true
		m.uv1_scale=Vector3.ONE*2.
		m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		m.roughness=.95 if finish==PAINT else .29
		if finish==GLAZE: m.metallic_specular=.63
	return m

## Keep the courier's original metre-space cradle and inventory identity.
static func insulate(container: Node3D):
	for part in container.get_children():
		if part is MeshInstance3D: part.free()
	var b=new()
	b.cooler()
	b.mount(container,"InsulatedBody",1,27.)

func cooler():
	soft(Vector3(0,.169,0),Vector3(.47,.308,.33),.024,Color("f3ebd8"),CLOTH,Basis.IDENTITY,.012)
	soft(Vector3(0,.043,0),Vector3(.473,.022,.333),.021,Color("d4c7b0"),CLOTH)
	soft(Vector3(0,.316,0),Vector3(.48,.014,.34),.019,Color("8c8267"),CLOTH)
	soft(Vector3(0,.346,0),Vector3(.49,.047,.35),.021,Color.WHITE,CLOTH,Basis.IDENTITY,.008)
	soft(Vector3(0,.369,0),Vector3(.436,.01,.289),.024,Color("f3ecda"),CLOTH)
	for side in [-1,1]:
		var tape=Color("315468")
		var x=.19*side
		box(Vector3(x,.375,0),Vector3(.046,.002,.35),tape,METAL)
		box(Vector3(x,.369,0),Vector3(.046,.012,.348),tape,METAL)
		for sign_z in [-1,1]:
			box(Vector3(x,.164,.166*sign_z),Vector3(.046,.299,.002),tape,METAL)
			box(Vector3(x,.348,.176*sign_z),Vector3(.046,.054,.002),tape,METAL)
			box(Vector3(x,.317,.171*sign_z),Vector3(.046,.015,.002),tape,METAL,Basis(Vector3.RIGHT,.81*sign_z))
			box(Vector3(x,.264,.1673*sign_z),Vector3(.046,.008,.0008),Color("557486"),METAL,Basis(Vector3.BACK,-.12*side))
		# Worn landing grooves either side for lifting the lid.
		box(Vector3(.236*side,.24,0),Vector3(.004,.045,.156),Color("cfc7ad"),CLOTH)
		soft(Vector3(.239*side,.263,0),Vector3(.016,.027,.172),.006,Color("fff0d6"),CLOTH)
		for rib in 3:
			box(Vector3(.236*side,.152,.105*(rib-1)),Vector3(.007,.082,.042),Color("e1d5be"),CLOTH)

func build(grey: bool,width: float) -> Node3D:
	var h=.179 if grey else HEIGHT
	var x=.325 if grey else .25
	var z=.211 if grey else .18
	grey_liner=grey
	var paper=Color.WHITE
	var seal=Color(.79,.76,.65) if grey else Color(.90,.68,.44)
	var crease=Color("634631")
	soft(Vector3(0,-.0025,0),Vector3(2*x,2*h-.005,2*z),.008,paper,PAINT,Basis.IDENTITY,.003)
	# Slightly different flap heights, with the dark fibre edge in the gap.
	box(Vector3(0,h-.004,0),Vector3(x*2-.005,.002,.016),crease)
	for side in [-1,1]:
		soft(Vector3(0,h-.0027,side*(z*.5+.001)),Vector3(x*2-.002,.005,z-.003),.006,paper if side<0 else paper.darkened(.04))
		box(Vector3(side*(x+.0003),h-.012,0),Vector3(.001,.025,.003),crease)
		box(Vector3(side*(x+.0006),h-.069,0),Vector3(.001,.131,.059),seal,GLAZE)
	# A single continuous seam under glossy packing tape, two transverse wraps.
	box(Vector3(0,h+.0006,0),Vector3(2*x+.002,.0014,.059),seal,GLAZE)
	box(Vector3(0,h+.0014,0),Vector3(2*x,.0004,.0018),crease,GLAZE)
	for side in [-1,1]:
		var strip=side*(x-.061)
		box(Vector3(strip,h+.002,0),Vector3(.039,.0012,2*z+.002),seal,GLAZE)
		for face in [-1,1]:
			box(Vector3(strip,0,face*(z+.0005)),Vector3(.039,2*h+.003,.0013),seal,GLAZE)
		box(Vector3(strip,.088,z+.0013),Vector3(.038,.006,.0006),Color(.97,.84,.68),GLAZE,Basis(Vector3.BACK,-.12*side))
	# Up arrows printed in two-colour ink on the shipping face.
	var ink=Color("4d4a3d")
	for mark in [-1,1]:
		var at=Vector3(-.081+mark*.029,-.018,z+.0004)
		box(at,Vector3(.012,.062,.001),ink)
		for turn in [-1,1]:
			box(at+Vector3(turn*.011,.024,0),Vector3(.011,.037,.001),ink,PAINT,Basis(Vector3.BACK,turn*.71))
	box(Vector3(-.081,-.045,z+.0005),Vector3(.107,.011,.001),ink)
	if grey:
		for i in 4:
			box(Vector3(.069-i*.001,.016-.017*i,z+.0005),Vector3(.102-.013*(i%2),.006,.001),Color("bd5742") if i==0 else ink)
	var holder=Node3D.new()
	holder.name="GreyParcel" if grey else "Parcel101"
	holder.add_to_group("travelling_prop")
	holder.set_meta("contact_size",Vector3(3.6*x,h,3.6*z)*(width/(2*x)))
	var shell=mount(holder,"SealedCarton",1,27.)
	shell.scale=Vector3.ONE*(width/(2*x))
	return holder
