extends "res://scripts/campaign/residential_mesh.gd"
## Two rubber plants in the bay and a trailing peperomia by the stairs.
## No billboards: the same creases and curled backs show up from the yard.
const GLAZED=5
const BLADE=6
const RIND=Color("7f8d48")
const ROOT=Color("5f5639")
const BROWN=Color("67472f")
const BLUE=Color("567574")
const POTS=[
	["Plants",Vector3(-.056,.458,6.848),1.,.2],
	["Plants_01",Vector3(5.434,.458,6.866),1.,1.93],
	["Plants_03",Vector3(-2.931,3.784,2.229),.743,3.21]]

static func fit(home: Node3D,visual: Node3D,layer: int):
	for row in POTS:
		var plant=new()
		plant.vessel(row[0]=="Plants_03")
		if row[0]=="Plants_03": plant.cascade()
		else: plant.grow(row[3])
		var item=plant.mount(home,"Planter_"+row[0],layer,14)
		item.transform=Transform3D(Basis(Vector3.UP,row[3]).scaled(Vector3.ONE*row[2]),row[1])
		visual.get_node(row[0]).hide()

func surface(finish: int) -> StandardMaterial3D:
	if finish==BLADE:
		var leaf=super.surface(PAINT)
		leaf.albedo_texture=preload("res://assets/fieldwork/rubber_leaf.png")
		leaf.texture_repeat=false
		leaf.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		leaf.roughness=.455; leaf.metallic_specular=.34
		leaf.cull_mode=BaseMaterial3D.CULL_DISABLED
		return leaf
	if finish==GLAZED:
		var pot=super.surface(GLAZE)
		pot.albedo_texture=preload("res://assets/fieldwork/rain_limewash.png")
		pot.uv1_triplanar=true; pot.uv1_scale=Vector3.ONE*1.16
		pot.albedo_color=Color(1.55,1.64,1.68); pot.roughness=.397
		return pot
	return super.surface(finish)

func vessel(short: bool):
	var foot=Color("9c6442")
	turn(Vector3.ZERO,[Vector2(.239,0),Vector2(.269,.009),Vector2(.293,.043),
		Vector2(.295,.063),Vector2(.276,.063),Vector2(.25,.033),Vector2(0,.033)],foot,GLAZED,36)
	var scale_y=.78 if short else 1.
	pose=Transform3D(Basis.from_scale(Vector3(1,scale_y,1)),Vector3.UP*.033)
	turn(Vector3.ZERO,[Vector2(.201,0),Vector2(.223,.016),Vector2(.248,.074),
		Vector2(.289,.266),Vector2(.318,.499),Vector2(.316,.525),
		Vector2(.301,.567),Vector2(.306,.586),Vector2(.303,.598),Vector2(.281,.598),Vector2(.279,.546)],
		BLUE if short else IVORY,GLAZED,40)
	for y in [.484,.522,.583]:
		var r=.311 if y>.54 else .317
		turn(Vector3.ZERO,[Vector2(r-.003,y-.01),Vector2(r+.003,y-.006),
			Vector2(r+.004,y+.006),Vector2(r-.004,y+.012)],IVORY if short else BLUE,GLAZE,40)
	for i in 24:
		var a=TAU*i/24.
		var p=Vector3(sin(a),0,cos(a))
		var axis=Basis(Vector3.UP,a)*Basis(Vector3.RIGHT,.165)
		soft(p*.289+Vector3.UP*.286,Vector3(.027,.324-.054*(i%2),.014),.006,
			BLUE if short else Color("c6b8a1"),GLAZED,axis,.014)
	turn(Vector3.UP*.547,[Vector2(.294,0),Vector2(.204,.022),Vector2(0,.016)],Color("34261e"),PAINT,32)
	for i in 41:
		var p=Vector3(sin(i*2.4),0,cos(i*2.4))*.041*sqrt(i)
		var r=.011+.004*sin(i*4.3)
		turn(p+Vector3.UP*.56,[Vector2(r,0),Vector2(r*.6,r),Vector2(0,r)],BROWN.lerp(ROOT,.45+.38*sin(i)),PAINT,6)
	pose=Transform3D.IDENTITY

