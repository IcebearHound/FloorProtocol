extends "res://scripts/campaign/route_objects.gd"
## The evacuation and facility cars share the PSX carriage, not transforms:
## one slides along street X, the other along world Z. Build in car space.
const Loops=preload("res://scripts/campaign/grab_loop.gd")

static func carriage(frame: Node3D,center: Vector3,yaw: float):
	var b=new()
	b.locate(center,yaw)
	b.handholds()
	preload("res://scripts/campaign/river_bands.gd").new().mount(frame,b)
	b.mount(frame,"StrapsAndRails",1,25.)
	Loops.new().install(frame,center,yaw)

# An actual backlit header just inside the boarding vestibule. +Z faces
# the boarding gap. Leave the crossing slab and all train bodies alone.
static func baggage(frame: Node3D,center: Vector3) -> Node3D:
	var panel=Node3D.new(); panel.name="ToolboxLightbox"
	frame.add_child(panel); panel.position=center
	var casework=new()
	casework.soft(Vector3.ZERO,Vector3(1.18,.225,.086),.031,STEEL,METAL)
	casework.box(Vector3(0,0,.044),Vector3(1.14,.187,.018),Color("0c2524"))
	for x in [-.427,.427]:
		casework.rod(Vector3(x,.102,0),Vector3(x,.791,0),.014,STEEL)
		casework.box(Vector3(x,.126,0),Vector3(.082,.047,.067),RUBBER)
	casework.mount(panel,"Cabinet")
	const Signs=preload("res://scripts/campaign/station_signs.gd")
	var lens=Signs.fit(panel,Signs.TOOLBOX,Vector3(0,0,.056),Vector2(1.127,.174))
	lens.name="Boarding"
	panel.hide()
	return panel

# The middle of the car has a deeper ribbed ceiling than the sides.
# Set each suspension into that actual 3.085 m return. Only the three
# luminous pairs need independent materials for the moving blackout.
static func pendants(frame:Node3D,centre:Vector3,speaker:Node3D) -> Array:
	var trim=new()
	var tubes=new()
	for side in [-1.,1.]:
		var z=side*.042
		tubes.rod(Vector3(-.651,-.035,z),Vector3(.651,-.035,z),.021,Color.WHITE,PAINT,14)
	var glass=tubes.bake()
	var pairs=[]
	trim.yoke(speaker,centre)
	for i in [-1,0,1]:
		var at=centre+Vector3(i*4.32,2.172,0)
		# The middle fitting is between the original standing poles.
		# Their metalwork starts at -.664 and +.687, not at the door jambs.
		var span=Vector3(.82 if i==0 else 1.,1.,1.)
		trim.locate(at)
		trim.pose=trim.pose.scaled_local(span)
		trim.bracket()
		var pair=MeshInstance3D.new()
		pair.name="TubeLight"+str(i+2)
		pair.mesh=glass
		pair.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		frame.add_child(pair)
		pair.position=at
		pair.scale=span
		var strip=StandardMaterial3D.new()
		strip.albedo_color=Color("efede0")
		strip.emission_enabled=true
		strip.emission=Color("f5ebd1")
		strip.emission_energy_multiplier=1.2
		strip.roughness=.45
		pair.material_override=strip
		pairs.append(pair)
	trim.mount(frame,"CarSuspensions",1,28.)
	return pairs

