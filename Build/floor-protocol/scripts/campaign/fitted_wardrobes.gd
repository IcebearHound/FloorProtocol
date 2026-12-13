extends RefCounted
## The two upstairs cupboards have different depths and different cuts.
## Retain the native bodies, hinges, drawer transforms and interaction policy.
const Craft=preload("res://scripts/campaign/residential_mesh.gd")
const FRAME=Color("e5a975")
const OAK=Color("ffc790")
const RECESS=Color("986441")
const DARK=Color("462f21")
const COATS=["48535b","897a64","e9dfc4","884639","58685f","354458","ceb38c"]

static func louvres(rig,layer: int):
	# Match each moving slab, including its inside face as seen while hiding.
	# The split down the centre and the driver's peek angle stay untouched.
	for leaf in rig.leaves:
		var hinge=leaf.node
		var slab=hinge.get_node("DoorCollision").get_child(0)
		var b=Craft.new()
		b.pose.origin=slab.position
		var w=leaf.width; var h=rig.size.y
		var edge=-leaf.side*(w*.5-.044)
		for side in [-1,1]:
			b.box(Vector3(side*(w*.5-.04),0,0),Vector3(.08,h,.035),FRAME,b.WOOD)
			b.box(Vector3(0,side*(h*.5-.05),0),Vector3(w-.159,.10,.035),FRAME,b.WOOD)
		var split=-h*.263
		b.box(Vector3(0,split,0),Vector3(w-.159,.073,.035),FRAME,b.WOOD)
		var lower=split+h*.5-.133
		for j in 5:
			var width=(w-.16)/5.
			b.soft(Vector3((j-2)*width,split-.035-lower*.5,0),Vector3(width,lower,.026),.005,OAK if j%2 else FRAME,b.WOOD)
		var gap=h*.5-.133-split
		var rows=roundi(gap/.06)
		b.box(Vector3(0,split+.035+gap*.5,-.011),Vector3(w-.159,gap,.01),DARK,b.WOOD)
		for j in rows:
			var y=split+.034+(j+.5)*gap/rows
			var pitch=gap/rows
			b.box(Vector3(0,y,.004),Vector3(w-.159,pitch*.84,.009),OAK,b.WOOD,Basis(Vector3.RIGHT,-.35))
			b.box(Vector3(0,y-pitch*.366,.013),Vector3(w-.162,.006,.006),FRAME,b.WOOD)
		for side in [-1,1]:
			b.box(Vector3(side*(w*.5-.074),0,.017),Vector3(.011,h-.011,.005),RECESS,b.WOOD)
		b.box(Vector3(0,split,.018),Vector3(w-.148,.009,.004),OAK,b.WOOD)
		var knob=Vector3(edge,-.159,0)
		b.rod(knob,knob+Vector3.BACK*.024,.033,DARK)
		b.rod(knob,knob+Vector3.BACK*.042,.014,Craft.BRASS)
		b.rod(knob+Vector3.BACK*.04,knob+Vector3.BACK*.06,.028,Craft.BRASS,Craft.METAL,20)
		for m in hinge.get_children():
			if m is MeshInstance3D: m.hide()
		b.mount(hinge,"Louvres",layer,0).ignore_occlusion_culling=true

