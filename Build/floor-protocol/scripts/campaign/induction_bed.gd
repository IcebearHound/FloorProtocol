extends "res://scripts/campaign/casting_surface.gd"
## An 18 mm raised deck above the standing datum. The garage paving
## covers the old flush lip by 5 mm. Lift the original support and build
## shallow returns over it rather than moving the interaction marker.
const DECK=.018
const GREY=Color("cbd2c9")
const GRAPHITE=Color("323e40")

func tread():
	var lip=Vector3.UP*DECK
	soft(lip-Vector3.UP*.011,Vector3(.734,.021,.713),.061,Color.WHITE,RUBBER,Basis.IDENTITY,.008)
	soft(lip-Vector3.UP*.003,Vector3(.701,.007,.681),.051,Color.WHITE,ZINC,Basis.IDENTITY,.003)
	soft(lip-Vector3.UP*.002,Vector3(.665,.006,.646),.036,Color.WHITE,JADE,Basis.IDENTITY,.002)
	soft(lip+Vector3(0,.0005,-.027),Vector3(.55,.003,.482),.065,Color.WHITE,RUBBER,Basis.IDENTITY,.001)
	soft(lip+Vector3(0,.001,.265),Vector3(.377,.004,.066),.011,Color.WHITE,IRON,Basis.IDENTITY,.001)
	for i in range(-7,8):
		var level=-.025+i*.029
		for sign_x in [-1.,1.]:
			soft(Vector3(sign_x*.061,DECK+.002,level),Vector3(.092,.003,.01),.005,GRAPHITE,PAINT,Basis(Vector3.UP,-sign_x*.22),.001)
	var coil=lip+Vector3(0,.002,-.025)
	rod(coil,coil+Vector3.UP*.0026,.064,SHADE,ZINC,36)
	rod(coil+Vector3.UP*.0026,coil+Vector3.UP*.003,.057,Color.WHITE,IRON,36)
	turn(coil,[Vector2(.035,.0035),Vector2(.04,.0035)],Color.WHITE,COPPER,36)
	for s in [-1.,1.]:
		box(coil+Vector3(.007*s,.004,.009*s),Vector3(.006,.001,.027),LIGHT,PAINT,Basis(Vector3.UP,-.72))
		for z in [-1.,1.]:
			var lug=Vector3(.291*s,DECK+.001,.277*z)
			rod(lug,lug+Vector3.UP*.002,.025,SHADE,RUBBER,16)
			stud(lug+Vector3.UP*.002,.86,Basis.IDENTITY)
			for j in 3:
				box(lug-Vector3((.040+j*.022)*s,-.001,0),Vector3(.011,.002,.045),BELT,PAINT,Basis(Vector3.UP,.4*s*z))
		for k in 7:
			box(Vector3(s*.17,DECK+.006,-.199+k*.058),Vector3(.047,.001,.008),GRAPHITE,PAINT)
		var dockside=Vector3(s*.297,DECK+.003,0)
		soft(dockside,Vector3(.046,.012,.451),.016,Color.WHITE,IRON)
		for z in [-.167,.167]:
			soft(dockside+Vector3(0,.006,z),Vector3(.022,.006,.066),.011,Color.WHITE,ZINC)
		for k in range(-4,5):
			box(dockside+Vector3(0,.006,k*.023),Vector3(.027,.002,.007),GRAPHITE,PAINT)
		stud(Vector3(s*.16,DECK+.002,.268),.54,Basis.IDENTITY)
		soft(Vector3(s*.17,DECK+.002,-.025),Vector3(.084,.004,.469),.02,Color.WHITE,ZINC)
	# Bridge the power cabinet to the pad. The coil feed ends underneath
	# the controller, clear of the working relay on the near wall.
	soft(Vector3(-.367,.024,.094),Vector3(.082,.034,.081),.011,Color.WHITE,RUBBER)
	for i in range(-2,3):
		rod(Vector3(-.402,.037,.094+i*.012),Vector3(-.337,.037,.094+i*.012),.004,Color.WHITE,ZINC,12)

func fit(dock: Node3D):
	if dock.has_node("InductionBed"): return
	tread()
	var layer=dock.get_node("Base").layers
	dock.get_node("Base").position.y+=DECK
	var deck=attach(dock,"InductionBed")
	deck.layers=layer
	var strip=MultiMeshInstance3D.new()
	strip.name="EdgeLights"; strip.multimesh=MultiMesh.new()
	strip.multimesh.transform_format=MultiMesh.TRANSFORM_3D
	strip.multimesh.instance_count=4; strip.layers=layer
	strip.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var lens=preload("res://scripts/campaign/casting_surface.gd").new()
	lens.soft(Vector3.ZERO,Vector3(.015,.005,.058),.007,Color.WHITE)
	strip.multimesh.mesh=lens.bake()
	dock.add_child(strip)
	for j in 4:
		strip.multimesh.set_instance_transform(j,Transform3D(Basis.IDENTITY,Vector3(.297 if j&1 else -.297,DECK+.013,.167 if j>1 else -.167)))
	strip.material_override=dock.get_node("StatusLamp").material_override
	var typeplate=dock.get_node("ChargingLabel")
	typeplate.position=Vector3(0,DECK+.004,.265); typeplate.pixel_size=.00081
	for i in [-1,1]:
		var rail=dock.get_node("ChargingRail"+str(i))
		rail.position.y=DECK+.0005
		rail.material_override=surface(COPPER)
