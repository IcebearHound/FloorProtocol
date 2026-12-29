extends "res://scripts/campaign/breath_lens.gd"
## A contact, not an execution. Anchor the borrowed suit by its moving face
## every frame so a low bite, a rotated hood and a tall resident all land.
const Tenant=preload("res://scripts/campaign/airless.gd")
const Porter=preload("res://scripts/campaign/night_porter.gd")
const Unseal=preload("res://scripts/campaign/unsealed.gd")
const Foley=preload("res://scripts/campaign/strike_foley.gd")
const Keeper=preload("res://scripts/campaign/rain_keeper.gd")
const Staff=preload("res://scripts/staff_avatar.gd")
const Glass=preload("res://scripts/watch_glass.gd")
const REACH=.205
const DURATION=.94
const INK="umbrella"
const ASH="bell_keeper"
var carrier: Node3D
var actor
var detail: Unseal
var rig: Skeleton3D
var bone=-1
var viewer: MeshInstance3D
var profile=""
var hands=[]
var company=[]
var fill: OmniLight3D
var edge: OmniLight3D
var red: OmniLight3D
var last=-1.
var length=DURATION
var focus=Vector3.ZERO

static func contact_style(style: String,skin: String) -> String:
	if style=="borrower" and skin==Glass.KEY: return "gaze"
	return style

static func duration(style: String) -> float:
	match style:
		"wrist": return .61
		"hatch": return .68
		"brute","platform","camp","gaze": return 1.08
		"mist","drain": return .84
	return DURATION

func fit(style: String,skin: String=""):
	profile=style
	length=duration(style)
	open("ImpactPortrait",43)
	if style in [INK,ASH,"mist","drain"]:
		lens.set_shader_parameter("wet",-1. if style=="mist" else 1.)
	carrier=Node3D.new()
	set_root.add_child(carrier)
	if style in [INK,ASH]:
		actor=Keeper.new()
		carrier.add_child(actor)
		actor.dress(style==ASH)
		# The canopy is behind the head and can otherwise clip the near lens.
		actor.cane.visible=false
		actor.strap.visible=false
	elif Porter.Uniform.DYES.has(style):
		actor=Porter.new()
		carrier.add_child(actor)
		actor.fit({"kind":style,"key":skin,"home":1,"pos":Vector3.ZERO,"yaw":0.})
		detail=Unseal.new()
		detail.mount(actor)
	elif style=="gaze" or not skin.is_empty():
		actor=Staff.new()
		actor.set_meta("visitor_tell",true)
		carrier.add_child(actor)
		if style=="gaze":
			actor.build(true,3,Glass.KEY)
			actor.weapon.hide()
			viewer=actor.model.find_child("ReverseGlass",true,false)
		else:
			actor.build(false,3,skin)
		actor.set_process(false)
		actor.animation.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		actor.animation.play("motion/attack",0.)
		rig=actor.skeleton
		if rig:
			for i in rig.get_bone_count():
				if Staff.Motion.tag(rig.get_bone_name(i))=="head":
					bone=i
					break
	else:
		actor=Tenant.new()
		carrier.add_child(actor)
		actor.build(1 if style=="procession" else 2 if style=="hatch" else 0,true)
	for side in [-1.,1.]:
		var grip=Tenant.grip(set_root,Vector3.ZERO,-.28)
		grip.scale=Vector3(-side,1,1)
		if style=="receipt": preload("res://scripts/campaign/paper_tendon.gd").impress(grip,true)
		hands.append(grip)
		if style=="procession":
			var mourner=Tenant.new()
			set_root.add_child(mourner)
			mourner.build(2 if side<0 else 0,true)
			company.append(mourner)
	fill=lamp(Vector3(-.24,.21,.025),Color("b1d9cd"),.4,1.7)
	edge=lamp(Vector3(.29,.18,-.61),Color("6fa6ba"),.65,1.4)
	red=lamp(Vector3(.03,-.32,-.13),Color("d8452c"),.27,1.24)
	if style in [INK,"alley","camp"]: edge.light_color=Color("e65531")
	if style in [ASH,"hatch","mist"]: fill.light_color=Color("89c6e6")
	if style in ["watcher","gaze"]: edge.light_color=Color("ffc75d")
	if style=="stalker": fill.light_color=Color("a998c9")
	if style=="wrist": edge.light_color=Color("ffbe6b")
	sample(0.,true)

