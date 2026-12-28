extends "res://scripts/campaign/walnut_cases.gd"
## House A, looking *out* of the dormer. +Z runs from the lip of the
## convector back to the glass. Depth 0 is also the collision plane.
const Moss=Color("44685b")
const Felt=Color("8bac99")
const Porcelain=Color("e7d7b9")
const Cinder=Color("282521")
const Pewter=Color("616259")
const Hasp=Color("a87542")
const REAR=5
var render_from_bench: Transform3D

func surface(finish:int) -> StandardMaterial3D:
	if finish==REAR:
		var shell=super.surface(PAINT)
		shell.resource_name="PlasterWhite"
		return shell
	var mat=super.surface(finish)
	if finish==CLOTH:
		mat.uv1_triplanar=false
		mat.uv1_scale=Vector3.ONE
		mat.normal_scale=.223
	return mat

func point(p:Vector3,n:Vector3,c:Color):
	if tool==sections.get(CLOTH): tool.set_uv(Vector2(p.x,p.z+p.y)*1.074)
	super.point(p,n,c)

func fitted(body:MeshInstance3D) -> ArrayMesh:
	var bounds=body.transform*body.mesh.get_aabb()
	var start=Vector3(bounds.get_center().x,bounds.position.y,bounds.position.z)
	render_from_bench=body.transform.affine_inverse()*Transform3D(Basis.IDENTITY,start)
	pose=render_from_bench
	var w=bounds.size.x
	var depth=bounds.size.z
	# The last return is part of the outer plaster. Do not allow daylight
	# to leak under the frame or use walnut for the underside outdoors.
	box(Vector3(0,bounds.size.y*.5,depth-.012),Vector3(w,bounds.size.y,.024),Color("ccc9c0"),REAR)
	box(Vector3(0,.348,.546),Vector3(w,.583,.957),Cinder,WOOD)
	box(Vector3(0,.058,.528),Vector3(w,.116,1.013),OIL,WOOD)
	box(Vector3(0,.051,.025),Vector3(w,.076,.03),RAIL,WOOD)
	box(Vector3(0,.122,.031),Vector3(w,.065,.028),HONEY,WOOD)
	box(Vector3(0,.106,.017),Vector3(w,.012,.01),REBATE,WOOD)
	box(Vector3(0,.555,.028),Vector3(w,.061,.032),RAIL,WOOD)
	soft(Vector3(0,.621,.516),Vector3(w,.072,1.032),.021,HONEY,WOOD,Basis.IDENTITY,.009)
	box(Vector3(0,.591,.005),Vector3(w-.02,.013,.006),OIL,WOOD)
	box(Vector3(0,.604,.007),Vector3(w-.01,.005,.01),GILT,METAL)
	for side in [-1,1]:
		upright=true
		box(Vector3(side*1.094,.343,.04),Vector3(.039,.417,.039),RAIL,WOOD)
		for x in [.604,1.039]:
			box(Vector3(x*side,.341,.037),Vector3(.074,.481,.052),RAIL,WOOD)
			box(Vector3((x-.014)*side,.338,.012),Vector3(.009,.425,.006),SAP,WOOD)
			for y in [.142,.539]:
				var at=Vector3(side*x,y,.013)
				rod(at,at+Vector3.FORWARD*.008,.009,GILT,METAL)
		upright=false
		vent(side)
	radiator()
	slipcover(depth)
	for finish in [WOOD,CLOTH]: sections[finish].generate_tangents()
	var mesh=bake()
	for i in sections.size():
		mesh.surface_set_name(i,{WOOD:"Apron",CLOTH:"Seat",REAR:"PlasterWhite",METAL:"Iron",PAINT:"Enamel"}[sections.keys()[i]])
	return mesh

func vent(side:int):
	var x=.822*side
	box(Vector3(x,.34,.062),Vector3(.397,.411,.025),OIL,WOOD)
	for i in 9:
		var y=.166+.0417*i
		box(Vector3(x,y,.041),Vector3(.365,.034,.033),HONEY,WOOD,Basis(Vector3.RIGHT,.49))
		box(Vector3(x,y+.005,.019),Vector3(.365,.007,.008),RAIL,WOOD)
	box(Vector3(x,.54,.008),Vector3(.121,.027,.006),Hasp,METAL)
	for i in 6:
		box(Vector3(x+(i-2.5)*.014,.54,.004),Vector3(.006,.011 if i!=2 else .007,.003),OIL,METAL)
	for end in [-1,1]:
		box(Vector3(x+.047*end,.54,.004),Vector3(.006,.006,.004),GILT,METAL)