func yoke(speaker:Node3D,centre:Vector3):
	# The station broadcast still comes from the wired box. Its grille
	# tilts down on two friction studs, clear of the central fluorescent.
	var at=centre+Vector3(0,2.6,-.485)
	speaker.position=at
	speaker.rotation.x=.31
	locate(at)
	var enamel=Color("344343")
	for side in [-1.,1.]:
		box(Vector3(side*.08,.084,0),Vector3(.012,.204,.044),enamel)
		rod(Vector3(side*.064,0,0),Vector3(side*.091,0,0),.013,STEEL,METAL)
		rod(Vector3(side*.09,0,0),Vector3(side*.094,0,0),.009,BRASS,METAL,6)
	box(Vector3(0,.184,0),Vector3(.172,.014,.044),enamel)
	rod(Vector3(0,.185,0),Vector3(0,.491,0),.018,STEEL,METAL,12)
	rod(Vector3(0,.184,0),Vector3(0,.225,0),.025,RUBBER)
	rod(Vector3(0,.459,0),Vector3(0,.49,0),.063,enamel)
	sweep(PackedVector3Array([Vector3(-.023,0,-.061),Vector3(-.023,.023,-.134),
		Vector3(-.023,.058,-.142),Vector3(-.023,.158,-.124),Vector3(-.023,.19,-.064),
		Vector3(-.023,.23,-.025),Vector3(-.017,.298,0)]),.005,RUBBER,PAINT,6)

func bracket():
	const JADE_INK=Color("314447")
	var caps=Color("97a7a5")
	var shade=Color("536461")
	soft(Vector3(0,.019,0),Vector3(1.436,.06,.21),.03,JADE_INK)
	soft(Vector3(0,-.009,0),Vector3(1.413,.013,.197),.022,caps,METAL)
	for end in [-1.,1.]:
		var p=Vector3(.55*end,0,0)
		rod(p,p+Vector3.UP*.916,.0165,STEEL)
		rod(p+Vector3.UP*.856,p+Vector3.UP*.922,.034,shade)
		rod(p+Vector3.UP*.89,p+Vector3.UP*.917,.071,JADE_INK)
		rod(p+Vector3.UP*.04,p+Vector3.UP*.079,.044,shade)
		rod(p+Vector3.UP*.063,p+Vector3.UP*.182,.024,STEEL)
		rod(p+Vector3.UP*.167,p+Vector3.UP*.184,.0255,BRASS)
		# Porcelain sockets gather both tubes at each end.
		for side in [-1.,1.]:
			var z=side*.042
			rod(Vector3(.646*end,-.035,z),Vector3(.682*end,-.035,z),.027,IVORY,PAINT,12)
			box(Vector3(.67*end,-.024,z),Vector3(.026,.034,.052),IVORY)
		box(Vector3(.698*end,-.019,0),Vector3(.024,.061,.196),shade)
		for slot in 8:
			box(Vector3((.05+slot*.054)*end,.021,.105),Vector3(.033,.012,.003),RUBBER)
			box(Vector3((.05+slot*.054)*end,.021,-.105),Vector3(.033,.012,.003),RUBBER)
	# Formed wire safety clips. Keep a gap under the luminous glass.
	for x in [-.512,0.,.512]:
		sweep(PackedVector3Array([Vector3(x,-.008,-.09),Vector3(x,-.055,-.09),Vector3(x,-.071,-.076),
			Vector3(x,-.072,-.06),Vector3(x,-.072,.06),Vector3(x,-.071,.076),
			Vector3(x,-.055,.09),Vector3(x,-.008,.09)]),.004,STEEL,METAL,6)

