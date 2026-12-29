extends Node3D
## A folded adult face with the borrowed eye in the mouth. The cocoon sits
## outside the player's silhouette; only the sleeves reach across the collar.
const Parts=preload("res://assets/plus_one/hitcher.res")
const Hand=preload("res://scripts/campaign/extra_hand.gd")
var back
var head
var iris
var hands=[]
var lamp: OmniLight3D

func piece(k: String,parent: Node3D) -> MeshInstance3D:
	var part=MeshInstance3D.new()
	part.mesh=Parts.get_item_mesh(Parts.find_item_by_name(k))
	part.name=k.capitalize()
	part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	part.visibility_range_end=23.
	part.set_meta("optical_only",true)
	parent.add_child(part)
	return part

func build():
	back=piece("case",self)
	head=piece("mask",self)
	iris=piece("marble",head)
	iris.position=Vector3(0,-.071,.093)
	for s in [-1,1]:
		var hand=Hand.new()
		add_child(hand)
		hand.scale=Vector3(1.17*s,1.28,1.12)
		hand.flesh.set_shader_parameter("ambient",.18)
		hands.append(hand)
	lamp=OmniLight3D.new()
	lamp.light_color=Color("ffe5cc")
	lamp.omni_range=1.1
	lamp.light_energy=.36
	lamp.omni_attenuation=1.63
	head.add_child(lamp)
	lamp.position=Vector3(-.13,.19,.27)

func pose(t: float,attention: Vector3,spasm: float,shed: float):
	var breathe=sin(t*4.26)
	var jerk=smoothstep(.7,1.,sin(t*4.6))
	var dip=smoothstep(.04,.89,shed)
	var panic=sin(t*29.)*spasm
	back.position=Vector3(.038*breathe,-.057+.015*panic,.021)
	back.rotation=Vector3(dip*.4,jerk*.08,.034*breathe+.17*panic)
	head.position=Vector3(.243+.026*sin(t*2.3)-.21*dip,.168+.024*breathe+.061*jerk+.024*panic,.027-.146*jerk+.15*dip)
	var ray=attention-head.position
	var target=atan2(ray.x,ray.z)
	head.rotation=Vector3(-atan2(ray.y,Vector2(ray.x,ray.z).length())-.041*breathe,target,lerpf(2.67+.12*breathe,.28,dip)+.19*jerk+.13*panic)
	iris.rotation=Vector3(.18*breathe,.34*sin(t*3.71)+.32*jerk,0.)
	iris.scale.y=.78+.22*breathe-.57*smoothstep(.89,.97,sin(t*1.57))
	for i in 2:
		var s=-1 if i==0 else 1
		var wrist=hands[i]
		wrist.position=Vector3(.179*s,-.052+.016*breathe,-.139).lerp(Vector3(.126*s,-.21,.05),dip)
		wrist.rotation=Vector3(-1.6-.132*breathe+.15*panic,-s*.28,s*.13).lerp(Vector3(1.99,-s*.57,.26*s),dip)
		wrist.reach(t+i,.48+.17*sin(t*4.8+i)+.21*spasm,.8+.22*dip)
