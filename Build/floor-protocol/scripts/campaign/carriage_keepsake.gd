extends RefCounted
## B10 only. Everything lives on the moving duplicate; there is no new
## interaction, physics body, light, clock or copy of the station carriage.
const Trip=preload("res://scripts/campaign/five_day_train_departure.gd")
# Top of the 34 mm horizontal return of Railing_V_004 is at +.838 m.
const HOOK=Vector3(-1.132,.82075,1.248)
var umbrella: MeshInstance3D
var lamp: StandardMaterial3D
var previous=-1.

func install(frame: Node3D,centre: Vector3):
	var doors=Model.new()
	doors.vestibule()
	var detail=doors.attach(frame,"SealedDoorReleases")
	detail.position=centre
	var cover=ShaderMaterial.new()
	cover.shader=preload("res://shaders/vessel_glass.gdshader")
	detail.set_surface_override_material(doors.sections.keys().find(Model.GLAZE),cover)
	var diffuser=Model.new()
	diffuser.casting(Vector3.ZERO,Vector3(.056,.198,.014),.012,Model.PAINT)
	var lens=diffuser.attach(frame,"BoardingDoorLens")
	lens.position=centre+Vector3(-1.029,1.963,1.682)
	lamp=lens.get_active_material(0)
	lamp.albedo_color=Color("b16a30")
	lamp.emission=Color("ffaf42")
	lamp.emission_energy_multiplier=1.1
	var lost=Model.new()
	lost.folded_umbrella()
	umbrella=lost.attach(frame,"RedUmbrella")
	umbrella.position=centre+HOOK
	previous=-1.

func sync(seconds: float,opening: float):
	# The lens goes dark when the actual boarding leaves meet, including
	# a late join. Not another timer or a cue to interact with the seal.
	var lit=opening>.01
	if lamp.emission_enabled!=lit: lamp.emission_enabled=lit
	if seconds==previous: return
	previous=seconds
	var angle=0.
	if seconds>Trip.CLOSE_SECONDS and seconds<Trip.DURATION:
		# Short restrained swing along +X on braking. Sample the same speed
		# curve backwards or forwards; no integration across a pause or restore.
		var acceleration=(Trip.speed(seconds+.08)-Trip.speed(seconds-.08))/.16
		var rail=Trip.displacement(seconds)*TAU/2.7
		angle=-.33*atan(acceleration/9.81)+.004*sin(rail)*Trip.speed(seconds)/Trip.SPEED
	umbrella.rotation.z=angle

