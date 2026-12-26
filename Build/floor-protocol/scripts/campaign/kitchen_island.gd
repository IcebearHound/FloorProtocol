extends "res://scripts/campaign/casting_surface.gd"
## Stamped Small Full mark from the third-day diner. The box on this
## counter has already been emptied. Don't leave a second edible slice.
const BOARD=Vector3(2.936,1.514,-4.515)
const TOP=1.481
const CELADON=Color("558781")
const FERN=Color("275859")
const OX=Color("b24032")
const TRAY=Color("dda658")
const TIN=Color("bec4bf")
const PAPER=11
const CHINA=12
const SIZE=.461
const MOTOR=Vector3(3.369,TOP,-4.761)
const PACK=Transform3D(Basis(Vector3.UP,-1.32),Vector3(2.994,TOP,-3.305))
const COBALT=Color("224b78")
const VESSEL=Color("eee9cf")
const MAPLE=Color("cf9b62")

func surface(finish: int) -> StandardMaterial3D:
	var m=super.surface(PAINT if finish in [PAPER,CHINA] else finish)
	if finish==CHINA:
		m.albedo_texture=preload("res://assets/fieldwork/china_ware.png")
		m.roughness=.26
		m.metallic_specular=.36
	elif finish==PAPER:
		m.uv1_triplanar=true; m.uv1_scale=Vector3.ONE*3.1
		m.albedo_texture=preload("res://assets/fieldwork/carton.png")
		m.albedo_color=Color(1.11,1.13,1.16)
		m.roughness=.89
	elif finish==METAL:
		m.uv1_triplanar=true; m.uv1_scale=Vector3.ONE*3.9
		m.albedo_texture=preload("res://assets/fieldwork/old_zinc.png")
		m.albedo_color=Color(1.43,1.41,1.39)
		m.roughness=.35
		m.metallic=.59
	elif finish==JADE:
		m.albedo_color=Color(1.33,1.07,1.14)
		m.roughness=.31
	if m.albedo_texture: m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m

# Keep the cut fronts, hinges, interaction origins and veining of this
# particular island. Only its own countertop gets the honed finish.
static func stone(source: MeshInstance3D):
	for i in source.mesh.get_surface_count():
		var original=source.get_active_material(i) as StandardMaterial3D
		if not original or not original.albedo_texture or original.albedo_texture.resource_path.get_file()!="Marble.jpg": continue
		var slab=original.duplicate()
		slab.roughness=.38; slab.metallic_specular=.31
		slab.albedo_color*=Color("e3e2d9")
		slab.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		Surfaces.relief(slab,Surfaces.PLASTER,.09)
		source.set_surface_override_material(i,slab)

static func fit(home: Node3D,visual: Node3D,layer: int):
	for name in ["Blender","Blender_Tapa","Blender_Vaso","Box_Pizza_002","Cutlery","Sarten","Gadgets","Plate_food_001"]:
		visual.get_node(name).hide()
	var b=load("res://scripts/campaign/kitchen_island.gd").new()
	stone(visual.get_node("Kitchen_01"))
	b.block()
	b.carton(home,layer)
	b.blender(home,layer)
	b.pan()
	b.crock()
	b.spices()
	b.mount(home,"Preparation",layer)
	preload("res://scripts/campaign/still_life.gd").fit(home,layer)

