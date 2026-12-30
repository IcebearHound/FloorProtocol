extends Node3D
## The same callers appear in places they could not have reached. Only the
## selected public feed sees these rigs. No NPC, pickup or combat bodies.
const Staff=preload("res://scripts/staff_avatar.gd")
const Wardrobe=preload("res://scripts/campaign/visiting_clothes.gd")
const Carton=preload("res://scripts/campaign/post_carton.gd")
const Layers=preload("res://scripts/render_layers.gd")
const LAYER=1<<15
enum {CARRIER,COPY,WOMAN,REFLECTION,MEDIC,PATIENT}
const SKIN=[2,2,0,0,1,3]
var cast={}
var cartons=[]
var stains

func _ready():
	var fill=OmniLight3D.new()
	fill.light_cull_mask=LAYER
	fill.light_color=Color("c1e5df")
	fill.light_energy=1.2
	fill.omni_range=6.
	fill.position=Vector3(.8,2.4,2.1)
	add_child(fill)

func clear_shot():
	for rig in cast.values(): rig.hide()
	for carton in cartons: carton.hide()
	if stains: stains.hide()

func isolate(root: Node):
	if root is GeometryInstance3D:
		Layers.set_mask(root,LAYER)
		root.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	for child in root.get_children(): isolate(child)

func play(slot: int,at: Vector3,yaw: float,clip: String,time: float,tilt:=0.,roll:=0.) -> Transform3D:
	if not cast.has(slot):
		var person=Staff.new()
		person.set_meta("visitor_tell",true)
		add_child(person)
		person.remove_from_group("dialogue_actors")
		person.build(false,3,Wardrobe.RESIDENTS[SKIN[slot]])
		person.set_process(false)
		person.animation.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		Wardrobe.imitation(person)
		isolate(person)
		cast[slot]=person
	var rig=cast[slot]
	rig.show()
	rig.transform=Transform3D(Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,tilt)*Basis(Vector3.BACK,roll),at)
	var animation=rig.animation
	var track="motion/"+clip
	if animation.current_animation!=track: animation.play(track,0.)
	var length=animation.get_animation(track).length
	animation.seek(fposmod(time,length) if clip in Staff.Motion.LOOPS else clampf(time,0.,length-.001),true)
	return rig.transform

# Both slips read 101. As the announcer asks listeners to verify companions,
# the men change places. After they disappear the parcels keep queuing.
func queue_at_post(t: float):
	if cartons.is_empty():
		for i in 2:
			var box=Carton.aunt(.43)
			add_child(box); isolate(box); cartons.append(box)
	for i in 2:
		var side=2*i-1
		var slot=CARRIER if i==0 else COPY
		var walk=smoothstep(3.6,7.5,t) if i else 1.
		var gone=t>=94. and t<154.
		var leave=smoothstep(88.,94.,t)
		var step=1.-smoothstep(154.,157.,t)
		var at=Vector3(side*.53,0,-.52-4.*(1.-walk))
		var yaw=0.
		if t>=62. and t<94.:
			at.x*=-1.
			yaw=side*PI*.5*(1.-smoothstep(66.,66.55,t))
			at.z+=leave*1.5
		elif t>=154.:
			at.z+=1.1*step
			yaw=PI*(1.-smoothstep(158.,158.4,t)) if t<179. else 0.
			if t>=179.: at=Vector3(side*.32,0,1.55)
		cartons[i].show()
		if gone:
			if cast.has(slot): cast[slot].hide()
			var crawl=smoothstep(113.+i,117.+i,t)
			cartons[i].position=Vector3(side*.53,.13,.58+1.1*crawl)
			cartons[i].rotation.y=-side*.18*crawl
		else:
			var moving=walk<1. or (t>88. and t<94.) or (t>=154. and step>0.)
			var frame=play(slot,at,yaw,"carry" if moving else "carry_idle",t)
			cartons[i].transform=frame.translated_local(Vector3(0,1.08+.012*sin(t*3.),.38))