func head_at(t: float,rush: float,grasp: float) -> Vector3:
	if actor is Tenant:
		actor.pose(t*1.25,grasp,rush*(.42+.58*grasp),t*.87)
		return actor.head.global_position+Vector3.DOWN*.034
	if actor is Keeper:
		actor.animate(t,"strike",grasp)
		return actor.head.global_position+Vector3.UP*.072
	if actor is Porter:
		actor.pose({"mode":"attack","target":1,"until":t+.42-lerpf(.03,.25,rush),"home":1},t,.62)
		detail.animate(t,rush,grasp)
		return actor.head.global_position+Vector3.UP*.083
	actor.animation.seek(actor.animation.current_animation_length*clampf(.18+t*.81,0.,1.),true)
	if viewer:
		# BoneAttachment3D updates at frame end. Use the current bone
		# pose in actor metres rather than last frame's global position.
		var head=rig.global_transform*rig.get_bone_global_pose(bone)
		var open_eye=smoothstep(.22,.414,t)*(1.-smoothstep(.55,.704,t))
		viewer.set_instance_shader_parameter("intrusion",open_eye)
		return head.origin+head.basis.orthonormalized()*Glass.SOCKET
	if is_instance_valid(actor.detailed_face):
		actor.detailed_face.set_instance_shader_parameter("thirst",grasp)
		actor.detailed_face.set_instance_shader_parameter("expression",.62*rush-1.62*grasp)
		actor.detailed_face.set_instance_shader_parameter("blink",-.28*grasp)
		if profile=="receipt": actor.detailed_face.set_instance_shader_parameter("impression",grasp)
	if bone>=0:
		return rig.global_transform*rig.get_bone_global_pose(bone).origin+Vector3.UP*.019
	return Vector3(0,1.65,.02)

