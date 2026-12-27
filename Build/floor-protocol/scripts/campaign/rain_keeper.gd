extends "res://scripts/campaign/night_porter.gd"
## The coat is on the same metre-scale hip / thigh / ankle rig as the
## station porters. Hands and a folding umbrella are solved independently.
const CUTS=preload("res://assets/fieldwork/rain_watch.res")
var cane: Node3D
var paper: MeshInstance3D
var chime: MeshInstance3D
var opening=1.
var listening=0.
var strain=0.
var slip=0.
var washed=false
var cloth: ShaderMaterial
var seep: ShaderMaterial
var draw_parts: Array[MeshInstance3D]=[]

func piece(parent: Node3D,label: String,at=Vector3.ZERO) -> MeshInstance3D:
	var node=MeshInstance3D.new()
	node.name=label
	node.mesh=CUTS.get_item_mesh(CUTS.find_item_by_name(label))
	node.visibility_range_end=69.
	node.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(node)
	node.position=at
	draw_parts.append(node)
	return node

func dress(ash: bool):
	washed=ash
	name="BellKeeper" if ash else "PaperKeeper"
	var cut="Ash" if ash else "Ink"
	opening=.065 if ash else 1.
	hips=Node3D.new(); add_child(hips)
	chest=piece(hips,cut+"coat")
	head=piece(chest,cut+"veil",Vector3(0,.66,0))
	for side in [-1,1]:
		var leg=piece(hips,"Trouser",Vector3(side*.108,0,0))
		var tail=piece(leg,cut+"tails")
		tail.scale.x=side
		var shin=piece(leg,"Shin",Vector3.DOWN*LEG)
		var foot=piece(shin,"Boot",Vector3.DOWN*LEG)
		var shoulder=piece(chest,cut+"upper",Vector3(side*.244,.47,-.019))
		var forearm=piece(shoulder,cut+"lower",Vector3.DOWN*.321)
		var palm=piece(forearm,"grip" if side<0 else "Glove",Vector3.DOWN*.353)
		limbs.append({side=side,thigh=leg,shin=shin,boot=foot,upper=shoulder,lower=forearm,hand=palm,tail=tail})
	cane=piece(self,"bamboo")
	paper=piece(cane,"canopy",Vector3.UP*.904)
	paper.extra_cull_margin=.67
	cloth=paper.mesh.surface_get_material(0).duplicate()
	paper.material_override=cloth
	cloth.set_shader_parameter("pale",ash)
	chime=piece(self,"bell")
	scale=Vector3(.843,1.086 if ash else 1.04,.943)
	animate(0.,"waiting",0.)

# Two-link IK in coat space: the two patterns have different proportions.
# Spinning the paper on its pin must never spin the wrist.
func hold(arm):
	var wrist=cane.transform*Vector3(-.053,-.004,-.041)
	var shoulder=to_local(arm.upper.global_position)
	var axis=shoulder.direction_to(wrist)
	var d=clampf(shoulder.distance_to(wrist),.04,.673)
	var elbow_dir=axis.cross(Vector3.RIGHT).normalized()
	if elbow_dir.z>0.: elbow_dir=-elbow_dir
	var out=(d*d+.321*.321-.353*.353)/(2.*d)
	var elbow=shoulder+axis*out+elbow_dir*sqrt(maxf(0.,.321*.321-out*out))
	for joint in [arm.upper,arm.lower]:
		var down=to_local(joint.global_position).direction_to(elbow if joint==arm.upper else wrist)
		var front=Vector3.RIGHT.cross(-down).normalized()
		joint.global_basis=global_basis*Basis((-down).cross(front),-down,front)
	arm.hand.global_basis=cane.global_basis

