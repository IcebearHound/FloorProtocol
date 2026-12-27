extends "res://dev/lodge_joinery.gd"
## Pots, greenhouse stock and the two eave baskets. These go straight
## into the current bench / planting batch. No nodes per pot or stem.
const LEAVES=[Color("668943"),Color("457e46"),Color("4f7940"),Color("789f47"),Color("92a956")]
const BLOOM=[Color("ffbe40"),Color("f98534"),Color("f37561"),Color("ffeed4"),Color("e49caf")]

func pot(at: Vector3,r: float,full: bool) -> Vector3:
	var color=Color("cb6c4c").darkened(rng.randf_range(.0,.21))
	var profile=[Vector2(.602,0),Vector2(.926,1.04),Vector2(1.,1.053),Vector2(1.,1.299),Vector2(.865,1.33)]
	# Stop at the soil line on planted pots. Reserve an inside wall for empties.
	if not full: profile.append_array([Vector2(.8,.942),Vector2(.607,.19),Vector2(0,.19)])
	else: profile.append(Vector2(.851,1.17))
	for i in profile.size(): profile[i]*=r
	turn(at,profile,color,CLAY,16)
	if full: turn(at,[Vector2(.859,1.19)*r,Vector2(0,1.19)*r],Color("3c3225"),CLAY,16)
	return at+UP*r*1.19

func leaf(at: Vector3,angle: float,span: float,rise: float,width: float,color: Color):
	# Two folded, bowed halves share the midrib. Darken the throat instead of
	# stacking crossed cards in the greenhouse.
	var ray=Vector3(cos(angle),0,sin(angle))
	var lateral=ray.cross(UP)
	use(LEAF)
	var base=count
	var bend=span*.434+absf(rise)*.128
	for j in 5:
		var t=.25*j
		var center=at+ray*span*t+UP*(rise*t+sin(PI*t)*bend)
		var normal=(UP*span-ray*(rise+cos(PI*t)*PI*bend)).normalized()
		var dye=color.darkened(.48*(1.-t)*(1.-t))
		if j==0 or j==4:
			point(center,normal,dye)
		else:
			var w=width*sin(t*PI)*1.28
			point(center-lateral*w,normal-lateral*.22,dye)
			point(center+normal*w*.25,normal,dye.lightened(.143))
			point(center+lateral*w,normal+lateral*.22,dye)
	for i in 2:
		tri(base,base+1+i,base+2+i)
		for r in [1,4]:
			var p=base+r+i
			tri(p,p+3,p+1); tri(p+1,p+3,p+4)
		tri(base+7+i,base+10,base+8+i)

func daisy(at: Vector3,axis: Vector3,r: float,tint: Color):
	var side=axis.cross(X).normalized()
	var ortho=axis.cross(side).normalized()
	var petals=8 if tint in [BLOOM[2],BLOOM[4]] else 11
	var phase=rng.randf_range(0.,.62)
	for i in petals:
		var a=TAU*i/petals+phase
		var v=side*cos(a)+ortho*sin(a)
		var tangent=axis.cross(v)
		var tip=at+v*r*rng.randf_range(.91,1.08)+axis*r*rng.randf_range(.16,.39)
		var shoulder=at+v*r*.731+axis*r*.12
		var offset=tangent*r*(2.35/petals)
		use(LEAF)
		var first=count
		point(at,axis,tint.lerp(Color("d47623"),.57))
		point(shoulder+offset,axis-tangent*.23,tint)
		point(tip+offset*.39,axis-v*.31,tint.lightened(.193))
		point(tip-offset*.39,axis-v*.29,tint.lightened(.193))
		point(shoulder-offset,axis+tangent*.23,tint)
		tri(first,first+1,first+4)
		tri(first+4,first+1,first+2); tri(first+4,first+2,first+3)
	turn(at,[Vector2(.295,.019)*r,Vector2(.244,.178)*r,Vector2(0,.245)*r],Color("e49a22") if tint!=BLOOM[0] else Color("804124"),LEAF,8,Basis(side,axis,-ortho))

