extends "res://scripts/campaign/casting_surface.gd"
## One set of pressings, lamp guards and timber cappings for all seven
## levels. Only fixed fittings: the call station, display and car are live.
const Type=preload("res://scripts/campaign/apartment_joinery.gd")
const Plan=preload("res://scripts/campaign/huaiyin_apartment.gd")
const Wayfinding=preload("res://scripts/campaign/scene_wayfinding.gd")
const MILK=Color("f8eace")
const GREEN=Color("345650")
const WOOD_STAIN=Color("915438")
const BRONZE=Color("ccc1a7")
static var dies={}

static func floor_finish(floor_node: Node3D,landing: Node3D,index: int):
	var y=index*Plan.STOREY
	var stair=floor_node.get_node("StairCore")
	# All seven landings use the same fixed surround, just like the rails.
	# Keep the placement, labels, controls and lights local to each floor.
	if not dies.has("surround"):
		var waiting=new()
		waiting.surround()
		dies.surround=waiting.bake()
	var trim=Type.instance(floor_node,"LandingInlay",dies.surround,26.)
	trim.position.y=y+(.02 if index==0 else 0.)
	for root in [floor_node,stair,landing]:
		for sign in root.get_children():
			if sign.has_meta("architectural_sign"): enamel(sign,index)
	if index==0: enamel(floor_node.get_node("../EnamelSign"),index)
	if index<Plan.FLOORS-1:
		if not dies.has("handrail"):
			var rail=new()
			rail.handrails()
			rail.bulkhead()
			dies.handrail=rail.bake()
		Type.instance(stair,"Banisters",dies.handrail).position.y=y
	if not dies.has("strip"):
		var housing=new()
		housing.fluorescent()
		dies.strip=housing.bake()
	var height=minf(3.76,27.59-y)
	for light in floor_node.get_children():
		if light is OmniLight3D and light.get_meta("circuit","")=="hallway":
			var lamp=Type.instance(floor_node,"ReededGlass",dies.strip)
			lamp.position=Vector3(light.position.x,y+height,light.position.z)

static func enamel(plate: Node3D,index: int):
	var label=plate.get_node("Lettering")
	var was: String=label.text
	if was.begins_with("楼层索引"): return
	var extent=plate.get_node("Plate").mesh.size
	var span=Vector2(extent.x+.048,extent.y+.044)
	var ink=Type.SANS
	var size=.208
	var kind=""
	var room_range=["一层　101 — 104","二层　201 — 204"]
	var caption=""
	if was.is_valid_int():
		ink=Type.TYPE
		label.text=was+"F"
	elif was.ends_with("/ LIFT") or was.ends_with("/ STAIRS"):
		kind="lift" if was.ends_with("/ LIFT") else "stairs"
		ink=Type.BRUSH
		label.text="电　梯" if kind=="lift" else "楼　梯"
		caption=kind.to_upper()
	elif was.begins_with("饮水点"):
		kind="water"
		label.text="饮水点\n请节约用水"; size=.088
	elif "预留" in was:
		label.text="%d 层　预留楼层\n← 电梯　　 楼梯 →"%(index+1)
		size=.141
	elif "槐荫公寓" in was:
		if "\n" in was:
			label.text="电梯 · 楼梯  →\n沿走廊直行"
			size=.181
		else:
			label.text=room_range[index]
			size=.169
	elif "下楼" in was:
		label.text="七 层　下楼 ↓"; size=.171
	else:
		# On the half-landing the old plate sat inside the ceramic cap.
		label.text="%d F　→　%d F"%[index+1,index+2]
	var emblem=not kind.is_empty()
	var key=Vector3(span.x,span.y,float(emblem))
	if not dies.has(key):
		var b=new()
		b.plaque(span,emblem)
		dies[key]=b.bake()
	Type.instance(plate,"PorcelainSign",dies[key],30.)
	Type.typeset(label,ink,size,MILK)
	label.position=Vector3(0,0,.072)
	if not emblem: return
	# The street pass can precede or follow the residential fit-out.
	# Centre the mark on the whole plate, not on the upper line of type.
	label.position.x=span.x*.135
	if caption:
		label.position.y=.068
		Type.print_on(plate,caption,Vector3(label.position.x,-.134,.072),.128,MILK,Type.TYPE,24.)
	var diameter=.155 if kind=="water" else .285
	var icon=label.get_node_or_null("WayfindingIcon")
	if not icon: icon=Wayfinding.emblem(label,Vector3.ZERO,kind,diameter,MILK)
	icon.position=Vector3(-span.x*.317-label.position.x,-label.position.y,.001)
	icon.modulate=MILK; icon.shaded=true
	icon.pixel_size=diameter/icon.texture.get_width()
	icon.layers=label.layers; icon.visibility_range_end=label.visibility_range_end
	icon.show()

