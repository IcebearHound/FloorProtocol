extends RefCounted
## Cut and fold each flower at three scales. One opaque indexed surface per
## cultivar; the levels share the same crown, root, aperture and wind bend.
## In planting coordinates Y is height, RADIUS is the full recorded radius.
const RADIUS=.21
const UP=Vector3.UP
const RIGHT=Vector3.RIGHT
const BLACK=Color("2f4936")
const BARK=Color("635039")
const SAGE=Color("688056")
const LAKE=Color("426345")
const MOSS=Color("92a569")
const YOLK=Color("e2a542")
const SMALL=["snapdragon","stock","gypsophila","feverfew"]
var verts=PackedVector3Array()
var normals=PackedVector3Array()
var shades=PackedColorArray()
var uv=PackedVector2Array()
var indices=[PackedInt32Array(),PackedInt32Array(),PackedInt32Array()]
var tier: int
var kind: String
var stem_colour: Color
var main_bend: Vector3

func point(pos: Vector3,n: Vector3,tone: Color,u:=0.,v:=0.,surface:=.0):
	verts.append(pos)
	normals.append(n.normalized())
	tone.a=surface
	shades.append(tone)
	uv.append(Vector2(u,v))

func face(a: int,b: int,c: int):
	indices[tier].append(a)
	indices[tier].append(b)
	indices[tier].append(c)

func quad(a: int,b: int,c: int,d: int):
	face(a,b,c)
	face(c,d,a)

func spoke(a: float) -> Vector3:
	return Vector3(cos(a),0,sin(a))

func rod(a: Vector3,b: Vector3,r: float,r_end: float,shade: Color):
	var axis=a.direction_to(b)
	var side=axis.cross(RIGHT if absf(axis.x)<.93 else UP).normalized()
	if tier==2:
		# Two orthogonal ribbons keep a subpixel stalk from vanishing
		# edge-on. The crown above them still has volume from every side.
		for strip in [side,axis.cross(side)]:
			var edge=verts.size()
			point(a-strip*r,strip,shade.darkened(.116))
			point(a+strip*r,-strip,shade.darkened(.116))
			point(b+strip*r_end,-strip,shade)
			point(b-strip*r_end,strip,shade)
			quad(edge,edge+1,edge+2,edge+3)
		return
	var n=5 if tier==0 else 3
	var first=verts.size()
	for i in n:
		var normal=side.rotated(axis,TAU*i/n)
		point(a+normal*r,normal,shade.darkened(.19))
		point(b+normal*r_end,normal,shade)
	for i in n:
		var x=first+2*i
		var y=first+2*((i+1)%n)
		quad(x,x+1,y+1,y)

func seed_pod(origin: Vector3,r: float,h: float,colour: Color,petal:=false,axis:=UP):
	var side=axis.cross(RIGHT if absf(axis.x)<.85 else UP).normalized()
	var n=7 if tier==0 else (5 if tier==1 else 3)
	if kind=="gypsophila": n=4 if tier==0 else 3
	var begin=verts.size()
	var code=1. if petal else .0
	point(origin,axis,colour.darkened(.62),0.,0.,code)
	for j in n:
		var normal=side.rotated(axis,TAU*j/n)
		point(origin+axis*h*.637+normal*r,normal+axis*.28,colour,.84,.66,code)
	point(origin+axis*h,axis,colour.lightened(.085),.0,1.,code)
	for j in n:
		var x=begin+1+j
		var y=begin+1+((j+1)%n)
		face(begin,x,y)
		face(begin+n+1,y,x)

func stem(y: float) -> Vector3:
	return UP*y+main_bend*y*(y-.34)+spoke(2.18)*sin(5.4*y)*.017