static func install(map: Node3D,layer: int,linen: bool):
	var rig=map.get_node("Cabinets/"+("cabinet_housea_wardrobe_1" if linen else "wardrobe"))
	var shell=map.get_node("Buildings/A02/"+("Wardrobe_01" if linen else "Wardrobe"))
	# The exported shell has the garments baked into two flat, opaque planes.
	# Leave its collision children in place; only retire the old render faces.
	shell.hide()
	for m in rig.find_children("*","MeshInstance3D",true,false):
		m.hide()
	var b=Craft.new()
	var w=rig.size.x-.026; var h=rig.size.y; var d=rig.size.z
	var split=.131 if linen else .224
	var base=1.033 if linen else .45
	for side in [-1,1]:
		var x=side*(w*.5-.023)
		b.box(Vector3(x,h*.5,-d*.5),Vector3(.046,h-.062,d-.028),FRAME,b.WOOD)
		b.box(Vector3(x,h*.5,-.012),Vector3(.034,h-.082,.021),OAK,b.WOOD)
	# The sloping bedroom wall cuts across the rear 6 cm of the shells.
	var back=.367 if linen else .321
	b.box(Vector3(0,h*.5,-back-.009),Vector3(w-.082,h-.08,.018),FRAME,b.WOOD)
	for j in 10:
		b.box(Vector3((j-4.5)*.119,h*.5,-back),Vector3(.003,h-.12,.003),RECESS,b.WOOD)
	b.soft(Vector3(0,h-.023,-d*.5),Vector3(w+.023,.044,d),.012,OAK,b.WOOD)
	b.box(Vector3(0,h-.059,-d*.5),Vector3(w,.024,d-.009),FRAME,b.WOOD)
	b.box(Vector3(0,h-.067,-.004),Vector3(w-.03,.005,.005),Craft.BRASS,b.METAL)
	b.box(Vector3(0,.066,-d*.5),Vector3(w-.022,.12,d-.064),DARK,b.WOOD)
	b.soft(Vector3(0,.121,-d*.5),Vector3(w+.006,.027,d-.009),.009,FRAME,b.WOOD)
	b.box(Vector3(split,(h+base)*.5-.027,-d*.5),Vector3(.038,h-base-.065,d-.027),FRAME,b.WOOD)
	b.box(Vector3(0,base,-d*.5),Vector3(w-.07,.027,d-.026),OAK,b.WOOD)
	var left=-w*.5+.049
	var width=split-left-.02
	var center=left+width*.5
	var rail=h-.138
	var depth=-.16
	b.rod(Vector3(left-.014,rail,depth),Vector3(split,rail,depth),.012,Craft.BRASS)
	for x in [left,split-.035]:
		b.rod(Vector3(x-.006,rail,depth),Vector3(x+.019,rail,depth),.024,DARK)
	if linen:
		shirt(b,Vector3(center,rail,depth))
	else:
		for i in 7:
			var x=left+(i+.57)*width/7.
			var length=[.936,.869,.79,.965,1.121,.976,.83][i]
			coat(b,Vector3(x,rail,depth),length,Color(COATS[i]),i)
	if linen:
		b.box(Vector3(.39,1.464,-d*.5),Vector3(.48,.026,d-.04),OAK,b.WOOD)
		parcel(b,Vector3(.388,1.478,-.242))
		folds(b,Vector3(.386,1.047,-.231),.40)
	else:
		# Low front, two right leaves and their existing independent pivots.
		b.box(Vector3(.443,.29,-.22),Vector3(.41,.32,.28),RECESS,b.WOOD)
		b.box(Vector3(.443,.165,-.027),Vector3(.413,.064,.036),FRAME,b.WOOD)
		for i in 2:
			var hinge=rig.leaves[i].node
			var panel=Craft.new()
			var y=1.221 if i==0 else .394
			var height=1.201 if i==0 else .358
			var face=Vector3(.451,y,-.049)-hinge.position
			front(panel,face,Vector2(.394,height))
			pull(panel,face+Vector3(-.134,-.123 if i==0 else 0,.021),true)
			panel.mount(hinge,"Panel",layer,0).ignore_occlusion_culling=true
		b.box(Vector3(.45,.597,-.03),Vector3(.403,.032,.034),OAK,b.WOOD)
		for y in [.207,.6,1.50]:
			b.box(Vector3(.45,y,-.218),Vector3(.397,.014,.267),FRAME,b.WOOD)
		folds(b,Vector3(.45,.609,-.202),.32)
		# Keep the hanging clothes clear of the lower shelf.
		folds(b,Vector3(center-.155,.465,-.183),.36,2)
	b.mount(rig,"Joinery",layer,0).ignore_occlusion_culling=true
	for i in rig.drawers.size():
		var at=Vector3(0,.292+i*.297,-.05) if linen else Vector3(-.213,.282,-.05)
		drawer(rig,rig.drawers[i].node,at,1.227 if linen else .835,.258 if linen else .272,back)