func handholds():
	for side in [-1,1]:
		for span in Loops.BAYS:
			var at=Loops.rail(span,side)
			var w=span[1]-.106
			rod(at-Vector3.RIGHT*w/2,at+Vector3.RIGHT*w/2,.024,STEEL,METAL,16)
			for end in [-1,1]:
				var p=at+Vector3.RIGHT*end*w/2
				var ceiling=p+Vector3(0,.494,side*.116)
				sweep(PackedVector3Array([p,p+Vector3.UP*.158,p+Vector3(0,.188,side*.005),
					p+Vector3(0,.214,side*.022),p+Vector3(0,.305,side*.099),
					p+Vector3(0,.331,side*.112),ceiling-Vector3.UP*.137,ceiling]),.022,STEEL,METAL,12)
				# Yellow cast elbow, inset screws and an escutcheon under the ceiling.
				rod(p-Vector3.UP*.037,p+Vector3.UP*.047,.035,SAFFRON,PAINT,12)
				rod(p+Vector3.UP*.038,p+Vector3.UP*.05,.0358,RUBBER)
				rod(p+Vector3.RIGHT*end*.033,p+Vector3.RIGHT*end*.038,.011,STEEL,METAL,6)
				rod(ceiling-Vector3.UP*.053,ceiling,.031,RUBBER)
				rod(ceiling-Vector3.UP*.019,ceiling+Vector3.UP*.009,.055,STEEL,METAL,16)
			# Dark kick strip and bright lip along the existing seat pedestal.
			box(Vector3(span[0],.23,1.112*side),Vector3(w,.24,.054),NAVY)
			box(Vector3(span[0],.325,1.08*side),Vector3(w,.039,.026),STEEL,METAL)
		for door in [-6.94,0.,6.94]:
			box(Vector3(door,-.021,1.478*side),Vector3(1.716,.017,.319),STEEL,METAL)
			for j in 4: box(Vector3(door,-.01,(1.373+.057*j)*side),Vector3(1.68,.005,.018),RUBBER)

# The camera disks sit in the open mouth of the west branch. Set the
# channel back beyond the groin and both moving leaves, into solid brick.
static func gate_camera_rail(parent: Node3D,face: Vector3,socket: float):
	var b=new()
	var iron=Color("464348")
	var web=Vector3(-.82,0,0)
	b.box(web,Vector3(.035,.156,6.56),iron,METAL)
	for side in [-1.,1.]:
		b.box(web+Vector3.UP*.08*side,Vector3(.15,.018,6.56),iron,METAL)
		var shoe=web+Vector3.BACK*3.29*side
		b.box(shoe,Vector3(.276,.274,.048),RUBBER)
		for x in [-.098,.098]:
			for y in [-.094,.094]:
				var bolt=shoe+Vector3(x,y,-.024*side)
				b.rod(bolt,bolt-Vector3.BACK*.017*side,.014,STEEL,METAL,6)
		var at=Vector3.BACK*socket*side
		b.box(at+Vector3(-.41,0,0),Vector3(.79,.075,.068),iron,METAL)
		b.rod(at+Vector3(-.8,.061,.31*side),at+Vector3(-.19,0,0),.018,iron,METAL)
		b.box(at+Vector3.LEFT*.012,Vector3(.024,.18,.18),iron,METAL)
	b.mount(parent,"GateCameraRail",1,0.).position=face

static func lift_pocket(parent: Node3D,closed: Vector3,metro: bool):
	# Fixed cast cheeks straddle the grille's full sweep (-.062 to
	# +.202). The recessed throat hides its edge before it meets brick.
	var b=new()
	var iron=Color("454246")
	for side in [-1.,1.]:
		var z=.07+.198*side
		b.box(Vector3(0,5.38,z),Vector3(5.92,1.84,.10),iron,METAL)
		b.box(Vector3(0,4.49,z),Vector3(5.96,.075,.115),STEEL,METAL)
		for x in [-2.48,-1.24,0.,1.24,2.48]:
			b.box(Vector3(x,5.38,z+.055*side),Vector3(.063,1.79,.038),iron,METAL)
			b.rod(Vector3(x,4.50,z),Vector3(x,4.50,z+.091*side),.023,STEEL,METAL,6)
	b.box(Vector3(0,4.62,.07),Vector3(5.88,.048,.31),RUBBER)
	b.box(Vector3(0,-.01,.07),Vector3(1.98,.026,.25),iron,METAL)
	if metro:
		b.box(Vector3(2.18,4.31,.373),Vector3(.132,.43,.133),iron,METAL)
	b.mount(parent,"MetroLiftPocket" if metro else "MunicipalLiftPocket",1,0.).position=closed