func radiator():
	# The cores are cast in one length with a darker hollow between each.
	# Rounded lobes at either end pick up the window under a raking light.
	for y in [.179,.495]:
		rod(Vector3(-.565,y,.053),Vector3(.514,y,.053),.027,Pewter,METAL)
	for i in 16:
		var x=-.519+.061*i
		var tone=Porcelain.darkened(.09+.037*sin(i*4.7))
		column(x,tone)
	# Drain cock, stem, pressed steel handwheel with a dished brass nut.
	var center=Vector3(.48,.368,.018)
	var valve=Color("903c25")
	rod(Vector3(.482,.147,.046),Vector3(.482,.501,.046),.019,Hasp,METAL)
	for y in [.207,.323,.415]:
		rod(Vector3(.482,y,.046),Vector3(.482,y+.027,.046),.029,GILT,METAL,6)
	rod(center+Vector3.BACK*.055,center,.031,Hasp,METAL,6)
	var ring=PackedVector3Array()
	for j in 37:
		var angle=TAU*j/36.
		var arm=Vector3(cos(angle),sin(angle),0)
		ring.append(center+arm*(.063+.005*cos(6.*angle)))
		if j%6==0 and j<36: rod(center,center+arm*.064,.005,valve,PAINT)
	sweep(ring,.009,valve,PAINT)
	rod(center+Vector3.BACK*.01,center+Vector3.FORWARD*.014,.018,BRASS,METAL,6)
	rod(center+Vector3.FORWARD*.014,center+Vector3.FORWARD*.016,.008,Cinder,METAL,8)

func column(x:float,tint:Color):
	use(PAINT)
	# A pressed rib. The hidden backs would sit inside the black plenum.
	var arc=[[-.026,.067,-.87,.44],[-.023,.026,-.95,.84],[-.016,.013,-.64,1.],
		[.016,.013,.61,.98],[.023,.026,.95,.76],[.026,.067,.86,.43]]
	var end=[[.154,.076,-.91,.92],[.181,.017,-.66,.89],[.203,0.,-.2,1.],
		[.221,0.,.2,1.],[.238,.006,.12,.94],[.436,.006,-.15,.98],[.45,0.,-.26,1.],
		[.475,0.,.16,1.],[.493,.018,.63,.89],[.52,.072,.94,.75]]
	for j in end.size():
		var e=end[j]
		for c in arc:
			var n=Vector3(c[2],e[2],-sqrt(maxf(.01,1.-c[2]*c[2]-e[2]*e[2]))).normalized()
			point(Vector3(x+c[0],e[0],c[1]+e[1]),n,tint.darkened(1.-e[3]*c[3]))
		if j: join(count-arc.size()*2,arc.size(),false)
	box(Vector3(x,.335,.017),Vector3(.009,.228,.008),tint.lightened(.22),PAINT)

func slipcover(depth:float):
	var welt=Color("ddaa62")
	var cover=Felt.lerp(Porcelain,.29)
	var width=2.185
	soft(Vector3(0,.7,.528),Vector3(width,.087,.97),.036,cover,CLOTH,Basis.IDENTITY,.023)
	# Ticking, binding, piped seam. Stop before the plaster at the back.
	for top in [.672,.721]:
		var cord=PackedVector3Array()
		for end in [1,-1]:
			var pivot=Vector3(end*(width*.5-.036),top,.079)
			if end==1: cord.append(pivot+Vector3(.036,0,.291))
			for i in 7:
				var a=(i if end==1 else 6-i)*PI/12.
				cord.append(pivot+Vector3(end*cos(a),0,-sin(a))*.036)
			if end==-1: cord.append(pivot+Vector3(-.036,0,.291))
		sweep(cord,.004,welt,CLOTH)
	for side in [-1,1]:
		for j in 4:
			var wide=[.019,.014,.051,.011][j]
			var x=side*(.737+[0.,.03,.074,.122][j])
			var color=[Moss,IVORY,Moss,Moss][j]
			box(Vector3(x,.744,.533),Vector3(wide,.002,depth-.135),color,CLOTH)
			box(Vector3(x,.7,.043),Vector3(wide,.04,.003),color,CLOTH)
			box(Vector3(x,.734,.051),Vector3(wide,.032,.007),color,CLOTH,Basis(Vector3.RIGHT,.787))
