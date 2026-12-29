extends "res://scripts/campaign/safe07_joinery.gd"
## A circular clarifier with a real walk-round footprint. The sight glass
## shows the impeller downstream of the original pump-room bypass.
const CENTER=Vector3(14.56,0,-40.785)
const RAIL=2.19
const COOL=Color("338082")
const INDIGO=Color("253d46")
const VERMILION=Color("bf482d")
const Ferrule=preload("res://scripts/campaign/residential_mesh.gd")

class Drive extends Node3D:
	var game
	var speed=0.
	var needle: Node3D
	var paddle: MeshInstance3D
	var lens: StandardMaterial3D
	var last=-1
	func _process(delta):
		if not is_visible_in_tree(): return
		var state=game.state
		var on=state.get("power_done",false)
		var moving=on and state.get("wing_relays",{}).get("relay_pump",false)
		var stage=2 if moving else 1 if on else 0
		if stage!=last:
			last=stage
			lens.emission=Color("64eaca") if moving else Color("f6b954")
			lens.emission_energy_multiplier=.0 if not on else 1.06
		if speed==0. and not moving: return
		speed=move_toward(speed,1. if moving else 0.,delta*.72)
		paddle.rotate_y(delta*speed*1.85)
		needle.rotation.z=lerpf(1.81,-.73,speed)