func block():
	pose.origin=BOARD
	# A recessed juice channel turns continuously through the corners.
	# Each row is inset, height, normal tilt (outward from Y) and colour.
	var maple=Color("dfb279")
	var hollow=Color("aa7546")
	use(WOOD)
	var start=count
	for row in [[.006,-.033,PI,MAPLE],[.001,-.031,2.1,MAPLE],[0.,-.027,PI*.5,MAPLE],
			[0.,-.006,PI*.5,maple],[.002,-.002,.79,maple],[.006,0.,0.,maple],
			[.017,0.,0.,maple],[.019,-.001,-.76,MAPLE],[.021,-.003,0.,hollow],
			[.023,-.001,.76,MAPLE],[.025,0.,0.,maple]]:
		for i in 4:
			var hub=Vector3(.163 if i in [0,3] else -.163,row[1],.251 if i<2 else -.251)
			for j in 7:
				var angle=(i+j/6.)*PI*.5
				var out=Vector3(cos(angle),0,sin(angle))
				point(hub+out*(.046-row[0]),out*sin(row[2])+Vector3.UP*cos(row[2]),row[3])
		if count>start+28: join(count-56,28)
	cap(start,28,false); cap(count-28,28,true)
	# Knife wear and narrow end-grain inlays stop at the channel.
	for i in 18:
		var at=Vector3(.091*cos(i*11.9),.00017,-.041+.083*sin(i*7.4))
		box(at,Vector3(.049+.027*cos(i*1.5),.00019,.0009),Color("c19564") if i%3 else Color("ebc18a"),WOOD,Basis(Vector3.UP,.44+.72*cos(i*2.2)))
	for side in [-1,1]:
		box(Vector3(0,0,.218*side),Vector3(.363,.0007,.006),Color("805037"),WOOD)
		for x in [-.161,.161]:
			rod(Vector3(x,-.003,.218*side),Vector3(x,.0008,.218*side),.0043,BRASS,METAL)
		rod(Vector3(-.193,-.017,.07*side),Vector3(-.235,-.017,.07*side),.0058,BRASS)
		rod(Vector3(-.203,-.017,.07*side),Vector3(-.212,-.017,.07*side),.013,TIN)
	sweep(PackedVector3Array([Vector3(-.231,-.017,-.07),Vector3(-.24,-.017,-.068),Vector3(-.244,-.017,-.061),Vector3(-.244,-.017,.061),Vector3(-.24,-.017,.068),Vector3(-.231,-.017,.07)]),.0061,BRASS)
	# The two blade edges and the back of the chipped red grip rest on wood.
	pose=Transform3D(Basis(Vector3.UP,-.24),BOARD+Vector3(.118,.0115,.119))
	soft(Vector3.ZERO,Vector3(.033,.023,.145),.016,OX,GLAZE,Basis.IDENTITY,.009)
	for z in [-.037,.041]:
		rod(Vector3(0,.009,z),Vector3(0,.012,z),.0037,TIN)
		box(Vector3(0,.0121,z),Vector3(.005,.0005,.0009),INK)
	for s in [-1,1]:
		sweep(PackedVector3Array([Vector3(.009*s,0,-.043),Vector3(.015*s,0,-.083),Vector3(.034*s,-.006,-.101),Vector3(.036*s,-.0085,-.136)]),.0029,TIN)
	for z in [-.123,-.131]:
		box(Vector3(0,-.009,z),Vector3(.073,.002,.006),TIN,METAL,Basis(Vector3.RIGHT,.28))
		box(Vector3(0,-.0073,z+.002),Vector3(.065,.0007,.0016),LIGHT,METAL)
	pose=Transform3D.IDENTITY

