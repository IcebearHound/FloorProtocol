extends "res://scripts/campaign/casting_surface.gd"
## Anchors from the original six-sided can and stamped lid. The mouth
## is 726 mm across the flats; its back corner runs out to z=-419 mm.
const AXIS=Vector3(0,.898,-.462)
const HEIGHT=.88
const KEEPER=Color("afbabb")
const DARK=Color("706867")
const Sound=preload("res://scripts/world_interaction_audio.gd")
var hinge: Node3D
var bounce: SpotLight3D
var pedal: Node3D
var parent: Node3D
var last=-1.
var loft=false
var flight: Transform3D
var released=false

func turn_hex(r: float,h: float,width: float,finish: int,tint: Color):
	for side in 6:
		var q=Basis(Vector3.UP,side*PI/3.)
		var a=q*Vector3(0,h,r)
		var b=q*Vector3(sin(PI/3.)*r,h,r*.5)
		rod(a,b,width,tint,finish,12)

func drum():
	turn_hex(.386,.022,.022,RUBBER,DARK)
	turn_hex(.425,.863,.016,ZINC,KEEPER)
	turn_hex(.421,.828,.007,IRON,Color.WHITE)
	turn_hex(.396,.183,.009,ZINC,KEEPER)
	for side in 6:
		pose=Transform3D(Basis(Vector3.UP,(side+.5)*TAU/6.),Vector3.ZERO)
		for j in range(-2,3):
			var x=j*.063
			var at=Vector3(x,.248,.343)
			rod(at,Vector3(x,.774,.363),.008,SHADE,ZINC,10)
		for j in [-1,1]:
			stud(Vector3(j*.18,.797,.363),.7)
		if side in [1,4]:
			for sign_x in [-1.,1.]:
				casting(Vector3(sign_x*.119,.642,.366),Vector3(.072,.142,.027),.014,IRON)
				rod(Vector3(sign_x*.119,.642,.366),Vector3(sign_x*.119,.642,.426),.016,SHADE,ZINC)
			rod(Vector3(-.119,.642,.426),Vector3(.119,.642,.426),.016,LIGHT,ZINC)
			rod(Vector3(-.081,.642,.426),Vector3(.081,.642,.426),.020,Color.WHITE,RUBBER)
		# Paired orange coronas across both facets facing the approach.
		if side in [0,5]:
			casting(Vector3(0,.531,.375),Vector3(.199,.215,.023),.019,IRON)
			casting(Vector3(0,.531,.389),Vector3(.174,.191,.006),.012,ORANGE)
			for sign_x in [-1.,1.]:
				box(Vector3(0,.531,.394),Vector3(.021,.168,.005),Color.WHITE,RUBBER,Basis(Vector3.BACK,.785*sign_x))
			for j in [-1.,1.]: stud(Vector3(.071*j,.610,.392),.4)
	pose=Transform3D.IDENTITY
	for j in [-1.,1.]:
		var x=j*.082
		rod(Vector3(x,.74,-.368),AXIS+Vector3.RIGHT*x,.019,SHADE,ZINC)
		rod(AXIS+Vector3.RIGHT*x*.66,AXIS+Vector3.RIGHT*x*1.28,.028,KEEPER,ZINC)
	rod(AXIS-Vector3.RIGHT*.125,AXIS+Vector3.RIGHT*.125,.017,Color.WHITE,COPPER)
	# Narrow pedal pivot below the corner in front.
	for j in [-1.,1.]:
		var anchor=Vector3(j*.057,.071,.386)
		rod(anchor,anchor+Vector3(0,0,-.067),.017,Color.WHITE,IRON)
	rod(Vector3(-.086,.071,.386),Vector3(.086,.071,.386),.017,KEEPER,ZINC)

func lip():
	turn_hex(.439,.007,.009,IRON,Color.WHITE)
	turn_hex(.429,.033,.009,ZINC,Color.WHITE)
	# The seal runs over the real bin lip. Peened studs and two beads
	# sit on the underside, exposed when the pedal opens the lid.
	turn_hex(.41,.002,.006,RUBBER,Color.WHITE)
	turn_hex(.327,-.002,.006,ZINC,LIGHT)
	turn_hex(.25,-.002,.006,IRON,KEEPER)
	for i in 6:
		var angle=Basis(Vector3.UP,(i+.5)*TAU/6.)
		for x in [-.109,.109]:
			stud(angle*Vector3(x,-.002,.284),.78,angle*Basis(Vector3.RIGHT,PI))
		rod(angle*Vector3(0,-.001,.032),angle*Vector3(0,-.001,.208),.008,KEEPER,ZINC)
	turn(Vector3.ZERO,[Vector2(.029,0),Vector2(.021,-.013),Vector2(.009,-.013),Vector2(0.,-.008)],LIGHT,ZINC,24)
	rod(Vector3(-.053,.018,-.462),Vector3(.053,.018,-.462),.031,Color.WHITE,IRON)
	casting(Vector3(0,.032,-.418),Vector3(.10,.028,.152),.01,ZINC)
	for x in [-.032,.032]: stud(Vector3(x,.049,-.363),.68,Basis.IDENTITY)
	for side in 6:
		var spin=Basis(Vector3.UP,side*TAU/6.)
		rod(spin*Vector3(0,.064,.088),spin*Vector3(0,.036,.418),.009,KEEPER,ZINC,10)
	for j in [-1.,1.]:
		casting(Vector3(0,.071,.095*j),Vector3(.09,.035,.055),.018,ZINC)
	rod(Vector3(0,.116,-.072),Vector3(0,.116,.072),.016,Color.WHITE,ORANGE,18)