func filter_house(game):
	locate(CENTER)
	var drum=CylinderShape3D.new()
	drum.radius=RAIL+.034
	drum.height=3.49
	var limit=CollisionShape3D.new()
	limit.shape=drum
	limit.position=CENTER+Vector3.UP*(drum.height*.5)
	limit.set_meta("safe07_plan","vessel")
	bodies.add_child(limit)
	# Return casing, radiused toe, bolted sight-glass rings and reducer.
	turn(Vector3.ZERO,[Vector2(2.116,0),Vector2(2.116,.104),Vector2(2.063,.167),Vector2(1.816,.167),Vector2(1.765,.221),Vector2(1.765,.414),Vector2(1.425,.658),Vector2(1.425,1.085)],INDIGO,GLAZED,40)
	turn(Vector3.ZERO,[Vector2(1.424,1.084),Vector2(1.424,2.422)],COOL,SCREEN,40)
	turn(Vector3.ZERO,[Vector2(1.424,2.419),Vector2(1.425,2.802),Vector2(1.396,2.91),Vector2(1.301,2.979),Vector2(.659,3.182),Vector2(.651,3.315),Vector2(.404,3.39)],COOL,SHEET,40)
	turn(Vector3.ZERO,[Vector2(0,.959),Vector2(1.414,.959),Vector2(1.414,1.096),Vector2(0,1.096)],OXIDE,BRUSH,36)
	turn(Vector3.ZERO,[Vector2(0,2.416),Vector2(1.42,2.416),Vector2(1.42,2.469)],OXIDE,BRUSH,36)
	for h in [1.062,2.44,2.789]:
		turn(Vector3.UP*h,[Vector2(1.391,-.073),Vector2(1.519,-.073),Vector2(1.541,-.051),Vector2(1.541,.059),Vector2(1.517,.082),Vector2(1.396,.082)],ALLOY,BRUSH,36)
	turn(Vector3.ZERO,[Vector2(1.415,2.312),Vector2(1.447,2.312),Vector2(1.447,2.367)],ALLOY,STRIP,36)
	task_light(room,CENTER+Vector3.UP*2.35,2.37,1.06,false)
	for i in 24:
		var r=Basis(Vector3.UP,TAU*i/24.)
		for y in [1.062,2.44]:
			rod(r.z*1.527+Vector3.UP*y,r.z*1.569+Vector3.UP*y,.042,INK,BRUSH,6)
		if i%2==0:
			box(r*Vector3(0,1.755,1.445),Vector3(.07,1.347,.123),OXIDE,GLAZED,r)
			rod(r.z*RAIL+Vector3.UP*.025,r.z*RAIL+Vector3.UP*.988,.03,ALLOY,BRUSH,7)
			rod(r.z*RAIL+Vector3.UP*.011,r.z*RAIL+Vector3.UP*.09,.069,INDIGO,BRUSH,8)
		# Mark the clearance around the tank without a walk-blocking kerb.
		box(r.z*2.386+Vector3.UP*.006,Vector3(.429,.009,.089),GOLD if i%2 else INK,GLAZED,r)
	for h in [.441,.965]:
		var rail=PackedVector3Array()
		for i in 37:
			rail.append(Vector3.UP*h+Vector3.BACK.rotated(Vector3.UP,TAU*i/36.)*RAIL)
		sweep(rail,.035,GOLD if h>.8 else ALLOY,BRUSH)
	# Two swept outfalls over the catwalk, split at the north wall.
	for signum in [-1.,1.]:
		var x=signum*.595
		var feed=PackedVector3Array([Vector3(x,2.618,0),Vector3(x,3.262,0)])
		for j in 8:
			var a=(j+1)*PI/16.
			feed.append(Vector3(x,3.262+.459*sin(a),-.459+.459*cos(a)))
		feed.append(Vector3(x,3.721,-4.851))
		sweep(feed,.14,COOL,SHEET,12)
		for z in [-1.108,-3.814]:
			var p=Vector3(x,3.721,z)
			for d in [-1.,1.]:
				rod(p+Vector3.BACK*.009*d,p+Vector3.BACK*.082*d,.197,ALLOY,BRUSH,14)
			for i in 6:
				var stud=p+Vector3.UP.rotated(Vector3.BACK,TAU*i/6.)*.173
				rod(stud-Vector3.BACK*.097,stud+Vector3.BACK*.097,.019,INK,BRUSH,6)
	rod(Vector3.UP*3.171,Vector3.UP*3.472,.319,INDIGO,BRUSH,24)
	# Twin roof trusses: chords and diagonals actually carry the header.
	for z in [-3.273,1.833]:
		for y in [3.986,4.462]:
			box(Vector3(.19,y,z),Vector3(10.47,.102,.153),OXIDE,BRUSH)
		for j in 14:
			var x=-4.997+j*.741
			rod(Vector3(x,4.004 if j%2 else 4.456,z),Vector3(x+.741,4.456 if j%2 else 4.004,z),.043,SAGE,BRUSH,6)
		for x in [-.595,.595]:
			if z<0:
				for side in [-1,1]:
					rod(Vector3(x+side*.202,3.503,z),Vector3(x+side*.202,4.074,z),.018,ALLOY,BRUSH)
				box(Vector3(x,3.516,z),Vector3(.448,.042,.093),ALLOY,BRUSH)
	# A mechanical front gauge just behind the handrail. The dial and
	# impeller change together, without a second process deciding power.
	var gauge=Vector3(0,1.52,1.921)
	rod(gauge-Vector3.UP*1.37,gauge,.069,OXIDE,BRUSH,12)
	rod(gauge-Vector3.BACK*.128,gauge,.324,INDIGO,SHEET,24)
	dial(gauge,.294,.0,false)
	var spin=Drive.new()
	spin.name="Pressure"
	spin.game=game
	spin.position=CENTER
	drive_parts(spin,gauge)
	room.add_child(spin)
	for port in [[Vector3(9.5,0,-40.),-PI*.5],[Vector3(18.7,0,-51.34),PI],[Vector3(17.,0,-35.64),0.]]:
		locate(port[0],port[1])
		box(Vector3(0,2.632,0),Vector3(2.568,.401,.187),INDIGO,BRUSH)
		enamel(Vector3(0,2.646,.098),1.904,.34,"净水机房")
		box(Vector3(0,2.447,0),Vector3(2.59,.038,.206),GOLD,METAL)
		for side in [-1.,1.]:
			rod(Vector3(side*1.04,2.772,0),Vector3(side*1.04,2.967,0),.022,ALLOY,BRUSH)
	gallery()