static func crossing(body: Node3D,width: float,height: float,metro: bool):
	var b=new()
	var tint=ENAMEL if metro else CLAY
	# All rivets and braces move with the original lift gate; no static
	# geometry across the passage changes the clearance when it opens.
	for x in 5:
		var at=Vector3((x*.25-.5)*width,height*.5,.07)
		b.box(at,Vector3(.084,height,.184),RUBBER)
		for side in [-1,1]:
			b.box(at+Vector3(0,0,.097*side),Vector3(.052,height-.14,.016),tint)
	for y in [.14,1.01,height-.2]:
		b.box(Vector3(0,y,.07),Vector3(width,.165,.18),tint)
		for side in [-1,1]:
			var edge=Vector3(0,y,.07+.099*side)
			b.box(edge+Vector3.UP*.073,Vector3(width,.018,.028),STEEL,METAL)
			for i in 5:
				var at=edge+Vector3.RIGHT*((i*.25-.5)*width)
				b.box(at,Vector3(.163,.127,.039),RUBBER)
				for x in [-.045,.045]:
					var p=at+Vector3(x,0,.016*side)
					b.rod(p,p+Vector3.BACK*side*.017,.018,STEEL,METAL,6)
			for i in 4:
				var x=(i*.25-.375)*width
				for j in 3:
					b.box(edge+Vector3(x+.118*(j-1),0,0),Vector3(.063,.14,.014),SAFFRON,PAINT,Basis(Vector3.BACK,.47 if i<2 else -.47))
	b.mount(body,"EnamelCrossbars")

static func transfer(parent: Node3D):
	var b=new()
	b.locate(Vector3(0,.78,-.35),PI)
	for x in [-1.2,1.2]:
		b.box(Vector3(x,-.366,.28),Vector3(1.212,.54,.046),ENAMEL)
		b.box(Vector3(x,-.159,.31),Vector3(1.216,.027,.018),IVORY)
		for side in [-1,1]:
			b.rod(Vector3(x+.53*side,-.62,.315),Vector3(x+.53*side,-.104,.315),.014,STEEL)
	b.clipboard(Vector3(.795,0,.057),-.069)
	b.stamp(Vector3(1.64,0,.105))
	b.mount(parent,"TransferLuggage")

static func platform(scene: Node3D,train: Node3D):
	carriage(train,Vector3(0,1.472,0),PI/2)
	preload("res://scripts/campaign/route_drum.gd").install(train)
	var b=new()
	# Tactile linear tiles, interrupted before the platform's three gates.
	for bay in 28:
		var z=38.5+bay
		var warning=absf(z-45)<1 or absf(z-52)<1 or absf(z-59)<1
		b.box(Vector3(.358,.008,z),Vector3(.444,.018,.979),SAFFRON if warning else KRAFT)
		for j in 5:
			var at=Vector3(.198+.08*j,.018,z)
			if warning:
				for k in 9:
					var point=at+Vector3(0,0,-.403+k*.101)
					b.rod(point,point+Vector3.UP*.009,.024,IVORY,PAINT,8)
			else: b.box(at,Vector3(.033,.015,.85),SAFFRON)
	for z in [41,48,55,62]:
		for y in [.237,2.625]:
			b.box(Vector3(-5.9,y,z),Vector3(.43,.134,.43),NAVY)
			b.box(Vector3(-5.9,y+.082,z),Vector3(.408,.025,.409),SAFFRON)
	for y in [.91,1.071,3.098]:
		b.box(Vector3(-7.904,y,52.5),Vector3(.041,.088 if y!=1.071 else .025,28.73),ENAMEL if y!=1.071 else KRAFT)
	b.locate(Vector3(-6.8,0,52.8),PI/2)
	b.soft(Vector3(0,.051,0),Vector3(.902,.102,.485),.034,NAVY)
	b.box(Vector3(0,1.745,0),Vector3(.856,.094,.471),ENAMEL)
	b.box(Vector3(0,1.714,.237),Vector3(.802,.016,.012),SAFFRON)
	for x in [-.394,.394]: b.rod(Vector3(x,.086,.024),Vector3(x,1.73,.024),.034,STEEL)
	b.mount(scene.get_node("Station"),"PlatformTiles",1,35.)
