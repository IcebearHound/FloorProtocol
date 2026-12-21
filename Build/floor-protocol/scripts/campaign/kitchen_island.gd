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
const SIZE=.461
const MOTOR=Vector3(3.369,TOP,-4.761)

func surface(finish: int) -> StandardMaterial3D:
	if finish!=PAPER: return super.surface(finish)
	var m=super.surface(PAINT)
	m.uv1_triplanar=true; m.uv1_scale=Vector3.ONE*3.1
	m.albedo_texture=preload("res://assets/fieldwork/carton.png")
	m.albedo_color=Color(1.11,1.13,1.16)
	m.roughness=.89
	return m

static func fit(home: Node3D,visual: Node3D,layer: int):
	for name in ["Blender","Blender_Tapa","Blender_Vaso","Box_Pizza_002","Cutlery","Sarten","Gadgets","Plate_food_001"]:
		visual.get_node(name).hide()
	var b=load("res://scripts/campaign/kitchen_island.gd").new()
	b.block()
	b.carton(home,layer)
	b.blender(home,layer)
	b.pan_and_crock()
	b.spices()
	b.mount(home,"Preparation",layer)
	preload("res://scripts/campaign/still_life.gd").fit(home,layer)

func block():
	pose.origin=BOARD
	soft(Vector3(0,-.0165,0),Vector3(.418,.033,.594),.046,Color("e2be89"),WOOD,Basis.IDENTITY,.006)
	# Walnut end splines, brass plugs and a bent pull secured on its underside.
	for side in [-1,1]:
		box(Vector3(0,-.016,.218*side),Vector3(.414,.033,.008),Color("825133"),WOOD)
		for x in [-.162,.162]:
			rod(Vector3(x,-.004,.218*side),Vector3(x,.001,.218*side),.0046,BRASS,METAL)
		rod(Vector3(-.193,-.017,.07*side),Vector3(-.235,-.017,.07*side),.0058,BRASS)
		rod(Vector3(-.203,-.017,.07*side),Vector3(-.212,-.017,.07*side),.013,TIN)
	tube([Vector3(-.235,-.017,-.07),Vector3(-.244,-.017,-.061),Vector3(-.244,-.017,.061),Vector3(-.235,-.017,.07)],.0061,BRASS)
	# U-shaped peeler, inner blade and two visible rivets.
	pose=Transform3D(Basis(Vector3.UP,-.24),BOARD+Vector3(.118,.013,.119))
	soft(Vector3.ZERO,Vector3(.033,.023,.145),.016,OX,GLAZE,Basis.IDENTITY,.009)
	for z in [-.037,.041]:
		rod(Vector3(0,.009,z),Vector3(0,.012,z),.0037,TIN)
	for s in [-1,1]:
		tube([Vector3(.009*s,0,-.043),Vector3(.015*s,0,-.083),Vector3(.037*s,0,-.101),Vector3(.036*s,0,-.136)],.0029,TIN)
	for z in [-.123,-.131]:
		box(Vector3(0,0,z),Vector3(.073,.003,.006),TIN,METAL,Basis(Vector3.RIGHT,.28))
	pose=Transform3D.IDENTITY

func carton(home: Node3D,layer: int):
	var mat=StandardMaterial3D.new()
	mat.albedo_texture=preload("res://assets/fieldwork/pizza_carton.png")
	mat.roughness=.91
	mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var lid=MeshInstance3D.new(); lid.name="XiaomanLid"
	lid.mesh=QuadMesh.new(); lid.mesh.size=Vector2.ONE*SIZE
	lid.material_override=mat; lid.layers=layer
	lid.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	home.add_child(lid)
	pose=Transform3D(Basis(Vector3.UP,-1.32),Vector3(2.994,TOP,-3.305))
	var e=SIZE*.5
	box(Vector3(0,.003,0),Vector3(SIZE,.006,SIZE),Color.WHITE,PAPER)
	box(Vector3(0,.007,0),Vector3(.43,.002,.43),IVORY)
	for s in [-1,1]:
		box(Vector3(s*(e-.004),.034,0),Vector3(.006,.064,SIZE-.003),Color.WHITE,PAPER)
		box(Vector3(0,.034,s*(e-.004)),Vector3(SIZE-.003,.064,.006),Color.WHITE,PAPER)
		box(Vector3(0,.014,s*e),Vector3(SIZE,.009,.001),OX)
		for i in 2:
			var z=s*(e+.0005)
			var d=.102+.029*i
			rod(Vector3(s*d,.043,z),Vector3(s*d,.043,z+.002*s),.0075,INK,PAINT,14)
	# Open at the thumb notch, back crease fixed to the tray.
	pose=pose*Transform3D(Basis(Vector3.RIGHT,-.172),Vector3(0,.067,-e))
	box(Vector3(0,.002,e),Vector3(SIZE,.006,SIZE),Color.WHITE,PAPER)
	lid.transform=pose*Transform3D(Basis(Vector3.RIGHT,-PI*.5),Vector3(0,.0059,e))
	for s in [-1,1]:
		box(Vector3(s*(e-.01),-.025,e),Vector3(.005,.052,SIZE-.038),Color.WHITE,PAPER)
		box(Vector3(s*.18,-.017,SIZE),Vector3(.035,.04,.004),Color.WHITE,PAPER)
		box(Vector3(s*.18,-.014,SIZE+.003),Vector3(.013,.035,.002),OX)
	box(Vector3(0,-.012,SIZE),Vector3(.126,.026,.004),Color.WHITE,PAPER)
	box(Vector3(0,-.012,SIZE+.003),Vector3(.037,.025,.002),Color("83291e"))
	pose=Transform3D.IDENTITY