class Model extends "res://scripts/campaign/casting_surface.gd":
	const OXBLOOD=Color("8f2825")
	const STEEL=Color("9faeb1")
	const GASKET=Color("25323a")
	const RED=Color("ed4536")

	func vestibule():
		# One release on the right-hand pier when facing each centre door.
		# Keep clear of both window apertures and the sliding leaf pockets.
		for side in [-1,1]:
			var facing=Basis(Vector3.UP,PI if side>0 else 0.)
			pose=Transform3D(facing,Vector3(-1.519*side,1.47,1.7288 if side>0 else -1.7263))
			release()
			for end in [-1,1]:
				pose=Transform3D(facing,Vector3(1.875*end,.206,1.085*side))
				intake()
		pose=Transform3D(Basis(Vector3.UP,PI),Vector3(-1.029,1.963,1.7288))
		casting(Vector3(0,0,.016),Vector3(.091,.286,.035),.018,ZINC)
		casting(Vector3(0,0,.035),Vector3(.074,.218,.015),.014,PAINT,GASKET)
		for side in [-1,1]:
			rod(Vector3(0,.124*side,.033),Vector3(0,.124*side,.037),.006,STEEL)
			box(Vector3(0,.124*side,.037),Vector3(.008,.002,.001),INK)
		for i in range(-3,4):
			box(Vector3(0,.024*i,.054),Vector3(.057,.003,.002),Color("794025"))

	func intake():
		# Pressed louvres along the original navy seat kick plate.
		casting(Vector3(0,0,.003),Vector3(.667,.145,.008),.013,PAINT,Color("47535a"))
		box(Vector3(0,0,.008),Vector3(.602,.112,.004),Color("101a22"))
		for i in range(-2,3):
			box(Vector3(0,.021*i,.014),Vector3(.599,.011,.011),STEEL,ZINC,Basis(Vector3.RIGHT,-.41))
		for side in [-1,1]:
			box(Vector3(.102*side,0,.014),Vector3(.009,.118,.014),Color("36424b"))
			rod(Vector3(.316*side,0,.006),Vector3(.316*side,0,.009),.005,STEEL)

	func release():
		casting(Vector3(0,0,.006),Vector3(.271,.366,.014),.026,PAINT,GASKET)
		casting(Vector3(0,0,.029),Vector3(.256,.351,.041),.021,ZINC)
		casting(Vector3(0,0,.049),Vector3(.246,.341,.013),.018,PAINT,OXBLOOD)
		casting(Vector3(0,-.03,.056),Vector3(.211,.211,.009),.012,PAINT,GASKET)
		for side in [-1,1]:
			# The stencil is a pair of door leaves parting, not lettering.
			box(Vector3(.022*side,.121,.056),Vector3(.032,.059,.002),IVORY)
			box(Vector3(.022*side,.129,.057),Vector3(.019,.026,.002),OXBLOOD)
			box(Vector3(.069*side,.121,.056),Vector3(.041,.007,.002),IVORY)
			for y in [-1,1]:
				box(Vector3(.083*side,.121+.008*y,.056),Vector3(.025,.007,.002),IVORY,PAINT,Basis(Vector3.BACK,-.78*y*side))
			for x in [-1,1]:
				rod(Vector3(.109*x,.153*side,.055),Vector3(.109*x,.153*side,.06),.006,STEEL)
				box(Vector3(.109*x,.153*side,.06),Vector3(.008,.0015,.001),INK)
		# Red T handle sits behind the polycarbonate, between two turned stops.
		rod(Vector3(0,.027,.059),Vector3(0,.027,.084),.028,STEEL,ZINC,18)
		rod(Vector3(0,.027,.083),Vector3(0,-.053,.083),.012,STEEL)
		rod(Vector3(-.077,-.055,.083),Vector3(.077,-.055,.083),.018,RED,PAINT,16)
		for side in [-1,1]:
			rod(Vector3(.068*side,-.055,.083),Vector3(.079*side,-.055,.083),.022,RED,PAINT,14)
			box(Vector3(.111*side,-.03,.083),Vector3(.011,.218,.061),STEEL,ZINC)
			box(Vector3(0,-.03+.105*side,.083),Vector3(.219,.011,.061),STEEL,ZINC)
		casting(Vector3(0,-.03,.113),Vector3(.22,.21,.004),.009,GLAZE)
		for side in [-1,1]:
			rod(Vector3(.063*side-.027,.075,.116),Vector3(.063*side+.027,.075,.116),.008,STEEL,ZINC)
		box(Vector3(0,-.136,.103),Vector3(.055,.016,.034),STEEL,ZINC)
		# Bent keeper wire and a small crimped brass seal below the catch.
		sweep(PackedVector3Array([Vector3(-.016,-.137,.117),Vector3(-.019,-.158,.136),Vector3(-.007,-.186,.131),Vector3(.01,-.157,.127),Vector3(.014,-.136,.116)]),.002,BRASS)
		rod(Vector3(-.007,-.181,.126),Vector3(-.007,-.181,.138),.014,BRASS,METAL,14)
		box(Vector3(-.007,-.181,.138),Vector3(.018,.004,.001),OXBLOOD)

	func folded_umbrella():
		# Lean out from the seat end. The crook, tied skirt, ferrule and
		# scalloped hems are a single rigid object hung over the return.
		pose=Transform3D(Basis(Vector3.RIGHT,.116),Vector3.ZERO)
		var crook=PackedVector3Array([Vector3(.077,-.156,0)])
		for i in 21:
			var a=i*PI/20.
			crook.append(Vector3(.077*cos(a),.077*sin(a)-.043,0))
		crook.append(Vector3(-.077,-.103,0))
		sweep(crook,.0145,Color("f7aa61"),WOOD,12)
		for end in [crook[0],crook[-1]]:
			rod(end-Vector3.UP*.005,end+Vector3.UP*.012,.0156,BRASS,METAL,14)
			rod(end,end+Vector3.UP*.003,.0159,OXBLOOD,PAINT,14)
		pose.origin=pose.basis.x*.077
		rod(Vector3(0,-.229,0),Vector3(0,-.15,0),.006,STEEL)
		turn(Vector3.ZERO,[Vector2(0,-.794),Vector2(.006,-.794),Vector2(.011,-.714),Vector2(.017,-.705),Vector2(.017,-.69),Vector2(0,-.69)],BRASS,METAL,14)
		rod(Vector3(0,-.799,0),Vector3(0,-.783,0),.008,GASKET,PAINT)
		# Each twisted gore gathers at the tie. Its high fold catches the
		# tunnel light; the adjacent trough is a deeper shade of the same dye.
		use(CLOTH)
		var rings=[
			[.012,-.7],[.026,-.637],[.035,-.546],[.043,-.456],[.038,-.387],
			[.036,-.369],[.038,-.35],[.051,-.278],[.053,-.226],
			[.054,-.218],[.054,-.211],[.055,-.199],[.01,-.206]]
		var shades=[Color("982022"),Color("de2d28"),Color("ff5945"),Color("be2021")]
		for i in rings.size():
			var y=rings[i][1]
			for j in 32:
				var phase=j%4
				var angle=TAU*j/32.+y*1.86
				var ridge=Vector3(cos(angle),0,sin(angle))
				var radius=rings[i][0]*[.67,.88,1.,.92][phase]
				var drop=(.007*sin(j*PI/2.)-.005*cos(j*PI/4.)) if i>=8 else 0.
				var normal=ridge.rotated(Vector3.UP,[.12,.56,-.12,-.59][phase])
				if i==12: normal=Vector3.UP
				point(ridge*radius+Vector3.UP*(y+drop),normal,IVORY if i in [9,10] else shades[phase])
			if i: join(count-64,32)
		cap(count-32,32,true)
		turn(Vector3.ZERO,[Vector2(.036,-.386),Vector2(.04,-.384),Vector2(.04,-.35),Vector2(.036,-.348)],OXBLOOD,PAINT,24)
		for y in [-.381,-.354]:
			turn(Vector3.ZERO,[Vector2(.0403,y),Vector2(.0403,y+.002)],IVORY,PAINT,24)
		var snap=Vector3(-.54,0,-.84)
		rod(Vector3(0,-.367,0)+snap*.037,Vector3(0,-.367,0)+snap*.045,.009,BRASS,METAL,14)
