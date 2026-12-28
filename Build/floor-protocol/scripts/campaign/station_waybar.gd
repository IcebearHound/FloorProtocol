extends "res://scripts/campaign/casting_surface.gd"
## B10 platform line diagrams, read facing the track (+X is the departure
## direction). Static ink and replaceable service blinds are different
## surfaces of one indexed assembly fixed to the station, not the train.
const LINE=preload("res://assets/fieldwork/huaiyin_line7.png")
const SIGNALS=preload("res://assets/fieldwork/huaiyin_signals.png")
const PILLAR=preload("res://assets/fieldwork/huaiyin_pillar.png")
const CASE=Color("213432")
const RIM=Color("afc1bc")
const SMOKE=Color("141c20")
enum { MAP=11, STENCIL, BLIND, DIODE, COLUMN, TO_RIGHT, TO_LEFT, COVER }
enum { LOCAL, EXPRESS, DEPARTED }

# Cuts inside the dividing rules of the original print sheets.
const DIAGRAM=Rect2(6,6,1762,283)
const NAMEPLATE=Rect2(6,302,874,283)
const FLASHING=Rect2(6,598,874,282)
const CALL=Rect2(894,598,874,282)
const PINCH=Rect2(6,598,610,282)
const HERE=Rect2(662,600,400,279)
const STOP=Rect2(1109,598,659,282)
const NUMBERS=[0,206,404,603,794,982,1180,1377,1575,1774]
const ROUTES=[Rect2(894,302,874,283),Rect2(6,6,873,283),Rect2(894,6,874,283)]
const PANEL=Rect2(9,9,352,868)
const RIGHT_ARROW=Rect2(386,10,1377,198)
const LEFT_ARROW=Rect2(386,232,1377,198)
const ALIGHT=Rect2(386,453,1377,198)
const CLOSED=Rect2(386,674,1377,198)
const CHART_SIZE=Vector2(3.41,.519)
const TILT=Basis(Vector3.RIGHT,.115)
const HEIGHT=2.934
const FACE_Z=.248

# Three shared materials for all nine cabinets. Down the line the train
# always travels right, but people on either side walk *towards* door 07.
class Displays:
	var destination: StandardMaterial3D
	var to_right: StandardMaterial3D
	var to_left: StandardMaterial3D
	var service=-1

	func sync(terminal: String,travel: float):
		var run=LOCAL
		if terminal=="SAFE-07": run=DEPARTED if travel>0. else EXPRESS
		if service==run: return
		service=run
		show(destination,LINE if run==LOCAL else SIGNALS,ROUTES[run])
		destination.albedo_color=Color("f4f2dc") if run==LOCAL else Color(1.74,1.58,1.28)
		var idle=CLOSED if run==DEPARTED else ALIGHT
		show(to_right,PILLAR,RIGHT_ARROW if run==EXPRESS else idle)
		show(to_left,PILLAR,LEFT_ARROW if run==EXPRESS else idle)

	func show(blind: StandardMaterial3D,stock: Texture2D,page: Rect2):
		var wh=Vector2(stock.get_size())
		var offset=page.position/wh
		var scale=page.size/wh
		blind.albedo_texture=stock
		blind.uv1_offset=Vector3(offset.x,offset.y,0.)
		blind.uv1_scale=Vector3(scale.x,scale.y,1.)

func surface(finish: int) -> StandardMaterial3D:
	if finish<MAP: return super.surface(finish)
	var ink=super.surface(PAINT)
	if finish==COVER:
		ink.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		ink.albedo_color=Color(.86,.97,1.,.17)
		ink.roughness=.082
		return ink
	ink.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.texture_repeat=false
	ink.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if finish==MAP: ink.albedo_texture=LINE
	if finish==STENCIL: ink.albedo_texture=SIGNALS
	if finish==COLUMN: ink.albedo_texture=PILLAR
	return ink

func fit(parent: Node3D) -> Displays:
	var unit=attach(parent,"LineDiagrams")
	var lamps=Displays.new()
	lamps.destination=unit.mesh.surface_get_material(sections.keys().find(BLIND))
	lamps.to_right=unit.mesh.surface_get_material(sections.keys().find(TO_RIGHT))
	lamps.to_left=unit.mesh.surface_get_material(sections.keys().find(TO_LEFT))
	return lamps

