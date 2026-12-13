extends Node3D
## A low moulded case on the dry strip between the laundry and the hatch.
## Local X is the long edge. The three sight windows face the lid reader.
const HALF_WIDTH=.415
const LID=.422
const FONT=preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
var materials={}
var tabs={}
var clasps=[]
var travel=0.

func paint(color: String,glow: float=0.0) -> StandardMaterial3D:
	if materials.has(color): return materials[color]
	var mat=StandardMaterial3D.new()
	mat.albedo_color=Color(color); mat.roughness=.72
	if glow>0:
		mat.emission_enabled=true; mat.emission=Color(color); mat.emission_energy_multiplier=glow
	materials[color]=mat
	return mat

func piece(at: Vector3,extent: Vector3,color: String,glow: float=0.0) -> MeshInstance3D:
	var n=MeshInstance3D.new(); var shape=BoxMesh.new(); shape.size=extent
	n.mesh=shape; n.material_override=paint(color,glow); n.position=at
	n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	return n

func ink(content: String,at: Vector3,size: float,tint: String):
	var l=Label3D.new(); l.text=content; l.font=FONT; l.font_size=42; l.pixel_size=size/42
	l.outline_size=0; l.modulate=Color(tint); l.position=at
	l.basis=Basis(Vector3.BACK,Vector3.RIGHT,Vector3.UP); l.double_sided=false
	l.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(l)

func build():
	name="ResidentialReserve"
	piece(Vector3(0,.191,0),Vector3(.812,.375,.385),"475553",.085)
	piece(Vector3(0,.348,0),Vector3(.814,.02,.392),"181f20")
	piece(Vector3(0,.389,0),Vector3(.83,.066,.406),"64716a",.11)
	for side in [-1,1]:
		for x in [-.33,-.26,.26,.33]:
			piece(Vector3(x,.193,side*.193),Vector3(.024,.32,.014),"394340",.09)
		for x in [-.386,.386]:
			piece(Vector3(x,.377,side*.19),Vector3(.056,.094,.035),"313b39",.07)
		for z in [-.13,.13]:
			piece(Vector3(side*HALF_WIDTH,.35,z),Vector3(.018,.129,.062),"2d312f",.2)
			piece(Vector3(side*.423,.363,z),Vector3(.014,.082,.044),"b9aa8b",.12)
		for z in [-.13,.13]:
			var clip=Node3D.new(); add_child(clip)
			clip.position=Vector3(side*.394,.433,z)
			clasps.append(clip)
			for k in 2:
				var grip=piece(Vector3.ZERO,Vector3(.068,.014,.057) if k==0 else Vector3(.024,.018,.053),"acb3a6" if k==0 else "222d2d",.23)
				grip.reparent(clip,false)
				grip.position.x=-side*(.012 if k==0 else .035)
		piece(Vector3(side*.42,.228,0),Vector3(.02,.119,.182),"323a37",.12)
		piece(Vector3(side*.442,.238,0),Vector3(.036,.033,.156),"191f1e",.1)
		piece(Vector3(side*.351,.426,0),Vector3(.025,.008,.357),"d29956",.38)
		piece(Vector3(0,.426,side*.165),Vector3(.67,.008,.014),"3c4a46",.15)
	piece(Vector3(.168,LID+.002,0),Vector3(.25,.004,.274),"ded0aa",.62)
	piece(Vector3(.252,LID+.005,0),Vector3(.054,.003,.275),"292c28",.46)
	ink("槐 荫 里    /    0 1",Vector3(.25,LID+.008,0),.023,"eadbb8")
	ink("避 难 储 备",Vector3(.177,LID+.007,0),.042,"26251f")
	for i in 3:
		var z=(i-1)*.083; var key=["bread","water","parts"][i]
		ink(["食 物","饮 水","维 修"][i],Vector3(.112,LID+.007,z),.018,"353228")
		piece(Vector3(.076,LID+.005,z),Vector3(.024,.003,.057),"242724")
		tabs[key]=piece(Vector3(.076,LID+.008,z),Vector3(.013,.003,.047),"65645c",.16)

func handles(opened: bool):
	var next=move_toward(travel,1. if opened else 0.,get_process_delta_time()*6.)
	if next==travel: return
	travel=next
	for i in clasps.size(): clasps[i].rotation.z=(1 if i<2 else -1)*smoothstep(0.,1.,travel)*1.95

func show_stock(goods: Dictionary):
	for item in tabs:
		var mat=paint("98d2ac",.85) if int(goods.get(item,0))>0 else materials["65645c"]
		if tabs[item].material_override!=mat: tabs[item].material_override=mat