static func front(b,at: Vector3,size: Vector2):
	b.box(at,Vector3(size.x,size.y,.024),OAK,b.WOOD)
	for side in [-1,1]:
		b.box(at+Vector3(0,side*(size.y*.5-.017),.016),Vector3(size.x,.034,.01),FRAME,b.WOOD)
		b.box(at+Vector3(side*(size.x*.5-.017),0,.016),Vector3(.034,size.y-.068,.01),FRAME,b.WOOD)
		b.box(at+Vector3(0,side*(size.y*.5-.037),.013),Vector3(size.x-.068,.005,.004),RECESS,b.WOOD)

static func pull(b,at: Vector3,vertical=false):
	var d=(Vector3.UP if vertical else Vector3.RIGHT)*.057
	for p in [at-d,at+d]:
		b.rod(p-Vector3.BACK*.011,p+Vector3.BACK*.002,.015,DARK)
		b.rod(p,p+Vector3.BACK*.019,.008,Craft.BRASS)
	b.rod(at-d*1.1+Vector3.BACK*.019,at+d*1.1+Vector3.BACK*.019,.008,Craft.BRASS)

static func drawer(rig,node: MeshInstance3D,at: Vector3,w: float,h: float,d: float):
	# Express new vertices in the imported drawer's units. The animation
	# controller continues to drive the same MeshInstance and collision.
	var b=Craft.new()
	b.pose=node.global_transform.affine_inverse()*rig.global_transform
	front(b,at,Vector2(w,h))
	for side in [-1,1]:
		pull(b,at+Vector3(side*w*.29,0,.021))
		b.box(at+Vector3(side*(w*.5-.026),-.024,-d*.36),Vector3(.018,h-.09,d*.67),FRAME,b.WOOD)
	b.box(at+Vector3(0,-h*.5+.026,-d*.36),Vector3(w-.04,.019,d*.67),OAK,b.WOOD)
	b.box(at+Vector3(0,-.024,-d*.68),Vector3(w-.04,h-.09,.02),FRAME,b.WOOD)
	node.mesh=b.bake()
	for i in node.mesh.get_surface_count():
		node.set_surface_override_material(i,null)
		node.mesh.surface_get_material(i).uv1_scale/=b.pose.basis.get_scale().abs()
	node.show()

static func folds(b,at: Vector3,width: float,number=4):
	for i in number:
		var p=at+Vector3(.009*sin(i*3.7),.036+.071*i,0)
		var tint=Color(["dfcfac","677d7a","b08b65","ddd5bf"][i])
		var rot=Basis(Vector3.UP,.044*sin(i*7.4))
		b.soft(p,Vector3(width,.073,.244),.039,tint,b.CLOTH,rot,.025)
		b.rod(p+rot*Vector3(-width*.39,-.005,.12),p+rot*Vector3(width*.39,-.005,.12),.003,tint.darkened(.27),b.CLOTH)

static func parcel(b,at: Vector3):
	b.soft(at+Vector3.UP*.113,Vector3(.402,.226,.323),.015,Color("829085"),b.CLOTH)
	b.soft(at+Vector3.UP*.226,Vector3(.416,.046,.34),.017,Color("acb2a0"),b.CLOTH)
	b.box(at+Vector3(0,.115,.163),Vector3(.127,.066,.008),Craft.BRASS,b.METAL)
	b.box(at+Vector3(0,.115,.168),Vector3(.109,.048,.003),Craft.IVORY)
	for y in [.124,.109]: b.box(at+Vector3(-.013,y,.171),Vector3(.06,.005,.002),DARK)