func print_face(at: Vector3,size: Vector2,stock: int,region: Rect2,tint:=Color.WHITE):
	use(stock)
	var k=count
	var canvas=Vector2(LINE.get_size() if stock==MAP else PILLAR.get_size() if stock==COLUMN else SIGNALS.get_size())
	for uv in [Vector2(0,1),Vector2.ZERO,Vector2(1,0),Vector2.ONE]:
		tool.set_uv(uv if region==Rect2() else (region.position+uv*region.size)/canvas)
		point(at+Vector3((uv.x-.5)*size.x,(.5-uv.y)*size.y,0),Vector3.BACK,tint)
	tri(k,k+1,k+2); tri(k,k+2,k+3)

func header(x: float,number: int):
	# The front of the lightbox rakes down toward eye level. A short
	# cabinet clears the service return beyond the first door.
	pose=Transform3D(TILT,Vector3(x,HEIGHT,FACE_Z))
	var service_end=number==1
	var left=-1.77 if service_end else -3.163
	var width=3.163-left
	var center=Vector3(left+width*.5,0,0)
	box(center+Vector3.FORWARD*.098,Vector3(width,.574,.198),CASE,IRON)
	box(center+Vector3.BACK*.005,Vector3(width-.035,.553,.016),SMOKE,RUBBER)
	for side in [-1,1]:
		box(center+Vector3(0,side*.278,.014),Vector3(width,.017,.048),RIM,ZINC)
		box(center+Vector3(0,side*.267,.021),Vector3(width-.046,.007,.013),LIGHT,METAL)
		var edge=center+Vector3(side*(width*.5-.014),0,.014)
		box(edge,Vector3(.028,.549,.044),RIM,ZINC)
		for y in [-.197,.197]: stud(edge+Vector3(0,y,.022),.62)
		if side<0 and service_end: continue
		var mullion=Vector3(side*1.733,0,.024)
		box(mullion,Vector3(.025,.539,.034),RIM,ZINC)
		var wing=Vector3(side*2.434,0,.017)
		if side==-1: print_face(wing,Vector2(1.34,.496),MAP,NAMEPLATE,Color("f4efda"))
		else: print_face(wing,Vector2(1.34,.496),BLIND,Rect2())
	print_face(Vector3.BACK*.017,CHART_SIZE,MAP,DIAGRAM,Color("e8e8da"))
	# The fifth stop is not at the geometric centre of the printed
	# route. Register its locator in the original plate's pixel space.
	var stop=((Vector2(923,182)-DIAGRAM.position)/DIAGRAM.size-Vector2(.5,.5))*CHART_SIZE
	var pin=Vector3(stop.x,-stop.y,.018)
	rod(pin,pin+Vector3.BACK*.006,.026,Color("a02c1c"),RUBBER,16)
	rod(pin+Vector3.BACK*.006,pin+Vector3.BACK*.009,.018,Color("ff371c"),DIODE,16)
	print_face(pin+Vector3(0,-.118,.002),Vector2(.188,.13),STENCIL,HERE,Color("e8e6d5"))
	pose=Transform3D.IDENTITY
	# Door code, warning and a strip of speaker slots below the diagram.
	var code=Vector3(x-.87,2.51,.222)
	box(code,Vector3(.222,.253,.025),SMOKE,RUBBER)
	var cell=Rect2(NUMBERS[number-1]+10,311,NUMBERS[number]-NUMBERS[number-1]-20,255)
	print_face(code+Vector3.BACK*.015,Vector2(.186,.219),STENCIL,cell,Color("ffce80"))
	print_face(Vector3(x+.83,2.511,.218),Vector2(.499,.162),MAP,FLASHING,Color("ffd481"))
	if number!=7:
		print_face(Vector3(x-.1,2.514,.213),Vector2(1.151,.18),TO_RIGHT if x<0. else TO_LEFT,Rect2(),Color("e3ebd9"))
	for side in [-1,1]:
		var vent=Vector3(x+side*1.408,2.516,.158)
		box(vent,Vector3(.451,.161,.054),SMOKE,IRON)
		for i in 12:
			box(vent+Vector3((i-5.5)*.034,0,.029),Vector3(.017,.107,.006),INK,RUBBER)
		# Pinch-point stickers stay on the fixed pane behind the sliding pocket.
		print_face(Vector3(x+side*1.19,1.76,-.022),Vector2(.249,.114),STENCIL,PINCH,Color("e0c78f"))

