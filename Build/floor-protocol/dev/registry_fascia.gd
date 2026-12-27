extends "res://scripts/campaign/casting_surface.gd"
## Tooling for the old A04 negatives shop. The brick return is 19.934 m
## long and the gutter is 251 mm proud of the wall. +Z faces the park.
const JADELITE=Color("73a293")
const OLD=Color("345e54")
const SIGN=Color("274740")
const TEA=Color("ffe2a9")
const MILK=Color("fff0d2")
const CRIMSON=Color("ba5031")
const RUST=Color("af7549")
const CERAMIC=Color("c3cab4")
const Serif=preload("res://assets/fonts/汇文明朝体.otf")
const Narrow=preload("res://assets/fonts/Oswald-Variable.ttf")
const Sans=preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")

# Painted ceramic letters, not the black forged-iron texture on the frame.
# Their satin bevel catches side light even on the shaded park return.
enum { LETTERS=11, OPAL }
func surface(finish: int) -> StandardMaterial3D:
	if finish not in [LETTERS,OPAL]: return super.surface(finish)
	var paint=super.surface(GLAZE)
	paint.roughness=.34 if finish==LETTERS else .27
	paint.emission_enabled=true
	paint.emission=Color("fff4db") if finish==LETTERS else Color("ffd29b")
	paint.emission_operator=BaseMaterial3D.EMISSION_OP_MULTIPLY
	paint.emission_energy_multiplier=.37 if finish==LETTERS else 2.05
	return paint

# Enamel bell with a spun rim, frosted globe and replaceable wire guard.
func bulkhead() -> ArrayMesh:
	var brass=Color("d6b37d")
	var zinc=Color("879b91")
	var root=Vector3(0,-.045,.004)
	turn(root,[Vector2(0,0),Vector2(.124,0),Vector2(.124,.018),Vector2(.11,.024),Vector2(.107,.037),Vector2(0,.037)],OLD,PAINT,32,FACE)
	turn(root,[Vector2(.101,.036),Vector2(.097,.043),Vector2(.084,.043),Vector2(.082,.036)],brass,COPPER,32,FACE)
	for i in 4:
		var a=root+Vector3(.072*cos(PI*.5*i),.072*sin(PI*.5*i),.037)
		rod(a,a+Vector3.BACK*.009,.009,zinc,ZINC,8)
	var pipe=PackedVector3Array([root,root+Vector3.BACK*.046])
	for i in 9:
		var t=PI*.5*i/8.
		pipe.append(root+Vector3(0,.108*(1.-cos(t)),.046+.108*sin(t)))
	for i in 13:
		var t=PI*i/12.
		pipe.append(root+Vector3(0,.166+.052*sin(t),.206-.052*cos(t)))
	pipe.append(Vector3(0,.108,.258))
	sweep(pipe,.0175,zinc,ZINC,12)
	var eye=Vector3(0,0,.258)
	var profile=[Vector2(0,.084),Vector2(.113,.037),Vector2(.148,.017),Vector2(.151,.021),Vector2(.151,.035),Vector2(.14,.035),Vector2(.098,.064),Vector2(.061,.089),Vector2(.035,.089),Vector2(.035,.127),Vector2(0,.127)]
	turn(eye,profile,OLD,PAINT,32)
	turn(eye,[Vector2(.147,.018),Vector2(.155,.02),Vector2(.154,.027),Vector2(.149,.029)],brass,COPPER,32)
	turn(eye,[Vector2(0,.018),Vector2(.13,.018),Vector2(.083,.045),Vector2(0,.045)],CERAMIC,LETTERS,28)
	var cup=[Vector2(0,-.176),Vector2(.034,-.169),Vector2(.061,-.149),Vector2(.072,-.115)]
	for i in 10:
		cup.append(Vector2(.072,-.11+i*.013))
		cup.append(Vector2(.076,-.104+i*.013))
	cup.append(Vector2(0,.025))
	turn(eye,cup,Color("ffe4bc"),OPAL,28)
	for i in 8:
		var rim=Basis(Vector3.UP,TAU*i/8.)
		var rib=PackedVector3Array()
		for section in [Vector2(.01,-.19),Vector2(.055,-.177),Vector2(.081,-.151),Vector2(.088,-.119),Vector2(.088,.017)]:
			rib.append(eye+rim*Vector3(section.x,section.y,0))
		sweep(rib,.0047,brass,COPPER,6)
	for height in [-.129,-.066,.001]:
		var ring=PackedVector3Array()
		for i in 33: ring.append(eye+Basis(Vector3.UP,TAU*i/32.)*Vector3(.089,height,0))
		sweep(ring,.0042,brass,COPPER,6)
	turn(eye,[Vector2(0,-.209),Vector2(.015,-.209),Vector2(.039,-.188),Vector2(.023,-.183),Vector2(0,-.183)],zinc,ZINC,18)
	return bake()

