extends Node3D
## The opening is life-size. First the sleeve moves towards the reader;
## then a hand comes out of it, and the camera crosses the rubber seal.
const Cast=preload("res://scripts/campaign/casting_surface.gd")
const Hand=preload("res://scripts/campaign/extra_hand.gd")
const Staff=preload("res://scripts/staff_avatar.gd")
const Coat=preload("res://scripts/laundry_coat.gd")
const TIME=1.94
const FOLDED=Vector3(0.,-.078,.075)
const LINING=Color("36444a")
var spin: MeshInstance3D
var coat: Node3D
var grasp=Hand.new()
var hand=preload("res://scripts/field_hand.gd").new()
var actor=Staff.new()
var head=Vector3(0.,1.65,.02)
var mouth: OmniLight3D
var back: OmniLight3D

# Same collar angle and starting position in the store and in the lens.
static func pull(item: Node3D,t: float):
	var lift=smoothstep(.33,.61,t)
	var recoil=smoothstep(.67,.82,t)
	var jerk=smoothstep(.85,1.27,t)
	item.position=FOLDED+Vector3(-.042*jerk,.037*lift-.092*jerk,.082*lift-.037*recoil-.74*jerk)
	item.rotation=Vector3(.73-.34*lift+.51*jerk,.11*recoil,-.046+.15*lift-1.49*jerk)
	item.visible=t<1.21

func shell():
	var lip=Cast.new()
	lip.turn(Vector3.ZERO,[Vector2(1.1,-.016),Vector2(.34,-.016),Vector2(.326,.004),Vector2(.291,.008),Vector2(.276,-.014)],Color.WHITE,Cast.IRON,64,Cast.FACE)
	lip.turn(Vector3.ZERO,[Vector2(.301,-.004),Vector2(.277,.019),Vector2(.26,.027),Vector2(.24,.013),Vector2(.229,-.018),Vector2(.221,-.005),Vector2(.214,-.014),Vector2(.228,-.057),Vector2(.26,-.077)],LINING,Cast.RUBBER,64,Cast.FACE)
	lip.turn(Vector3.ZERO,[Vector2(.282,.013),Vector2(.279,.024),Vector2(.273,.025),Vector2(.27,.019)],Color.WHITE,Cast.ZINC,64,Cast.FACE)
	for i in 12:
		var v=Vector2.from_angle(TAU*i/12.)
		lip.stud(Vector3(v.x*.313,v.y*.313,.006),.64)
	lip.attach(self,"Seal04")
	var drum=Cast.new()
	drum.turn(Vector3.ZERO,[Vector2(.27,-.047),Vector2(.25,-.067),Vector2(.262,-.12),Vector2(.262,-1.02),Vector2(.205,-1.09),Vector2(0.,-1.1)],Color("c6dcdd"),Cast.ZINC,60,Cast.FACE)
	for j in 5:
		var z=-.15-j*.18
		drum.turn(Vector3(0,0,z),[Vector2(.263,.009),Vector2(.254,.003),Vector2(.254,-.003),Vector2(.263,-.009)],Color.WHITE,Cast.ZINC,60,Cast.FACE)
		for i in 30:
			var radial=Vector3.RIGHT.rotated(Vector3.BACK,TAU*(i+.5*(j%2))/30.)
			for k in 2:
				var p=radial*.26+Vector3.BACK*(z-.049-.049*k)
				drum.rod(p,p-radial*.003,.009,Color("171e21"),Cast.RUBBER,7)
	for j in 3:
		var basis=Basis(Vector3.BACK,TAU*j/3.)
		drum.box(basis*Vector3(0,.251,-.576),Vector3(.05,.042,.805),Color.WHITE,Cast.ZINC,basis)
		for s in [-1.,1.]:
			drum.rod(basis*Vector3(.024*s,.234,-.18),basis*Vector3(.024*s,.234,-.965),.007,Color.WHITE,Cast.ZINC)
	spin=drum.attach(self,"Rotor04")

