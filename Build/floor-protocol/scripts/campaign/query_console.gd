extends "res://scripts/campaign/casting_surface.gd"
## D6. The query and the independently mounted train plate use different
## sources. The clerk's tube must never borrow the destination from the train.
const BISCUIT=Color("e8d7b7")
const HIDE=Color("58473d")
const OCEAN=Color("366260")
const SEAL=Color("ba5537")
const GLASS=Color("101e21")
const TUBE=Vector3(1.2,1.055,-.122)
const GLOW=Color("c0ffcc")
const TAB=Color("f2bd67")
var display: Node3D
var run_id: Label3D
var destination: Label3D
var coach: Label3D
var signal_lamp: StandardMaterial3D
var button: Node3D
var phosphor: ShaderMaterial
var confirmed: Variant

func casework():
	# Local origin: centre of the curved front glass, facing +Z.
	# The bottom of the rubber foot is on the original .78 m desk.
	soft(Vector3(0,-.265,-.178),Vector3(.356,.02,.358),.031,INK,RUBBER)
	soft(Vector3(0,-.246,-.178),Vector3(.374,.024,.389),.032,BISCUIT,IRON)
	turn(Vector3(0,-.234,-.154),[Vector2(.122,0.),Vector2(.122,.014),Vector2(.116,.019),Vector2(.113,.041)],HIDE,GLAZE,30)
	casting(Vector3(0,-.018,-.249),Vector3(.362,.329,.279),.036,IRON,BISCUIT)
	casting(Vector3(0,-.012,-.101),Vector3(.454,.384,.17),.036,IRON,BISCUIT)
	casting(Vector3(0,-.012,-.056),Vector3(.458,.388,.019),.033,RUBBER)
	casting(Vector3(0,-.012,-.035),Vector3(.461,.39,.041),.035,IRON,IVORY)
	casting(Vector3(0,.004,-.012),Vector3(.419,.297,.016),.031,ZINC,SHADE)
	casting(Vector3(0,.004,-.006),Vector3(.402,.281,.011),.023,RUBBER,GLASS)
	# A single raised control lives below the active face.
	casting(Vector3(.141,-.171,-.011),Vector3(.13,.044,.014),.011,RUBBER)
	casting(Vector3(-.15,-.172,-.011),Vector3(.106,.028,.014),.004,ZINC)
	for x in [.038,.078]:
		var center=Vector3(x,-.173,-.009)
		turn(center,[Vector2(.015,0.),Vector2(.015,.005),Vector2(.012,.013),Vector2(0.,.013)],HIDE,GLAZE,20,FACE)
		box(center+Vector3(0,.005,.014),Vector3(.002,.007,.002),BISCUIT)
	for j in 8:
		casting(Vector3(-.067+.009*j,-.172,-.013),Vector3(.004,.021,.006),.002,RUBBER)
	for x in [-1.,1.]:
		for i in 14:
			var z=-.205-i*.012
			# Slats in the vent reveal the dark secondary casing.
			box(Vector3(x*.181,.051,z),Vector3(.004,.098,.005),GLASS)
			box(Vector3(x*.185,.054,z-.002),Vector3(.005,.103,.003),BISCUIT,IRON,Basis(Vector3.UP,.33*x))
		for i in 4:
			box(Vector3(x*(.063+.016*i),.148,-.24),Vector3(.008,.003,.127),HIDE)
		for y in [.134,-.16]:
			stud(Vector3(.211*x,y,-.015),.458)
	# Exit from the transformer, down the back of the desk.
	tube([Vector3(.11,-.027,-.377),Vector3(.11,-.04,-.464),Vector3(.104,-.084,-.528),
		Vector3(.077,-.155,-.571),Vector3(.068,-.386,-.607),Vector3(.087,-.737,-.594),
		Vector3(.121,-1.035,-.659)],.009,INK,RUBBER)