# Pose consumes the already interpolated actor position. Gait, cloth and
# audible footfalls all use travelled distance, including around corners.
func animate(now: float,mood: String,pull: float) -> bool:
	var dt=clampf(now-last,0.,.12)
	var snap=last<0. or now<last or now-last>.38 or previous.distance_squared_to(position)>4.
	var travel=0. if snap else previous.distance_to(position)
	previous=position; last=now
	var spring=1. if snap else 1.-exp(-13.*dt)
	run=lerpf(run,1. if mood in ["closing","rush","strike"] else 0.,spring)
	moving=lerpf(moving,1. if travel>.00015 else 0.,spring)
	listening=lerpf(listening,1. if mood in ["listen","held","call","lost"] else 0.,spring)
	strain=lerpf(strain,1. if mood in ["strike","snatch"] else 0.,spring)
	slip=lerpf(slip,1. if mood in ["miss","retreat","hit"] else 0.,spring)
	var stride=lerpf(1.26,2.12,run)
	var landed=int(phase*2.)!=int((phase+travel/stride)*2.)
	phase=fposmod(phase+travel/stride,1.)
	var sway=sin(phase*TAU)*moving
	var t=now*2.04
	var veil=.46 if washed else -.08
	var bow=.071+.19*run+.126*absf(sway)*run+.49*strain-.16*slip+.057*listening
	hips.position=Vector3(.026*sway,.968-.042*absf(sway)-.074*run-.13*strain,.04*strain-.052*slip)
	chest.rotation=Vector3(bow+.019*sin(t),-.098*sway-.21*strain,.034*sway+veil*listening*.56)
	head.rotation=Vector3(-bow*.84+.026*sin(t*.7)-.21*listening,.09*sway+.13*sin(t*.61),veil*.85+.087*sin(t*.48)-(.26 if washed else .11)*listening)
	var target=.1 if washed else (1.-.09*run-.81*strain)
	if mood=="call": target=.19 if washed else .96
	if mood=="held": target=.04
	if mood in ["retreat","gone"]: target=.012
	opening=lerpf(opening,target,spring)
	cloth.set_shader_parameter("spread",opening)
	cloth.set_shader_parameter("call",pull)
	cloth.set_shader_parameter("clock",now)
	paper.rotation.y=.125*now
	if washed:
		cane.position=Vector3(-.313,.998+.16*absf(sway)+.12*listening+.19*strain,.237-.228*sway+.155*strain)
		cane.rotation=Vector3(PI-.185-.315*sway-.27*run-.97*strain-.107*listening,0.,-.15-.061*sway)
	else:
		var fold=1.-opening
		cane.position=Vector3(-.24-.118*fold,1.335-.036*absf(sway)-.047*run-.145*strain,.354-.047*sway+.058*strain)
		cane.rotation=Vector3(-.17+.13*run+.36*fold+.22*strain+.046*sin(t*.73),0.,-.247+.51*fold+.047*sway)
	for arm in limbs:
		leg_pose(arm,phase if arm.side<0 else fposmod(phase+.5,1.),hips.position.y,stride)
		arm.tail.rotation.x=.08-.63*arm.thigh.rotation.x+.21*run
		if arm.side<0:
			hold(arm)
			continue
		arm.upper.rotation=Vector3(.38*sway-.048-.19*run-.92*strain,.11,.135+.18*listening+.34*strain)
		arm.lower.rotation=Vector3(-.087-.28*run-.68*strain-1.38*listening*float(washed),0,-.091)
		arm.hand.rotation=Vector3(.017+.056*sin(t)+.28*strain,-.43,-.14)
	chime.global_position=limbs[1].hand.to_global(Vector3(.012,-.148,.017))
	chime.rotation=Vector3(.38*sway+.38*sin(now*15.)*listening,0,-.084-.14*absf(sway))
	return landed

func dissolve(amount: float):
	if amount<=0.:
		if seep:
			for part in draw_parts:
				if part!=paper: part.material_override=null
			seep=null
		paper.show()
		return
	if not seep:
		seep=ShaderMaterial.new()
		seep.shader=preload("res://shaders/rain_seep.gdshader")
		seep.set_shader_parameter("fibre",preload("res://assets/fieldwork/carriage_condensation.png"))
		seep.set_shader_parameter("pale",washed)
		for part in draw_parts:
			if part!=paper: part.material_override=seep
	seep.set_shader_parameter("grade",global_position.y)
	seep.set_shader_parameter("lift",amount)
	paper.visible=amount<(.122 if washed else .636)
