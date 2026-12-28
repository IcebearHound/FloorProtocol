extends "res://scripts/campaign/linen_grip.gd"
## Sleeves, hat brim and both hands stay on the same passenger rig as
## at the telephone. Three successive strokes, driven by the host gaze.
const Brass=preload("res://scripts/campaign/residential_mesh.gd")
const HOLES=[.19,.51,.83]
const AXLE=.118
const NICK=.09964
const BLUE=Color("425c60")
const STEEL=Color("cdc9bd")
const RED=Color("b43924")
const PIVOT=Color("b38a4a")
var paper:MeshInstance3D
var jaws:Node3D
var handle_arm:Node3D
var press:AudioStreamPlayer3D
var bones={}
var amount=0.
var time=0.
var snips=0
var previous_count=-1
var lift=0.
var closing=0.

static func count_at(f:float) -> int:
	var count=0
	for t in HOLES:
		if f>=t: count+=1
	return count

static func retreat(f:float) -> float:
	var steps=0.
	for t in HOLES:
		steps+=smoothstep(t-.075,t+.116,f)
	return steps/3.

func install(figure):
	bind(figure)
	name="TicketClerk"
	for i in rig.get_bone_count(): bones[actor.Motion.tag(rig.get_bone_name(i))]=i
	var ink=ShaderMaterial.new()
	ink.shader=preload("res://shaders/last_fare.gdshader")
	ink.set_shader_parameter("fare",preload("res://assets/after_hours/crossing.png"))
	paper=MeshInstance3D.new()
	paper.name="PassageHome"
	var sheet=QuadMesh.new()
	sheet.size=Vector2(.212,.136)
	sheet.material=ink
	paper.mesh=sheet
	paper.hide()
	actor.add_child(paper)
	build_clipper()
	dress()
	active=false

func build_clipper():
	jaws=Node3D.new()
	jaws.name="Punch"
	paper.add_child(jaws)
	handle_arm=Node3D.new()
	jaws.add_child(handle_arm)
	var pivot=Vector3(AXLE,0,0)
	handle_arm.position=pivot
	var b=Brass.new()
	b.box(pivot+Vector3(.022,0,-.013),Vector3(.093,.021,.014),STEEL,b.METAL)
	b.rod(pivot+Vector3(0,-.014,0),pivot+Vector3(0,.014,0),.014,PIVOT,b.METAL,14)
	b.rod(pivot+Vector3(0,-.016,0),pivot+Vector3(0,.016,0),.006,STEEL,b.METAL,10)
	b.box(Vector3(NICK,0,-.006),Vector3(.02,.018,.009),BLUE,b.METAL)
	b.sweep(PackedVector3Array([pivot+Vector3(.023,-.012,-.012),pivot+Vector3(.048,-.009,.005),pivot+Vector3(.079,-.003,.016),pivot+Vector3(.107,-.016,.019),pivot+Vector3(.118,-.019,.018)]),.012,RED,b.PAINT)
	b.mount(jaws,"Fixed",1,17.)
	var moving=Brass.new()
	moving.box(Vector3(.021,0,.011),Vector3(.092,.022,.013),STEEL,b.METAL)
	moving.rod(Vector3(NICK-AXLE,0,.001),Vector3(NICK-AXLE,0,.013),.01,PIVOT,b.METAL)
	moving.sweep(PackedVector3Array([Vector3(.023,.012,.011),Vector3(.043,.014,-.012),Vector3(.064,.006,-.022),Vector3(.089,.002,-.027),Vector3(.115,-.007,-.029)]),.011,RED,b.PAINT)
	# Three brass tally marks on the barrel above the stamp.
	moving.rod(Vector3(0,0,.011),Vector3(0,0,.023),.012,BLUE,b.METAL,20)
	moving.rod(Vector3(0,0,.022),Vector3(0,0,.026),.007,PIVOT,b.METAL,18)
	moving.box(Vector3(0,0,.026),Vector3(.009,.002,.001),BLUE,b.METAL)
	moving.box(Vector3(.025,0,.018),Vector3(.022,.009,.001),BLUE,b.METAL)
	for n in 3:
		moving.box(Vector3(.017+n*.006,0,.019),Vector3(.0015,.008,.001),PIVOT,b.METAL)
	moving.mount(handle_arm,"Jaw",1,17.)
	press=AudioStreamPlayer3D.new()
	press.stream=preload("res://assets/after_hours/berth_ticket.wav")
	press.unit_size=3.
	press.volume_db=-12.
	press.bus="SFX"
	jaws.add_child(press)