func carton(home: Node3D,layer: int):
	# Empty box returned to its tabs, not a second pizza. The front panel
	# overlaps the locked flap. The two side wings tuck inside the tray.
	pose=PACK
	var e=SIZE*.5
	var kraft=Color("efd7ba")
	var edge=Color("9c6e49")
	var seal=Color("933324")
	soft(Vector3(0,.0023,0),Vector3(SIZE,.0046,SIZE),.008,kraft,PAPER,Basis.IDENTITY,.0011)
	for sign in [-1,1]:
		soft(Vector3(sign*(e-.004),.033,0),Vector3(.007,.061,SIZE-.008),.003,kraft,PAPER,Basis.IDENTITY,.001)
		soft(Vector3(0,.033,sign*(e-.004)),Vector3(SIZE-.013,.061,.007),.003,Color.WHITE,PAPER,Basis.IDENTITY,.001)
		# Crushed edges on the internal double fold and the lower side stripe.
		box(Vector3(sign*(e-.012),.033,0),Vector3(.005,.058,SIZE-.026),kraft,PAPER)
		box(Vector3(sign*(e-.0003),.016,0),Vector3(.001,.008,SIZE-.018),seal,PAPER)
		box(Vector3(0,.016,sign*(e-.0003)),Vector3(SIZE-.019,.008,.001),seal,PAPER)
		for i in 2:
			var d=sign*(.111+.03*i)
			var at=Vector3(d,.041,sign*(e-.0005))
			turn(at,[Vector2(.0093,0),Vector2(.0088,.001),Vector2(.0072,.0012),Vector2(.0069,0)],edge,PAINT,18,FACE if sign>0 else Basis(Vector3.RIGHT,-PI*.5))
			rod(at,at+Vector3.BACK*sign*.0007,.007,INK,PAINT,16)
		# Folded triangles lock the lid flush to the front returns.
		for z in [-1,1]:
			box(Vector3(sign*(e-.006),.033,z*(e-.012)),Vector3(.016,.06,.009),kraft,PAPER,Basis(Vector3.UP,.79*sign*z))
	# The cover, return and exposed corrugation have physical thickness.
	soft(Vector3(0,.0658,0),Vector3(SIZE+.002,.0058,SIZE+.001),.009,Color.WHITE,PAPER,Basis.IDENTITY,.0012)
	for sign in [-1,1]:
		box(Vector3(sign*(e+.0003),.065,0),Vector3(.0016,.0028,SIZE-.018),edge,PAPER)
		box(Vector3(0,.065,sign*e),Vector3(SIZE-.018,.0029,.0016),edge,PAPER)
		for row in 3:
			var z=-.146+row*.131
			box(Vector3(sign*(e+.0009),.065,z),Vector3(.001,.0024,.072),kraft,PAPER)
	# Central thumb tab and the torn remnant of a vermilion guarantee.
	soft(Vector3(0,.051,e+.0018),Vector3(.116,.004,.032),.006,Color.WHITE,PAPER,FACE,.0007)
	soft(Vector3(-.002,.045,e+.0042),Vector3(.036,.001,.041),.003,seal,PAPER,FACE,.0003)
	for i in 2: box(Vector3(-.002,.059-.026*i,e+.0048),Vector3(.031,.0014,.0003),IVORY)
	for i in 8:
		box(Vector3(-.0178+.0044*i,.0659,e+.0042),Vector3(.0046,.001+.0019*(i%3),.0009),seal,PAPER)
	var lid=MeshInstance3D.new(); lid.name="XiaomanLid"
	lid.mesh=QuadMesh.new(); lid.mesh.size=Vector2.ONE*(SIZE-.01)
	var mat=StandardMaterial3D.new()
	mat.albedo_texture=preload("res://assets/fieldwork/pizza_carton.png")
	mat.roughness=.88
	mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	lid.material_override=mat; lid.layers=layer
	lid.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	home.add_child(lid)
	lid.transform=PACK*Transform3D(Basis(Vector3.RIGHT,-PI*.5),Vector3(0,.0691,0))
	pose=Transform3D.IDENTITY

