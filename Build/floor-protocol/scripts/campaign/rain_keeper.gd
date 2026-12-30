extends "res://scripts/campaign/night_porter.gd"
## The coat and its linings are baked in hip space. Drive the binding
## points with the same measured gait as the footstep and the chase.
const Rig=preload("res://scripts/campaign/rain_pattern.gd")
const CUTS=preload("res://assets/fieldwork/rain_watch.res")
const RAIN=preload("res://assets/fieldwork/carriage_condensation.png")
var cane: Node3D
var paper: MeshInstance3D
var chime: MeshInstance3D
var strap: MeshInstance3D
var hair: ShaderMaterial
var stride_length=1.31
var suit: Skeleton3D
var opening=1.
var listening=0.
var strain=0.
var slip=0.
var washed=false
var cloth: ShaderMaterial
var seep: Dictionary={}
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

func joint(parent: Node3D,at=Vector3.ZERO) -> Node3D:
	var node=Node3D.new()
	parent.add_child(node)
	node.position=at
	return node

func dress(ash: bool):
	washed=ash
	name="BellKeeper" if ash else "PaperKeeper"
	var cut="Ash" if ash else "Ink"
	opening=.045 if ash else 1.
	hips=joint(self)
	chest=joint(hips)
	suit=Skeleton3D.new()
	hips.add_child(suit)
	for i in Rig.COUNT: suit.add_bone("stitch_%d"%i)
	var coat=piece(suit,cut+"coat")
	coat.skin=suit.create_skin_from_rest_transforms()
	coat.skeleton=NodePath("..")
	coat.extra_cull_margin=.7
	head=piece(chest,cut+"veil",Vector3(0,.65,.036))
	for i in head.mesh.get_surface_count():
		var mat=head.mesh.surface_get_material(i)
		if mat is ShaderMaterial and mat.shader==preload("res://shaders/rain_locks.gdshader"):
			hair=mat.duplicate()
			head.set_surface_override_material(i,hair)
			break
	for side in [-1,1]:
		var leg=piece(hips,"Trouser",Vector3(side*.108,0,0))
		var shin=piece(leg,"Shin",Vector3.DOWN*LEG)
		var foot=piece(shin,"Boot",Vector3.DOWN*LEG)
		var shoulder=joint(chest,Rig.socket(side))
		var forearm=joint(shoulder,Vector3.DOWN*Rig.UPPER)
		var palm=piece(forearm,"grip" if side<0 else "Glove",Vector3.DOWN*Rig.LOWER)
		limbs.append({side=side,thigh=leg,shin=shin,boot=foot,upper=shoulder,lower=forearm,hand=palm})
	cane=piece(self,"bamboo")
	strap=piece(self,"strap")
	paper=piece(cane,"canopy",Vector3.UP*.904)
	paper.extra_cull_margin=.79
	cloth=paper.mesh.surface_get_material(0).duplicate()
	paper.material_override=cloth
	cloth.set_shader_parameter("pale",ash)
	cloth.set_shader_parameter("fibre",RAIN)
	chime=piece(self,"bell")
	scale=Vector3(.877,1.086 if ash else 1.04,.943)
	animate(0.,"waiting",0.)

func grip_basis() -> Basis:
	return cane.basis*Basis(Vector3.RIGHT,PI) if washed else cane.basis

# Two-link IK. Turning the umbrella over must not turn the entire forearm
# upside down. Keep the elbow out of the ribs and the grip inside reach.
func hold(arm):
	var hand=grip_basis()
	var wrist=cane.position-hand*Rig.HANDLE
	var shoulder=to_local(arm.upper.global_position)
	var axis=shoulder.direction_to(wrist)
	var d=clampf(shoulder.distance_to(wrist),.046,Rig.UPPER+Rig.LOWER-.001)
	wrist=shoulder+axis*d
	cane.position=wrist+hand*Rig.HANDLE
	var elbow_dir=Vector3(-.44,-1.,-.63).slide(axis).normalized()
	var out=(d*d+Rig.UPPER*Rig.UPPER-Rig.LOWER*Rig.LOWER)/(2.*d)
	var elbow=shoulder+axis*out+elbow_dir*sqrt(maxf(0.,Rig.UPPER*Rig.UPPER-out*out))
	for part in [arm.upper,arm.lower]:
		var down=to_local(part.global_position).direction_to(elbow if part==arm.upper else wrist)
		var front=Vector3.RIGHT.cross(-down).normalized()
		part.global_basis=global_basis*Basis((-down).cross(front),-down,front)
	arm.hand.global_basis=global_basis*hand

