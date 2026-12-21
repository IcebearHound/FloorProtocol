extends RefCounted
## Huaiyin clinic stock. +Z is the carrying-case face; +Y is the clean
## side of a packet on the table. Dimensions are metres before shelf fitting.
const Metal=preload("res://scripts/campaign/route_objects.gd")
const BADGES=preload("res://assets/fieldwork/clinic_badges.png")
const LINEN=preload("res://assets/fieldwork/clinic_linen.png")
const BONE=Color("ebdfc9")
const TEAL=Color("296963")
const GASKET=Color("342e28")
const CRIMSON=Color("a4382c")
const INOX=Color("c9bca4")
const LID=Vector3(0,-.112,.008)
const PAD=.011
static func node(key: String) -> Node3D:
	var root=Node3D.new()
	root.name=key
	return root

static func printed(sheet: Texture2D,area: Rect2,roughness: float=.79) -> StandardMaterial3D:
	var mat=StandardMaterial3D.new()
	mat.albedo_texture=sheet
	mat.uv1_scale=Vector3(area.size.x,area.size.y,1)
	mat.uv1_offset=Vector3(area.position.x,area.position.y,0)
	mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.texture_repeat=false
	mat.roughness=roughness
	return mat

static func label(parent: Node3D,key: String,at: Vector3,size: Vector2,mat: Material,table=false):
	var face=MeshInstance3D.new()
	face.name=key
	var plane=QuadMesh.new()
	plane.size=size
	plane.material=mat
	face.mesh=plane
	# Share the receiving mesh's origin. At the campaign's 3 km offset,
	# rounding two separate transforms can bury a paper label in its plate.
	plane.center_offset=Vector3(at.x,-at.z,at.y) if table else at
	if table:face.rotation.x=-PI/2.
	face.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(face)

static func kit(width=.30) -> Node3D:
	var root=node("HuaiyinClinicCase")
	root.scale=Vector3.ONE*(width/.30)
	root.add_to_group("travelling_prop")
	var b=Metal.new()
	b.soft(Vector3(0,-.02,-.017),Vector3(.298,.043,.198),.022,BONE,b.GLAZE,b.FACE,.008)
	b.soft(Vector3(0,-.02,.003),Vector3(.30,.008,.20),.023,TEAL,b.PAINT,b.FACE,.0018)
	b.soft(Vector3(0,-.02,.006),Vector3(.294,.004,.194),.022,GASKET,b.PAINT,b.FACE,.001)
	b.soft(Vector3(0,-.02,.0075),Vector3(.273,.002,.173),.016,Color("5c796e"),b.PAINT,b.FACE,.0005)
	# Two feet, stiff handle, hinge knuckles and backing plates stay fixed.
	for s in [-1,1]:
		b.soft(Vector3(s*.096,-.117,-.019),Vector3(.028,.006,.024),.004,GASKET)
		b.soft(Vector3(s*.055,.081,-.011),Vector3(.023,.009,.027),.004,INOX,b.METAL)
		b.rod(Vector3(s*.055,.079,-.011),Vector3(s*.055,.106,-.011),.005,INOX)
		b.rod(Vector3(s*.055,.105,-.011),Vector3(s*.046,.112,-.011),.005,INOX)
		b.soft(Vector3(s*.095,.079,-.014),Vector3(.036,.005,.033),.003,INOX,b.METAL)
		b.rod(Vector3(s*.105,-.115,.007),Vector3(s*.068,-.115,.007),.004,INOX)
	b.soft(Vector3(0,.112,-.011),Vector3(.094,.016,.016),.006,TEAL,b.PAINT,Basis.IDENTITY,.005)
	for j in 4:
		var x=-.094+.063*j
		b.soft(Vector3(x,-.024,.011),Vector3(.054,.009,.123),.006,Color("d7cead"),b.PAINT,b.FACE,.002)
		b.box(Vector3(x,-.002,.016),Vector3(.054,.018,.001),TEAL)
		b.box(Vector3(x,-.045,.016),Vector3(.054,.008,.001),CRIMSON)
	b.soft(Vector3(0,-.02,.018),Vector3(.27,.003,.025),.004,Color("968465"),b.CLOTH,b.FACE,.001)
	b.mount(root,"BailAndLining",1,32.)
	var hinge=node("LowerHinge")
	hinge.position=LID
	root.add_child(hinge)
	var lid=Metal.new()
	# A shell, not a slab: leave clearance above the four packets.
	lid.soft(Vector3(0,-.02,.032)-LID,Vector3(.298,.013,.198),.022,BONE,lid.GLAZE,lid.FACE,.005)
	lid.soft(Vector3(0,-.02,.038)-LID,Vector3(.204,.004,.109),.008,Color("cdbfa7"),lid.GLAZE,lid.FACE,.0015)
	for s in [-1,1]:
		lid.soft(Vector3(.142*s,-.02,.018)-LID,Vector3(.013,.02,.174),.005,BONE,lid.GLAZE,lid.FACE)
		lid.soft(Vector3(0,-.02+.092*s,.018)-LID,Vector3(.276,.02,.013),.005,BONE,lid.GLAZE,lid.FACE)
		lid.rod(Vector3(s*.126,-.02,.039)-LID,Vector3(s*.126,-.02,.041)-LID,.003,INOX)
		lid.soft(Vector3(s*.095,.079,.02)-LID,Vector3(.036,.005,.027),.003,INOX,lid.METAL)
	lid.mount(hinge,"EnamelLid",1,32.)
	label(hinge,"ClinicStock",Vector3(0,-.02,.041)-LID,Vector2(.196,.098),printed(BADGES,Rect2(.005,.335,.99,.661)))
	var lock=node("Latch")
	lock.position=Vector3(0,.082,-.017)
	root.add_child(lock)
	var clasp=Metal.new()
	for s in [-1,1]:
		clasp.soft(Vector3(s*.095,.003,.019),Vector3(.025,.007,.043),.004,INOX,clasp.METAL)
		clasp.box(Vector3(s*.095,.006,.031),Vector3(.022,.003,.012),CRIMSON)
		clasp.rod(Vector3(s*.112,.003,0),Vector3(s*.078,.003,0),.0035,INOX)
	clasp.mount(lock,"Clips",1,25.)
	return root