func desk_trim():
	# Arches bridge the original posts to the trestle, whose front edge
	# is 25 mm behind the centre line. Both signs keep their aim points.
	for x in [-.76,.748]:
		soft(Vector3(x,.785,-.031),Vector3(.149,.01,.171),.014,OCEAN,IRON)
		casting(Vector3(x,.753,.031),Vector3(.148,.065,.018),.013,ZINC)
		for side in [-1.,1.]:
			stud(Vector3(x+.053*side,.756,.039),.56)
		turn(Vector3(x,.79,.018),[Vector2(.039,0),Vector2(.039,.009),Vector2(.034,.016),Vector2(.023,.018),Vector2(.023,.032)],SHADE,METAL,18)
	for x in [-1.2,1.2]:
		box(Vector3(x,.736,-.017),Vector3(1.395,.048,.021),OCEAN,IRON)
		box(Vector3(x,.761,-.008),Vector3(1.39,.006,.012),IVORY,COPPER)
		for side in [-1.,1.]:
			var cap=Vector3(x+.658*side,.742,-.011)
			casting(cap,Vector3(.08,.08,.029),.006,ZINC)
			stud(cap+Vector3(0,0,.014),.69)
	# The platform is on the +Z side. Face the staff books toward the aisle.
	for i in 4:
		var pos=Vector3(1.584+i*.073,.78,-.232-.013*(i%2))
		var hue=[OCEAN,SEAL,Color("395478"),HIDE][i]
		var h=.283+.015*sin(float(i))
		soft(pos+Vector3(0,h*.5,0),Vector3(.058,h-.006,.244),.006,BISCUIT,PAINT)
		for side in [-1.,1.]:
			box(pos+Vector3(side*.032,h*.5,0),Vector3(.005,h,.264),hue,GLAZE)
		soft(pos+Vector3(0,h*.5,.128),Vector3(.069,h,.037),.017,hue,GLAZE)
		casting(pos+Vector3(0,h-.08,.147),Vector3(.044,.112,.004),.003,PAINT,IVORY)
		for j in 4:
			box(pos+Vector3(-.004,h-.049-j*.012,.15),Vector3(.031-j*.003,.003,.001),hue)
		var at=pos+Vector3(0,.069,.146)
		turn(at,[Vector2(.017,0.),Vector2(.017,.004),Vector2(.012,.006),Vector2(.011,.003)],SHADE,METAL,18,FACE)
		rod(at+Vector3.BACK*.002,at+Vector3.BACK*.004,.0115,INK,RUBBER,14)
	var strip=Vector3(0,2.414,-.222)
	for i in 2:
		casting(strip+Vector3(0,.028*i,0),Vector3(4.08,.025,.058),.01,IRON,[BISCUIT,OCEAN][i])
	for x in [-1.86,1.86]:
		turn(Vector3(x,.0,-.60),[Vector2(.112,.0),Vector2(.112,.021),Vector2(.096,.029),Vector2(.066,.04),
			Vector2(.055,.059),Vector2(.055,.184),Vector2(.044,.198)],SHADE,ZINC,20)
		for y in [.34,1.354,1.858]:
			turn(Vector3(x,y,-.6),[Vector2(.044,0.),Vector2(.049,.003),Vector2(.049,.036),Vector2(.044,.039)],BISCUIT,METAL,18)

func install(host,root: Node3D,screen: Label3D):
	display=host.mount(root,TUBE)
	display.name="QueryConsole"
	casework()
	attach(display,"Cabinet")
	var metal=new();metal.desk_trim();metal.attach(root,"CheckIn")
	var face=QuadMesh.new();face.size=Vector2(.378,.263)
	var pane=MeshInstance3D.new()
	pane.name="Phosphor"
	pane.mesh=face; pane.position=Vector3(0,.004,.0)
	pane.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	phosphor=ShaderMaterial.new()
	phosphor.shader=preload("res://shaders/consist_tube.gdshader")
	pane.material_override=phosphor;display.add_child(pane)
	# Ticket labels are local to the actual glass, not screen-space copies.
	run_id=screen
	screen.reparent(display,false)
	screen.position=Vector3(-.061,.061,.0015)
	screen.font_size=72;screen.pixel_size=.000661
	screen.modulate=GLOW
	screen.double_sided=false
	host.print_on(display,Vector3(.119,.079,.0016),"车 厢",.02,TAB)
	coach=host.print_on(display,Vector3(.119,.017,.0016),"",.071,TAB)
	destination=host.print_on(display,Vector3(-.061,-.015,.0016),"",.048,GLOW)
	host.print_on(display,Vector3(-.15,-.172,-.002),"HY   •   07",.014,INK)
	button=host.mount(display,Vector3(.162,-.171,-.006))
	var cap=new()
	cap.casting(Vector3.ZERO,Vector3(.073,.033,.024),.009,GLAZE,SEAL)
	cap.casting(Vector3(0,.006,.012),Vector3(.045,.004,.002),.001,GLAZE,BISCUIT)
	cap.attach(button,"Confirm")
	signal_lamp=host.lit(host.plate(display,Vector3(.103,-.171,-.003),Vector3(.021,.009,.003),INK),TAB)

func sync(source: Dictionary,checked: bool):
	if run_id.text!=source.car: run_id.text=source.car
	if coach.text!=source.carriage:coach.text=source.carriage
	if destination.text!=source.destination:destination.text=source.destination
	if confirmed==checked:return
	confirmed=checked
	phosphor.set_shader_parameter("confirmed",checked)
	signal_lamp.emission=GLOW if checked else TAB
	button.position.z=-.012 if checked else -.004