# Reuse the project's licensed type. Commit the outlines once, not six
# TextMeshes made while the player is entering or crossing the compound.
func metal_text(at: Vector3,title: String,width: float,height: float,amount: float,tint: Color,font: Font=Serif):
	var letters=TextMesh.new()
	letters.text=title
	letters.font=font
	letters.font_size=82
	letters.curve_step=1.28
	letters.depth=.03
	var data=letters.get_mesh_arrays()
	var box3=letters.get_aabb()
	if box3.size.x<=0. or not data[Mesh.ARRAY_VERTEX]:
		push_error("No contours: "+title)
		return
	var stretch=Vector3(width,height,amount)/box3.size
	var verts=data[Mesh.ARRAY_VERTEX]; var normals=data[Mesh.ARRAY_NORMAL]
	var idx=data[Mesh.ARRAY_INDEX]
	use(LETTERS)
	var k=count
	for i in verts.size():
		var inward=normals[i].z<.8
		point(at+(verts[i]-box3.get_center())*stretch,(normals[i]/stretch).normalized(),tint.darkened(.42) if inward else tint)
	if idx:
		for i in range(0,idx.size(),3): tri(k+idx[i],k+idx[i+1],k+idx[i+2])
	else:
		for i in range(0,verts.size(),3): tri(k+i,k+i+1,k+i+2)

func fascia():
	var base=Vector3(13.43,2.35,.04)
	# Green timber backing, end caps and two strips of rolled brass.
	box(base,Vector3(10.7,1.84,.088),SIGN,PAINT)
	for i in range(27):
		box(base+Vector3(.39*(i-13),0,.052),Vector3(.387,1.745,.024),OLD.lerp(SIGN,.19+.18*sin(71*i)),PAINT)
	for s in [-1.,1.]:
		box(base+Vector3(0,.863*s,.075),Vector3(10.68,.049,.06),TEA,COPPER)
		box(base+Vector3(5.30*s,0,.075),Vector3(.04,1.78,.055),TEA,COPPER)
		for x in 9:
			var at=base+Vector3(1.25*(x-4),s*.77,.071)
			rod(at,at+Vector3.BACK*.013,.02,RUST,COPPER)
	# Punched sun-and-shutter mark on the left-hand bay.
	var hub=base+Vector3(-4.27,0,.104)
	turn(hub,[Vector2(0,0),Vector2(.704,0),Vector2(.704,.026),Vector2(.673,.042),Vector2(0,.042)],TEA,COPPER,44,FACE)
	rod(hub+Vector3.BACK*.033,hub+Vector3.BACK*.06,.643,CRIMSON,PAINT,40)
	for i in 6:
		var pivot=Basis(Vector3.BACK,i*PI/3.)
		var hinge=hub+pivot*Vector3(0,.345,.081)
		box(hinge,Vector3(.482,.179,.028),MILK,LETTERS,pivot*Basis(Vector3.BACK,.356))
		var edge=hub+pivot*Vector3(0,.559,.065)
		rod(edge,edge+Vector3.BACK*.014,.024,TEA,COPPER)
	metal_text(base+Vector3(.985,.024,.143),"槐荫照相馆",7.70,1.18,.144,MILK)
	for i in 5:
		var at=base+Vector3(-2.54+1.78*i,1.036,.036)
		tube([at,at+Vector3.UP*.26,at+Vector3.UP*.30+Vector3.BACK*.39,at+Vector3(.0,.225,.472)],.026,SIGN,ZINC)
		var axis=Basis(Vector3.RIGHT,-.32)
		var shade=at+Vector3(0,.19,.472)
		turn(shade,[Vector2(0,-.025),Vector2(.181,-.025),Vector2(.183,.005),Vector2(.087,.112),Vector2(.05,.122),Vector2(.05,.164),Vector2(0,.164)],JADELITE,IRON,14,axis)
		rod(shade-axis.y*.031,shade-axis.y*.022,.147,MILK,LETTERS,14)
		rod(shade-axis.y*.067,shade-axis.y*.023,.052,TEA,OPAL,12)
	# A way out of the rectangular court, rather than an omnipresent marker.
	var arrow=Vector3(16.96,.97,.042)
	box(arrow,Vector3(3.52,.571,.077),CRIMSON,PAINT)
	metal_text(arrow+Vector3(-.33,0,.05),"底片交接",2.34,.34,.016,MILK,Sans)
	var end=arrow+Vector3(1.58,0,.062)
	box(end-Vector3.RIGHT*.267,Vector3(.53,.061,.028),MILK,LETTERS)
	for s in [-1.,1.]:
		box(end+Vector3(-.088,s*.077,0),Vector3(.253,.067,.022),MILK,LETTERS,Basis(Vector3.BACK,-s*.73))
	var plaque=Vector3(6.826,2.109,.042)
	casting(plaque,Vector3(1.04,.814,.076),.049,METAL,MILK)
	casting(plaque+Vector3.BACK*.04,Vector3(.988,.762,.016),.029,PAINT,Color("205368"))
	metal_text(plaque+Vector3(0,-.09,.071),"A04",.741,.404,.011,MILK,Narrow)
	metal_text(plaque+Vector3(0,.228,.071),"槐 荫 里",.728,.153,.009,MILK,Sans)