func blender(home: Node3D,layer: int):
	pose=Transform3D(Basis(Vector3.UP,-1.84),MOTOR)
	var o=Vector3.ZERO
	# Three compliant feet keep the blade drive off the stone.
	for foot in [Vector3(-.078,0.,.076),Vector3(.078,0.,.076),Vector3(0.,0.,-.077)]:
		turn(foot,[Vector2(0.,0.),Vector2(.026,0.),Vector2(.027,.003),Vector2(.028,.014)],INK,RUBBER,16)
	soft(Vector3(0,.024,0),Vector3(.255,.028,.238),.042,INK,RUBBER)
	soft(Vector3(0,.085,0),Vector3(.257,.122,.243),.056,Color.WHITE,JADE,Basis.IDENTITY,.026)
	soft(Vector3(0,.027,0),Vector3(.259,.009,.245),.054,BRASS,METAL)
	soft(Vector3(0,.135,-.012),Vector3(.214,.029,.194),.046,FERN,GLAZE,Basis.IDENTITY,.012)
	for side in [-1,1]:
		for i in 7:
			var z=i*.014-.046
			soft(Vector3(side*.128,.075,z),Vector3(.008,.004,.048),.003,INK,PAINT,Basis(Vector3.BACK,PI*.5)*Basis(Vector3.UP,PI*.5),.0013)
			box(Vector3(side*.13,.081,z+.004),Vector3(.004,.041,.0025),CELADON,GLAZE)
		for x in [-.075,.075]:
			rod(Vector3(x,.066,side*.115),Vector3(x,.066,side*.122),.004,TIN,METAL,12)
	turn(o,[Vector2(.107,.137),Vector2(.091,.157),Vector2(.085,.169),Vector2(.079,.171)],TIN,METAL,36)
	turn(o,[Vector2(.081,.169),Vector2(.081,.178),Vector2(.061,.192),Vector2(0,.192)],FERN,GLAZE,36)
	# Steel spindle and two crossed pitched blades, visible through the pitcher.
	rod(Vector3(0,.187,0),Vector3(0,.236,0),.011,TIN)
	for i in 2: box(Vector3(0,.211+.011*i,0),Vector3(.099,.002,.013),TIN,METAL,Basis(Vector3.UP,.71+i*PI*.5)*Basis(Vector3.BACK,.16))
	var dial=Vector3(0,.09,.122)
	turn(dial,[Vector2(.045,-.005),Vector2(.044,.005),Vector2(.036,.009),Vector2(0,.009)],LIGHT,GLAZE,32,FACE)
	turn(dial,[Vector2(.028,.008),Vector2(.026,.032),Vector2(.022,.035),Vector2(0,.035)],FERN,GLAZE,32,FACE)
	for k in 9:
		var rot=Basis(Vector3.BACK,-.34*(k-4))
		box(dial+rot*Vector3(0,.037,.009),Vector3(.0026,.008,.0018),OX if k==0 else INK,PAINT,rot)
	for i in 22:
		var t=Basis(Vector3.BACK,TAU*i/22.)
		box(dial+t*Vector3(0,.026,.021),Vector3(.0037,.0023,.018),CELADON,GLAZE,t)
	box(dial+Vector3(0,.012,.035),Vector3(.004,.023,.003),LIGHT)
	turn(dial,[Vector2(.006,.034),Vector2(.005,.037),Vector2(0.,.037)],BRASS,METAL,16,FACE)
	var glass=preload("res://scripts/campaign/residential_mesh.gd").new()
	glass.pose=pose
	glass.turn(o,[Vector2(.068,.181),Vector2(.078,.218),Vector2(.11,.427),Vector2(.109,.454),Vector2(.106,.461),Vector2(.103,.451)],IVORY,PAINT,40)
	for i in 10:
		var dir=Vector3.RIGHT.rotated(Vector3.UP,TAU*i/10.)
		glass.rod(dir*.078+Vector3.UP*.224,dir*.11+Vector3.UP*.424,.0035,LIGHT)
	for i in 8:
		var z=.083+.0036*i
		box(Vector3(0,.249+.024*i,z),Vector3(.043 if i%2==0 else .022,.0023,.0022),LIGHT)
	var cup=glass.mount(home,"ClearPitcher",layer)
	var liquid=ShaderMaterial.new(); liquid.shader=preload("res://shaders/vessel_glass.gdshader")
	cup.material_override=liquid
	sweep(PackedVector3Array([Vector3(.075,.258,0),Vector3(.129,.263,0),Vector3(.145,.269,0),Vector3(.156,.284,0),Vector3(.169,.399,0),Vector3(.165,.415,0),Vector3(.154,.425,0),Vector3(.137,.427,0),Vector3(.099,.427,0)]),.014,FERN,GLAZE,12)
	turn(o,[Vector2(.078,.192),Vector2(.08,.204),Vector2(.078,.216)],TIN,METAL,40)
	turn(o,[Vector2(.109,.438),Vector2(.112,.447)],INK,RUBBER,40)
	turn(o,[Vector2(.111,.441),Vector2(.117,.45),Vector2(.116,.464),Vector2(.099,.473),Vector2(.05,.478),Vector2(0,.478)],Color.WHITE,JADE,40)
	turn(o,[Vector2(.116,.448),Vector2(.117,.454)],TIN,METAL,40)
	turn(o,[Vector2(.039,.476),Vector2(.041,.491),Vector2(.034,.499),Vector2(0,.499)],FERN,GLAZE,24)
	pose=Transform3D.IDENTITY

