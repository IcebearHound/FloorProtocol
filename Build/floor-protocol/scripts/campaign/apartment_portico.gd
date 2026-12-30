extends "res://scripts/campaign/apartment_print.gd"
## Street side of A01. All sections are measured from the surveyed opening,
## NOT the middle of the nearest window bay. Both grilles are pinned back
## against the wall: the original 2.78 m passage stays clear.
const Joinery=preload("res://scripts/campaign/apartment_joinery.gd")
const Tiling=preload("res://scripts/campaign/apartment_tiling.gd")
const Bracket=preload("res://scripts/campaign/swallow_landing.gd")
const Elevation=preload("res://scripts/campaign/apartment_elevation.gd")
const OPENING=Vector3(6.095,0,13.50)
const PARCHMENT=Color("efe0be")
const BRONZE_PIPE=Color("948e7b")
const COOL=Color("929da2")

static func elevations(block: Node3D):
	Elevation.coat(block)
	var drains=new()
	for i in Tiling.CORNERS.size():
		var a=Tiling.CORNERS[i]; var b=Tiling.CORNERS[(i+1)%Tiling.CORNERS.size()]
		var right=Vector3(b.x-a.x,0,b.y-a.y).normalized()
		drains.pose=Transform3D(Basis(right,Vector3.UP,right.cross(Vector3.UP)),Vector3(a.x,0,a.y))
		drains.leader(Elevation.LEADER)
	var pipes=block.get_node_or_null("Downpipes")
	if pipes:
		pipes.mesh=drains.bake()
	else:
		pipes=drains.mount(block,"Downpipes")
	pipes.visibility_range_end=61.
	pipes.visibility_range_end_margin=3.
	pipes.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func leader(x: float):
	# A stand-off, swaged joint and retaining strap at each floor.
	var base=Vector3(x,.14,.15)
	rod(base,Vector3(x,28.35,.15),.057,BRONZE_PIPE,ZINC,10)
	# A turned shoe feeds the tiled plinth instead of ending in midair.
	sweep(PackedVector3Array([Vector3(x,.162,.15),Vector3(x,.111,.15),Vector3(x,.084,.122),
		Vector3(x,.084,.072),Vector3(x,.084,.005)]),.055,BRONZE_PIPE,ZINC)
	rod(Vector3(x,.084,.027),Vector3(x,.084,.062),.078,LIGHT,IRON,10)
	for i in Tiling.Plan.FLOORS:
		var p=Vector3(x,.438+i*Tiling.Plan.STOREY,.15)
		rod(p,p+Vector3.UP*.096,.065,LIGHT,ZINC,10)
		rod(p+Vector3.UP*.087,p+Vector3.UP*.123,.07,LIGHT,IRON,10)
		box(p+Vector3(0,.102,-.09),Vector3(.072,.033,.147),LIGHT,IRON)
	for h in [.124,28.31]:
		var start=Vector3(x,h,.15)
		rod(start,start+Vector3.UP*.101,.067,LIGHT,IRON,10)

static func street(block: Node3D):
	var porch=new()
	porch.canopy()
	porch.transom(.195)
	porch.pose=Transform3D(Basis(Vector3.UP,PI),Vector3(-.095,0,-.20))
	porch.transom(.085)
	porch.pose=Transform3D.IDENTITY
	var hood=porch.mount(block,"Canopy",1,56.)
	hood.position=OPENING
	var district=block.get_node_or_null("../../District")
	if district:
		for label in district.get_children():
			if label is Label3D and label.text.replace(" ","")=="槐荫公寓·住户入口":
				label.hide()
	# Concealed under the drip. Light the real letters rather than
	# making the sign glow independently of the hallway breaker.
	var lamp=SpotLight3D.new()
	lamp.name="FasciaLight"; lamp.set_meta("circuit","hallway")
	lamp.position=Vector3(0,3.502,1.239)
	lamp.basis=Basis.looking_at(Vector3(0,-.32,-1.))
	lamp.spot_range=2.61; lamp.spot_angle=71.; lamp.spot_angle_attenuation=.38
	lamp.spot_attenuation=.79; lamp.light_color=Color("fff0d8")
	lamp.light_energy=.55; lamp.light_specular=.042; lamp.light_size=.46
	lamp.light_bake_mode=Light3D.BAKE_DISABLED
	lamp.distance_fade_enabled=true; lamp.distance_fade_begin=28.; lamp.distance_fade_length=8.
	hood.add_child(lamp)
	var nameplate=Joinery.print_on(hood,"槐　荫　公　寓",Vector3(0,3.28,.229),.337,PARCHMENT,Joinery.BRUSH,48.)
	nameplate.outline_size=2; nameplate.outline_modulate=PARCHMENT
	var sconce=Bracket.new()
	sconce.opal(hood,Vector3(-1.978,3.22,.337),.018)
	sconce.mount(hood,"WallLamp")
	var blue=new()
	blue.address(Vector3(-1.978,2.6,.052))
	blue.mount(hood,"Address",1,33.)
	Joinery.print_on(hood,"住 户 入 口",Vector3(0,2.943,.217),.121,PARCHMENT,Joinery.SANS,22.)
	for side in [-1,1]:
		var poem="一\n院\n春\n风\n迎\n旧\n客" if side>0 else "万\n家\n灯\n火\n照\n归\n人"
		var couplet=Joinery.print_on(hood,poem,Vector3(1.482*side,1.437,.353),.128,Color("ffe0a2"),Joinery.BRUSH,21.)
		couplet.line_spacing=roundi(.246/couplet.pixel_size-couplet.font.get_height(couplet.font_size))

