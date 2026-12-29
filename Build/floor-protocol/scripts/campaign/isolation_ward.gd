extends "res://scripts/campaign/casting_surface.gd"
## Pressed-metal hospital lights. One fixed housing and one live diffuser
## per original ceiling point. Rails sit above every doorway and sign.
const OLD=Color("a79e8d")
const RIM=Color("d8e1ef")
const BLACK=Color("676b78")
const DOWN=Basis(Vector3.RIGHT,PI)

func drum():
	turn(Vector3.ZERO,[Vector2(.228,-.009),Vector2(.261,.011),Vector2(.258,.043),Vector2(.243,.049),Vector2(.243,.088),Vector2(.279,.099),Vector2(.286,.138),Vector2(.283,.154),Vector2(.272,.172),Vector2(.232,.172),Vector2(.222,.16),Vector2(.211,.128),Vector2(.0,.128)],Color.WHITE,IRON,48,DOWN)
	turn(Vector3.ZERO,[Vector2(.284,.133),Vector2(.288,.137),Vector2(.286,.151),Vector2(.281,.154),Vector2(.273,.155)],LIGHT,ZINC,48,DOWN)
	turn(Vector3.ZERO,[Vector2(.234,.17),Vector2(.228,.178),Vector2(.219,.178),Vector2(.216,.15)],RIM,COPPER,48,DOWN)
	for i in 24:
		var a=i*TAU/24.
		var direction=Vector3.RIGHT.rotated(Vector3.UP,a)
		var rib=Basis(Vector3.UP,a)
		box(direction*.255+Vector3.DOWN*.072,Vector3(.028,.054,.016),OLD,ZINC,rib)
		if i%3==0: stud(direction*.256+Vector3.DOWN*.173,1.,DOWN)
	# The steel birdcage swells below the lens.
	for i in 8:
		var side=Vector3.RIGHT.rotated(Vector3.UP,i*TAU/8.)
		tube([side*.222+Vector3.DOWN*.164,side*.214+Vector3.DOWN*.207,side*.172+Vector3.DOWN*.245,side*.066+Vector3.DOWN*.264,Vector3.DOWN*.265],.0048,RIM,ZINC)
	var brace=[]
	for j in 41:
		brace.append(Vector3.RIGHT.rotated(Vector3.UP,j*TAU/40.)*.172+Vector3.DOWN*.246)
	tube(brace,.0042,RIM,ZINC)
	turn(Vector3.ZERO,[Vector2(.037,.249),Vector2(.036,.267),Vector2(.023,.272),Vector2(.019,.277),Vector2(.0,.277)],RIM,COPPER,18,DOWN)

func lamp():
	turn(Vector3.ZERO,[Vector2(.219,.145),Vector2(.218,.174),Vector2(.201,.201),Vector2(.17,.225),Vector2(.13,.237),Vector2(.076,.247),Vector2(.0,.249)],Color.WHITE,GLAZE,48,DOWN)

func lattice():
	for axis in [-1.,1.]:
		# Enclosed bell circuits turn along the crown of each wing.
		var x=3.72*axis
		for d in [-.035,.035]:
			rod(Vector3(x+d,3.119,-7.91),Vector3(x+d,3.119,7.69),.023,IVORY,ZINC)
			rod(Vector3(-10.91,3.128,1.12*axis+d),Vector3(10.92,3.128,1.12*axis+d),.017,RIM,ZINC)
		for z in [-6.5,-4.5,-2.5,-1.12,1.12,3.35,5.5,7.68]:
			soft(Vector3(x,3.135,z),Vector3(.194,.122,.139),.017,BLACK,IRON)
			stud(Vector3(x,3.071,z),1.09,DOWN)
	for area in preload("res://scripts/campaign/safe07_structure.gd").SLABS:
		var mid=area.get_center()
		for i in range(ceili(area.position.x/1.146),ceili(area.end.x/1.146)):
			box(Vector3(i*1.146,3.182,mid.y),Vector3(.021,.038,area.size.y),OLD,ZINC)
		for i in range(ceili(area.position.y/1.053),ceili(area.end.y/1.053)):
			box(Vector3(mid.x,3.184,i*1.053),Vector3(area.size.x,.033,.021),OLD,ZINC)
	for x in [-7.,0.,7.]:
		for z in [-5.,3.]:
			var rail=1.12*signf(z)
			rod(Vector3(x,3.139,rail),Vector3(x,3.139,z),.018,OLD,ZINC)
			var at=Vector3(x+1.56,3.144,z-.67)
			soft(at,Vector3(.71,.052,.62),.055,OLD,ZINC)
			soft(at+Vector3.DOWN*.036,Vector3(.651,.044,.57),.036,Color.WHITE,RUBBER)
			for j in 14:
				box(at+Vector3(0,-.063,.236-j*.036),Vector3(.611,.021,.022),RIM,ZINC,Basis(Vector3.RIGHT,-.6))
	# Drop to the terminal and along its sill. Nothing across the east door.
	rod(Vector3(6.1,1.738,-1.853),Vector3(6.1,3.123,-1.853),.024,IVORY,ZINC)
	for y in [1.88,2.59,3.064]:
		casting(Vector3(6.1,y,-1.87),Vector3(.122,.068,.095),.012,IRON)
		for n in [-1.,1.]: stud(Vector3(6.1+.042*n,y,-1.822),.61)
	tube([Vector3(6.1,3.118,-1.853),Vector3(6.1,3.118,-1.19),Vector3(6.17,3.119,-1.12)],.024,IVORY,ZINC)

static func ceiling(parent):
	var metal=new()
	metal.lattice()
	metal.attach(parent,"ServiceRails")
	var shell=new(); shell.drum()
	var lamp=new(); lamp.lamp()
	return [shell.bake(),lamp.bake()]

static func fit(parent,point,lenses: Array) -> StandardMaterial3D:
	var glass=StandardMaterial3D.new()
	glass.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	for i in 2:
		var casing=MeshInstance3D.new()
		casing.mesh=lenses[i]
		casing.name=("Cage" if i==0 else "Opal")+str(point.get_index())
		casing.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(casing); casing.position=Vector3(point.position.x,3.162,point.position.z)
		if i==1: casing.material_override=glass
	return glass

static func plaster(source: Material,top: bool) -> StandardMaterial3D:
	var washed=source.duplicate()
	washed.albedo_texture=preload("res://assets/fieldwork/rain_limewash.png")
	washed.uv1_triplanar=true
	washed.uv1_scale=Vector3(.115,.398,.115)
	washed.albedo_color=Color("fffef3" if top else "b6c5d6")
	washed.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	washed.roughness=.824
	return washed

static func trim(source: Material) -> StandardMaterial3D:
	var coating=source.duplicate()
	coat(coating,IRON)
	coating.albedo_color=Color(1.88,1.92,2.02)
	coating.uv1_scale=Vector3.ONE*.58
	return coating
