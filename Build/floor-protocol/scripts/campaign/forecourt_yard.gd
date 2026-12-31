extends "res://scripts/campaign/field_hardware.gd"
## Run the public walk down the side of the shop. Vehicle access to 03 is
## from the pump end only; a 1.4 m personnel exit stays open at the back.
const Sheet=preload("res://scripts/campaign/forecourt_shift.gd")
const Livery=preload("res://scripts/campaign/petrol_eaves.gd")
const Lines=preload("res://scripts/campaign/forecourt_lines.gd")
const Print=preload("res://scripts/campaign/forecourt_print.gd")
var shell=StaticBody3D.new()

class Fittings extends "res://scripts/campaign/casting_surface.gd":
	const PALE=Color("d1cdc6")

	func support(at: Vector3):
		soft(at+Vector3.UP*.041,Vector3(.222,.075,.221),.022,PALE,IRON)
		box(at+Vector3.UP*.542,Vector3(.096,1.012,.093),Livery.SHADE)
		for y in [.21,.77,.925]:
			box(at+Vector3.UP*y,Vector3(.102,.067,.102),BELT if y<.8 else LIGHT)
		box(at+Vector3.UP*1.044,Vector3(.122,.04,.112),Color.WHITE,ZINC)

	func guardrail_span(start: Vector3,end: Vector3):
		var axis=start.direction_to(end)
		var span=start.distance_to(end)
		var rot=Basis(Vector3.UP,-atan2(axis.z,axis.x))
		for y in [.48,1.055]:
			rod(start+Vector3.UP*y,end+Vector3.UP*y,.043,Color.WHITE,ZINC)
			for d in [.14,span-.14]:
				var sleeve=start+axis*d+Vector3.UP*y
				rod(sleeve-axis*.085,sleeve+axis*.085,.047,BELT)
		box((start+end)*.5+Vector3.UP*.179,Vector3(span,.176,.069),PALE,IRON,rot)
		for idx in 5:
			var band=start+axis*((idx+.5)*span/5.)+Vector3.UP*.18
			box(band,Vector3(.129,.147,.074),BELT,PAINT,rot*Basis(Vector3.BACK,-.39))

	func service():
		var front=Vector3(Sheet.GATE.x,0,Sheet.GATE.z)
		var north=Vector3(front.x,0,Sheet.REAR)
		for side in [-1,1]:
			var offset=Vector3.RIGHT*Sheet.RAIL*side
			var post=front+offset
			var foot=north+offset
			var centre=post.lerp(foot,.5)
			support(centre); support(foot)
			guardrail_span(foot,centre); guardrail_span(centre,post)
			# Knee braces, motor rail and galvanised column shoes.
			soft(post+Vector3.UP*.055,Vector3(.32,.11,.368),.03,Color.WHITE,IRON)
			box(post+Vector3(0,1.591,-.133),Vector3(.12,3.16,.09),PALE,IRON)
			rod(post+Vector3(0,3.068,-.138),centre+Vector3.UP*1.042,.058,Color.WHITE,IRON)
			rod(post+Vector3(0,2.508,-.138),centre+Vector3.UP*.491,.033,Color.WHITE,ZINC)
			# Shallow tyre stops, away from the open pedestrian gap.
			var shoe=north+Vector3(side*.81,.052,.787)
			soft(shoe,Vector3(.805,.088,.189),.052,Color.WHITE,RUBBER)
			for dx in [-.21,.21]: box(shoe+Vector3(dx,.003,0),Vector3(.162,.089,.19),BELT)
		var end=north+Vector3.RIGHT*.15
		support(end); guardrail_span(north+Vector3.LEFT*Sheet.RAIL,end)
		# Drain and flush service plates, not an unmodelled open pit.
		var mid=Vector3(Sheet.BAY.x,.019,Sheet.BAY.z)
		box(mid,Vector3(.876,.023,2.765),Color.WHITE,IRON)
		box(mid+Vector3.UP*.012,Vector3(.77,.006,2.634),Color.WHITE,RUBBER)
		for i in 27:
			box(mid+Vector3(0,.021,(i-13)*.097),Vector3(.756,.012,.041),PALE,ZINC)
		for i in [-1,1]:
			box(mid+Vector3(i*.157,.023,0),Vector3(.028,.016,2.64),PALE,ZINC)

	func header():
		for x in [-.597,.597]:
			rod(Vector3(x,.41,0),Vector3(x,1.595,0),.025,PALE,ZINC)
			box(Vector3(x,1.54,0),Vector3(.162,.059,.171),Livery.PLATE)
		casting(Vector3.ZERO,Vector3(1.684,1.124,.18),.126,IRON)
		casting(Vector3(0,0,.093),Vector3(1.608,1.038,.029),.11,PAINT,Livery.WHITE)
		casting(Vector3(0,0,.114),Vector3(1.537,.966,.023),.092,PAINT,Livery.RED)
		box(Vector3(0,-.519,.089),Vector3(.784,.074,.085),Livery.OXIDE)

	func blade():
		for y in [.28,-.28]:
			box(Vector3(-.91,y,0),Vector3(.388,.062,.07),Color.WHITE,IRON)
			box(Vector3(-1.083,y,0),Vector3(.057,.26,.176),Color.WHITE,ZINC)
		casting(Vector3.ZERO,Vector3(1.811,.765,.107),.079,PAINT,Livery.RED)
		for z in [-.056,.056]:
			box(Vector3(0,-.321,z),Vector3(1.684,.053,.011),Livery.WHITE)