func blender(home: Node3D,layer: int):
	pose=Transform3D(Basis(Vector3.UP,-1.84),MOTOR)
	var o=Vector3.ZERO
	soft(Vector3(0,.019,0),Vector3(.255,.034,.238),.042,INK)
	soft(Vector3(0,.085,0),Vector3(.257,.122,.243),.056,CELADON,GLAZE,Basis.IDENTITY,.026)
	soft(Vector3(0,.027,0),Vector3(.259,.009,.245),.054,BRASS,METAL)
	for side in [-1,1]:
		for i in 7:
			box(Vector3(side*.128,.072,i*.013-.046),Vector3(.003,.046,.0065),FERN)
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
	box(dial+Vector3(0,.012,.035),Vector3(.004,.023,.003),LIGHT)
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
	tube([Vector3(.075,.258,0),Vector3(.136,.263,0),Vector3(.156,.284,0),Vector3(.169,.399,0),Vector3(.156,.427,0),Vector3(.099,.427,0)],.014,FERN,GLAZE)
	turn(o,[Vector2(.111,.441),Vector2(.117,.45),Vector2(.116,.464),Vector2(.099,.473),Vector2(.05,.478),Vector2(0,.478)],CELADON,GLAZE,40)
	turn(o,[Vector2(.116,.448),Vector2(.117,.454)],TIN,METAL,40)
	turn(o,[Vector2(.039,.476),Vector2(.041,.491),Vector2(.034,.499),Vector2(0,.499)],FERN,GLAZE,24)
	pose=Transform3D.IDENTITY

func pan_and_crock():
	var o=Vector3.ZERO
	pose=Transform3D(Basis(Vector3.UP,-.087),Vector3(3.431,TOP,-3.695))
	turn(o,[Vector2(.103,0),Vector2(.112,.003),Vector2(.118,.015),Vector2(.139,.068),Vector2(.14,.072)],OX,GLAZE,40)
	turn(o,[Vector2(.14,.072),Vector2(.139,.079),Vector2(.133,.077),Vector2(.132,.073)],TIN,METAL,40)
	turn(o,[Vector2(.133,.075),Vector2(.106,.016),Vector2(.1,.012),Vector2(0,.012)],Color("34393c"),PAINT,40)
	for s in [-1,1]:
		var a=Vector3(.018*s,.052,.119)
		rod(a,a+Vector3.BACK*.038,.006,TIN)
	soft(Vector3(0,.064,.189),Vector3(.044,.036,.098),.02,TIN,METAL,Basis(Vector3.RIGHT,-.24))
	soft(Vector3(0,.09,.301),Vector3(.054,.044,.205),.022,FERN,GLAZE,Basis(Vector3.RIGHT,-.20),.012)
	rod(Vector3(0,.124,.378),Vector3(0,.137,.378),.009,TIN)
	pose.origin=Vector3(3.213,TOP,-4.049)
	turn(o,[Vector2(.055,0),Vector2(.067,.007),Vector2(.074,.165),Vector2(.08,.185),Vector2(.077,.19),Vector2(.069,.19),Vector2(.066,.151),Vector2(.058,.01),Vector2(0,.01)],IVORY,GLAZE,36)
	for y in [.016,.141,.175]:
		var w=.075 if y>.1 else .068
		turn(o,[Vector2(w,y),Vector2(w+.002,y+.008)],FERN,GLAZE,36)
	for i in 7:
		var rot=Basis(Vector3.UP,i*2.4+.48)
		var a=rot*Vector3(.016,.01,0)
		var tip=rot*Vector3(.071+.01*(i%2),.253+.017*(i%4),0)
		rod(a,tip,.005,TRAY,WOOD)
		rod(tip,tip+(tip-a)*.25,.006,OX if i%2 else FERN,GLAZE)
		rod(tip,tip+(tip-a)*.018,.0062,BRASS)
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