func assemble(resident: String,finish: ShaderMaterial):
	name="Inside04"
	shell()
	coat=Coat.create(true,resident)
	add_child(coat)
	hand.mount(self)
	if is_instance_valid(finish):
		for key in ["skin","jacket","glove"]: hand.finish.set_shader_parameter(key,finish.get_shader_parameter(key))
	add_child(grasp)
	grasp.flesh.set_shader_parameter("cuff",-.135)
	grasp.flesh.set_shader_parameter("ambient",.17)
	add_child(actor)
	actor.build(false,3,"cast/psx/Character_35_Female",true)
	actor.remove_from_group("dialogue_actors")
	actor.set_process(false)
	actor.animation.pause()
	var rig=actor.skeleton
	if is_instance_valid(rig):
		for i in rig.get_bone_count():
			if Staff.Motion.tag(rig.get_bone_name(i))=="head":
				head=actor.to_local(rig.global_transform*rig.get_bone_global_pose(i).origin)+Vector3.UP*.019
				break
	mouth=OmniLight3D.new(); add_child(mouth)
	mouth.position=Vector3(-.19,.23,.33); mouth.light_color=Color("eaf4da")
	mouth.omni_range=.92
	back=OmniLight3D.new(); add_child(back)
	back.light_color=Color("b8efec"); back.omni_range=.52

func sample(t: float,eye: Camera3D,motion: bool):
	var take=smoothstep(.035,.42,t)
	var grip=smoothstep(.44,.68,t)
	var slip=smoothstep(.65,.76,t)
	var drag=smoothstep(.84,1.49,t)
	var flash=smoothstep(1.28,1.36,t)
	var rush=smoothstep(1.47,1.72,t)
	pull(coat,t)
	# A brief failed pull outwards makes the reversal readable. Resolve
	# the intruder's fingers against the actual animated wrist each frame.
	hand.model.visible=t<1.29
	grasp.visible=t>.39 and t<1.31
	if hand.model.visible:
		var target=Vector3(.27,-.29,.373).lerp(coat.position+Vector3(.043,.012,.057),take)
		var direction=Vector3(-.29,.54,-.86).normalized()
		var normal=Vector3(-.14,-.45,-.81).slide(direction).normalized()
		hand.place(Transform3D(Basis(normal.cross(direction),direction,-normal),target),"Clutch",smoothstep(.25,.44,t))
		var wrist=hand.bone_pose(hand.wrist).origin
		var reach=Vector3(.73,-.39,.54).normalized()
		var knuckles=Vector3.UP.slide(reach).normalized()
		grasp.basis=Basis(reach.cross(knuckles),reach,knuckles)
		grasp.position=(coat.position+Vector3(-.08,-.019,-.128)).lerp(wrist-reach*.098+knuckles*.048,grip)
		grasp.reach(t*2.,.04+.91*slip,1.-.7*slip)
	spin.rotation.z=-(.37*grip+drag*4.2) if motion else -.15*grip
	eye.position=Vector3(.018,.242,.629).lerp(Vector3(0.,.003,-.456),drag)
	eye.position.z+=.055*slip*(1.-drag)
	eye.fov=57.+(19. if motion else 4.)*sin(PI*drag)
	eye.rotation=Vector3(-.46*(1.-drag),.026*(1.-drag),(.062*slip-.53*sin(drag*PI)) if motion else 0.)
	mouth.light_energy=.63*(1.-smoothstep(.84,1.26,t))
	back.position=Vector3(.117,-.087,eye.position.z-.068)
	back.light_energy=.035+flash*(.31+.12*rush)
	actor.visible=t>=1.05
	actor.rotation=Vector3(.1-.18*rush,-.046,PI-.28+.31*rush)
	actor.position=Vector3(.021*(1.-rush),.024,-.972+.247*rush)-actor.basis*head
	if is_instance_valid(actor.detailed_face):
		actor.detailed_face.set_instance_shader_parameter("thirst",rush)
		actor.detailed_face.set_instance_shader_parameter("expression",.24-1.24*rush)
		actor.detailed_face.set_instance_shader_parameter("blink",.95-1.19*flash)
