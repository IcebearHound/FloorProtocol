extends "res://scripts/campaign/river_imprint.gd"
## The story case stays on the ottoman. Each other seat is one cushion,
## never the empty air in the elbow of the sectional. House A metres.
const PAIR="Armchair_15_001"
const CORNER="Armchair_17_001"
const FLOOR=.454
const CASE="Armchair_19_002"
# Cushion centre, finished size, front yaw.
const SEATS={
	PAIR:[
		[Vector3(3.535,.899,2.789),Vector3(.877,.196,.652),PI],
		[Vector3(4.426,.899,2.789),Vector3(.877,.196,.652),PI]],
	CORNER:[
		[Vector3(2.434,.856,5.361),Vector3(.786,.216,.781),-PI/2],
		[Vector3(3.208,.856,6.159),Vector3(.715,.216,.777),0.],
		[Vector3(3.974,.856,6.159),Vector3(.786,.216,.777),0.],
		[Vector3(2.434,.856,6.159),Vector3(.79,.216,.777),-PI/4],
		[Vector3(2.434,.856,4.607),Vector3(.786,.216,.711),-PI/2]]
}
const TWEED=preload("res://huaiyin_v6/assets/house/Fabric.jpg")
const MAPLE=Color("975837")
const COCOA=Color("673620")
const FLAX=Color("ebc698")
const PIPING=Color("b89164")
const SAGE=Color("649e91")
const PERSIMMON=Color("bd603e")
const PLY=36
const NAP=5
const SACK=6

static func fit(home: Node3D,visual: Node3D):
	for key in [PAIR,CORNER,CASE]:
		var shell=visual.get_node(key) as MeshInstance3D
		var b=new()
		b.pose=shell.global_transform.affine_inverse()*home.global_transform
		if key==PAIR: b.pair()
		elif key==CORNER: b.corner()
		else: b.archive()
		for i in shell.mesh.get_surface_count(): shell.set_surface_override_material(i,null)
		shell.mesh=b.bake()
		shell.set_meta("home_receiver_mesh",shell.mesh)
	visual.get_node("Fried_Foods_001").hide()
	visual.get_node("Magazines").hide()

func surface(finish: int) -> StandardMaterial3D:
	var mat=super.surface(CLOTH if finish in [NAP,SACK] else finish)
	if finish in [NAP,SACK,WOOD]:
		mat.uv1_world_triplanar=true
		if finish==NAP:
			mat.albedo_texture=TWEED; mat.albedo_color=Color.WHITE
			mat.normal_enabled=false; mat.uv1_scale=Vector3.ONE*1.27
			mat.resource_name="Fabric_15"
	return mat

func legs(origin: Vector3,extents: Vector2,foot=FLOOR):
	for s in [-1.,1.]:
		for k in [-1.,1.]:
			var p=Vector3(origin.x+s*extents.x,foot,origin.z+k*extents.y)
			turn(p,[Vector2(.032,0),Vector2(.031,.033),Vector2(.039,.102),
				Vector2(.058,.127),Vector2(.058,.164)],MAPLE,WOOD,10)
			turn(p,[Vector2(.033,.001),Vector2(.034,.037),Vector2(.03,.039)],BRASS,METAL,10)

func pair():
	# Undercarriage, fabric, then hardware. Keep the herringbone in
	# surface 1 on the retained source as well as in the security feeds.
	soft(Vector3(3.982,.609,2.661),Vector3(2.076,.063,.86),.044,MAPLE,WOOD)
	soft(Vector3(3.982,.716,2.661),Vector3(2.099,.187,.882),.066,Color("c8b8b1"),NAP,Basis.IDENTITY,.047)
	legs(Vector3(3.982,0,2.661),Vector2(.92,.34),.443)
	soft(Vector3(3.982,1.034,2.302),Vector3(2.074,.773,.169),.058,IVORY,NAP,Basis.IDENTITY,.051)
	for s in [-1.,1.]:
		var arm=Vector3(3.982+.969*s,.95,2.689)
		soft(arm,Vector3(.167,.401,.849),.071,IVORY,NAP,Basis.IDENTITY,.052)
		soft(arm+Vector3.UP*.186,Vector3(.171,.009,.833),.066,PIPING,SACK)
		soft(arm+Vector3.UP*.207,Vector3(.176,.041,.855),.067,MAPLE,WOOD)
		soft(arm+Vector3(0,-.066,.42),Vector3(.089,.17,.012),.004,MAPLE,WOOD)
		for h in [-.117,-.027]:
			rod(arm+Vector3(0,h,.419),arm+Vector3(0,h,.431),.008,BRASS)
	for row in SEATS[PAIR]:
		pad(row[0],row[1])
		pad(Vector3(row[0].x,1.211,2.418),Vector3(.878,.221,.549),Basis(Vector3.RIGHT,1.435),IVORY,NAP,true)
	pad(Vector3(3.282,1.176,2.627),Vector3(.367,.149,.394),Basis(Vector3.UP,.22)*Basis(Vector3.RIGHT,1.28),PERSIMMON,SACK,true)
	pad(Vector3(4.714,1.18,2.627),Vector3(.367,.147,.401),Basis(Vector3.UP,-.33)*Basis(Vector3.RIGHT,1.36),SAGE,SACK,true)