# The deeply creased dorsal ridge catches a different light on each half.
func leaf(at: Vector3,angle: float,reach: float,rise: float,width: float,green: Color,teeth:=0.):
	var along=spoke(angle)
	var axis=along.cross(UP)
	var n=(7 if teeth>0. else 5) if tier==0 else (3 if tier==1 else 1)
	if tier==2:
		var first=verts.size()
		var center=at+along*reach*.59+UP*(rise*.55+.03)
		var normal=UP-along*(rise/maxf(reach,.03))
		point(at,normal,BLACK)
		point(center-axis*width,normal-axis*.44,green,-1.,.5,.39)
		point(at+along*reach+UP*rise,normal,green.lightened(.1),0.,1.,.39)
		point(center+axis*width,normal+axis*.44,green,1.,.5,.39)
		quad(first,first+1,first+2,first+3)
		return
	var depth=reach*.29+.012
	var start=verts.size()
	for j in n+1:
		var t=float(j)/n
		var shoulder=pow(sin(t*PI)*.999+.001,.62)
		if j%2==0: shoulder*=1.-teeth
		var p=at+along*t*reach+UP*(rise*t+sin(PI*t)*depth)
		var tangent=along*reach+UP*(rise+cos(PI*t)*PI*depth)
		var normal=axis.cross(tangent).normalized()
		var colour=BLACK.lerp(green,.22+.78*t)
		for u in [-1.,0.,1.]:
			var edge=absf(u)
			var ridge=width*shoulder
			var pos=p+ridge*(axis*u+UP*(.271*edge+t*u*.46))
			point(pos,normal-axis*(.63*u+.24*t),colour.lightened(.056*(1.-edge)),u,t,.39)
		if j==0: continue
		var z=start+j*3
		for k in [z,z+1]: quad(k-3,k-2,k+1,k)

func leaves():
	var slender=kind in ["carnation","stock","snapdragon","gypsophila"]
	var base=kind=="freesia"
	var count=11 if slender else (7 if base else 8)
	if kind=="rose": count=5
	for i in count:
		var t=i/float(count)
		var y=.137+.626*t
		var angle=i*2.39996+.417
		var spread=.945+.079*sin(t*21.)
		var green=LAKE.lerp(SAGE,t*.81).lerp(MOSS,.162*float((i*7)%3))
		if tier==2 and i%3!=0: continue
		if tier==1 and i%2==1 and kind in SMALL: continue
		if base:
			leaf(stem(.073),angle,(.085+.058*sin(i*3.87))*spread,.48+.237*cos(i*1.21),.023,green)
		elif slender:
			var extent=(1.-.52*t)*spread
			leaf(stem(y),angle,.15*extent,.11*extent-.018,.023*extent,green)
			if tier==0: leaf(stem(y),angle+PI,.14*extent,.089*extent,.02*extent,green)
		else:
			var origin=stem(y)
			var dir=spoke(angle)
			var joint=origin+dir*.072+UP*(.019+.035*t)
			var length=.106*spread*(1.-.23*t)
			if tier==2:
				leaf(origin,angle,.164,.048,.048,green)
				continue
			rod(origin,joint,.006,.004,stem_colour)
			var width=.039 if kind=="rose" else .051
			var serration=.48 if kind=="feverfew" else .195
			leaf(joint,angle,length,.009+.02*t,width,green,serration)
			for sign_x in [-1.,1.]:
				leaf(joint,angle+sign_x*1.36,length*.76,.014,width*.79,green.darkened(.156),serration)