func plaque(span: Vector2,emblem: bool):
	var p=Vector3(0,0,.034)
	casting(p,Vector3(span.x,span.y,.05),.031,IRON)
	casting(p+Vector3.BACK*.025,Vector3(span.x-.027,span.y-.027,.011),.026,PAINT,MILK)
	casting(p+Vector3.BACK*.031,Vector3(span.x-.047,span.y-.047,.008),.019,JADE)
	for s in [-1.,1.]: stud(Vector3(s*(span.x*.5-.056),0,.07),.786)
	if emblem: box(Vector3(-span.x*.187,0,.069),Vector3(.008,span.y*.65,.002),MILK)

func surround():
	# Continuous sill and return up the stationary cheeks of ElevatorNew.
	# The two central gate leaves and the illuminated header stay exposed.
	for i in 3:
		box(Vector3(1.3,.003,-3.027+i*.04),Vector3(2.15,.005,.018),BRONZE,COPPER)
	for s in [-1.,1.]:
		var x=1.3+s*1.13
		box(Vector3(x,.004,-3.),Vector3(.085,.006,.272),GREEN)
		box(Vector3(x,1.304,-2.936),Vector3(.074,2.608,.128),LIGHT,IRON)
		box(Vector3(x,1.39,-2.869),Vector3(.031,2.427,.01),BRONZE,ZINC)
		casting(Vector3(x,.104,-2.869),Vector3(.096,.208,.024),.008,IRON)
	box(Vector3(1.3,2.59,-2.942),Vector3(2.337,.044,.128),LIGHT,IRON)
	box(Vector3(1.3,2.61,-2.875),Vector3(2.348,.021,.02),BRONZE,ZINC)

func handrails():
	# Same rise, tread and setback as the two existing flights. The timber
	# grip wraps over the old steel, with a brass ferrule over each end.
	for flight in 2:
		var x=7.5 if flight==0 else 9.35
		var z0=.35 if flight==0 else -4.15
		var z1=-4.15 if flight==0 else .35
		for side in [-.76,.76]:
			var start=Vector3(x+side,1.084+flight*2,z0)
			var end=Vector3(x+side,3.084+flight*2,z1)
			var axis=(end-start).normalized()
			rod(start,end,.052,WOOD_STAIN,WOOD,12)
			for t in [0.,1.]:
				var joint=start.lerp(end,t)
				rod(joint-axis*.037,joint+axis*.037,.054,BRONZE,COPPER,12)
			for i in [0,4,8,12]:
				var base=start.lerp(end,i/12.)-Vector3.UP*.948
				rod(base-Vector3.UP*.039,base+Vector3.UP*.082,.031,LIGHT,IRON,8)

func bulkhead():
	var p=Vector3(8.475,3.55,-5.85)
	casting(p-Vector3.BACK*.032,Vector3(.758,.262,.053),.047,IRON)
	for s in [-1.,1.]:
		box(p+Vector3(0,s*.099,.018),Vector3(.708,.022,.108),LIGHT,JADE)
		casting(p+Vector3(s*.342,0,.02),Vector3(.044,.206,.115),.019,JADE)
		stud(p+Vector3(s*.342,0,.078),.65)
	for x in [-.263,-.217,.217,.263]:
		rod(p+Vector3(x,-.104,.064),p+Vector3(x,.104,.064),.005,LIGHT,ZINC,8)

func fluorescent():
	# Leave the original lamp face in place, between new end caps.
	soft(Vector3(0,-.037,0),Vector3(1.003,.073,.299),.047,Color.WHITE,IRON)
	soft(Vector3(0,-.073,0),Vector3(.99,.029,.25),.035,BRONZE,ZINC)
	for s in [-1.,1.]:
		soft(Vector3(.451*s,-.101,0),Vector3(.096,.099,.221),.019,LIGHT,JADE)
		stud(Vector3(.452*s,-.151,0),.752,Basis(Vector3.RIGHT,PI))
		box(Vector3(0,-.096,.098*s),Vector3(.886,.054,.018),MILK,GLAZE)
		for x in [.314,.358]:
			rod(Vector3(x*s,-.125,-.106),Vector3(x*s,-.125,.106),.004,LIGHT,ZINC,6)
	for i in 7:
		rod(Vector3(-.417,-.121,.025*(i-3)),Vector3(.417,-.121,.025*(i-3)),.008,MILK,GLAZE,6)
