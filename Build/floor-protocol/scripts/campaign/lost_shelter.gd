extends "res://scripts/campaign/lost_architecture.gd"
## One recognisable municipal stop. Keep the glass and slats outside the
## walking strip, and keep the name and timetable readable from the road.
const ENAMEL=Color("275454")
const RIM=Color("9da89c")
const RUBBER=Color("1a2426")
const CHERRY=Color("a53327")
const OAK_RED=Color("b87344")
const MILK=Color("f3ead1")
const FACE=Vector3(2.418,2.224,Z+3.04)
const SIGNAL_AT=Vector3(2.086,2.742,Z-.68)
const TUBE_AT=Vector3(2.816,2.564,Z)
const POSTER=Vector3(3.911,1.416,Z+2.488)
const PLAIN=preload("res://assets/fieldwork/street_glass.webp")
const OTHER=preload("res://assets/fieldwork/street_glass_after.png")
const LAUNDRY=preload("res://assets/fieldwork/shopfronts.png")

func canopy():
	# Brushed, rolled eaves over a dull enamel box. Both ends have a
	# recessed station plate. No glowing roof painted onto the underside.
	var centre=Vector3(3.554,2.813,Z)
	soft(centre,Vector3(2.872,.387,5.62),.176,ENAMEL,METAL,Basis.IDENTITY,.027)
	soft(centre+Vector3.UP*.217,Vector3(3.028,.092,5.73),.197,STEEL,METAL)
	soft(centre+Vector3.UP*.259,Vector3(2.864,.057,5.559),.169,RUBBER,METAL)
	soft(centre-Vector3.UP*.182,Vector3(2.96,.059,5.701),.152,STEEL,METAL)
	for z in [-2.482,2.482]:
		box(centre+Vector3(0,-.526,z),Vector3(2.491,.086,.097),STEEL,METAL)
		for x in [2.483,4.739]:
			var socket=Vector3(x,.088,Z+z)
			rod(socket,socket+Vector3.UP*2.62,.046,RIM,METAL,12)
			rod(socket,socket+Vector3.UP*.176,.078,RUBBER)
			rod(socket+Vector3.UP*2.156,socket+Vector3.UP*2.244,.061,SOOT)
			rod(socket+Vector3.UP*1.924,socket+Vector3((3.56-x)*.631,2.55,0.),.022,STEEL)
	for i in 8:
		var x=2.32+i*.35
		box(Vector3(x,2.607,Z),Vector3(.045,.052,5.489),RUBBER,METAL)
	for x in [TUBE_AT.x,4.22]:
		box(Vector3(x,2.561,Z),Vector3(.171,.088,4.027),RIM,METAL)
		for side in [-1,1]:
			var tube=Vector3(x,2.496,Z+side*.997)
			rod(tube-Vector3.BACK*.947,tube+Vector3.BACK*.947,.034,Color("d0ffea"),LIT)
			for i in [-1,1]:
				box(tube+Vector3.BACK*.951*i,Vector3(.149,.097,.059),RUBBER,METAL)
	for side in [-1,1]:
		box(centre+Vector3(0,0,side*2.812),Vector3(2.33,.342,.051),RUBBER,METAL)
		box(centre+Vector3(0,0,side*2.841),Vector3(2.266,.291,.011),Color("24433f"),LIT)
		for i in [-1,1]:
			var at=Vector3(2.103,2.791,Z+side*(1.314+i*.281))
			box(at,Vector3(.025,.061,.386),MILK,METAL)
	# Steel backing rails, split panes and a timber bench with bent end arms.
	for z in [-2.49,-.836,.836,2.49]:
		box(Vector3(4.76,1.33,Z+z),Vector3(.089,2.46,.084),ENAMEL,METAL)
	for y in [.446,1.21,2.32]:
		box(Vector3(4.766,y,Z),Vector3(.086,.07,4.954),ENAMEL,METAL)
	for z in [-1.54,0.,1.54]:
		rod(Vector3(4.187,.082,Z+z),Vector3(4.187,.546,Z+z),.044,RIM)
		sweep(PackedVector3Array([Vector3(3.904,.507,Z+z),Vector3(4.367,.507,Z+z),Vector3(4.49,1.078,Z+z)]),.024,STEEL)
		if z!=0.:
			sweep(PackedVector3Array([Vector3(3.908,.51,Z+z),Vector3(3.928,.719,Z+z),Vector3(3.987,.768,Z+z),Vector3(4.42,.768,Z+z)]),.023,STEEL)
	for i in 5:
		box(Vector3(3.946+.106*i,.556,Z),Vector3(.094,.057,3.48),OAK_RED.darkened(.044*(i%3)),WOOD)
	for i in 3:
		box(Vector3(4.35+.027*i,.706+.134*i,Z),Vector3(.079,.115,3.48),OAK_RED,WOOD,Basis(Vector3.BACK,-.18))
	# Last light: a small hooded optic, not a whole red roof.
	rod(SIGNAL_AT-Vector3.RIGHT*.018,SIGNAL_AT+Vector3.RIGHT*.081,.137,RUBBER,METAL,20)
	rod(SIGNAL_AT-Vector3.RIGHT*.064,SIGNAL_AT-Vector3.RIGHT*.016,.108,CHERRY,GLAZE,20)
	# An 07 enamel roundel seen head-on when the corner opens.
	rod(Vector3(FACE.x,.09,FACE.z),FACE,.041,STEEL,METAL,12)
	rod(Vector3(FACE.x,.078,FACE.z),Vector3(FACE.x,.345,FACE.z),.077,RUBBER)
	rod(FACE-Vector3.BACK*.048,FACE+Vector3.BACK*.048,.382,ENAMEL,METAL,42)
	rod(FACE-Vector3.BACK*.053,FACE+Vector3.BACK*.053,.354,Color("bcc6ae"),LIT,42)
	rod(FACE-Vector3.BACK*.058,FACE+Vector3.BACK*.058,.332,Color("204442"),LIT,42)
	rod(FACE-Vector3.BACK*.061,FACE+Vector3.BACK*.061,.307,Color("edd8ac"),LIT,42)
	box(FACE-Vector3.UP*.66,Vector3(.572,.436,.076),ENAMEL,METAL)
	box(FACE-Vector3.UP*.66,Vector3(.538,.399,.082),Color("254541"),LIT)
	# Glazed poster case on the approach. Inside is an actual route card.
	box(POSTER,Vector3(1.334,1.974,.114),RIM,METAL)
	box(POSTER,Vector3(1.277,1.926,.143),RUBBER,GLAZE)
	for y in [-.832,.832]:
		box(POSTER+Vector3(0,y,0),Vector3(1.651,.091,.094),STEEL,METAL)
	box(POSTER-Vector3.BACK*.081,Vector3(1.203,1.83,.021),Color("b4b299"),LIT)
	var far=Vector3(3.75,1.427,Z-2.488)
	box(far,Vector3(1.758,1.51,.092),RUBBER,METAL)
	box(far,Vector3(1.671,1.411,.113),Color("d5ccb1"),LIT)
	box(far+Vector3.UP*.497,Vector3(1.679,.323,.124),Color("1e4643"),LIT)
	for i in 3:
		box(far+Vector3(-.526+i*.526,.17,0.),Vector3(.051,.056,.13),CHERRY,LIT)
	box(far+Vector3.UP*.17,Vector3(1.19,.018,.125),CHERRY,LIT)