func leaf(pos: Vector3,rot: Basis,length: float,width: float,drop: float,tint: Color):
	# Darker base, broad shoulders, narrow ochre tip. Radial crease and
	# subtler secondaries are in the surface, not drawn onto a billboard.
	use(BLADE)
	# The folded lamina follows the scanned rib, stem to tip. Vary its
	# crop, reflect across the midrib and let the oldest margins yellow.
	var crop=.074+.066*cos(pos.z*15.+pos.x*13.)
	var side=1. if pos.x<0. else -1.
	var dye=Color("99c3ed").lerp(Color("f5f1d6"),smoothstep(.28,.72,tint.g))
	if tint.r>.66: dye=Color("fc9963")
	for row in 11:
		var q=row*.1
		var crest=sin(PI*q)
		var breadth=width*(.068+.932*pow(maxf(0,crest),.733))*(.851+.248*q)
		var line=Vector3(q*length,-drop*q*q,.076*crest*length)
		var slope=Vector3(length,-2*drop*q,.076*PI*cos(PI*q)*length)
		for cut in [-1.,-.62,-.034,.034,.62,1.]:
			var curl=absf(cut)*(.18+.053*cos(row*2.17+cut))
			var depth=breadth*(curl-.114*absf(cut)*q)
			var p=line+Vector3(0,depth,breadth*cut)
			var normal=Vector3(0,signf(cut)*.163,1.).cross(slope).normalized()
			var color=dye.darkened(.135*(1.-q)+.051*cut)
			if absf(cut)>.9: color=color.lerp(Color("edbd89"),smoothstep(.51,1.,q))
			tool.set_uv(Vector2(crop+q*(.992-crop),.5+side*.474*cut*breadth/width))
			point(pos+rot*p,rot*normal,color)
		if row: join(count-12,6,false)

func grow(offset: float):
	for stem in 4:
		var yaw=TAU*stem/4.+offset*.371
		var size=[1.015,.749,.878,.469][stem]
		var at=Vector3(.059*sin(yaw),.58,.059*cos(yaw))
		var light=Vector3(.056,0,.005)
		var count_leaves=9 if stem<3 else 5
		for i in count_leaves:
			var t=i/float(count_leaves)
			var next=at+Vector3(0,size/count_leaves,0)+light.rotated(Vector3.UP,yaw+2.*t)*(.74-.43*t)
			rod(at,next,.015-.009*t,ROOT.lerp(RIND,t),PAINT,8)
			rod(next+(at-next)*.07,next,.016-.009*t,BROWN,PAINT,8)
			var a=yaw+.13+i*2.37
			var frame=Basis(Vector3.UP,a)*Basis(Vector3.BACK,.356+.525*t)
			var base=next+frame.x*.09
			rod(next,base,.005,RIND,PAINT,7)
			var tint=Color("264938").lerp(Color("819137"),.104+.44*t+.106*sin(i*6.76+offset))
			leaf(base,frame*Basis(Vector3.RIGHT,.332*sin(i)),.27-.057*t,.083+.009*cos(a),.196-.131*t,tint)
			at=next
		var end=at+Vector3(.03,.127,.009)
		rod(at,end,.009,RIND,PAINT,9)
		leaf(at+Vector3.UP*.038,Basis(Vector3.UP,yaw)*Basis(Vector3.BACK,1.33),.134,.022,.022,Color("b67a3f"))

func cascade():
	for i in 19:
		var yaw=Basis(Vector3.UP,2.4*i)
		var base=Vector3.UP*.458
		for j in (6 if i%4==0 else 3):
			var shoot=yaw*Vector3(.102,.18-.085*j+.004*(i%3),.04*sin(i+j))
			if j>=3: shoot=yaw*Vector3(.036,-.103,.012*cos(i+j))
			var top=base+shoot
			rod(base,top,.005,RIND,PAINT,6)
			var frame=yaw*Basis(Vector3.UP,.606 if j%2==0 else -.79)*Basis(Vector3.BACK,.745-.317*j)
			var tint=Color("277247").lerp(Color("98ae43"),.54+.41*sin(i+j))
			leaf(top,frame,.196+.027*cos(i),.081,.074,tint)
			base=top