static func coat(b,at: Vector3,length: float,tint: Color,seed: int):
	var x=at.x; var y=at.y; var z=at.z
	var hook=[at+Vector3(-.023,-.008,0),at+Vector3(-.02,.018,0),at+Vector3(0,.023,0),at+Vector3(.021,.012,0),at+Vector3(.019,-.009,0),at+Vector3(0,-.032,0),at+Vector3(0,-.068,0)]
	b.tube(hook,.0035,Craft.BRASS)
	var tilt=.015+.017*sin(seed*1.8)
	b.rod(at-Vector3.UP*.056,at+Vector3(tilt,-.125,.136),.012,OAK,b.WOOD)
	b.rod(at-Vector3.UP*.056,at+Vector3(-tilt,-.125,-.136),.012,OAK,b.WOOD)
	# Loft a gathered body, tapered shoulder and turned collar; each hem
	# has a different wave so the silhouettes stay distinct from the aisle.
	b.use(b.CLOTH)
	var start=b.count
	for row in [[length,.046,.134],[length-.024,.046,.134],[.245,.04,.142],[.126,.033,.14],[.081,.031,.062],[.054,.026,.047]]:
		for j in 24:
			var a=TAU*j/24
			var t=row[0]/length
			var ripple=sin(6*a+seed+t)*t
			var p=Vector3(x+cos(a)*(row[1]+.009*ripple)+sin(a)*tilt,y-row[0]+t*.013*sin(3*a+seed),z+sin(a)*row[2])
			var normal=Vector3(cos(a),.6 if row[0]<.14 else .03,.35*sin(a)).normalized()
			b.point(p,normal,tint.darkened(.12-.10*ripple if row[0]<length else .32))
		if b.count>start+24: b.join(b.count-48,24)
	b.cap(start,24,false)
	var cuff=at+Vector3(tilt-.012,-length*.79,.12)
	b.rod(at+Vector3(tilt,-.139,.107),cuff,.033,tint,b.CLOTH,12)
	b.rod(cuff,cuff-Vector3.UP*.036,.035,tint.darkened(.23),b.CLOTH,12)
	b.rod(cuff+Vector3(0,-.016,.031),cuff+Vector3(0,-.016,.036),.005,Craft.BRASS)

static func shirt(b,at: Vector3):
	# The white shirt on the drying calendar, hanging face-on in the short bay.
	var white=Color("fff3d8")
	b.pose.origin=at
	b.tube([Vector3(-.018,0,0),Vector3(-.018,.022,0),Vector3(.017,.016,0),Vector3(.016,-.015,0),Vector3(0,-.028,0),Vector3(0,-.067,0)],.004,Craft.BRASS)
	for side in [-1,1]:
		b.rod(Vector3(0,-.055,0),Vector3(side*.211,-.128,0),.016,OAK,b.WOOD)
		var rot=Basis(Vector3.BACK,side*.29)
		b.soft(Vector3(side*.227,-.32,0),Vector3(.122,.411,.078),.032,white,b.CLOTH,rot,.023)
		b.soft(Vector3(side*.284,-.511,0),Vector3(.129,.055,.085),.023,Color("dbcfaf"),b.CLOTH,rot)
	b.use(b.CLOTH)
	for row in [[-.701,.208],[-.68,.207],[-.411,.178],[-.175,.215],[-.134,.201],[-.073,.075]]:
		for j in 32:
			var a=TAU*j/32.
			var arc=cos(a); var edge=sin(a)
			var fold=sin(arc*14.+row[0]*4)
			var p=Vector3(arc*row[1],row[0]+.009*cos(4*a),edge*(.068+.011*fold))
			b.point(p,Vector3(.45*arc,0,edge).normalized(),white.darkened(.087-.074*fold))
		if row[0]>-.701: b.join(b.count-64,32)
	for side in [-1,1]:
		b.soft(Vector3(.052*side,-.129,.065),Vector3(.052,.124,.029),.011,white,b.CLOTH,Basis(Vector3.BACK,-side*.52))
	b.box(Vector3(.0,-.425,.08),Vector3(.022,.533,.006),white,b.CLOTH)
	for i in 6:
		var p=Vector3(0,-.184-.09*i,.081)
		b.rod(p,p+Vector3.BACK*.01,.007,Craft.BRASS)
	b.soft(Vector3(.101,-.291,.067),Vector3(.098,.108,.015),.006,Color("ede2c6"),b.CLOTH)
	b.pose=Transform3D.IDENTITY