## Use authoritative progress, including rewind, interruption and restore.
static func open_to(case_model: Node3D,amount: float):
	case_model.get_node("Latch").rotation.x=-1.42*smoothstep(0.,.31,amount)
	case_model.get_node("LowerHinge").rotation.x=.98*smoothstep(.29,.99,amount)

static func seal(width=.15) -> Node3D:
	var flap=node("PeelHere")
	flap.scale=Vector3.ONE*(width/.15)
	# The wrapper is heat-sealed down at the four margins. The print crosses
	# the bevel continuously; its rim can relax when a finger lifts it.
	var paper=MeshInstance3D.new()
	paper.name="TearStrip"
	var profile=[-.075,-.071,-.068,-.061,-.056,.056,.061,.068,.071,.075]
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stride=profile.size()
	for j in stride:
		for i in stride:
			var x=profile[i]; var z=profile[j]
			var edge=maxf(absf(x),absf(z))
			var slope=sin(clampf((edge-.056)/.015,0.,1.)*PI)*1.89
			var normal=Vector3(signf(x)*slope if absf(x)==edge else 0.,1.,signf(z)*slope if absf(z)==edge else 0.)
			st.set_normal(normal.normalized())
			st.set_uv(Vector2(x,z)/.15+Vector2(.5,.5))
			st.add_vertex(Vector3(x,.0005-.0184*smoothstep(.056,.071,edge),z))
			if i==0 or j==0:continue
			var n=j*stride+i
			for k in [n-stride-1,n-stride,n-1,n-1,n-stride,n]:st.add_index(k)
	var mat=printed(LINEN,Rect2(.503,.004,.493,.992),.57)
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	st.set_material(mat)
	paper.mesh=st.commit()
	flap.add_child(paper)
	return flap

static func packet(width=.15,covered=true) -> Node3D:
	var parent=node("HuaiyinDressing")
	parent.add_to_group("travelling_prop")
	parent.scale=Vector3.ONE*(width/.15)
	var b=Metal.new()
	b.soft(Vector3.DOWN*.009,Vector3(.15,.003,.15),.003,BONE,b.PAINT,Basis.IDENTITY,.001)
	for i in 4:
		b.soft(Vector3(0,-.0056+.0044*i,0),Vector3(.111,.0044,.111),.005,BONE,b.PAINT,Basis.IDENTITY,.0016)
	b.mount(parent,"FoldedLayers",1,25.)
	label(parent,"Cotton",Vector3.UP*.010,Vector2.ONE*.103,printed(LINEN,Rect2(.004,.006,.486,.988),1.),true)
	if covered:
		var paper=seal()
		paper.position.y=PAD
		parent.add_child(paper)
	return parent