static func print_at(kit,cell,at: Vector3,words: String,size: float,ink: Color,yaw:=0.):
	var text=kit.print_on(cell,at,words,size,ink)
	text.rotation.y=yaw
	text.font_size=88
	text.outline_size=2
	text.outline_modulate=ink
	text.pixel_size=size/88.
	text.visibility_range_end=19. if size>.145 else 11.
	text.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	text.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func lettering(kit,cell):
	for side in [-1,1]:
		var yaw=0. if side>0 else PI
		print_at(kit,cell,Vector3(3.554,2.815,Z+side*2.856),"槐 荫 里    HUAIYINLI",.195,MILK,yaw)
		print_at(kit,cell,FACE+Vector3.BACK*.07*side,"07",.332,SOOT,yaw)
		print_at(kit,cell,FACE+Vector3(0.,-.612,.052*side),"槐荫里",.146,MILK,yaw)
		print_at(kit,cell,FACE+Vector3(0.,-.755,.052*side),"夜 班 车",.067,MILK,yaw)
	print_at(kit,cell,Vector3(2.105,2.818,Z+.18),"槐 荫 里",.221,MILK,-PI*.5)
	var plate=Vector3(3.75,1.427,Z-2.41)
	print_at(kit,cell,plate+Vector3.UP*.5,"夜 07   槐荫里",.197,MILK)
	print_at(kit,cell,plate-Vector3.UP*.047,"下一站    槐荫里",.162,Color("4c1919"))
	print_at(kit,cell,plate-Vector3.UP*.399,"首班 05:30   末班 23:40",.119,SOOT)
	print_at(kit,cell,POSTER+Vector3(0,.622,-.106),"槐荫里",.194,SOOT,PI)
	print_at(kit,cell,POSTER+Vector3(0,.318,-.106),"夜 07  ·  环线",.123,CHERRY,PI)
	print_at(kit,cell,POSTER+Vector3(0,-.168,-.106),"在站台内等候\n请勿追车\n\n末班 23:40",.118,SOOT,PI)