func bind_sleeve(arm):
	var id=Rig.CANE if arm.side<0 else Rig.BELL
	var shoulder=Rig.socket(arm.side)
	var elbow=shoulder+Vector3.DOWN*Rig.UPPER
	var first=chest.transform*arm.upper.transform
	var cuff=first*arm.lower.transform
	# The short middle binding bisects the bend to retain elbow volume.
	var middle=Transform3D(first.basis.orthonormalized().slerp(cuff.basis.orthonormalized(),.5),cuff.origin)
	suit.set_bone_pose(id,first.translated_local(-shoulder))
	suit.set_bone_pose(id+1,middle.translated_local(-elbow))
	suit.set_bone_pose(id+2,cuff.translated_local(-elbow))

func drape(arm):
	var id=Rig.LEFT_KNEE if arm.side<0 else Rig.RIGHT_KNEE
	var pivot=arm.thigh.position
	var lift=arm.thigh.rotation.x
	var follow=clampf(lift*.39,-.372,.27)
	# The front folds are pushed forward by the knee but hang down
	# under their own weight. A rigid copy of the thigh flips a skirt up.
	var offset=Vector3(0,.064*smoothstep(.31,1.12,-lift),LEG*(sin(follow)-sin(lift)))
	var upper=Transform3D(Basis(Vector3.RIGHT,follow),pivot+offset)
	var lower=upper.translated_local(Vector3.DOWN*LEG)
	var hem_angle=clampf(follow*.36+.37*arm.shin.rotation.x+.106*run,-.37,.69)
	lower.basis=Basis(Vector3.RIGHT,hem_angle)
	suit.set_bone_pose(id,upper.translated_local(-pivot))
	suit.set_bone_pose(id+1,lower.translated_local(-pivot+Vector3.UP*LEG))

# In a run the foot is planted for less than a third of the cycle.
# Keep the planted part at street speed and limit lift behind the knee;
# scaling the whole contact arc by the rush speed makes the boots skate.
func tread(arm,t: float):
	var contact=lerpf(.48,.274,run)
	var swing=clampf(inverse_lerp(contact,1.,t),0.,1.)
	var reach=minf(.42,contact*stride_length*.5)
	var sweep=lerpf(reach,-reach,t/contact) if t<contact else lerpf(-reach,reach,smoothstep(0.,1.,swing))
	var at=lerpf(arm.side*.063,sweep,moving)-hips.position.z
	var lift=sin(PI*swing)*moving
	var drop=hips.position.y-ANKLE-lift*lerpf(.069,.137,run)
	var knee=acos(clampf(Vector2(at,drop).length()/(2.*LEG),0.,1.))
	var hip=-atan2(at,drop)-knee
	arm.thigh.rotation.x=hip
	arm.shin.rotation.x=knee*2.
	arm.boot.rotation.x=-hip-knee*2.+lift*.38
	arm.boot.rotation.y=.058*arm.side