func call_point(x: float):
	# Recessed face of the fixed mullion. Neither the call box nor its
	# break-glass cover intrudes beyond the existing collision face.
	var at=Vector3(x,1.315,.029)
	box(at+Vector3.FORWARD*.043,Vector3(.314,2.16,.079),CASE,IRON)
	casting(at,Vector3(.292,.925,.051),.028,ZINC,RIM)
	casting(at+Vector3.BACK*.026,Vector3(.265,.891,.009),.019,RUBBER,SMOKE)
	print_face(at+Vector3(0,.351,.033),Vector2(.245,.112),STENCIL,STOP)
	casting(at+Vector3(0,.169,.04),Vector3(.226,.213,.024),.018,ORANGE,Color("ce3124"))
	box(at+Vector3(0,.169,.053),Vector3(.183,.169,.008),Color("472e22"),IRON)
	var button=at+Vector3(0,.171,.058)
	rod(button,button+Vector3.BACK*.012,.067,Color("ca8e35"),DIODE,24)
	rod(button+Vector3.BACK*.012,button+Vector3.BACK*.016,.058,SMOKE,RUBBER,24)
	rod(button+Vector3.BACK*.016,button+Vector3.BACK*.022,.048,Color("9b2013"),DIODE,24)
	rod(button+Vector3.BACK*.022,button+Vector3.BACK*.025,.041,Color("e6371c"),DIODE,24)
	box(at+Vector3(0,.17,.089),Vector3(.18,.174,.005),Color.WHITE,COVER)
	for side in [-1,1]:
		box(at+Vector3(side*.091,.17,.068),Vector3(.012,.174,.039),RIM,ZINC)
		for y in [-.422,.423]: stud(at+Vector3(side*.109,y,.032),.55)
	var hinge=at+Vector3(0,.266,.082)
	rod(hinge-Vector3.RIGHT*.11,hinge+Vector3.RIGHT*.11,.011,RIM,ZINC,12)
	for side in [-1,1]:
		box(hinge+Vector3(.075*side,-.011,.008),Vector3(.017,.029,.01),RIM,ZINC)
	print_face(at+Vector3(0,-.019,.033),Vector2(.243,.079),MAP,CALL)
	for i in 8:
		box(at+Vector3(0,-.094-i*.016,.032),Vector3(.171,.007,.004),RIM,ZINC)
	var key=at+Vector3(0,-.309,.032)
	rod(key,key+Vector3.BACK*.02,.05,RIM,ZINC,24)
	rod(key+Vector3.BACK*.02,key+Vector3.BACK*.026,.035,Color("93d7bd"),DIODE,20)
	rod(key+Vector3.BACK*.026,key+Vector3.BACK*.032,.027,RIM,ZINC,20)

func pier(center: Vector3):
	# Recessed enamel station plates fit between the original two collars.
	for yaw in [-PI*.5,0.,PI*.5]:
		var rot=Basis(Vector3.UP,yaw)
		pose=Transform3D(rot,center+rot.z*(.387 if yaw==0. else .412))
		casting(Vector3(0,0,.01),Vector3(.536,1.365,.054),.029,ZINC,RIM)
		box(Vector3(0,0,.038),Vector3(.513,1.336,.005),CASE,RUBBER)
		print_face(Vector3.BACK*.042,Vector2(.49,1.3),COLUMN,PANEL,Color("d6d8c4"))
		for side in [-1,1]:
			stud(Vector3(0,side*.663,.04),.62)
	pose=Transform3D.IDENTITY

func camera_head(x: float,direction: float):
	var base=Vector3(x,3.09,.119)
	box(base,Vector3(.169,.288,.097),RIM,ZINC)
	rod(base,base+Vector3.BACK*.405,.028,RIM,ZINC)
	rod(base+Vector3.BACK*.405,base+Vector3(0,-.175,.405),.043,CASE,IRON)
	pose=Transform3D(Basis(Vector3.UP,direction*1.19)*Basis(Vector3.RIGHT,.237),base+Vector3(0,-.217,.405))
	box(Vector3.ZERO,Vector3(.198,.168,.361),RIM,IRON)
	box(Vector3(0,.086,.036),Vector3(.216,.021,.453),LIGHT,ZINC)
	box(Vector3(0,0,.181),Vector3(.18,.151,.028),SMOKE,RUBBER)
	rod(Vector3(0,0,.195),Vector3(0,0,.219),.059,RIM,ZINC,20)
	rod(Vector3(0,0,.219),Vector3(0,0,.223),.048,Color("173745"),GLAZE,20)
	rod(Vector3(.071,-.049,.196),Vector3(.071,-.049,.198),.007,Color("ff492b"),DIODE)
	pose=Transform3D.IDENTITY