func pan():
	pose=Transform3D(Basis(Vector3.UP,-.154),Vector3(3.431,TOP,-3.695))
	var o=Vector3.ZERO
	# Rolled rim and the turned steel heat-spreader are separate from the
	# outer enamel and the dark, scuffed cooking surface.
	turn(o,[Vector2(.0,0.),Vector2(.092,0.),Vector2(.097,.001),Vector2(.103,.005)],TIN,METAL,48)
	turn(o,[Vector2(.103,.005),Vector2(.115,.009),Vector2(.123,.017),Vector2(.129,.029),Vector2(.138,.067),Vector2(.14,.072)],Color("a63223"),GLAZE,48)
	turn(o,[Vector2(.14,.072),Vector2(.141,.075),Vector2(.139,.078),Vector2(.134,.078),Vector2(.132,.075)],TIN,METAL,48)
	turn(o,[Vector2(.132,.075),Vector2(.121,.032),Vector2(.112,.021),Vector2(.102,.016),Vector2(.091,.014),Vector2(0.,.014)],Color("98a4a9"),IRON,48)
	turn(o,[Vector2(.132,.044),Vector2(.134,.051)],Color("bc4734"),GLAZE,48)
	# Inner rivets on a steel saddle, with an insulated ferrule around the
	# walnut tang. Rivets and hanging eye align with the tilted handle.
	for side in [-1,1]:
		var at=Vector3(.022*side,.049,.121)
		turn(at,[Vector2(.0,0.),Vector2(.006,.0005),Vector2(.0075,.003),Vector2(.007,.016)],TIN,METAL,16,FACE)
		sweep(PackedVector3Array([at+Vector3.BACK*.008,at+Vector3.BACK*.034,Vector3(.012*side,.06,.17)]),.005,TIN)
	soft(Vector3(0.,.063,.174),Vector3(.046,.033,.069),.014,TIN,METAL,Basis(Vector3.RIGHT,-.228),.009)
	pose=pose*Transform3D(Basis(Vector3.RIGHT,-.177),Vector3(0.,.066,.192))
	soft(Vector3(0,0,.099),Vector3(.05,.037,.224),.024,FERN,GLAZE,Basis.IDENTITY,.014)
	soft(Vector3(0,0,.012),Vector3(.052,.039,.011),.005,BRASS,METAL,Basis.IDENTITY,.004)
	soft(Vector3(0,.016,.102),Vector3(.03,.007,.164),.014,Color("955b37"),WOOD)
	for z in [.042,.162]:
		rod(Vector3(0,.018,z),Vector3(0,.02,z),.0045,TIN,METAL,12)
		box(Vector3(0,.0204,z),Vector3(.005,.0008,.001),INK,PAINT,Basis(Vector3.UP,z*20.))
	var loop=PackedVector3Array()
	for i in 17:
		var angle=PI*(i/16.-.5)
		loop.append(Vector3(.019*sin(angle),0.,.198+.03*cos(angle)))
	sweep(loop,.003,TIN,METAL,8)
	pose=Transform3D.IDENTITY

