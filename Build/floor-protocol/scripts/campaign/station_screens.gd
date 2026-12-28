extends "res://scripts/campaign/casting_surface.gd"
## Stationary B10 glazing. Measure from the real centre of the car, not a
## rounded map pin or a moving train transform. Only berth 07 can release.
const EDGE=-78.68
const EAST=6.46
const WEST=69.32
const HALF=.94
const PITCH=7.
const SEAL=Color("1b292a")
const ENAMEL=Color("154942")
const ALLOY=Color("cbd6d2")
const MARKS=preload("res://assets/fieldwork/huaiyin_sills.png")
enum { GLASS=11, DECAL, LAMP }

class Pair:
	var left: MeshInstance3D
	var right: MeshInstance3D
	var stop: StaticBody3D
	var legend: Label3D
	var lamps: StandardMaterial3D
	var gap=-1.

	func sync(deck: ShaderMaterial,amount: float,display: Label3D):
		# Reuse the verified boarding state, including pause, a late join
		# and an already departing train. No second animation clock.
		var words=display.text if display else ""
		if legend.text!=words: legend.text=words
		if gap==amount: return
		gap=amount
		left.position.x=-HALF*gap
		right.position.x=HALF*gap
		stop.collision_layer=0 if gap>=.99 else 1
		var color=Color("80ffcc") if gap>=.99 else Color("ffc061")
		legend.modulate=color
		lamps.emission=color
		lamps.albedo_color=color
		deck.set_shader_parameter("doorway",gap*HALF)

static func install(host,axis: float) -> Pair:
	var wall=Node3D.new()
	wall.name="PlatformScreens"
	host.add_child(wall)
	wall.position=Vector3(axis,host.FLOOR,EDGE)
	var pair=Pair.new()
	var fixed=new()
	var a=EAST-axis
	var b=WEST-axis
	fixed.lintel(a,b,11.09-axis)
	var start=a
	for i in 9:
		var x=PITCH*(i-6)
		fixed.bay(start,x-HALF)
		fixed.portal(host,wall,x,i+1,pair)
		start=x+HALF
	fixed.bay(start,b)
	var glass=ShaderMaterial.new()
	glass.shader=preload("res://shaders/station_glass.gdshader")
	glass.set_shader_parameter("berth",wall.global_position)
	fixed.glaze(wall,"FixedGlazing",glass)
	for side in [-1,1]:
		var door=new()
		door.leaf(0.,side)
		var pane=door.glaze(wall,"LeftDoor" if side<0 else "RightDoor",glass)
		if side<0: pair.left=pane
		else: pair.right=pane
	# A continuous collision line, split only at the measured opening.
	# Neither the shutter nor the train owns any part of it.
	for span in [Vector2(a,-HALF),Vector2(HALF,b)]:
		host.solid(wall,"FixedScreen",Vector3((span.x+span.y)*.5,1.725,.018),Vector3(span.y-span.x,3.45,.18))
	host.solid(wall,"DoorMotor",Vector3(0,2.896,.021),Vector3(2.*HALF,1.108,.27))
	pair.stop=host.solid(wall,"PlatformInterlock",Vector3(0,1.196,.064),Vector3(2.*HALF,2.392,.105))
	pair.sync(host.deck,0.,null)
	return pair

func glaze(parent: Node3D,key: String,glass: Material) -> MeshInstance3D:
	var part=attach(parent,key)
	part.set_surface_override_material(sections.keys().find(GLASS),glass)
	return part

func surface(finish: int) -> StandardMaterial3D:
	if finish<GLASS: return super.surface(finish)
	var m=super.surface(PAINT)
	if finish==DECAL:
		m.albedo_texture=MARKS
		m.texture_repeat=false
		m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		m.emission_enabled=true
		m.emission_operator=BaseMaterial3D.EMISSION_OP_MULTIPLY
		m.emission_texture=MARKS
		m.emission=Color("fff6e4")
		m.emission_energy_multiplier=.39
	elif finish==LAMP:
		m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	return m

func sheet(at: Vector3,w: float,h: float,strip: int=-1):
	use(GLASS if strip<0 else DECAL)
	var k=count
	# ImageGen set the four printed rows at these actual guillotine cuts.
	const CUTS=[0.,.257,.514,.762,1.]
	for uv in [Vector2(0,1),Vector2.ZERO,Vector2(1,0),Vector2.ONE]:
		if strip>=0:
			tool.set_uv(Vector2(uv.x,lerpf(CUTS[strip]+.004,CUTS[strip+1]-.004,uv.y)))
		point(at+Vector3((uv.x-.5)*w,(.5-uv.y)*h,0),Vector3.BACK,Color.WHITE)
	tri(k,k+1,k+2); tri(k,k+2,k+3)