## Revolved strips map an entire print to the circumference once. No cap
## UVs or reversed label on the far side of a transparent drum.
static func wrap_strip(parent: Node3D,key: String,r: float,y: float,h: float,mat: Material,angle=0.,arc=TAU):
	var ribbon=MeshInstance3D.new()
	ribbon.name=key
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 65:
		var u=i/64.
		var a=(u-.5)*arc+angle
		var n=Vector3(sin(a),0,cos(a))
		for k in 2:
			st.set_normal(n)
			st.set_uv(Vector2(u,k))
			st.add_vertex(n*r+Vector3.UP*(y+h*(.5-k)))
		if i==0:continue
		var j=2*i-2
		for v in [j,j+2,j+1,j+1,j+2,j+3]:st.add_index(v)
	st.set_material(mat)
	ribbon.mesh=st.commit()
	parent.add_child(ribbon)

static func medicine() -> Node3D:
	var root=node("Held_medicine")
	var b=Metal.new()
	var amber=Color("65321c")
	b.turn(Vector3.ZERO,[Vector2(0,-.066),Vector2(.026,-.066),Vector2(.031,-.065),Vector2(.034,-.061),Vector2(.034,-.056),Vector2(.033,-.053),Vector2(.033,.017),Vector2(.034,.019),Vector2(.034,.023),Vector2(.032,.029),Vector2(.027,.034),Vector2(.022,.036),Vector2(.022,.046),Vector2(0,.046)],amber,b.GLAZE,56)
	b.turn(Vector3.ZERO,[Vector2(.021,.038),Vector2(.026,.039),Vector2(.026,.043),Vector2(.021,.044)],TEAL,b.PAINT,48)
	b.turn(Vector3.ZERO,[Vector2(.02,.044),Vector2(.026,.044),Vector2(.026,.063),Vector2(.024,.066),Vector2(0,.066)],BONE,b.PAINT,48)
	for i in 44:
		var spin=Basis(Vector3.UP,i*TAU/44.)
		b.box(spin*Vector3(0,.054,.026),Vector3(.0015,.016,.0016),BONE,b.PAINT,spin)
	b.mount(root,"AmberAndIvory",1,28.)
	wrap_strip(root,"Pharmacy",.03316,-.017,.054,printed(BADGES,Rect2(.003,.001,.994,.329)),-.48)
	return root

static func bandage() -> Node3D:
	var root=node("Held_bandage")
	var b=Metal.new()
	b.turn(Vector3.ZERO,[Vector2(.012,-.058),Vector2(.036,-.058),Vector2(.038,-.056),Vector2(.038,.056),Vector2(.036,.058),Vector2(.012,.058),Vector2(.012,-.058)],BONE,b.PAINT,52)
	for end in [-1,1]:
		for i in 8:
			var r=.013+.003*i
			b.turn(Vector3.ZERO,[Vector2(r+.0018,.058),Vector2(r+.001,.0586),Vector2(r,.058)],Color("d2c4a6"),b.PAINT,48,Basis(Vector3.RIGHT,0 if end>0 else PI))
	b.mount(root,"CottonCore",1,24.)
	var mat=printed(LINEN,Rect2(.005,.005,.485,.99),1.)
	wrap_strip(root,"Weave",.03815,0,.111,mat)
	# Folded pharmacy paper locks the end in place. The two sides of
	# the wrap rise as they reach the tear-off, revealing a cut gauze edge.
	var liner=Metal.new()
	for end in [-1.,1.]:
		var axis=Basis(Vector3.RIGHT,0 if end>0 else PI)
		for j in 2:
			var y=.0475+.0021*j
			liner.turn(Vector3.ZERO,[Vector2(.03808,y),Vector2(.03874,y+.00036),Vector2(.03808,y+.00099)],TEAL,liner.CLOTH,48,axis)
		for i in 18:
			var azimuth=Basis(Vector3.UP,(i*TAU/18.+.06*end))
			var pos=azimuth*Vector3(0,-.052*end,.038)
			liner.rod(pos,pos+azimuth*Vector3(.002,-.0045*end,.001),.00037,BONE,liner.PAINT,5)
	liner.turn(Vector3.ZERO,[Vector2(.0381,-.019),Vector2(.03895,-.019),Vector2(.03895,.019),Vector2(.0381,.019)],BONE,liner.PAINT,60)
	liner.mount(root,"BoundEdges",1,24.)
	wrap_strip(root,"CottonBand",.03925,0.,.038,printed(BADGES,Rect2(.003,.001,.994,.329)),-.29,3.82)
	var tail=node("LooseEdge")
	root.add_child(tail)
	tail.rotation.y=-2.22
	var hem=Metal.new()
	hem.box(Vector3(-.007,0,.0404),Vector3(.02,.038,.0019),BONE)
	hem.box(Vector3(-.016,0,.0409),Vector3(.005,.037,.0019),TEAL)
	for i in 10:
		hem.box(Vector3(.001,-.017+.0037*i,.0412),Vector3(.00086,.0017,.00057),GASKET)
	hem.mount(tail,"TearHere",1,24.)
	return root
