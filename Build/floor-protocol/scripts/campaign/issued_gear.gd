extends "res://scripts/campaign/casting_surface.gd"
## Issued items share their castings between the two hands, bag and floor.
## The front is +Z. Dimensions below are in millimetres, before fitting.
const SLATE=Color("1b272b")
const STEEL=Color("879797")
const MILK=Color("f4ead3")
const JADE_INK=Color("206465")
const VERMILION=Color("b7432e")
const FONT=preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
# Finger pad centres on the near corner, clear of the photo, reels and glass.
const GRIP={
	"badge":Vector3(.028,-.047,.001),
	"resident_key":Vector3(.028,-.023,0),
	"tapes":Vector3(.055,-.035,.001),
	"terminal":Vector3(.101,-.066,.003)
}
static var castings={}
static var standby: QuadMesh

static func kind(key: String) -> String:
	return "resident_key" if key.ends_with("_key") else key

static func supports(key: String) -> bool:
	return GRIP.has(kind(key))

static func create(key: String,stamp: String="") -> Node3D:
	var holder=Node3D.new(); holder.name="Held_"+key
	if not castings.has(key):
		var die=new()
		match key:
			"badge": die.pass_card()
			"resident_key": die.door_key()
			"tapes": die.cassette()
			"terminal": die.monitor()
		castings[key]=die.bake()
	var body=MeshInstance3D.new()
	body.name="Casting"; body.mesh=castings[key]
	holder.add_child(body)
	match key:
		"badge":
			printed(holder,"Shift","夜 班     0 7",Vector3(0,17,3.5),5.6,MILK)
			printed(holder,"Pass","工 作 证",Vector3(0,-32,3.5),5.7,SLATE)
		"resident_key":
			printed(holder,"Unit",stamp if not stamp.is_empty() else "住 户",Vector3(-8,2,2.12),12,SLATE)
		"tapes":
			printed(holder,"Side","A",Vector3(-45,21,7.22),6,SLATE)
			printed(holder,"Archive","原 始 录 音     /     0 7",Vector3(4,21,7.22),4.5,SLATE)
		"terminal":
			var display=MeshInstance3D.new(); display.name="Standby"
			display.mesh=standby; display.position=Vector3(-.009,.001,.0148)
			holder.add_child(display)
	return holder

static func printed(holder: Node3D,id: String,words: String,at: Vector3,height: float,dye: Color):
	var label=Label3D.new(); label.name=id
	label.font=FONT; label.font_size=48; label.outline_size=0
	label.double_sided=false; label.pixel_size=height*.001/48.
	label.position=at*.001; label.text=words; label.modulate=dye
	label.shaded=true
	holder.add_child(label)

func slab(x: float,y: float,z: float,w: float,h: float,d: float,r: float,color: Color,finish=PAINT):
	casting(Vector3(x,y,z)*.001,Vector3(w,h,d)*.001,r*.001,finish,color)

func disc(x: float,y: float,z: float,r: float,depth: float,color: Color,finish=PAINT):
	var a=Vector3(x,y,z)*.001
	rod(a,a+Vector3.BACK*depth*.001,r*.001,color,finish,24)

func pass_card():
	# Crimped nickel sleeve, cotton insert and a hinged spring clip.
	slab(0,-9,0,61,83,5,4,Color.WHITE,ZINC)
	slab(0,-9,2.42,57,79,.92,2.5,MILK)
	slab(0,17,3,56,11,.47,.7,JADE_INK)
	slab(0,-7,3,31,31,.5,1.5,Color("b4b4a9"))
	disc(0,-3,3.24,6.9,.21,Color("555e60"))
	slab(0,-10,3.28,8,8,.22,2,Color("555e60"))
	slab(0,-16,3.3,24,10,.33,4.8,Color("555e60"))
	for i in 23:
		slab(-20+1.83*i,-42,3,1.2 if i%3==0 else .55,6,.24,.12,SLATE)
	slab(0,-9,-2.44,57,79,.9,2.5,Color("d4cbb6"))
	slab(0,9,-2.98,56,13,.26,1,SLATE)
	for i in 4: slab(-4,-13-5*i,-2.94,37-i*3,1,.26,.2,JADE_INK)
	slab(0,35,0,14,25,2,2,Color("45484b"),CLOTH)
	slab(0,41,-2.6,16,27,2.7,2,Color.WHITE,ZINC)
	slab(0,42,2.6,16,23,2.5,2,Color.WHITE,ZINC)
	rod(Vector3(-.010,.048,0),Vector3(.010,.048,0),.004,Color.WHITE,ZINC,16)
	disc(0,34,3.84,2.5,.57,Color.WHITE,COPPER)
	for i in 3: slab(0,39+i*2,3.9,10,.84,.64,.37,STEEL,METAL)