func zinc(item: Node3D):
	# These two imported hulls use a shared low-resolution pixel atlas.
	# Project the same worn galvanising as the ribs at the scale of the die.
	var parts=item.find_children("*","MeshInstance3D",true,false)
	if item is MeshInstance3D: parts.append(item)
	for mesh in parts:
		var sheet=StandardMaterial3D.new()
		coat(sheet,ZINC)
		sheet.vertex_color_use_as_albedo=false
		sheet.albedo_color=Color("93988d")
		sheet.uv1_scale=mesh.global_basis.get_scale().abs()*3.1
		sheet.cull_mode=BaseMaterial3D.CULL_DISABLED
		mesh.material_override=sheet

func fit(root: Node3D,at: Vector3,lid: Node3D,shell: Node3D):
	zinc(lid)
	zinc(shell)
	parent=Node3D.new(); parent.name="YardReceiver"; root.add_child(parent); parent.position=at
	drum()
	attach(parent,"PressedSkirt")
	hinge=Node3D.new(); hinge.name="Trunnion"; parent.add_child(hinge); hinge.position=AXIS
	lid.reparent(hinge,false)
	lid.position-=at+AXIS
	var top=get_script().new()
	top.lip()
	top.attach(hinge,"Crown").position=Vector3.UP*HEIGHT-AXIS
	pedal=Node3D.new(); pedal.name="FootRelease"; parent.add_child(pedal); pedal.position=Vector3(0,.071,.386)
	var foot=get_script().new()
	foot.soft(Vector3(0,0,.064),Vector3(.179,.022,.143),.027,Color.WHITE,ORANGE)
	for i in 5:
		foot.box(Vector3(0,.012,.035+.017*i),Vector3(.145,.006,.009),Color.WHITE,RUBBER)
	foot.attach(pedal,"Heel")
	# Catch the street light from the open side of the veranda. Keep its
	# spill on the catch and near hands, away from the bedroom window.
	bounce=SpotLight3D.new(); bounce.name="StepReflection"
	parent.add_child(bounce)
	bounce.position=Vector3(-1.32,2.13,-.385)
	bounce.look_at(parent.to_global(Vector3(0,.95,.46)))
	bounce.spot_range=3.13; bounce.spot_angle=33.
	bounce.spot_angle_attenuation=1.13
	bounce.light_color=Color("fbdfb4")
	bounce.light_energy=1.63; bounce.hide()

func follow(c,row: Dictionary,bundle: Node3D):
	var amount=clampf(row.lid,0.,1.)
	bounce.visible=row.get("broken",false) and not row.get("resting",false)
	if amount>0. and last==0.: Sound.play(c,pedal,"lock_cam",0.,.77)
	if last>.0 and amount==0.: Sound.play(c,hinge,"slat_catch",0.,.73)
	# An interrupted hold can release the pedal. Only the confirmed
	# disposal lets go of the bundle, and this toss never grants inventory.
	if row.disposed and not released and bundle.visible and bundle.position.distance_to(parent.position)<2.75:
		loft=true
		flight=bundle.transform
		released=true
		Sound.play(c,bundle,"cargo_store",.08,.88)
	if row.disposed:
		if loft:
			var u=clampf((1.-amount)*1.65,0.,1.)
			var mouth=parent.position+Vector3.UP*1.115
			var point=flight.origin.lerp(mouth,smoothstep(.0,.56,u))
			point.y+=.108*sin(u*PI)-.956*pow(maxf(0.,(u-.54)/.46),2.)
			var rot=flight.basis.slerp(Basis(Vector3.RIGHT,.23),smoothstep(.01,.79,u))
			bundle.transform=Transform3D(rot,point)
			if u>=1.:
				loft=false; Sound.play(c,parent,"cargo_place",.32,.69)
		bundle.visible=loft
	else:
		loft=false; released=false
	var lift=smoothstep(0.,.63,amount) if row.disposed else smoothstep(0.,1.,amount)
	hinge.rotation.x=-1.73*lift
	pedal.rotation.x=lerpf(-.31,.30,lift)
	last=amount