func corner():
	for i in 2:
		var at=Vector3(3.096,.681,6.237) if i==0 else Vector3(2.338,.681,4.93)
		var span=Vector3(2.554,.164,1.051) if i==0 else Vector3(1.026,.164,1.526)
		soft(at-Vector3.UP*.074,span*Vector3(.974,.232,.975),.055,MAPLE,WOOD)
		soft(at,span,.042,Color("d6c4b7"),NAP,Basis.IDENTITY,.026)
		legs(at,Vector2(span.x,span.z)*.5-Vector2(.124,.121))
	soft(Vector3(3.099,.941,6.669),Vector3(2.56,.677,.198),.075,IVORY,NAP,Basis.IDENTITY,.063)
	soft(Vector3(1.924,.941,5.456),Vector3(.206,.677,2.566),.075,IVORY,NAP,Basis.IDENTITY,.063)
	soft(Vector3(2.42,.932,4.217),Vector3(.807,.286,.108),.048,IVORY,NAP,Basis.IDENTITY,.041)
	soft(Vector3(2.42,1.066,4.222),Vector3(.809,.021,.135),.041,MAPLE,WOOD)
	for row in SEATS[CORNER]: pad(row[0],row[1])
	for i in 3:
		pad(Vector3(2.451+i*.766,1.211,6.544),Vector3(.756,.206,.556),Basis(Vector3.RIGHT,-1.416),IVORY,NAP,true)
		pad(Vector3(2.021,1.211,4.566+i*.744),Vector3(.731,.206,.554),Basis(Vector3.UP,PI/2)*Basis(Vector3.RIGHT,1.414),IVORY,NAP,true)
	pad(Vector3(4.032,1.142,6.269),Vector3(.365,.157,.388),Basis(Vector3.UP,-2.92)*Basis(Vector3.RIGHT,1.307),FLAX,SACK,true)
	# Keep a clear place to sit at the corner.
	pad(Vector3(2.242,1.14,6.314),Vector3(.396,.169,.413),Basis(Vector3.UP,2.378)*Basis(Vector3.RIGHT,1.263),PERSIMMON,SACK,true)

func archive():
	# The top of the two issues is also the bottom of the story archive.
	legs(Vector3(4.023,0,4.573),Vector2(.299,.301),.441)
	soft(Vector3(4.023,.674,4.573),Vector3(.762,.344,.761),.061,IVORY,NAP,Basis.IDENTITY,.031)
	soft(Vector3(4.023,.542,4.573),Vector3(.766,.049,.764),.071,MAPLE,WOOD)
	pad(Vector3(4.023,.891,4.573),Vector3(.768,.157,.764))
	var top=Vector3(4.037,.97,4.597)
	soft(top+Vector3.UP*.006,Vector3(.661,.013,.568),.024,COCOA,WOOD,Basis(Vector3.UP,.061))
	for i in 2:
		var rot=Basis(Vector3.UP,.061 if i==0 else -.109)
		var p=top+Vector3(.021*i,.016+i*.0065,-.014*i)
		box(p,Vector3(.445,.006,.503),IVORY,PAINT,rot)
		box(p+Vector3.UP*.003,Vector3(.449,.001,.504),SAGE if i==0 else PERSIMMON,PAINT,rot)
		issue(p+rot*Vector3(-.009,.0042,0),Vector2(.417,.497),i==1,rot)
		box(p+rot*Vector3(.217,0,0),Vector3(.019,.008,.505),PIPING,SACK,rot)

# Dense only along the welts. Relax the foam between the centres of
# the springs. The sharply creased, lighter band runs around the sides.
func pad(at: Vector3,span: Vector3,rot:=Basis.IDENTITY,tint:=Color.WHITE,finish:=NAP,button:=false):
	use(finish)
	var h=span*.5
	var sections=[
		Vector2(.26,-.99),Vector2(.74,-.93),Vector2(.908,-.856),Vector2(.963,-.69),
		Vector2(.982,-.59),Vector2(.996,-.58),Vector2(.997,-.531),Vector2(.987,-.512),
		Vector2(1.,-.146),Vector2(1.,.148),Vector2(.987,.535),
		Vector2(.999,.549),Vector2(.998,.599),Vector2(.982,.624),Vector2(.963,.708),
		Vector2(.901,.887),Vector2(.713,.952),Vector2(.486,.991),
		Vector2(.32,1.),Vector2(.208,.997),Vector2(.137,.989),Vector2(.062,.991)]
	var dirs=[]
	for j in PLY:
		var a=TAU*j/PLY
		var x=cos(a); var z=sin(a)
		var d=pow(pow(x,8.)+pow(z,8.),-.125)
		dirs.append(Vector3(x*d,cos(7.*a+at.x*4.)*.013+.009*sin(14.*a),z*d))
	var start=count
	for i in sections.size():
		var profile=sections[i]
		var slope=sections[mini(i+1,sections.size()-1)]-sections[maxi(i-1,0)]
		var seam=i in [5,6,11,12]
		var weight=1.-smoothstep(.062,.36,profile.x)
		var dart=weight if i>16 and button else 0.
		for j in PLY:
			var d=dirs[j]
			var crease=d.y*.68*profile.x*(.29 if seam else 1.)
			var y=h.y*(profile.y+crease*2.)-dart*.027
			var p=Vector3(d.x*h.x*(profile.x+crease*.36),y,d.z*h.z*(profile.x+crease*.36))
			var radial=Vector3(pow(d.x,7.)*h.z,0,pow(d.z,7.)*h.x).normalized()
			var t=slope.y*h.y-.029*dart
			var n=(radial*t-Vector3.UP*(slope.x*minf(h.x,h.z))).normalized()
			var color=PIPING if seam else tint.darkened(clampf(.065-profile.y*.064+dart*.39,0.,.55))
			point(at+rot*p,rot*n,color)
		if i: join(count-PLY*2,PLY)
	cap(start,PLY,false); cap(count-PLY,PLY,true)
	if button:
		var center=at+rot.y*(h.y-.027)
		rod(center-rot.y*.002,center+rot.y*.009,.014,BRASS,METAL,12)
		rod(center+rot.y*.009,center+rot.y*.01,.011,tint.darkened(.13),finish,12)
