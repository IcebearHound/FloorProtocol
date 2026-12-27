extends "res://scripts/campaign/residential_mesh.gd"
## The original 07 landing motors own the two pivots. One moving mesh per
## pivot, including the returns, compressible edge, pressings and intake.
const STOCK=preload("res://assets/night_round/lift_leaf.png")
const SHEET=5
const HALF=Vector2(.685,1.34)
const FRONT=.037
const SHADOW=Color("182127")
const EDGE=Color("95a4a6")
const POLISH=Color("c9d2cf")
const HATCH=Color("ad8962")
var side=1

static func fit(leaf: Node3D,hand: int) -> MeshInstance3D:
	var b=new()
	b.side=hand
	b.blank()
	b.hardware()
	var skin=b.mount(leaf,"PressedSteel",1,0.)
	skin.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return skin

static func kick_grilles(landing: Node3D) -> MeshInstance3D:
	# Two fixed returns under the reader and the rules board. Stay entirely
	# on the lobby side of the sleeves, clear of the retracting leaf pockets.
	var b=new()
	for hand in [-1,1]:
		var at=Vector3(hand*2.37,.2545,.154)
		b.box(at+Vector3.BACK*.002,Vector3(.904,.205,.006),SHADOW)
		for end in [-1,1]:
			b.box(at+Vector3(0,end*.095,.02),Vector3(.903,.014,.041),EDGE,METAL)
			b.box(at+Vector3(end*.443,0,.02),Vector3(.016,.186,.041),EDGE,METAL)
		b.fins(at+Vector3.BACK*.021,.872,4,.042)
		b.box(at+Vector3.BACK*.027,Vector3(.014,.182,.041),EDGE,METAL)
	var mesh=b.mount(landing,"SillReturns",1,0.)
	mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mesh

func surface(finish: int) -> StandardMaterial3D:
	var m=super.surface(PAINT if finish==SHEET else finish)
	if finish==SHEET:
		m.albedo_texture=STOCK
		m.texture_repeat=false
		m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		m.albedo_color=Color("f1f4f3") if side<0 else Color("e6eef1")
		m.metallic=.38
		m.roughness=.43 if side<0 else .47
	return m

# A single UV field follows the press tool over the bends, with the torn
# adhesive at the top and shoe scuffs at the foot. Reverse only the grain's
# horizontal direction on the second leaf; never tile a strip into a fastener.
func vertex(p: Vector3,n: Vector3,tint: Color,finish: int):
	if finish==SHEET:
		tool.set_uv(Vector2(.5-side*p.x/(2.*HALF.x),.5-p.y/(2.*HALF.y)))
	point(p,n,tint)

func rim(center: Vector2,w: float,h: float,clip: float,z: float) -> PackedVector3Array:
	var ring=PackedVector3Array()
	for p in [Vector2(clip-w,h),Vector2(w-clip,h),Vector2(w,h-clip),Vector2(w,clip-h),
			Vector2(w-clip,-h),Vector2(clip-w,-h),Vector2(-w,clip-h),Vector2(-w,h-clip)]:
		ring.append(Vector3(center.x+p.x,center.y+p.y,z))
	return ring

func fold(outer: PackedVector3Array,inner: PackedVector3Array,col=Color.WHITE,finish=SHEET) -> PackedVector3Array:
	use(finish)
	for i in 8:
		var j=(i+1)%8
		var a=outer[i]; var b=outer[j]; var c=inner[j]; var d=inner[i]
		# A square corner stepping into a clipped one has a triangular return.
		if a==b and c==d: continue
		var n=(d-a).cross((c if a==b else b)-a).normalized()
		var k=count
		vertex(a,n,col,finish)
		if a!=b: vertex(b,n,col,finish)
		vertex(c,n,col,finish)
		if c!=d: vertex(d,n,col,finish)
		tri(k,k+1,k+2)
		if count==k+4: tri(k,k+2,k+3)
	return inner

func close_face(ring: PackedVector3Array,col: Color,finish: int,reverse=false):
	use(finish)
	var k=count
	for i in ring.size():
		vertex(ring[i],Vector3.FORWARD if reverse else Vector3.BACK,col,finish)
	cap(k,ring.size(),not reverse)