static func print_stock(stock: Texture2D,crop: Vector2,tint: Color) -> StandardMaterial3D:
	var ink=StandardMaterial3D.new()
	ink.albedo_texture=stock
	ink.albedo_color=tint
	ink.uv1_scale=Vector3(crop.x,crop.y,1.)
	ink.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	ink.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	return ink

static func panel(host,key: String,at: Vector3,dims: Vector2,mat: Material,yaw:=0.) -> MeshInstance3D:
	var obj=MeshInstance3D.new()
	var plane=QuadMesh.new()
	plane.size=dims
	obj.name=key
	obj.mesh=plane
	obj.material_override=mat
	obj.position=at
	obj.rotation.y=yaw
	obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	host.add_child(obj)
	return obj

# The open umbrella reappears outside the illustration. Make the real one
# from eight scalloped gores; the rim drops below the eyes on the approach.
func umbrella():
	const PANELS=8
	const RINGS=5
	use(CLOTH)
	for i in PANELS:
		var dye=Color("c9271e") if i%2==0 else Color("a8211e")
		for j in RINGS+1:
			var f=float(j)/RINGS
			for k in 5:
				var s=k*.25
				var rad=TAU*(float(i)+s)/PANELS
				var spoke=Vector3(cos(rad),0,sin(rad))
				var edge=sin(PI*s)
				var p=spoke*maxf(.002,f*(.612-.037*edge))
				p.y=.259-.244*f*f+edge*.046*f
				point(p,(Vector3.UP+spoke*f*.77).normalized(),dye)
				if j>0 and k>0:
					var a=count-7
					tri(a,a+5,a+1)
					tri(a+1,a+5,a+6)
	for i in PANELS:
		var rib=PackedVector3Array()
		var rad=TAU*i/PANELS
		for j in RINGS+1:
			var f=float(j)/RINGS
			rib.append(Vector3(cos(rad)*f*.613,.25-.245*f*f,sin(rad)*f*.613))
		sweep(rib,.007,Color("5b211b"),METAL,5)
		rod(Vector3.DOWN*.091,rib[3],.005,RUBBER,METAL,5)
	rod(Vector3.DOWN*.717,Vector3.UP*.327,.01,STEEL,METAL,8)
	rod(Vector3.UP*.26,Vector3.UP*.296,.036,RUBBER,METAL)
	sweep(PackedVector3Array([Vector3(0,-.58,0),Vector3(0,-.74,0),Vector3(.024,-.782,0),Vector3(.079,-.782,0),Vector3(.109,-.734,0)]),.017,SOOT,WOOD,8)