func address(at: Vector3):
	# The same cracked cobalt and bone slip as A02, with a straight
	# stencilled 1 on the last blank. Preserve the old rolled edge.
	casting(at,Vector3(.605,.312,.06),.021,IRON)
	var p=at+Vector3.BACK*.032
	for part in [[0.,.74,0.,.74],[.74,.94,.738,.753],[.94,1.,.94,1.]]:
		panel(p+Vector3.RIGHT*((part[0]+part[1]-1.)*.295),Vector2((part[1]-part[0])*.59,.295),
			ADDRESS,Basis.IDENTITY,Rect2(part[2],0,part[3]-part[2],1))
	var slip=Rect2(.562,.276,.043,.462)
	panel(p+Vector3(.207,-.003,.001),Vector2(.036,.207),ADDRESS,Basis.IDENTITY,slip)
	panel(p+Vector3(.179,.073,.002),Vector2(.047,.032),ADDRESS,Basis(Vector3.BACK,.49),slip)
	for s in [-1.,1.]: stud(p+Vector3(.286*s,0,0),.73)

func canopy():
	# Folded roof, standing seams, exposed boards and two triangulated
	# brackets. The downstand of the outer drip hides the board ends.
	var pitch=Basis(Vector3.RIGHT,.067)
	box(Vector3(0,3.693,.616),Vector3(3.943,.052,1.395),Color.WHITE,ZINC,pitch)
	for i in range(-6,7):
		box(Vector3(i*.324,3.724,.616),Vector3(.025,.03,1.399),SHADE,ZINC,pitch)
	for i in range(-9,10):
		box(Vector3(.202*i,3.644,.617),Vector3(.20,.048,1.351),Color("aa8360"),WOOD,pitch)
	box(Vector3(0,3.583,1.313),Vector3(3.96,.153,.071),Color.WHITE,JADE)
	box(Vector3(0,3.543,1.351),Vector3(3.967,.024,.016),Color.WHITE,IRON)
	rod(Vector3(-1.982,3.51,1.349),Vector3(1.982,3.51,1.349),.012,LIGHT,ZINC)
	for i in 12: stud(Vector3(-1.87+i*.34,3.611,1.349),.91)
	box(Vector3(0,3.519,1.257),Vector3(1.244,.111,.077),LIGHT,IRON)
	rod(Vector3(-.571,3.517,1.208),Vector3(.571,3.517,1.208),.025,PARCHMENT,GLAZE,10)
	for side in [-1.,1.]:
		var x=1.515*side
		var root=Vector3(x,2.687,.222)
		var tip=Vector3(x,3.56,1.18)
		box(Vector3(1.951*side,3.63,.617),Vector3(.056,.151,1.366),LIGHT,JADE,pitch)
		box(Vector3(x,3.574,.63),Vector3(.077,.095,1.323),Color.WHITE,IRON,pitch)
		box(root,Vector3(.146,.276,.043),LIGHT,JADE)
		for y in [-.1,.1]: stud(root+Vector3(0,y,.025),1.26)
		rod(root,tip,.032,Color.WHITE,IRON,12)
		for t in [.034,.08,.868,.916]: rod(root.lerp(tip,t),root.lerp(tip,t+.022),.039,LIGHT,ZINC,12)
		# Running into the original jamb on all three faces hides the raw
		# end of the shaft, without widening the physical stop.
		box(Vector3(side*1.50,1.806,.086),Vector3(.216,3.616,.207),LIGHT,IRON)
		box(Vector3(side*1.478,1.826,.19),Vector3(.161,3.621,.039),LIGHT,JADE)
		box(Vector3(side*1.41,1.477,-.046),Vector3(.04,2.965,.365),LIGHT,IRON)
		box(Vector3(side*1.407,1.432,.207),Vector3(.028,2.871,.015),SHADE,ZINC)
		box(Vector3(side*1.513,.17,.098),Vector3(.235,.345,.238),SHADE,IRON)
		box(Vector3(side*1.513,.346,.198),Vector3(.237,.016,.05),SHADE,ZINC)
		# Last spring's faded couplets. Folded leaves rest behind the
		# rain lips; even the inner edge of the lip clears the 2.78 m gate.
		var post=Vector3(side*1.482,1.437,.274)
		box(post,Vector3(.173,2.058,.137),LIGHT,IRON)
		box(post+Vector3(0,0,.072),Vector3(.157,1.944,.006),Color("b13c28") if side>0 else Color("a73520"),CLOTH)
		for edge in [-1.,1.]:
			box(post+Vector3(edge*.069,0,.076),Vector3(.004,1.913,.001),Color("d4ad6f"),CLOTH)
			box(post+Vector3(0,edge*.939,.076),Vector3(.14,.005,.001),Color("d4ad6f"),CLOTH)
		# Inside, the lining is centred on the 6.00 m bay instead.
		box(Vector3(side*1.567-.095,1.412,-.24),Vector3(.154,2.826,.099),Color.WHITE,IRON)
		box(Vector3(side*1.567-.095,1.415,-.29),Vector3(.101,2.83,.036),LIGHT,JADE)
	box(Vector3(0,2.94,.108),Vector3(3.037,.193,.208),LIGHT,IRON)
	box(Vector3(-.095,2.92,-.237),Vector3(3.29,.148,.133),LIGHT,IRON)
	box(Vector3(0,2.414,-.058),Vector3(3.02,.057,.453),LIGHT,IRON)
	box(Vector3(-1.506,1.196,-.229),Vector3(.224,2.405,.121),LIGHT,IRON)
	box(Vector3(0,3.286,.098),Vector3(3.109,.53,.205),LIGHT,JADE)
	var at=Vector3(0,3.275,.21)
	casting(at,Vector3(2.773,.487,.013),.047,IRON)
	casting(at+Vector3.BACK*.007,Vector3(2.739,.453,.006),.037,GLAZE,PARCHMENT)
	casting(at+Vector3.BACK*.011,Vector3(2.716,.43,.006),.031,JADE,SHADE)
	for x in [-1.305,1.305]:
		for y in [-.152,.152]: stud(at+Vector3(x,y,.014),.78)
	# Polished sill with two non-slip grooves at the pavement edge.
	box(Vector3(0,.006,0),Vector3(2.775,.037,.547),Color("b2aca1"),ZINC)
	for z in [.12,.19]: box(Vector3(0,.025,z),Vector3(2.76,.003,.015),Color.WHITE,RUBBER)