func blank():
	# The reverse stays solid and exactly at -37 mm: the duplicate serial
	# slips in the cabin are installed a further 3 mm behind this plane.
	var back=rim(Vector2.ZERO,HALF.x,HALF.y,0.,-FRONT)
	close_face(PackedVector3Array([back[0],back[2],back[4],back[6]]),Color("dae3e1"),SHEET,true)
	fold(back,rim(Vector2.ZERO,HALF.x,HALF.y,0.,FRONT),EDGE,METAL)
	# Both blanks meet under the existing enamel prohibition band.
	var top=Vector2(0,.493)
	var row=rim(Vector2(0,.575),HALF.x,.765,0.,FRONT)
	row=fold(row,rim(top,.569,.472,.077,FRONT))
	row=fold(row,rim(top,.555,.458,.069,.042))
	row=fold(row,rim(top,.547,.450,.064,.042),Color("e4e6e4"))
	row=fold(row,rim(top,.526,.429,.051,.024),Color("b0bdba"))
	row=fold(row,rim(top,.514,.417,.044,.022))
	# Different shallow trolley dents, formed in the sheet, not decals.
	var dent=Vector2(.282,.285) if side<0 else Vector2(-.158,.367)
	row=fold(row,rim(dent,.107,.053,.034,.022))
	row=fold(row,rim(dent+Vector2(.014,.007),.062,.034,.021,.018),Color("f3f5f5"))
	row=fold(row,rim(dent+Vector2(.031,.005),.024,.014,.011,.016))
	close_face(row,Color.WHITE,SHEET)
	var mid=Vector2(0,-.71)
	row=rim(Vector2(0,-.765),HALF.x,.575,0.,FRONT)
	row=fold(row,rim(mid,.352,.222,.025,FRONT))
	row=fold(row,rim(mid,.342,.212,.019,.046),Color("e4eaeb"))
	row=fold(row,rim(mid,.295,.181,.011,.046),Color("d1d8d7"))
	row=fold(row,rim(mid,.282,.168,.006,.034),EDGE,METAL)
	row=fold(row,rim(mid,.282,.168,.006,-.023),Color("38454b"),PAINT)
	close_face(row,Color("10181c"),PAINT)
	fins(Vector3(0,mid.y,.009),.567,7,.044)

func fins(at: Vector3,width: float,rows: int,pitch: float):
	# Inclined folded blades, with a downturned bright nose separated by
	# a real sightline into the dark well. No face closes the vent mouth.
	for i in rows:
		var p=at+Vector3.UP*(i-.5*(rows-1))*pitch
		box(p,Vector3(width,.006,.032),EDGE,METAL,Basis(Vector3.RIGHT,.47))
		box(p+Vector3(0,-.01,.014),Vector3(width,.011,.006),POLISH,METAL)

func fastener(at: Vector3,angle: float):
	rod(at,at+Vector3.BACK*.002,.012,SHADOW,PAINT,12)
	rod(at+Vector3.BACK*.002,at+Vector3.BACK*.005,.0095,POLISH,METAL,12)
	box(at+Vector3.BACK*.005,Vector3(.012,.002,.001),SHADOW,PAINT,Basis(Vector3.BACK,angle))

func hardware():
	# Rubber and a folded steel guard on the meeting edge. Neither crosses
	# the stock silhouette, even when the leaves are only 10 mm apart.
	soft(Vector3(-side*.664,0,.036),Vector3(.04,2.666,.04),.014,SHADOW)
	box(Vector3(-side*.635,0,.042),Vector3(.022,2.665,.014),EDGE,METAL)
	rod(Vector3(-side*.626,-1.332,.048),Vector3(-side*.626,1.332,.048),.004,POLISH,METAL)
	rod(Vector3(-side*.667,-1.332,.053),Vector3(-side*.667,1.332,.053),.004,Color("3d4647"),PAINT)
	for x in [-1,1]:
		for y in [-1,1]:
			fastener(Vector3(.318*x,-.71+.173*y,.046),x*.62+y*.81+side*.42)
		fastener(Vector3(.53*x,-1.178,FRONT),side*.31+x*.64)
	box(Vector3(0,-1.062,.039),Vector3(1.217,.023,.008),SHADOW)
	box(Vector3(0,-1.073,.043),Vector3(1.217,.011,.009),EDGE,METAL,Basis(Vector3.RIGHT,-.31))
	# Same brass rule and four diagonal marks as the original warning.
	box(Vector3(0,-.308,.046),Vector3(1.217,.016,.017),HATCH)
	for i in 4:
		box(Vector3(side*(.258+i*.083),-.186,.059),Vector3(.036,.146,.007),HATCH,PAINT,Basis(Vector3.BACK,side*.41))