func lintel(a: float,b: float,canopy: float):
	var length=b-a
	var x=(a+b)*.5
	box(Vector3((a+canopy)*.5,4.053,0),Vector3(canopy-a,1.334,.23),ENAMEL,IRON)
	box(Vector3(x,3.116,0),Vector3(length,.704,.158),SEAL,IRON)
	for i in 8:
		box(Vector3(x,2.858+i*.075,.084),Vector3(length,.042,.044),Color("718784"),ZINC)
	box(Vector3(x,2.591,.005),Vector3(length,.416,.273),ENAMEL,IRON)
	box(Vector3(x,2.796,.025),Vector3(length,.049,.289),ALLOY,ZINC)
	box(Vector3(x,2.417,.02),Vector3(length,.025,.268),BELT,COPPER)
	box(Vector3(x,2.364,.033),Vector3(length,.053,.24),SEAL)
	box(Vector3(x,.024,0),Vector3(length,.048,.219),SEAL,IRON)
	for z in [-.082,-.019,.074]:
		box(Vector3(x,.048,z),Vector3(length,.009,.022),ALLOY,ZINC)
	for end in [a+.057,b-.057]:
		box(Vector3(end,1.735,0),Vector3(.114,3.47,.208),ENAMEL,IRON)

func bay(a: float,b: float):
	var span=b-a
	var mid=(a+b)*.5
	box(Vector3(mid,.156,-.025),Vector3(span,.215,.107),ENAMEL,IRON)
	for y in [.077,.255]:
		box(Vector3(mid,y,-.021),Vector3(span,.032,.131),ALLOY,ZINC)
	box(Vector3(mid,2.291,-.029),Vector3(span,.114,.091),SEAL,IRON)
	box(Vector3(mid,2.246,-.029),Vector3(span,.024,.113),ALLOY,ZINC)
	var n=ceili(span/1.57)
	for i in n:
		var x=a+span*(i+.5)/n
		sheet(Vector3(x,1.25,-.026),span/n-.018,2.009)
		if i%2==0: sheet(Vector3(x,1.041,-.018),.336,.084,0)
		if i==0: continue
		var line=a+span*i/n
		box(Vector3(line,1.276,-.024),Vector3(.047,2.133,.087),SEAL)
		box(Vector3(line,1.276,-.024),Vector3(.026,2.135,.097),ALLOY,ZINC)
		if i%2==0:
			box(Vector3(line,1.757,-.039),Vector3(.096,3.427,.17),Color("6d807c"),ZINC)
			box(Vector3(line,2.605,.144),Vector3(.009,.343,.012),SEAL)

func portal(host,wall: Node3D,x: float,index: int,pair: Pair):
	for side in [-1,1]:
		var edge=x+side*(HALF+.043)
		box(Vector3(edge,1.216,-.019),Vector3(.089,2.342,.091),ALLOY,ZINC)
		box(Vector3(edge,1.216,.029),Vector3(.013,2.335,.009),SEAL)
		box(Vector3(edge,3.124,.097),Vector3(.088,.677,.078),ALLOY,ZINC)
		if index!=7: leaf(x,side)
	# Black ceramic drive cover, gasket and one recessed direction lamp.
	var at=Vector3(x,2.604,.154)
	box(at,Vector3(2.29,.329,.074),SEAL,IRON)
	box(at+Vector3.BACK*.04,Vector3(2.242,.287,.025),Color("111f21"))
	var number=host.print_on(wall,at+Vector3(-.894,0,.058),"%02d"%index,.196,Color("ffdb8b"))
	number.shaded=false
	box(at+Vector3(-.679,0,.055),Vector3(.011,.214,.007),ALLOY,ZINC)
	var lens=at+Vector3(0,-.229,.019)
	box(lens,Vector3(1.916,.078,.095),SEAL)
	if index==7:
		pair.legend=host.print_on(wall,at+Vector3(.19,.001,.058),"",.129)
		var cell=host.plate(wall,lens+Vector3.BACK*.052,Vector3(1.843,.035,.012),LIGHT)
		pair.lamps=host.lit(cell,BELT)
	else:
		sheet(at+Vector3(.199,0,.058),.713,.177,3)
		box(lens+Vector3.BACK*.052,Vector3(1.843,.023,.012),Color("c6d9cf"),LAMP)

func leaf(x: float,side: int):
	var center=x+side*HALF*.5
	sheet(Vector3(center,1.238,.067),HALF-.048,2.07)
	for dx in [-1.,1.]:
		var edge=center+dx*(HALF-.041)*.5
		box(Vector3(edge,1.194,.067),Vector3(.041,2.292,.054),SEAL)
		box(Vector3(edge,1.194,.067),Vector3(.027,2.288,.062),ALLOY,ZINC)
	var joint=x+side*.027
	box(Vector3(joint,1.208,.101),Vector3(.018,2.22,.009),BELT)
	for y in [.147,2.299]:
		box(Vector3(center,y,.066),Vector3(HALF-.02,.192 if y<1. else .099,.066),ALLOY,ZINC)
		box(Vector3(center,y,.102),Vector3(HALF-.066,.012,.009),SEAL)
	sheet(Vector3(center,1.041,.074),.367,.092,1 if side<0 else 2)
	# Paired white chevrons are carried away with their respective leaves.
	for dy in [-1.,1.]:
		box(Vector3(center-.281*side,1.041+dy*.019,.078),Vector3(.012,.067,.009),LIGHT,LAMP,Basis(Vector3.BACK,side*dy*.894))