func transom(z: float):
	# Reeded fanlight on both faces of the existing solid lintel. The
	# opaque diffuser keeps the slab behind it and the sky from leaking.
	var centre=Vector3(0,2.633,z)
	box(centre-Vector3.BACK*.092,Vector3(2.991,.46,.167),Color.WHITE,IRON)
	casting(centre,Vector3(2.794,.442,.033),.016,GLAZE,Color("718886"))
	for i in range(-33,34):
		var blue=Color("9eada3").lerp(Color("688785"),.34+.24*sin(i*.46)+.18*sin(i*2.48))
		box(centre+Vector3(.041*i,0,.013),Vector3(.038,.403,.022),blue,GLAZE,Basis(Vector3.UP,.43))
	for s in [-1.,1.]:
		box(centre+Vector3(0,.217*s,.012),Vector3(2.787,.059,.054),LIGHT,IRON)
		box(centre+Vector3(0,.193*s,.043),Vector3(2.786,.014,.013),SHADE,ZINC)
	for i in range(-2,3):
		box(centre+Vector3(.69*i,0,.034),Vector3(.039,.41,.044),LIGHT,JADE)
		box(centre+Vector3(.69*i,0,.056),Vector3(.019,.406,.008),LIGHT,IRON)

static func grille(block: Node3D,side: int):
	var door=new()
	door.ironwork(side)
	var leaf=door.mount(block,"WestGrille" if side<0 else "EastGrille",1,37.)
	leaf.position=OPENING+Vector3(2.177*side,0,.277)