# A folded, pigmented membrane, not a card. The axis can be tilted for the
# drooping inflorescences. UVs run across the lip and along the veins.
func floret(o: Vector3,axis: Vector3,dir: Vector3,length: float,width: float,lift: float,cup: float,tint: float,frill:=0.):
	var side=axis.cross(dir)
	var b=verts.size()
	var front=(axis*length-dir*lift).normalized()
	if tier>0 or length<.034:
		point(o,front,Color(.49*tint,.0,.0),0.,0.,1.)
		point(o+dir*length*.681+side*width+axis*(lift*.74+cup),front-side*.27,Color(tint,.078,.0),1.,.67,1.)
		point(o+dir*length+axis*lift,front+dir*.126,Color(tint,.223,.0),0.,1.,1.)
		point(o+dir*length*.74-side*width+axis*(lift*.831+cup),front+side*.34,Color(.884*tint,.0,.0),-1.,.74,1.)
		quad(b,b+1,b+2,b+3)
		return
	var rows=5 if kind in ["rose","carnation","dahlia"] else 3
	var edge=6 if kind in ["rose","carnation"] else 2
	for i in rows+1:
		var t=i/float(rows)
		var expansion=.06+.91*sin(t*2.041)
		if kind=="dahlia": expansion=.084+sin(t*2.834)
		var base=o+dir*(length*t)+axis*(t*lift+cup*sin(t*PI))
		var tangent=(dir*length+axis*(lift+PI*cup*cos(PI*t))).normalized()
		var n=tangent.cross(side)
		for j in edge+1:
			var s=-1.+2.*j/edge
			var curl=t*t*s*s
			var bevel=cos(s*15.4+dir.z*2.38)*frill*t*t
			var radial=side*s*width*expansion
			var lip=(.12*curl+bevel)*length
			var p=base+radial+n*width*(s*s*.253+s*.138)*t-dir*lip
			var shade=tint*(.353+t*.647+s*.063)
			point(p,n-side*(s*.48+t*.194)+dir*(.25*curl+bevel),Color(shade,.172*t*t+.071*curl,.0),s,t,1.)
			if i==0 or j==0: continue
			var x=verts.size()-1
			quad(x-edge-2,x-edge-1,x,x-1)

func rosette(o: Vector3,axis: Vector3,r: float,petals: int,lift: float,width: float,arch: float,first: float,tint:=1.,frill:=0.):
	var zero=axis.cross(RIGHT if absf(axis.x)<.84 else UP).normalized()
	for i in petals:
		var spin=first+i*TAU/petals
		var d=zero.rotated(axis,spin)
		floret(o+d*r*.081,axis,d,r*(1.+.055*cos(spin*4.1)),r*width,lift+.028*r*cos(spin*2.),arch,tint*(.947+.081*sin(spin*1.32)),frill)

func corolla(o: Vector3,axis: Vector3,r: float):
	if tier==2:
		seed_pod(o,r*.87,r*.903,Color(.963,.079,.0),true,axis)
		return
	if tier==1:
		rosette(o,axis,r,8,r*.559,.41,-r*.02,.436)
		seed_pod(o+axis*.21*r,r*.64,r*.691,Color(.812,.196,.0),true,axis)
		return
	# The five pointed sepals clasp the foot of the flower.
	for i in 5:
		var side=spoke(i*TAU/5.+.183)
		var a=o-axis*.154*r
		var n=side.cross(axis)
		var p=verts.size()
		point(a,side,BLACK)
		point(a+(side*.41+n*.153+axis*.3)*r,side+n,LAKE)
		point(a+(side*.883+axis*.347)*r,side+axis,SAGE)
		point(a+(side*.41-n*.153+axis*.3)*r,side-n,LAKE)
		quad(p,p+1,p+2,p+3)
	match kind:
		"rose":
			# A broad outer cup and successive curls around a tight heart.
			rosette(o,axis,r,6,.03,.695,.025,.18,.878)
			rosette(o,axis,.79*r,6,.059,.736,.014,.734,.962)
			rosette(o+axis*.021,axis,.538*r,5,.061,.878,-.006,1.17,1.)
			rosette(o+axis*.035,axis,.317*r,4,.057,.96,-.004,.17,.829)
			seed_pod(o+axis*.049,.019,.045,Color(.59,.024,0),true,axis)
		"carnation":
			rosette(o,axis,r,8,.035,.58,.026,.26,.831,.118)
			rosette(o+axis*.016,axis,.818*r,7,.058,.76,.016,.61,.987,.132)
			rosette(o+axis*.037,axis,.557*r,8,.051,.718,.011,1.33,.923,.182)
			rosette(o+axis*.064,axis,.367*r,6,.043,.846,.005,.11,.97,.096)
			seed_pod(o+axis*.061,.018,.022,Color(.63,.12,0),true,axis)
		"dahlia":
			rosette(o,axis,r,17,.016,.209,.033,.223,.851)
			rosette(o+axis*.018,axis,.862*r,14,.045,.286,.025,.02,.999)
			rosette(o+axis*.03,axis,.682*r,12,.063,.307,.012,.215,1.)
			rosette(o+axis*.054,axis,.461*r,11,.048,.349,.01,.143,.886)
			rosette(o+axis*.079,axis,.261*r,8,.033,.481,.006,.296,.811)
			seed_pod(o+axis*.091,.021,.019,YOLK,false,axis)