func plant(base: Vector3,r: float,height: float,flower: int=-1,hung:=false):
	if not hung: contact(base,r*1.19,r*1.19)
	var root=pot(base,r,true)
	var hue=LEAVES[rng.randi_range(0,LEAVES.size()-1)]
	for j in 12:
		var t=j/12.
		var rise=height*(-.024+t)*rng.randf_range(.73,1.05)
		var spread=r*(1.485-t*.86)*rng.randf_range(.73,1.2)
		leaf(root,2.4*j+rng.randf_range(-.4,.4),spread,rise,r*.33,hue.lerp(LEAVES[4],.34*t))
	if flower<0: return
	var phase=rng.randf_range(0.,TAU)
	for j in 5:
		var a=phase+2.4*j
		var ray=Vector3(cos(a),0,sin(a))
		var tip=root+UP*height*rng.randf_range(.789,1.21)+ray*r*rng.randf_range(.48,1.079)
		rod(root,tip,.0035,hue,LEAF,5)
		leaf(root.lerp(tip,.63),a+.77,r*.59,r*.38,r*.17,hue.lightened(.065))
		daisy(tip,(ray+UP*rng.randf_range(.59,1.36)).normalized(),rng.randf_range(.34,.545)*r,BLOOM[flower])

func rosette(base: Vector3,r: float,glaze: Color):
	# Succulents in a squat glazed dish, including a contrasting unglazed foot.
	contact(base,r*1.12,r*1.12)
	turn(base,[Vector2(.64,0)*r,Vector2(.64,.128)*r],COPING,CLAY,18)
	turn(base,[Vector2(.64,.119)*r,Vector2(.93,.37)*r,Vector2(1.,.705)*r,Vector2(.981,.78)*r,Vector2(.90,.793)*r,Vector2(.875,.65)*r],glaze,RUBBED,18)
	turn(base,[Vector2(.896,.66)*r,Vector2(0,.66)*r],OIL,CLAY,18)
	var center=base+UP*r*.664
	for i in 21:
		var t=i/21.
		var dye=Color("53847a").lerp(Color("bfd185"),t)
		leaf(center,i*2.4,r*(1.28-t*1.12),r*(.135+t*1.04),r*(.216-.158*t),dye)

func fern(base: Vector3,r: float,h: float):
	contact(base,r*1.21,r*1.21)
	var center=pot(base,r,true)
	for i in 9:
		var angle=i*2.4
		var d=Vector3(cos(angle),0,sin(angle))
		var points=PackedVector3Array([center])
		for j in range(1,8):
			var t=j/7.
			var at=center+UP*h*(sin(t*2.28)+.27*sin(float(i))*t)+d*r*(1.48-.055*i)*t*t
			points.append(at)
			if j>1:
				for s in [-1.,1.]:
					leaf(at,angle+1.14*s,r*(1.12-.86*t),(.42-t*.24)*r,r*(.211-.122*t),LEAVES[(i+j)%5])
		sweep(points,.0032,LEAVES[0],LEAF,4)

func vines(at: Vector3,spread: float,hanging: int):
	# A little slack at the rim, then alternating pairs of drooping leaves.
	for k in 6:
		var angle=k*TAU/6.
		var d=Vector3(cos(angle),0,sin(angle))
		var path=PackedVector3Array([at])
		for j in hanging+k%3:
			var p=at+d*(spread+.016*sin(j+k*.3))+UP*(.04-.089*j)
			path.append(p)
			leaf(p,angle+(-.83 if j%2 else .74),.087,-.082,.046,LEAVES[(k+j)%5])
		sweep(path,.0037,LEAVES[1],LEAF,5)

func basket(at: Vector3,hook: Vector3,hanging: int,bloom: int):
	var r=.174
	var top=at+UP*minf(.603,(hook.y-at.y)*.841)
	for j in 3:
		var rim=at+Vector3(cos(j*TAU/3.)*r,.204,sin(j*TAU/3.)*r)
		rod(rim,top,.005,SLATE,SEAM,6)
	rod(top,hook,.009,SLATE,SEAM,6)
	plant(at,r,.169,bloom,true)
	turn(at,[Vector2(.174,.185),Vector2(.178,.193),Vector2(.178,.206)],SUN,RUBBED,16)
	vines(at+UP*.207,r+.042,hanging)
