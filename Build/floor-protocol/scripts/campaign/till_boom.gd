extends "res://scripts/campaign/route_objects.gd"
## B02. The tilted glass is an idle screen, not a missing price display.
## The fixed arm lights its original glass, computer and cable chase. No
## camera feed, new switch, animated indicator or change to donor materials.
const ANCHOR=Vector3(2.114,1.812,-1.891)
const WRIST=Vector3(1.026,1.149,-1.172)
const THROW=Vector3(-.54,-.14,-.837)
const POST=-4.516
const PATINA=Color("44706b")
const ZINC=Color("918e79")
const INSULATOR=Color("363431")

static func install(map: Node3D,hatch: Node3D):
	if hatch.has_node("RegisterArm"): return
	var screen=map.get_node_or_null("Buildings/B02/Management_008") as MeshInstance3D
	if not screen or not screen.mesh: return
	# Both layouts translate the whole lot. Only fit this particular pillar
	# and metal arm; neither the screen nor its material is ours to reset.
	var pivot=hatch.global_transform.affine_inverse()*screen.global_transform
	if pivot.origin.distance_to(Vector3(.2592,1.563,-4.07974))>.005: return
	var work=new()
	work.chase()
	work.boom()
	var arm=work.mount(hatch,"RegisterArm",screen.layers,16.)
	arm.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var light=SpotLight3D.new()
	light.name="DeskReturn"
	arm.add_child(light)
	light.transform=Transform3D(Basis.looking_at(THROW),WRIST+THROW.normalized()*.222)
	light.light_color=Color("ffe9c9")
	light.light_energy=2.55; light.light_specular=.84
	light.light_bake_mode=Light3D.BAKE_DISABLED
	light.spot_range=4.65; light.spot_attenuation=.82
	light.spot_angle=54.; light.spot_angle_attenuation=.75
	light.distance_fade_enabled=true; light.distance_fade_begin=8.; light.distance_fade_length=5.

func chase():
	# The existing cast bracket passes into the plaster here. Bolt a saddle
	# around it, with a bent lead down to the trunking left of the screen.
	var foot=Vector3(0,1.898,POST+.017)
	soft(foot,Vector3(.289,.034,.38),.027,PATINA,PAINT,FACE)
	for x in [-.119,.119]:
		for y in [-.162,.162]:
			var end=foot+Vector3(x,y,.018)
			rod(end,end+Vector3.BACK*.011,.012,ZINC,METAL,6)
	var trunk=Vector3(-.585,0,POST)
	box(trunk+Vector3(0,.925,.025),Vector3(.085,1.99,.050),ZINC)
	box(trunk+Vector3(0,.925,.053),Vector3(.072,1.99,.008),Color("c1bda8"))
	for y in [.29,.96,1.717]:
		box(trunk+Vector3(0,y,.047),Vector3(.094,.038,.033),PATINA)
	var joint=trunk+Vector3(.016,1.292,.048)
	soft(joint,Vector3(.164,.096,.196),.013,PATINA,PAINT,FACE)
	box(joint+Vector3.BACK*.052,Vector3(.14,.012,.171),ZINC)
	rod(trunk+Vector3(0,1.902,.025),foot+Vector3.LEFT*.134,.021,ZINC,METAL)
	# Coax service loop, behind the lower left lip of the actual housing.
	sweep(PackedVector3Array([Vector3(-.137,1.355,-3.956),Vector3(-.191,1.241,-4.115),
		Vector3(-.256,1.19,-4.215),Vector3(-.340,1.177,-4.359),
		Vector3(-.405,1.188,-4.431),joint+Vector3(.049,-.084,.024)]),.013,INSULATOR,PAINT)
	rod(joint+Vector3(.049,-.102,.024),joint+Vector3(.049,-.073,.024),.022,INSULATOR,PAINT)

func boom():
	# Above the stock rack, clear of the approach, glass, and drawer. The
	# shade opens INTO the office: the customer sees only its painted back.
	soft(ANCHOR+Vector3.LEFT*.023,Vector3(.046,.194,.165),.021,PATINA)
	var shoulder=ANCHOR+Vector3.LEFT*.115
	rod(ANCHOR,shoulder,.042,ZINC,METAL,12)
	var elbow=Vector3(1.517,1.732,-1.420)
	for direction in [-1,1]:
		var gap=Vector3.UP*.034*direction
		rod(shoulder+gap,elbow+gap,.014,PATINA,PAINT)
		rod(elbow+gap,WRIST+gap,.014,PATINA,PAINT)
	for joint in [shoulder,elbow,WRIST]:
		rod(joint-Vector3.BACK*.038,joint+Vector3.BACK*.031,.055,PATINA,PAINT,16)
		rod(joint+Vector3.BACK*.030,joint+Vector3.BACK*.042,.026,BRASS,METAL,12)
	var axis=Basis(Quaternion(Vector3.UP,THROW.normalized()))
	turn(WRIST,[Vector2(.043,0),Vector2(.050,.067),Vector2(.073,.083),
		Vector2(.117,.193),Vector2(.117,.204),Vector2(.108,.204),
		Vector2(.099,.179),Vector2(0,.179)],PATINA,PAINT,20,axis)
	turn(WRIST,[Vector2(.051,.051),Vector2(.052,.063)],BRASS,METAL,20,axis)
	turn(WRIST,[Vector2(.117,.191),Vector2(.121,.197),Vector2(.120,.208),
		Vector2(.106,.208),Vector2(.099,.185)],IVORY,PAINT,20,axis)
	turn(WRIST,[Vector2(.099,.181),Vector2(0,.192)],PAPER,GLAZE,20,axis)

func surface(finish: int) -> StandardMaterial3D:
	var material=super.surface(finish)
	if finish==GLAZE:
		material.emission_enabled=true
		material.emission=Color("ffe9c9"); material.emission_energy_multiplier=.76
	return material