func tall():
	var count=14 if kind=="snapdragon" else 11
	var size=.057 if kind=="snapdragon" else .047
	for i in count:
		var t=i/float(count)
		var y=.477+t*.449
		var a=i*2.39996
		var d=spoke(a)
		var axis=(UP*(.69+t*.66)+d).normalized()
		var r=size*(1.-.499*t)
		var o=stem(y)+d*.022
		if tier==2:
			if i%2==0: seed_pod(o-axis*.024,r*1.26,.078,Color(.91,.131,0),true,axis)
			continue
		rod(stem(y),o,.006,.004,LAKE)
		if t>.83:
			seed_pod(o,r*.652,r*1.53,Color(.874,.126,0),true,axis)
			continue
		if kind=="stock":
			rosette(o,axis,r,4,r*.78,.676,r*.21,a+.132)
			seed_pod(o+axis*r*.41,.009,.013,YOLK,false,axis)
		else:
			seed_pod(o,r*.664,r*1.42,Color(.719,.035,0),true,axis)
			var lip=o+axis*r*.81
			var up=axis.cross(spoke(a+PI*.5)).normalized()
			if up.y<0.: up=-up
			floret(lip,axis,up,r,r*.774,r*.6,r*.138,.934)
			floret(lip,axis,-up,r*.835,r*.791,r*.749,-r*.134,.816)
			seed_pod(lip+axis*r*.32,r*.21,r*.26,YOLK,false,axis)
	seed_pod(stem(.93),.022,.069,Color(.678,.118,0),true)

func wand():
	var base=stem(.718)
	var reach=spoke(1.37)
	var old=base
	for i in 7:
		var q=i/6.
		var joint=base+reach*.196*q+UP*(.082*q+.029*sin(q*PI))
		var d=spoke(1.37+(.98 if i%2==0 else -.98))
		var top=joint+d*.023+UP*.036
		var axis=(UP+d*.641).normalized()
		var size=.073*(1.-q*.514)
		if i>0: rod(old,joint,.006,.005,SAGE)
		old=joint
		if i>=5:
			seed_pod(top-axis*.028,.016,.062,Color(.963,.212,0),true,axis)
		elif tier==2:
			seed_pod(joint,size,size*1.525,Color(.918,.1,0),true,axis)
		else:
			rod(joint,top,.006,.005,LAKE)
			rosette(top,axis,size,6,size*1.392,.557,-.019,q)
			seed_pod(top+axis*size*.77,.017,.03,Color("fcad46"),false,axis)
			if tier==0:
				for j in 3:
					var tip=top+axis*size*1.38+spoke(2.098*j)*.012
					rod(top,tip,.003,.002,YOLK)
					seed_pod(tip,.004,.011,Color("b57534"))