func crock():
	pose=Transform3D(Basis.IDENTITY,Vector3(3.213,TOP,-4.049))
	var o=Vector3.ZERO
	turn(o,[Vector2(0.,.005),Vector2(.047,.005),Vector2(.048,0.),Vector2(.058,0.),Vector2(.061,.005),Vector2(.061,.011),Vector2(.068,.019),Vector2(.069,.027)],VESSEL,GLAZE,40)
	turn(o,[Vector2(.075,.152),Vector2(.076,.159),Vector2(.08,.164),Vector2(.08,.171),Vector2(.078,.175),Vector2(.072,.176),Vector2(.069,.173),Vector2(.068,.164),Vector2(.061,.029),Vector2(.055,.014),Vector2(0,.014)],VESSEL,GLAZE,40)
	for y in [.012,.022,.156,.168]:
		var r=.0799 if y>.16 else .0757 if y>.15 else .0688 if y>.02 else .0648
		turn(o,[Vector2(r-.0005,y),Vector2(r+.0004,y+.001),Vector2(r+.0005,y+.003),Vector2(r-.0007,y+.004)],COBALT,GLAZE,40)
	# A transfer from the same blue-and-white kiln as the supper bowls;
	# one continuous river panorama, duplicated seam on the far side.
	use(CHINA)
	var start=count
	for j in 2:
		for i in 41:
			var t=i/40.
			var dir=Vector3(cos(TAU*t),0,sin(TAU*t))
			tool.set_uv(Vector2(.997-.994*t,.239-.231*j))
			point(dir*(.069+.006*j)+Vector3.UP*(.027+.125*j),(dir-Vector3.UP*.048).normalized(),Color.WHITE)
	join(start,41,false)
	# Two matched pairs: square lacquering above, taper to the fine tips.
	# Rest each pair against the inside of the rim, not through the glaze.
	for pair in 2:
		var group=Basis(Vector3.UP,-.78 if pair==0 else .235)
		for side in [-1,1]:
			var a=group*Vector3(.003*side,.014,.034)
			var rim=group*Vector3(.0046*side,.17,.064)
			var top=a+(rim-a)*((.28-.031*pair+.003*side)/.156)
			var axis=Basis(Quaternion(Vector3.UP,(top-a).normalized()))
			var h=top.distance_to(a)
			var dye=Color("843129") if pair==0 else Color("54342a")
			turn(a,[Vector2(.0022,0.),Vector2(.0037,.153),Vector2(.0042,h-.053)],TRAY,WOOD,8,axis)
			turn(a,[Vector2(.0042,h-.053),Vector2(.0044,h-.004),Vector2(.004,h),Vector2(0.,h)],dye,GLAZE,8,axis)
			for z in [h-.049,h-.045,h-.012]:
				turn(a,[Vector2(.00458,z),Vector2(.00458,z+.0016)],BRASS,METAL,8,axis)
	# One turned bamboo rice paddle; the neck flares into a curved blade.
	var pivot=Vector3(-.021,.014,-.017)
	var rot=Basis(Vector3.RIGHT,-.235)*Basis(Vector3.UP,-1.12)
	turn(pivot,[Vector2(.009,0.),Vector2(.012,.009),Vector2(.010,.181),Vector2(.009,.21)],MAPLE,WOOD,12,rot)
	var origin=pose
	pose=pose*Transform3D(rot,pivot)
	use(WOOD)
	for section in [[.187,.009,.009,0.],[.21,.011,.006,0.],[.23,.024,.004,.002],[.257,.034,.004,.004],[.279,.036,.004,.008],[.295,.03,.003,.014],[.303,.023,.0029,.017],[.309,.009,.0024,.02],[.31,.001,.001,.021]]:
		for k in 20:
			var a=TAU*k/20.
			var n=Vector3(.4*cos(a),.13,sin(a)).normalized()
			var edge=cos(a)
			point(Vector3(section[1]*edge,section[0],section[3]+section[2]*(sin(a)+edge*edge)),n,MAPLE if k%3 else Color("d6ab72"))
		if section[0]>.187: join(count-40,20)
	cap(count-20,20,true)
	pose=origin
	# The handle sits behind the chopsticks; each wire turns back into its
	# own ferrule. Silhouette and the stripes stay legible at room distance.
	var grip=Vector3(.023,.014,-.015)
	var axle=Basis(Vector3.BACK,-.166)*Basis(Vector3.RIGHT,-.064)
	turn(grip,[Vector2(.011,0.),Vector2(.013,.007),Vector2(.013,.169),Vector2(.01,.191),Vector2(.01,.204),Vector2(0.,.204)],Color("58342a"),WOOD,14,axle)
	turn(grip,[Vector2(.011,.188),Vector2(.011,.206),Vector2(0.,.206)],TIN,METAL,14,axle)
	for i in 5:
		var across=Vector3.RIGHT.rotated(Vector3.UP,PI*i*.2)
		var path=PackedVector3Array()
		for sample in 21:
			var step=PI*sample/20.
			var r=.007+.056*pow(maxf(0.,sin(step)),1.39)
			var h=.205+(.131-.002*i)*sin(step)
			path.append(grip+axle*(across*cos(step)*r+Vector3.UP*h))
		sweep(path,.0018,LIGHT,METAL,6)
	pose=Transform3D.IDENTITY