# At machine 04 the second face comes down from above the first one.
# Each loss of sync leaves less distance between the duplicate and the lens.
func wash(t: float):
	var turn=smoothstep(24.7,25.25,t)
	var sway=.07*sin(t*1.7)
	var down=smoothstep(21.,26.,t)
	var foot=Vector3(.28,0,.04)
	var hanging=Vector3(-.81+sway,4.99-1.83*down,.13)
	if t>=48.:
		foot=Vector3(-1.42,0,.2)
		hanging=Vector3(.51+sway,3.24,.55)
	if t>=107.:
		hanging=Vector3(1.23,3.37+sway,1.02)
	if t>=143.:
		foot=Vector3(-.35,3.15-sway,0)
		hanging=Vector3(.6,3.24+sway,.26)
	if t>=186.:
		foot=Vector3(.25,0,.04)
		hanging=Vector3(1.89,3.76,1.62)
	var inverted=t>=143. and t<186.
	play(WOMAN,foot,lerpf(PI,.85,turn),"crouch_idle" if t>=48. and t<107. else "idle",t,0.,PI if inverted else 0.)
	play(REFLECTION,hanging,.85,"offer" if t>=107. else "idle",t,0.,PI+sway)

# The patient stands up without bending a knee. The medic falls, then
# rises the same way when the broadcaster starts giving first-aid advice.
func ward(t: float):
	var rise=smoothstep(39.8,40.6,t)
	var fallen=smoothstep(76.3,77.12,t)-smoothstep(121.8,122.42,t)
	var approach=smoothstep(164.,167.,t)
	var turn=smoothstep(123.,124.2,t)
	var patient=Vector3(.05+.41*rise,.21*(1.-rise),-.12+1.48*approach)
	var medic=Vector3(-.45+.65*approach,.21*fallen,.12+1.25*approach)
	var clip="attack" if t>=76. and t<76.65 else "walk" if approach>0. and approach<1. else "injured_guard"
	play(PATIENT,patient,lerpf(-PI*.5,.31,turn)+.49*(1.-rise),clip,t-76.,-PI*.5*(1.-rise))
	var tending="crouch_idle" if t<40. else "bandage_helper" if t<76.3 else "idle"
	play(MEDIC,medic,lerpf(PI*.5,.31,turn)-.78*fallen,tending,t,-PI*.5*fallen,.14*turn)
	spill(Vector3(-.37,1.33,.12),Vector3(-1.15,0,-.5),t-76.3,0.,t-76.3)

# A rush, two impacts and a long drag back down the service lane. The
# return pass runs backwards over the stain. The second rush changes sides.
func alley(t: float):
	var second=t>=134.
	var age=t-(135.3 if second else 15.3)
	var side=-1. if second else 1.
	var rush=smoothstep(-2.1,-.33,age)
	var fallen=smoothstep(0.,.81,age)
	var drag=3.65*smoothstep(13.7,19.4,age)
	var strike=age+.3 if age<2. else age-2.8
	var clip="attack" if strike>=0. and strike<.65 else "run" if rush>0. and rush<1. else "crouch_idle" if fallen>0. else "idle"
	var assailant=Vector3(-.12*side,0,-.51-4.*(1.-rush)-drag)
	var victim=Vector3(.26*side,.22*fallen,.22-drag)
	if t>=85. and t<134.:
		var retreat=smoothstep(85.,87.6,t)
		victim=Vector3(.2,0,2.-retreat*4.2)
		play(PATIENT,victim,-.2,"run" if retreat<1. else "injured_guard",-t)
		play(CARRIER,Vector3(-.7,0,.35),-.21,"offer",t)
	elif t>=174.:
		play(CARRIER,Vector3(-1.16,0,3.04),-.37,"windup",.56,.1,.23)
		play(PATIENT,victim,PI,"idle",t,-PI*.5)
	else:
		play(CARRIER,assailant,.44*side,clip,strike if clip=="attack" else t)
		play(PATIENT,victim,PI,"injured_guard" if age<0. else "idle",t,-PI*.5*fallen)
	var spray=Vector3(.16*side,1.36,.07)
	var since=age
	if age>=3.1:
		since-=3.1
		spray.y=.39
	spill(spray,Vector3(.27*side,0,1.03),age,drag,since)

func spill(wound: Vector3,ground: Vector3,age: float,drag: float,spray: float):
	if age<0.:
		if stains: stains.hide()
		return
	if not stains:
		stains=preload("res://scripts/campaign/broadcast_spill.gd").new()
		add_child(stains)
		isolate(stains)
	stains.show()
	stains.present(wound,ground,age,drag,spray)