func sample(age: float,motion: bool):
	var t=clampf(age/length,0.,1.)
	var rush=smoothstep(.005,REACH,t)*(1.-smoothstep(.68,1.,t))
	var second=smoothstep(.3,.42,t)*(1.-smoothstep(.46,.68,t))
	var grasp=smoothstep(.078,.286,t)*(1.-smoothstep(.59,.88,t))
	var jolt=sin(t*89.)*exp(-absf(t-.222)*18.)+.33*second
	var side=-1. if profile in ["listener",INK,"alley","procession","borrower"] else 1.
	var low=profile in ["hatch","drain","wrist"]
	var roll=side*(.14*(1.-rush)-.087*grasp+.055*jolt)
	var start=Vector3(.32*side,-.52 if low else .12,-1.58)
	var twist=0.
	var slide=0.
	var shove=0.
	match profile:
		"wrist":
			start=Vector3(-.54,-.33,-.93)
			twist=.29*grasp
			slide=-.035*grasp
		"stalker":
			# It peers down from above. The head comes off the ceiling;
			# the player's horizon never turns upside down.
			start=Vector3(-.26,.93,-1.33)
			twist=PI-.37*grasp
		"gaze":
			start=Vector3(.84,.37,-1.24)
			twist=-.68*(1.-rush)+.25*grasp-.43*second
			slide=.037*(grasp-1.5*second)
		"mist","alley":
			start=Vector3(-.07,1.08,-1.63)
			twist=-.65*(1.-rush)+.27*second
		"listener","borrower":
			start=Vector3(side*1.42,.04,-.65)
			twist=.36*grasp*side
			slide=side*.069*(grasp-1.67*second)
		"brute","camp":
			start=Vector3(.05,-.14,-2.08)
			shove=.068*sin(PI*smoothstep(.21,.6,t))-.091*second
			if profile=="brute": shove+=.018*grasp+.045*second
		"receipt":
			start=Vector3(.03,-.67,-1.28)
			twist=.71*grasp-.56*second
		"drain","hatch": twist=-.49*grasp
		"umbrella","watcher":
			twist=.42*grasp-.54*second
			if profile=="watcher":
				slide=.031*second
				shove=.018*grasp+.012*second
		"platform": slide=-.072*grasp+.15*second
	var close=.38
	if viewer: close=.54-.134*second
	elif actor is Keeper: close=.46
	elif actor is Porter: close=.568 if profile=="watcher" else .665 if profile=="brute" else .654 if profile=="stalker" else .604
	elif actor is Tenant: close=.387
	var distance=close+.025*sin(t*16.)-.029*second
	var aim=Vector3(.016*side*sin(t*13.)+slide,-.009+.011*jolt+shove,-distance)
	# Sample in the origin frame. Never feed the previous camera move back
	# into the head joint and compound a translation each rendered frame.
	carrier.transform=Transform3D.IDENTITY
	focus=head_at(t,rush,grasp)
	carrier.rotation=Vector3(.055*second,side*(.38*(1.-rush)-.059*second),twist+(roll if motion else 0.))
	carrier.position=start.lerp(aim,rush)-carrier.basis*focus
	eye.fov=lerpf(61.,51.,rush)-4.*second if motion else 54.
	eye.rotation=Vector3(.031*jolt,-.014*jolt,roll*.27) if motion else Vector3.ZERO
	for i in 2:
		var q=i*2.-1.
		var curl=grasp if i==0 else smoothstep(.16,.36,t)*(1.-smoothstep(.55,.89,t))
		var hand=hands[i]
		hand.reach(age+q,.16+.39*curl+.21*second,1.04-.39*curl,.46 if profile=="wrist" else 0.)
		hand.position=Vector3(q*lerpf(.73,.194,curl),lerpf(-.51,-.15+.027*q,curl),lerpf(-.72,-.27,curl))
		hand.rotation=Vector3(-.33+.18*curl,.24*q,(PI+.75*q)-q*curl*.33)
		# Let them get hold of different parts of the viewer. A claw
		# clamped on a chin never covers both eyes during the lunge.
		match profile:
			"wrist":
				if i==1: hand.hide()
				else:
					hand.position.x+=.089*curl
					hand.position.y-=.069*curl
			"mist","stalker":
				hand.position.y=-hand.position.y
				hand.rotation.z-=PI
				if profile=="mist":
					hand.position.y-=.044*second
					hand.rotation.z-=.37*q*curl
			"gaze":
				# One hand peels the upper lid back; the other pulls
				# against it as the smaller pupil looks through.
				hand.position.x+=q*(.061-.043*second)*curl
				hand.position.y=q*(hand.position.y-.078*second)
				if i==0: hand.rotation.z-=PI
				hand.rotation.z-=.48*q*curl
			"watcher","platform":
				hand.position.x+=q*(.072-.047*second)*curl
				hand.position.y+=.117*curl
				hand.rotation.z+=q*(.98-.27*second)*curl
			"alley","camp","borrower":
				if i==1:
					hand.position.y=-hand.position.y
					hand.rotation.z-=PI
				hand.position.x+=q*(.066-.094*second)
			"umbrella","drain":
				hand.position.y-=.057*curl
				hand.position.x-=q*.044*curl
				hand.rotation.z-=.43*curl*q
			"bell_keeper":
				if i==0:
					hand.position.y+=.123*curl
					hand.rotation.z-=.81*curl
				else: hand.position.y-=.26*second
			"hatch","brute":
				hand.position.x-=q*.055*second
				hand.position.y+=(-.076+.083*second)*curl
				hand.rotation.z-=.36*curl*q
		if profile=="receipt":
			hand.material_override.set_shader_parameter("printing",t*12.)
			hand.position.y+=.21*curl if i==1 else -.012
			hand.rotation.z+=.58*q
		if i<company.size():
			var extra=company[i]
			var follow=smoothstep(.12+.09*i,.39+.1*i,t)*(1.-smoothstep(.61,.92,t))
			extra.transform=Transform3D.IDENTITY
			extra.pose(t+i*.48,follow,follow*(1.-second),t*.43)
			var head=extra.head.global_position
			extra.rotation=Vector3(.04,-q*.44,-q*(.24+.47*follow))
			extra.position=Vector3(q*lerpf(.83,.258,follow),.06-.038*q,-.925+.47*follow)-extra.basis*head
	fill.light_energy=.23+.16*rush-.124*second
	edge.light_energy=.77+.25*grasp
	red.light_energy=.03+.175*grasp+.09*second
	grade(t,grasp if motion else 0.,0. if profile=="wrist" else grasp,smoothstep(0.,.082,t)*(1.-smoothstep(.76,1.,t)))

func advance(game,age: float):
	sample(age,game.head_bob)
	var t=age/length
	Foley.advance(game.sound,profile,last,t)
	last=t