# Pose consumes the already interpolated actor position. Gait, cloth and
# audible footfalls all use travelled distance, including around corners.
func animate(now: float,mood: String,pull: float) -> bool:
	var dt=clampf(now-last,0.,.12)
	var snap=last<0. or now<last or now-last>.38 or previous.distance_squared_to(position)>4.
	var travel=0. if snap else previous.distance_to(position)
	previous=position; last=now
	var spring=1. if snap else 1.-exp(-13.*dt)
	# The red figure stops in mid-step, not in a new, neutral idle pose.
	var frozen=mood=="held" and not washed and not snap
	if not frozen:
		var pace=travel/maxf(.001,dt)
		var fast=mood in ["closing","rush","strike"] or (washed and mood=="call" and pace>3.2)
		run=lerpf(run,1. if fast else 0.,spring)
		moving=lerpf(moving,1. if travel>.00015 else 0.,spring)
		stride_length=lerpf(stride_length,lerpf(1.31,clampf(2.35+.122*pace,2.58,3.87),run),spring)
	listening=lerpf(listening,1. if mood in ["listen","held","call","lost"] else 0.,spring)
	strain=lerpf(strain,1. if mood in ["strike","snatch"] else 0.,spring)
	slip=lerpf(slip,1. if mood in ["miss","retreat","hit"] else 0.,spring)
	var stride=stride_length
	var landed=int(phase*2.)!=int((phase+travel/stride)*2.)
	if not frozen: phase=fposmod(phase+travel/stride,1.)
	var sway=sin(phase*TAU)*moving
	var t=now*2.04
	var veil=.245 if washed else -.064
	var bow=.063+.165*run+.102*absf(sway)*run+.433*strain-.134*slip+.046*listening
	hips.position=Vector3(.022*sway,.966-.028*absf(sway)-.086*run-.091*strain,.04*strain-.052*slip)
	chest.rotation=Vector3(bow+.015*sin(t),-.115*sway-.21*strain,.031*sway+veil*listening*.49)
	head.rotation=Vector3(-bow*.91+.051+.022*sin(t*.7)-.091*listening,.1*sway+.086*sin(t*.61),veil+.073*sin(t*.48)-(.31 if washed else .088)*listening)
	var target=.043 if washed else (1.-.029*run-.79*strain)
	if mood=="call": target=.127 if washed else .96
	if mood=="held": target=.042
	if mood in ["retreat","gone"]: target=.012
	opening=lerpf(opening,target,1. if snap else 1.-exp(-6.4*dt))
	cloth.set_shader_parameter("spread",opening)
	cloth.set_shader_parameter("call",pull)
	cloth.set_shader_parameter("clock",now)
	var wind=Vector3(-.067*head.rotation.z+.023*sway+.007*sin(t*1.81),.024*run,-.071*run-.034*strain)
	hair.set_shader_parameter("drift",wind)
	if seep.has(hair): seep[hair].set_shader_parameter("drift",wind)
	paper.rotation.y=.34+.076*sin(t*.67)+.23*(1.-opening)
	if washed:
		cane.position=Vector3(-.437-.116*strain,1.066+.083*absf(sway)+.116*listening+.093*strain,.292-.117*sway+.167*strain)
		cane.rotation=Vector3(PI-.187-.135*sway-.265*run-.441*strain-.107*listening,0.,.091-.051*sway)
	else:
		var fold=1.-opening
		cane.position=Vector3(-.298-.213*fold,1.291-.024*absf(sway)-.047*run-.117*strain,.337-.041*sway+.07*strain)
		cane.rotation=Vector3(-.177+.149*run+.276*fold+.176*strain+.042*sin(t*.73),0.,-.226+.391*fold+.037*sway)
	suit.set_bone_pose(Rig.BACK,chest.transform)
	suit.set_bone_pose(Rig.TRAIN,Transform3D(Basis(Vector3.RIGHT,.026+.162*run+.067*sin(phase*TAU)*moving),Vector3.ZERO))
	var cord=Basis(Vector3.RIGHT,-.26-.42*absf(sway)-.22*run)*Basis(Vector3.BACK,.132*sway)
	suit.set_bone_pose(Rig.CORD,chest.transform*Transform3D(cord,Rig.KNOT).translated_local(-Rig.KNOT))
	for arm in limbs:
		tread(arm,phase if arm.side<0 else fposmod(phase+.5,1.))
		drape(arm)
		if arm.side<0:
			hold(arm)
		else:
			arm.upper.rotation=Vector3(.353*sway-.082-.21*run-.91*strain,.11,.183+.147*listening+.32*strain)
			arm.lower.rotation=Vector3(-.214-.275*run-.71*strain-1.28*listening*float(washed),0,-.122)
			arm.hand.rotation=Vector3(.09+.056*sin(t)+.23*strain,-.21,-.14)
		bind_sleeve(arm)
	strap.position=cane.transform*(Vector3.DOWN*.184)
	strap.rotation=Vector3(.16*sway-.116*run,.137*sin(t),-.46-.12*run if washed else -.12+.16*sway)
	chime.global_position=limbs[1].hand.to_global(Rig.LOOP+Vector3(.021,-.067,-.007))
	chime.rotation=Vector3(.27*sway+.39*sin(now*14.)*listening,0,-.062-.096*absf(sway))
	return landed and not frozen

# The coat is shared by every street sighting. Only this actor's copies
# should bleed away. Leave the folding paper on its own animated shader.
func rain_material(source: Material) -> ShaderMaterial:
	if seep.has(source): return seep[source]
	var m=ShaderMaterial.new()
	m.shader=preload("res://shaders/rain_seep.gdshader")
	m.set_shader_parameter("fibre",RAIN)
	m.set_shader_parameter("pale",washed)
	if source==hair:
		m.set_shader_parameter("locks",true)
		m.set_shader_parameter("drift",hair.get_shader_parameter("drift"))
	elif source is ShaderMaterial:
		m.set_shader_parameter("atlas",source.get_shader_parameter("atlas"))
	seep[source]=m
	return m

func dissolve(amount: float):
	var wash=Vector4(global_position.x,global_position.y,global_position.z,amount)
	cloth.set_shader_parameter("runoff",wash)
	var dissolving=amount>0.
	var was_dissolving=not seep.is_empty()
	if dissolving!=was_dissolving:
		for part in draw_parts:
			if part==paper: continue
			for i in part.mesh.get_surface_count():
				var mat=part.mesh.surface_get_material(i)
				var locks=part==head and mat is ShaderMaterial and mat.shader==hair.shader
				var original=hair if locks else null
				var next=rain_material(hair if locks else mat) if dissolving else original
				part.set_surface_override_material(i,next)
		if not dissolving: seep.clear()
	for m in seep.values(): m.set_shader_parameter("runoff",wash)
