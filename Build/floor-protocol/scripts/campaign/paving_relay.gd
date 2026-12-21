extends "res://scripts/campaign/casting_surface.gd"
## A junction post embedded in the courtyard paving. Keep the little
## board's inspect radius and live indicator; replace only its shell.
const FOOT=-.275
const GREEN=Color("58847d")
const MARK=Color("efab52")

func assemble():
	soft(Vector3(0,FOOT+.012,0),Vector3(.177,.029,.143),.027,Color.WHITE,ZINC)
	soft(Vector3(0,FOOT+.028,0),Vector3(.134,.014,.11),.017,SHADE,IRON)
	for x in [-.063,.063]:
		for z in [-.048,.048]: stud(Vector3(x,FOOT+.026,z),.67,Basis.IDENTITY)
	turn(Vector3(0,FOOT+.032,0),[Vector2(.052,0),Vector2(.052,.009),
		Vector2(.041,.021),Vector2(.032,.026),Vector2(.032,.118),
		Vector2(.047,.125),Vector2(.047,.147)],Color.WHITE,ZINC,28)
	for k in 2:
		var x=k*2-1
		rod(Vector3(.054*x,-.115,0),Vector3(.054*x,-.137,0),.014,Color.WHITE,COPPER,6)
		tube([Vector3(.054*x,-.132,0),Vector3(.054*x,-.151,0),Vector3(.044*x,-.165,0),
			Vector3(.027*x,-.167,0)],.008,SHADE,RUBBER)
		rod(Vector3(0,-.145-k*.041,0),Vector3(0,-.157-k*.041,0),.034,Color.WHITE,ORANGE,24)
	casting(Vector3(0,-.006,-.012),Vector3(.221,.244,.085),.022,IRON)
	casting(Vector3(0,-.006,.031),Vector3(.222,.245,.015),.019,RUBBER)
	casting(Vector3(0,-.006,.039),Vector3(.226,.25,.024),.021,JADE)
	soft(Vector3(0,.124,0),Vector3(.247,.019,.132),.017,Color.WHITE,ZINC,Basis(Vector3.RIGHT,.08))
	for x in [-.092,.092]:
		for y in [-.108,.095]: stud(Vector3(x,y,.05),.6)
	casting(Vector3(0,.05,.053),Vector3(.132,.059,.012),.014,IRON)
	for i in 5:
		casting(Vector3(0,-.017-i*.018,.053),Vector3(.142,.011,.006),.005,IRON)
		casting(Vector3(0,-.013-i*.018,.058),Vector3(.151,.008,.012),.004,JADE)
	# The service face points away from the window. A folded steel heat
	# sink and amber tracer on the back break the square silhouette.
	casting(Vector3(0,.001,-.055),Vector3(.203,.224,.018),.018,JADE)
	for i in 11:
		var x=(i-5)*.015
		casting(Vector3(x,.018,-.067),Vector3(.008,.139-.006*absf(i-5),.017),.004,IRON)
	casting(Vector3(0,-.077,-.066),Vector3(.158,.021,.006),.005,ORANGE)
	for i in 3: box(Vector3(.018+i*.024,-.077,-.07),Vector3(.011,.021,.003),INK,PAINT,Basis(Vector3.BACK,-.4))

static func install(home: Node3D):
	var target=home.get_node("Gameplay/SpiderbotRoute/landing_relay")
	if target.has_node("Junction"): return
	var old=target.get_node("Housing")
	var wall=new(); wall.assemble()
	wall.mount(target,"Junction",old.layers,26.)
	old.hide()
	var pilot=target.get_node("Indicator")
	pilot.position.z=.061
	var bezel=new()
	bezel.casting(Vector3.ZERO,Vector3(.101,.032,.01),.012,GLAZE)
	pilot.mesh=bezel.bake()