func solid(at: Vector3,size: Vector3):
	var shape=CollisionShape3D.new()
	shape.shape=BoxShape3D.new(); shape.shape.size=size
	shell.add_child(shape); shape.position=at

func canopy_name():
	# Press the shop lettering and drop again on the three street-facing
	# returns. Leave the inner hem clear above the window and time clock.
	var sign=Livery.new()
	sign.letters.begin(Mesh.PRIMITIVE_TRIANGLES)
	var font=FontVariation.new()
	font.base_font=Livery.TYPE; font.variation_embolden=.32
	# Three identical returns: contour and tessellate the lettering once.
	var die=TextMesh.new()
	die.font=font; die.font_size=64
	die.curve_step=4.; die.pixel_size=.667/64.
	die.depth=.049; die.text="槐  荫  里"
	var inset=Transform3D(Basis.IDENTITY,Vector3(2.023,.008,.018)-die.get_aabb().get_center())
	var centre=Vector3(-110.7776,0,22.46695)+Livery.CANOPY
	for side in [-1,0,1]:
		var rot=Basis(Vector3.UP,side*PI*.5)
		var width=10.83745 if side==0 else 8.363725
		var origin=Transform3D(rot,centre+rot.z*(8.363725 if side==0 else 10.83745))
		var nameplate=origin*Transform3D(Basis.IDENTITY,Vector3(-width+1.152,.059,.046))
		sign.pose=nameplate*Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*.733),Vector3.ZERO)
		sign.crest()
		sign.letters.append_from(die,0,nameplate*inset)
		sign.pose=origin*Transform3D(Basis.IDENTITY,Vector3(width-2.99,.052,.027))
		sign.wing(1.)
	var stamp=sign.mount(self,"StreetSideName",1,0.)
	stamp.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sign.fit_letters(stamp)

func install():
	name="PublicApron"
	shell.name="BayRails"
	shell.collision_layer=1; shell.collision_mask=0
	add_child(shell)

func steps(parts) -> Array:
	return [_lanes,parts.inspection.attach.bind(self,"InspectionLane"),parts.drains.fit.bind(self),
		canopy_name,parts.canopy.fit.bind(self),_islands]