func door_key():
	# The amber door card and its mechanical spare hang on the same split ring.
	slab(-12,2,0,88,56,3,4,Color("f0ae36"))
	slab(-12,-14,1.48,87,7,.35,.3,SLATE)
	slab(-12,12,-1.53,87,10,.25,.3,SLATE)
	slab(-17,-4,-1.53,58,8,.29,1,MILK)
	slab(-41,14,1.55,14,11,.44,1.7,Color("795833"))
	for x in [-45.2,-41.,-36.8]:
		for y in [11.64,16.36]: slab(x,y,1.79,3.8,4.25,.33,.75,Color("ffdf9a"),METAL)
	disc(24,19,1.41,3.95,.7,Color.WHITE,ZINC)
	disc(24,19,2.08,2.61,.18,SLATE)
	var ring=PackedVector3Array()
	for i in 37:
		var a=TAU*i/32.
		ring.append(Vector3(.036-.012*cos(a),.019+.011*sin(a),.005*sin(a)+.001*(a/TAU-.5)))
	sweep(ring,.00118,Color.WHITE,ZINC)
	disc(48,12,-1.4,11,2.8,Color.WHITE,COPPER)
	disc(48,18,1.39,2.7,.17,SLATE)
	slab(48,-8,0,7,40,2.1,1.6,Color.WHITE,COPPER)
	slab(44,-1,0,5,5,2,1,Color.WHITE,COPPER)
	for i in [0,1,3,6]:
		slab(44,-5-3*i,0,4,3.4,2,1.2,Color.WHITE,COPPER)
	slab(49.4,-12,1.04,.92,28,.36,.4,Color("60402f"))

func cassette():
	# Recessed tape path, screw bosses, toothed spools and write-protect edge.
	slab(0,0,0,114,72,12,4,Color.WHITE,RUBBER)
	for side in [-1,1]:
		slab(0,0,side*5.83,111,69,1.4,3,Color("333b39"))
		slab(0,5,side*6.57,102,43,.46,2.6,MILK if side==1 else Color("d7ccb6"))
		slab(0,2,side*6.87,102,11,.35,.75,VERMILION)
		slab(0,1,side*7.04,71,23,.55,6,SLATE)
		slab(0,1,side*7.38,20,14,.3,2,Color("697879"))
		for x in [-6,-3,0,3,6]: slab(x,1,side*7.62,.65,9 if x==0 else 5,.25,.28,MILK)
		for x in [-24,24]:
			disc(x,1,side*7.26,10,side*.72,Color("101416"))
			disc(x,1,side*7.96,8.35,side*.52,MILK)
			disc(x,1,side*8.48,5.73,side*.23,SLATE)
			for i in 6:
				var angle=i*PI/3.
				var offset=Vector2.from_angle(angle)*.0055
				box(Vector3(x*.001+offset.x,.001+offset.y,side*.0088),Vector3(.003,.002,.0005),MILK,PAINT,Basis(Vector3.BACK,angle))
		slab(0,-28,side*6.9,82,14,2.25,2,Color("252f32"))
		for x in [-32,-17,17,32]: disc(x,-29,side*8.02,2.6,side*.36,Color("101618"))
	for x in [-52,52]:
		for y in [-31,31]: stud(Vector3(x,y,6.5)*.001,.168)
	for x in [-35,0,35]: slab(x,-35,0,13,2,9,1,SLATE)
	slab(0,-35.6,0,77,.94,4,.44,Color("663b27"))

func monitor():
	# The idle LCD is a four-view equipment print, not a second live feed.
	standby=preload("res://scripts/campaign/terminal_standby.gd").panel()
	slab(0,0,0,211,150,24,14,Color.WHITE,RUBBER)
	slab(0,0,9,198,140,9,10,Color("546366"),METAL)
	slab(-9,1,12,165,121,4.4,7,SLATE)
	slab(-9,1,13,152,108,2.5,4,Color("080f14"),GLAZE)
	for sign_x in [-1,1]:
		for sign_y in [-1,1]:
			slab(91*sign_x,60*sign_y,0,36,37,31,10,Color.WHITE,RUBBER)
			slab(87*sign_x,71*sign_y,0,57,13,30,5,Color.WHITE,RUBBER)
			stud(Vector3(.098*sign_x,.061*sign_y,.0154),.26)
		for y in range(-26,32,8): slab(sign_x*104,y,-2,6,3,20,1.25,Color("455659"))
	for y in [-25,0,25]:
		slab(87,y,13,17,22,4,5,SLATE)
		slab(87,y,16,12,17,5,3,BELT)
		for d in [-3,0,3]: slab(87,y+d,18.55,7,.86,.56,.35,Color("a66c29"))
	slab(0,-67,13,66,7,4,2,SLATE)
	for i in 16: slab(-26+i*3.45,-67,15,1.32,5,.68,.42,STEEL)
	slab(0,0,-12,130,99,6,8,Color("384345"))
	slab(0,0,-15,120,88,4,6,Color.WHITE,RUBBER)
	for i in 8: slab(-25,20-i*5,-17,44,2,.63,.9,SLATE)
	slab(32,0,-17,34,20,.8,2,Color("c2c2b0"))
	for i in 8: slab(21+3*i,0,-17.45,1.9 if i%3==0 else .8,13,.36,.23,SLATE)
