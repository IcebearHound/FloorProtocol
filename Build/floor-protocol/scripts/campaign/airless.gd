extends Node3D
## The teeth and inner cheek share a continuous corrective pose. No
## skeleton wake-up, navigation agent or gameplay collider on a reveal.
const PARTS=preload("res://assets/inhale/tenant.res")
const Cast=preload("res://scripts/campaign/visitor_cast.gd")
const Hand=preload("res://scripts/campaign/extra_hand.gd")
const SUIT={"cranium":"Gasp","shroud":"Shroud","sleeve":"Sleeve","wrist":"Forearm"}
var torso: MeshInstance3D
var head: MeshInstance3D
var slip: MeshInstance3D
var arms=[]
var tilt=0.
var phase=0.

static func grip(parent: Node3D,at:=Vector3.ZERO,cut:=-.042) -> Hand:
	var hand=Hand.new()
	hand.hang(cut)
	hand.reach(0.,.37,.86)
	hand.position=at
	hand.visibility_range_end=35.
	parent.add_child(hand)
	return hand

static func part(parent: Node3D,key: String,at:=Vector3.ZERO,library: MeshLibrary=PARTS) -> MeshInstance3D:
	if library==PARTS:
		if key=="claw": return grip(parent,at)
		if SUIT.has(key):
			var shape=Cast.part(parent,SUIT[key],at)
			shape.visibility_range_end=35.
			return shape
	var piece=MeshInstance3D.new()
	piece.mesh=library.get_item_mesh(library.find_item_by_name(key))
	piece.position=at
	piece.name=key.capitalize()
	piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	piece.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	piece.visibility_range_end=35.
	piece.set_meta("optical_only",true)
	parent.add_child(piece)
	return piece

func build(variant: int,face_only:=false):
	tilt=[-.14,.32,-.43,.07][variant%4]
	phase=variant*1.71
	torso=part(self,"shroud")
	head=part(torso,"cranium")
	slip=part(head,"token")
	slip.visible=variant%2==1
	for side in [-1,1]:
		if face_only: continue
		var upper=part(torso,"sleeve",Vector3(side*.223,.532,.023))
		var lower=part(upper,"wrist",Vector3.DOWN*.41)
		var palm=grip(lower,Vector3.DOWN*.425)
		palm.scale.x=-side
		arms.append({"upper":upper,"lower":lower,"hand":palm,"side":side})
	pose(0.,0.,0.,0.)

func pose(t: float,reach: float,gape: float,stride: float):
	var lurch=sin(stride*TAU+phase)
	var air=sin(t*2.52+phase)
	var jerk=smoothstep(.76,.97,sin(t*4.9+phase))
	torso.position=Vector3(.033*lurch,1.118+.031*air+.029*absf(lurch)-.092*reach,.07*reach)
	torso.rotation=Vector3(.05+.19*reach+.019*air,.16*lurch*(1.-reach),-.048*lurch)
	head.position=Vector3(.03*sin(phase+t*1.2),.826+.013*air-.034*jerk,.079+.076*reach)
	head.rotation=Vector3(-torso.rotation.x-.052*air+.07*jerk,-torso.rotation.y+.027*air,tilt+.08*lurch-.18*jerk)
	slip.position=Vector3(.017,-.021,.145)
	slip.rotation=Vector3(-.21*reach,.06*air,.11+.05*air)
	slip.rotation.z+=gape*1.87
	slip.position.x+=gape*.104
	slip.position.y+=gape*.123
	var draw=clampf(.149+.044*air+.077*jerk+gape*.81,0.,1.)
	Cast.pose(head,draw,0.,.031,.32+.42*gape)
	for arm in arms:
		var side=arm.side
		var lift=clampf(reach*(1.12+side*.22*lurch),0.,1.)
		arm.upper.rotation=Vector3(-.09+.28*lurch*side-lift*1.38,.13*side,side*(.16+.33*lift))
		arm.lower.rotation=Vector3(-.35-.15*air-.13*side*lurch-lift*.12,.37*lift*side,-.22*side)
		arm.hand.rotation=Vector3(.18+.43*lift+.08*air,side*(.47+.31*lift),-.24*side)
		arm.hand.reach(t+side,.27+.12*air+.32*lift,1.-.49*lift)