func spices():
	# Wire bail storage jars replace the open placeholder dishes.
	for i in 3:
		var a=Vector3(5.198 if i==2 else 5.43,TOP,-3.61-.175*(i%2))
		var h=.159 if i==0 else .184 if i==1 else .092
		var glaze=[FERN,CELADON,IVORY][i]
		turn(a,[Vector2(.044,0),Vector2(.058,.006),Vector2(.066,.02),Vector2(.067,h-.026),Vector2(.062,h-.01),Vector2(.05,h),Vector2(0,h)],glaze,GLAZE,32)
		turn(a,[Vector2(.049,h-.002),Vector2(.055,h+.006),Vector2(.055,h+.02),Vector2(.046,h+.027),Vector2(0,h+.027)],TRAY,WOOD,32)
		turn(a,[Vector2(.066,h-.026),Vector2(.066,h-.015)],BRASS,METAL,32)
		for sign in [-1,1]:
			tube([a+Vector3(-.063,h-.021,.011*sign),a+Vector3(-.073,h+.015,.011*sign),a+Vector3(-.036,h+.03,.011*sign),a+Vector3(.038,h+.03,.011*sign),a+Vector3(.066,h-.022,.011*sign)],.0024,TIN)
		box(a+Vector3(-.07,h-.031,0),Vector3(.009,.042,.029),TIN,METAL)
		rod(a+Vector3(-.076,h-.04,-.02),a+Vector3(-.076,h-.04,.02),.003,BRASS)
	# Tools actually suspended from the rail under the cupboard.
	rod(Vector3(5.725,1.979,-4.425),Vector3(5.725,1.979,-3.518),.012,TIN)
	for z in [-4.39,-3.551]: rod(Vector3(5.711,1.979,z),Vector3(5.835,1.979,z),.019,FERN,GLAZE)
	for i in 6:
		var top=Vector3(5.675,1.93,-4.292+i*.129)
		var end=top-Vector3.UP*(.219+.027*(i%3))
		tube([top,top+Vector3(0,.063,0),top+Vector3(.063,.065,0),top+Vector3(.073,.031,0)],.004,TIN)
		rod(top,end,.008,TIN)
		rod(top,top.lerp(end,.47),.013,TRAY if i%2==1 else OX,WOOD if i%2 else GLAZE)
		if i in [1,4]:
			for j in 5:
				rod(end+Vector3(0,-.078,.017*(j-2)),end,.005,TIN)
			rod(end+Vector3(0,-.076,-.034),end+Vector3(0,-.076,.034),.005,TIN)
		else:
			turn(end-Vector3.UP*.04,[Vector2(0,-.011),Vector2(.029,-.007),Vector2(.04,.008),Vector2(.04,.012),Vector2(.028,-.005),Vector2(0,-.008)],TIN,METAL,18,Basis(Vector3.BACK,1.1))