func drive_parts(spin,gauge: Vector3):
	var plant=Ferrule.new()
	plant.rod(Vector3.UP*1.041,Vector3.UP*2.481,.189,ALLOY,METAL,16)
	for i in 6:
		var a=Basis(Vector3.UP,TAU*i/6.)
		var b=a*Basis(Vector3.UP,.31)
		plant.box(a*Vector3(0,1.753,.639),Vector3(.084,.96,.975),COOL if i%2 else MOSS,PAINT,b)
		plant.box(a*Vector3(.142,1.74,1.086),Vector3(.09,1.022,.079),GOLD if i%2 else MILK,METAL,b)
		for y in [1.205,2.305]:
			plant.rod(Vector3.UP*y,a.z*1.139+Vector3.UP*y,.056,INDIGO,METAL,7)
	spin.paddle=plant.mount(spin,"Impeller",1,25.)
	plant=Ferrule.new()
	plant.box(Vector3.UP*.096,Vector3(.018,.282,.008),CLARET)
	plant.rod(Vector3.ZERO,Vector3.BACK*.029,.036,INK,METAL,12)
	spin.needle=plant.mount(spin,"Needle",1,18.)
	spin.needle.position=gauge+Vector3.BACK*.052
	spin.needle.rotation.z=1.81
	var pilot=MeshInstance3D.new()
	var glass=SphereMesh.new()
	glass.radius=.05; glass.height=.1
	glass.radial_segments=12; glass.rings=6
	pilot.mesh=glass
	pilot.position=gauge+Vector3(0,-.137,.053)
	spin.lens=StandardMaterial3D.new()
	spin.lens.albedo_color=Color("302a23")
	spin.lens.emission_enabled=true
	pilot.material_override=spin.lens
	spin.add_child(pilot)

func gallery():
	# Perforated maintenance walk with a pair of long supply pipes. Keep
	# its underside above the trolley opening on the isolation side.
	locate(Vector3(19.868,0,-40.647),-PI*.5)
	for i in 5:
		var p=Vector3((i-2)*1.935,0,0)
		box(p+Vector3(0,2.878,.517),Vector3(.119,.216,1.129),ALLOY,BRUSH)
		rod(p+Vector3(0,2.338,.022),p+Vector3(0,2.786,.98),.054,ALLOY,BRUSH,6)
		rod(p+Vector3(0,2.831,1.005),p+Vector3(0,3.853,1.005),.029,GOLD,BRUSH,7)
	for y in [3.231,3.838]:
		rod(Vector3(-3.914,y,1.005),Vector3(3.914,y,1.005),.033,GOLD,BRUSH)
	for j in 34:
		box(Vector3(-3.806+j*.231,2.962,.528),Vector3(.188,.066,1.065),INDIGO,BRUSH)
	for y in [.48,.941]:
		var z=.299 if y<.8 else .34
		var end=2.611 if y<.8 else 3.194
		var color=COOL if y<.8 else VERMILION
		conduit(Vector3(-4.943,y,z),Vector3(end,y,z),.125,color)
		var drain=PackedVector3Array([Vector3(end-.01,y,z)])
		for i in range(1,9):
			var a=i*PI/16.
			drain.append(Vector3(end+.253*sin(a),y-.253*(1.-cos(a)),z))
		drain.append(Vector3(end+.253,.013,z))
		sweep(drain,.125,color,SHEET,12)
		rod(Vector3(end+.253,0,z),Vector3(end+.253,.083,z),.213,INDIGO,BRUSH,16)
	solid(Vector3(-.64,.62,.246),Vector3(8.584,1.24,.518),"counter")
	# Folded steel cover over the lower rungs, with a grab rail that
	# returns onto the catwalk. There is no climb prompt behind the guard.
	for z in [.222,.883]:
		tube([Vector3(4.107,.216,z),Vector3(4.107,3.596,z),Vector3(4.031,3.714,z),Vector3(3.819,3.714,z),Vector3(3.773,3.626,z),Vector3(3.773,2.941,z)],.034,GOLD,BRUSH)
		for y in [.37,1.835,2.937]:
			rod(Vector3(4.107,y,z),Vector3(4.58,y,z),.032,ALLOY,BRUSH)
	for j in 9:
		var y=.392+j*.306
		rod(Vector3(4.107,y,.22),Vector3(4.107,y,.88),.023,ALLOY,BRUSH)
	box(Vector3(4.058,.947,.552),Vector3(.059,1.537,.764),INDIGO,SHEET)
	for y in [.361,1.532]: box(Vector3(4.024,y,.552),Vector3(.018,.064,.764),GOLD,BRUSH)
	solid(Vector3(4.258,1.48,.552),Vector3(.49,2.96,.775),"counter")