func lace():
	var white=kind=="gypsophila"
	var sprays=(6 if tier==0 else 4) if white else (4 if tier<2 else 3)
	for i in sprays:
		var direction=spoke(i*2.39996)
		var t=i/float(sprays)
		var p=stem(.361+t*.29)
		var anchor=p+direction*(.116-.091*t)+UP*(.253+.012*cos(float(i)))
		if tier==2:
			rod(p,anchor,.004,.003,LAKE)
			seed_pod(anchor,.038,.087,Color(.737,.319,.0),true)
			continue
		rod(p,anchor,.0051,.0031,SAGE)
		if tier==0: leaf(p,i*2.39996-.143,.039,.032,.022,SAGE,.319)
		for j in ((4 if tier==0 else 3) if white else 1):
			var side=spoke(j*2.29+i*2.14)
			var end=anchor+UP*(.123-.024*j)+side*(.053 if white else .02)
			var axis=(UP+side*.415).normalized()
			rod(anchor,end,.0032,.0024,MOSS)
			if white:
				if tier==0: rosette(end,axis,.022,5,.014,.583,.007,.58)
				seed_pod(end,.014 if tier==0 else .022,.016,Color(.98,.079,.0),true,axis)
			else:
				rosette(end,axis,.054,12 if tier==0 else 7,.012,.27 if tier==0 else .435,.014,.23)
				seed_pod(end,.021,.022,YOLK,false,axis)

func stalk(top: float):
	var segments=[7,4,2][tier]
	var base=.009 if kind=="rose" else .0065
	for i in segments:
		var t=i/float(segments)
		var low=stem(t*top)
		var high=stem((i+1)*top/segments)
		rod(low,high,base*(1.-.32*t),base*(.921-.33*t),stem_colour.lerp(SAGE,t*.65))

func unfurl(root: Vector3):
	var axis=(UP+spoke(-.33)*.31).normalized()
	if tier==0 and kind=="rose":
		for j in 5:
			var angle=j*TAU/5.
			leaf(root,angle,.029,.033,.009,LAKE)
		rosette(root+axis*.024,axis,.027,4,.047,.916,.011,.45,.81)
		rosette(root+axis*.033,axis,.023,3,.049,.93,.004,.96,.95)
		seed_pod(root+axis*.051,.017,.031,Color(.784,.082,.0),true,axis)
	else:
		seed_pod(root,.027,.062,Color(.738,.084,.0),true,axis)

func cut(label: String) -> ArrayMesh:
	kind=label
	main_bend=spoke(2.61)*(.049 if kind in SMALL else .071)
	stem_colour=BARK if kind=="rose" else LAKE
	for lod in 3:
		tier=lod
		leaves()
		if tier<2:
			for i in (7 if tier==0 else 4):
				leaf(stem(.067),i*2.4,.137+.037*cos(i*2.1),.044+.03*sin(i*3.83),.031,SAGE)
		match kind:
			"gypsophila","feverfew":
				stalk(.678)
				lace()
			"stock","snapdragon":
				stalk(.946)
				tall()
			"freesia":
				stalk(.718)
				wand()
			_:
				stalk(.875)
				corolla(stem(.875),(UP+spoke(2.11)*.425).normalized(),.122 if kind=="dahlia" else .094)
				var at=stem(.616)
				var tip=at+spoke(-.33)*.08+UP*.118
				rod(at,tip,.006,.004,SAGE)
				unfurl(tip)
	var tall_y=.0
	var reach=.0
	for p in verts:
		tall_y=maxf(tall_y,p.y)
		reach=maxf(reach,Vector2(p.x,p.z).length())
	var factor=Vector3(RADIUS*.946/reach,1./tall_y,RADIUS*.946/reach)
	for i in verts.size():
		verts[i]=verts[i]*factor
		normals[i]=(normals[i]/factor).normalized()
	var data=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=verts
	data[Mesh.ARRAY_NORMAL]=normals
	data[Mesh.ARRAY_COLOR]=shades
	data[Mesh.ARRAY_TEX_UV]=uv
	data[Mesh.ARRAY_INDEX]=indices[0]
	var flower=ArrayMesh.new()
	flower.resource_name="槐荫里 · "+kind
	var lace_small=kind in ["gypsophila","feverfew"]
	var cuts={.00177:indices[1],.00538:indices[2]} if lace_small else {.0047:indices[1],.0138:indices[2]}
	flower.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data,[],cuts)
	print("BLOOM ",kind," triangles ",indices.map(func(path):return path.size()/3)," vertices ",verts.size()," bounds ",flower.get_aabb())
	return flower