func present(in_view:bool,age:float,progress:float,paused:bool):
	active=in_view
	if active!=paper.visible:
		paper.visible=in_view
		cap.visible=in_view
		if tunic: tunic.set_shader_parameter("fitted_gloves",in_view)
		if cut: actor.detailed_face.set_surface_override_material(hair,cut if in_view else null)
	if press.stream_paused!=paused: press.stream_paused=paused
	if not in_view: return
	amount=progress
	time=age
	snips=count_at(amount)
	if previous_count!=snips:
		paper.mesh.material.set_shader_parameter("cuts",snips)
		if previous_count>=0 and snips>previous_count:
			press.pitch_scale=.85+.056*snips
			press.play()
		previous_count=snips
	lift=smoothstep(.35,1.76,age)
	closing=0.
	for t in HOLES:
		closing+=smoothstep(t-.093,t,amount)*(1.-smoothstep(t+.032,t+.107,amount))
	var at=Vector3(-.064,1.185+.171*lift+.008*sin(2.21*age),.25+.127*lift)
	paper.transform=Transform3D(Basis(Vector3.BACK,.085*(1.-lift)-.036*closing)*Basis(Vector3.RIGHT,-.141*(1.-lift)),at)
	var row=smoothstep(.28,.408,amount)+smoothstep(.60,.72,amount)
	jaws.position=Vector3(0,.0408*(1.-row),0)
	handle_arm.rotation.y=.18*(1.-closing)

# The hands inside the gloves use this character's two authored cuff
# sockets. Store the wrist frames, not two copies of the garment mesh.
const LEFT=Transform3D(Basis(Vector3(.680178,.822109,-.165204),Vector3(-.833162,.686629,-.013407),Vector3(.094851,.135925,1.066924)),Vector3(.278253,-.046273,-.076879))
const RIGHT=Transform3D(Basis(Vector3(.988605,-.34771,.259916),Vector3(.358322,1.01853,-.000331),Vector3(-.245079,.08656,1.047971)),Vector3(-.14749,-.111739,-.054933))
var cap:MeshInstance3D
var holder:MeshInstance3D
var grip:MeshInstance3D
var tunic:ShaderMaterial
var cut:ShaderMaterial
var hair=-1

func fit(parent:Node3D,label:String,mesh:Mesh) -> MeshInstance3D:
	var item=MeshInstance3D.new()
	item.mesh=mesh
	item.name=label
	parent.add_child(item)
	return item

func dress():
	cap=fit(actor,"FerryCap",preload("res://assets/after_hours/ferryman.res"))
	cap.hide()
	holder=fit(paper,"PaperHand",preload("res://assets/after_hours/hold_ticket.res"))
	grip=fit(jaws,"PunchHand",preload("res://assets/after_hours/hold_punch.res"))
	var body=actor.detailed_face
	if not is_instance_valid(body): return
	tunic=body.get_active_material(0).duplicate()
	body.set_surface_override_material(0,tunic)
	hair=body.mesh.surface_find_by_name("hair")
	if hair>=0:
		cut=ShaderMaterial.new()
		cut.shader=preload("res://shaders/ferryman_hair.gdshader")
		cut.set_shader_parameter("hair_color",body.get_active_material(hair).get_shader_parameter("hair_color"))

func _process_modification_with_delta(_delta:float):
	hand_error=0.
	var frame=actor.global_basis.orthonormalized()
	var look=.218*(1.-lift)+.106*closing+.025*sin(time)
	orient(bones.head,Basis(frame.x,look)*Basis(frame.z,-.15+.22*amount)*world_pose(bones.head).basis.orthonormalized())
	cap.global_transform=world_pose(bones.head).orthonormalized()
	if cut: cut.set_shader_parameter("cap",cap.global_transform)
	for side in chains:
		var target=jaws.global_transform*LEFT if side=="left" else paper.global_transform*RIGHT
		reach_with_clavicle(chains[side],target.origin)
		if side=="right":
			# The ticket hand is held upright: tuck the elbow under the card.
			var arm=chains[side]
			bend(arm.arm,arm.forearm,arm.hand,target.origin,frame*Vector3(.08,-1.,-.06))
			hand_error=maxf(hand_error,world_pose(arm.hand).origin.distance_to(target.origin))
		else: solve(side,target.origin)
		orient(chains[side].hand,target.basis.orthonormalized())
