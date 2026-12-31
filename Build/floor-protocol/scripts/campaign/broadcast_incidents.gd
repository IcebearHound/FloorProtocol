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
const Look=preload("res://scripts/campaign/phone_face_pose.gd")
var cast={}
var looks={}
var cartons=[]
var stains

func _ready():
	var fill=OmniLight3D.new()
	fill.light_cull_mask=LAYER
	fill.light_color=Color("d0d9f5")
	fill.light_energy=.64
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

# Keep the soles planted and the arms in the original captured idle.
# The head modifier is applied after the animation; no accumulated turns.
func actor(slot: int,at: Vector3,yaw: float,t: float,look:=Vector2.ZERO,stride:=0.):
	if not cast.has(slot):
		var person=Staff.new()
		add_child(person)
		person.remove_from_group("dialogue_actors")
		person.set_process(false)
		person.mount_model(false,3,Wardrobe.RESIDENTS[SKIN[slot]])
		person.animation=Staff.Motion.build(person,false,true).player
		person.animation.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		person.install_detail()
		if slot in [CARRIER,COPY]: Wardrobe.dress(person,Wardrobe.VEST)
		if slot==MEDIC: Wardrobe.dress(person,Wardrobe.FOB)
		var head=Look.new()
		person.skeleton.add_child(head)
		head.setup(person)
		looks[slot]=head
		isolate(person)
		cast[slot]=person
	var rig=cast[slot]
	rig.show()
	rig.transform=Transform3D(Basis(Vector3.UP,yaw),at)
	looks[slot].turn=look
	var animation=rig.animation
	var clip="motion/walk" if stride>0. else "motion/idle"
	if animation.current_animation!=clip: animation.play(clip,0.)
	var take=animation.get_animation(clip)
	var phase=t*.42+slot*1.73
	if stride>0.:
		var step=Staff.Motion.Style.stride("walk")*float(take.get_meta("leg_scale",1.))
		phase=stride*take.length/step
	animation.seek(fposmod(phase,take.length),true)

func absent(slot: int):
	if cast.has(slot): cast[slot].hide()

# A second courier stops behind the first. The two parcels stay where
# they were set down even when the queue disappears.
func queue_at_post(t: float):
	if cartons.is_empty():
		for i in 2:
			var box=Carton.aunt(.43)
			add_child(box); isolate(box); cartons.append(box)
	for i in 2:
		var side=2*i-1
		var slot=CARRIER if i==0 else COPY
		cartons[i].visible=i==0 or t>=62.
		cartons[i].position=Vector3(side*.43,.13,.34 if t<114. else .86)
		cartons[i].rotation.y=-side*.18
		if t>=94. and t<154.:
			absent(slot)
			continue
		var distance=clampf((t-3.2)*.92,0.,3.3) if i else 3.3
		var at=Vector3(side*.48,0.,-.39-(3.3-distance)-.46*i)
		if t>=154.: at=Vector3(side*.44,0.,-.17 if t<179. else .38)
		var turn=smoothstep(61.9+i*.74,63.+i*.74,t)-smoothstep(66.,67.,t)
		var look=Vector2(-side*.48*turn,-.16*smoothstep(154.1,155.5,t))
		actor(slot,at,-side*.11,t,look,distance if distance>0. and distance<3.3 else 0.)

# One woman turns toward a noise. After the signal breaks the same
# woman is still there behind her, repeating the turn a beat late.
func wash(t: float):
	var first=Vector3(.28,0,.04)
	var second=Vector3(-1.04,0,.16)
	var glance=smoothstep(23.7,24.9,t)-smoothstep(27.5,29.,t)
	if t>=143.: absent(WOMAN)
	else: actor(WOMAN,first,1.39,t,Vector2(-.56*glance,-.07*glance))
	if t<48.:
		absent(REFLECTION)
		return
	if t>=107.: second=Vector3(-.19,0,1.01)
	if t>=186.: second=Vector3(.89,0,1.06)
	var echo=smoothstep(48.6,49.8,t)-smoothstep(53.,54.,t)
	var lens=smoothstep(107.2,108.7,t)
	actor(REFLECTION,second,1.4,t-1.2,Vector2(-.56*echo-.3*lens,-.24*lens))

# Different depths and eyelines: a nurse stops to listen, then looks
# behind her. The patient vanishes before the spot is checked. In the
# next pass he is back, facing the lens where she used to stand.
func ward(t: float):
	var desk=Vector3(-.56,0,.28)
	var hall=Vector3(.45,0,-.73)
	if t<122.:
		var check=smoothstep(40.,41.3,t)-smoothstep(44.,45.2,t)
		var listen=smoothstep(76.45,77.3,t)
		actor(MEDIC,desk,.97,t,Vector2(-.46*check+.58*listen,.11-.21*check))
	else: absent(MEDIC)
	if t<76.3:
		var notice=smoothstep(40.95,42.,t)
		actor(PATIENT,hall,-.36,t,Vector2(.56*notice,-.13*notice))
	elif t>=122.:
		var lift=smoothstep(122.25,123.6,t)
		var distance=clampf((t-164.)*.64,0.,.91)
		var step=Vector3(sin(.65),0,cos(.65))*distance
		actor(PATIENT,desk+step,.65,t,Vector2(0.,.19-.44*lift),distance if distance<.91 else 0.)
	else: absent(PATIENT)

# The impact is heard across a cut, not acted out in close-up. Only a
# dark mark remains until the missing resident walks past it again.
func alley(t: float):
	if t<15.3:
		var distance=clampf((t-12.1)*1.06,0.,3.4)
		actor(PATIENT,Vector3(.22,0,.9),-.54,t,Vector2(-.41*smoothstep(14.,14.8,t),0.))
		actor(CARRIER,Vector3(-.24,0,-3.1+distance),0.,t,Vector2.ZERO,distance)
	else:
		if t>=85. and t<134.:
			var walk=clampf((t-84.6)*.93,0.,3.4)
			actor(PATIENT,Vector3(.23,0,-1.58+walk),0.,t,Vector2(-.52*smoothstep(86.,87.6,t),-.12),walk if walk<3.4 else 0.)
		else: absent(PATIENT)
		if t>=85. and t<134.: absent(CARRIER)
		else:
			var at=Vector3(-.63,0,-.46)
			if t>=134.: at=Vector3(.56,0,.36)
			if t>=174.: at=Vector3(-.73,0,2.18)
			actor(CARRIER,at,-.4,t,Vector2(.38-.42*smoothstep(16.,17.6,t),.25-.42*smoothstep(17.,18.6,t)))
	if t<15.3:
		if stains: stains.hide()
		return
	if not stains:
		stains=preload("res://scripts/campaign/broadcast_spill.gd").new()
		add_child(stains)
		isolate(stains)
	stains.show()
	stains.present(t-15.3)