func ironwork(side: int):
	for s in [-1.,1.]:
		box(Vector3(.65*s,1.222,0),Vector3(.071,2.277,.055),LIGHT,JADE)
		box(Vector3(.65*s,1.222,.029),Vector3(.042,2.267,.009),LIGHT,IRON)
		for y in [.121,.777,2.321]:
			stud(Vector3(.65*s,y,.035),.89)
	for y in [.122,.771,2.321]:
		box(Vector3(0,y,0),Vector3(1.244,.077,.057),LIGHT,JADE)
		box(Vector3(0,y,.028),Vector3(1.235,.031,.009),LIGHT,IRON)
	# Pressed lower sheet, two recessed fields, rounded drain slots.
	box(Vector3(0,.448,-.009),Vector3(1.245,.608,.014),SHADE,JADE)
	for s in [-1.,1.]:
		var pan=Vector3(.3*s,.449,0)
		casting(pan,Vector3(.569,.522,.013),.023,IRON)
		casting(pan+Vector3.BACK*.007,Vector3(.548,.498,.016),.023,JADE)
		casting(pan+Vector3.BACK*.014,Vector3(.486,.438,.014),.023,JADE,COOL)
		for j in 3:
			var slot=pan+Vector3(0,-.074+j*.074,.022)
			casting(slot,Vector3(.352,.029,.005),.014,RUBBER)
			box(slot+Vector3(0,.015,.009),Vector3(.355,.018,.027),LIGHT,JADE,Basis(Vector3.RIGHT,.47))
	# The same bent stock forms three arches. A pair of circular welds
	# and narrow ties have the scale of the old courtyard window grilles.
	for x in [-.40,0.,.40]:
		var bow=PackedVector3Array([Vector3(x-.137,.791,0)])
		for i in 13:
			var angle=i*PI/12.
			bow.append(Vector3(x-.137*cos(angle),2.13+.137*sin(angle),0))
		bow.append(Vector3(x+.137,.791,0))
		sweep(bow,.014,LIGHT,IRON)
		for y in [1.141,2.13]:
			var roll=PackedVector3Array()
			for i in 21:
				var angle=i*TAU/20.
				roll.append(Vector3(x+.137*cos(angle),y+.137*sin(angle),0))
			sweep(roll,.012,LIGHT,JADE)
			for sign_x in [-1.,1.]:
				box(Vector3(x+.137*sign_x,y,0),Vector3(.042,.047,.037),SHADE,ZINC)
		rod(Vector3(x,1.272,0),Vector3(x,1.998,0),.012,LIGHT,JADE)
		var loop=PackedVector3Array()
		for d in [Vector2.UP,Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT,Vector2.UP]:
			loop.append(Vector3(x+d.x*.131,1.636+d.y*.285,0))
		sweep(loop,.012,LIGHT,IRON)
	for y in [1.,2.275]: box(Vector3(0,y,-.008),Vector3(1.26,.03,.029),LIGHT,IRON)
	for y in [.294,1.041,2.066]:
		var bearing=Vector3(-.696*side,y,-.027)
		box(bearing+Vector3(-.037*side,0,-.028),Vector3(.086,.175,.052),Color.WHITE,IRON)
		box(bearing+Vector3(.053*side,0,.015),Vector3(.088,.073,.041),LIGHT,JADE)
		for j in 3:
			rod(bearing+Vector3.UP*(j*.062-.09),bearing+Vector3.UP*(j*.062-.031),.029,LIGHT,ZINC,12)
	# Latch on the active leaf. A floor bolt, rather than a second
	# keyhole, holds the passive leaf open.
	if side<0:
		var c=Vector3(-.575,1.074,.035)
		casting(c,Vector3(.204,.312,.064),.022,IRON)
		for s in [-1.,1.]: stud(c+Vector3(-.064,s*.11,.032),.79)
		rod(c,c+Vector3.BACK*.055,.039,Color.WHITE,COPPER,16)
		box(c+Vector3(0,.002,.056),Vector3(.005,.035,.002),Color.WHITE,RUBBER)
		sweep(PackedVector3Array([c+Vector3(.053,-.118,0),c+Vector3(.053,-.118,.091),
			c+Vector3(.053,-.09,.118),c+Vector3(.053,.104,.118),
			c+Vector3(.053,.13,.094),c+Vector3(.053,.13,0)]),.018,LIGHT,ZINC,12)
	else:
		var c=Vector3(.65,.063,.059)
		rod(c-Vector3.UP*.052,c+Vector3.UP*.65,.016,LIGHT,ZINC,12)
		rod(c+Vector3.UP*.636,c+Vector3(-.126,.636,0),.016,LIGHT,ZINC,12)
		for y in [.17,.508]:
			casting(c+Vector3(0,y,-.012),Vector3(.118,.068,.076),.013,IRON)
			for s in [-1.,1.]: stud(c+Vector3(.039*s,y,.026),.72)