func maintenance():
	rod(Vector3(.21,3.98,.225),Vector3(19.89,3.98,.225),.106,CERAMIC,ZINC,14)
	for i in 20:
		var at=Vector3(.31+i*1.014,3.98,.225)
		rod(at,at+Vector3.RIGHT*.055,.118,JADELITE,ZINC,12)
		box(at-Vector3(0,.05,.095),Vector3(.062,.08,.30),OLD,ZINC)
	for x in [3.82,7.707,19.45]:
		sweep(PackedVector3Array([Vector3(x,.22,.333),Vector3(x,.305,.14),Vector3(x,.367,.108),Vector3(x,3.64,.108),Vector3(x,3.88,.225),Vector3(x,3.98,.225)]),.086,CERAMIC,ZINC,14)
		for y in [.43,1.46,2.82,3.647]:
			rod(Vector3(x,y,.108),Vector3(x,y+.064,.108),.097,OLD,IRON,14)
			box(Vector3(x,y+.038,.041),Vector3(.24,.06,.092),RUST,COPPER)
		box(Vector3(x,.15,.206),Vector3(.331,.061,.56),INK,IRON)
		for j in 7: box(Vector3(x,.19,.03+.063*j),Vector3(.317,.025,.023),RUST,ZINC)
	for line in 3:
		var cord=PackedVector3Array()
		for i in 65:
			var t=i/64.
			cord.append(Vector3(.2+19.60*t,3.723+.056*line-absf(sin(t*PI*4))*(.266-line*.045),.21+line*.04))
		sweep(cord,.018,INK,IRON,7)
	# The former darkroom. Its timber louvers are closed, never usable windows.
	for i in 2:
		var flap=Vector3(1.128+i*1.584,2.082,.046)
		box(flap,Vector3(1.551,1.361,.09),INK,IRON)
		for v in 10:
			var rib=flap+Vector3(0,(v-4.5)*.12,.081)
			box(rib,Vector3(1.373,.042,.176),OLD.lerp(JADELITE,.15+.06*(v%3)),ZINC,Basis(Vector3.RIGHT,.56))
		for s in [-1.,1.]:
			box(flap+Vector3(.727*s,0,.071),Vector3(.106,1.39,.243),JADELITE,IRON)
			box(flap+Vector3(0,.647*s,.085),Vector3(1.55,.11,.263),JADELITE,IRON)
	var at=Vector3(5.375,2.29,.073)
	box(at,Vector3(1.027,1.088,.161),JADELITE,IRON)
	box(at+Vector3.BACK*.089,Vector3(.901,.989,.044),SIGN,IRON)
	for i in 8:
		var u=Basis(Vector3.BACK,i*PI*.25)
		var corner=at+u*Vector3(.235,.024,.165)
		box(corner,Vector3(.284,.145,.042),CERAMIC,ZINC,u*Basis(Vector3.BACK,.38))
	rod(at+Vector3.BACK*.087,at+Vector3.BACK*.22,.145,JADELITE,ZINC,16)
	for j in 4:
		var loop=PackedVector3Array()
		for a in 33: loop.append(at+Vector3.BACK*.242+Basis(Vector3.BACK,TAU*a/32.)*Vector3.RIGHT*(.139+j*.095))
		sweep(loop,.009,RUST,ZINC,6)
	for j in 5:
		var bar=Basis(Vector3.BACK,TAU*j/5.)*Vector3.UP
		rod(at+Vector3.BACK*.237+bar*.138,at+Vector3.BACK*.237+bar*.48,.01,RUST,ZINC,6)

func produce() -> ArrayMesh:
	fascia()
	maintenance()
	return bake()