func _lanes():
	var paint=Lines.new(); paint.paint()
	paint.mount(self,"TrafficPaint",1,0.).cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var wear=Lines.Rubber.new()
	wear.apply()
	wear.mount(self,"WheelScuffs",1,42.).cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _islands():
	var gate=Sheet.GATE
	var depth=gate.z-Sheet.REAR
	for side in [-1,1]:
		var x=gate.x+Sheet.RAIL*side
		solid(Vector3(x,.542,gate.z-depth*.5),Vector3(.124,1.09,depth+.104))
		solid(Vector3(x,2.35,gate.z),Vector3(.187,4.7,.247))
	solid(Vector3(gate.x-.78,.542,Sheet.REAR),Vector3(1.965,1.09,.126))
	for point in [Sheet.CALL,Sheet.CLOCK]:
		solid(point+Vector3(0,1.13,0),Vector3(1.41,2.01,.294))
	var island=Fittings.new(); island.header()
	var plate_mesh=island.bake()
	for x in [Sheet.ISLAND_01,Sheet.ISLAND_02]:
		for z in [26.52,40.98]:
			var root=mount(self,Vector3(x,4.974,z),PI if z<30 else 0.)
			var metal=MeshInstance3D.new(); metal.mesh=plate_mesh
			metal.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; root.add_child(metal)
			var code=Print.ONE if x==Sheet.ISLAND_01 else Print.TWO
			Print.mount(root,Vector3(0,.01,.13),Vector2(1.51,.926),Print.BAYS,code,0.,.18,67.)
			Print.mount(root,Vector3(0,.01,-.097),Vector2(1.51,.926),Print.BAYS,code,PI,.18,67.)
			if z<30:
				plate(root,Vector3(0,-.758,0),Vector3(1.497,.402,.12),INK)
				Print.mount(root,Vector3(0,-.754,.064),Vector2(1.47,.383),Print.LANE,Print.CARDS+code)
				Print.mount(root,Vector3(0,-.754,-.064),Vector2(1.47,.383),Print.LANE,Print.STOP+code,PI)
	# The back of the service kiosks faces approaching drivers.
	for x in [Sheet.ISLAND_01,Sheet.ISLAND_02]:
		var placard=mount(self,Vector3(x,1.466,26.548))
		plate(placard,Vector3.ZERO,Vector3(1.174,.812,.042),Livery.OXIDE)
		Print.mount(placard,Vector3(0,0,.025),Vector2(1.15,.778),Print.BAYS,Print.TEA if x==Sheet.ISLAND_01 else Print.AIR)
	# Projecting blade on the shop return, readable before turning the
	# corner from the west gate. No free-standing obstruction in the walk.
	var arm=mount(self,Vector3(-107.41,3.118,14.57))
	var blade=Fittings.new(); blade.blade(); blade.attach(arm,"ServiceBlade")
	Print.mount(arm,Vector3(0,.032,-.061),Vector2(1.741,.531),Print.LANE,Print.RIGHT,PI)
	Print.mount(arm,Vector3(0,.032,.061),Vector2(1.741,.531),Print.LANE,Print.LEFT)
	var parking=mount(self,Sheet.PARK+Vector3(0,.01,0),PI)
	var stencil=Print.mount(parking,Vector3.ZERO,Vector2(2.46,.74),Print.LED,Print.PARK,0.,0.,22.)
	stencil.rotation.x=-PI*.5
	var rule=mount(self,Vector3(gate.x-Sheet.RAIL-.074,.765,gate.z-1.235),-PI*.5)
	plate(rule,Vector3.ZERO,Vector3(1.46,.386,.045),Livery.OXIDE)
	Print.mount(rule,Vector3(0,0,.027),Vector2(1.443,.376),Print.LANE,Print.JACK)
	var exit=mount(self,Vector3(gate.x-.78,.776,Sheet.REAR+.084))
	plate(exit,Vector3.ZERO,Vector3(1.452,.382,.041),Livery.PLATE)
	Print.mount(exit,Vector3(0,0,.025),Vector2(1.435,.37),Print.LANE,Print.EXIT)
