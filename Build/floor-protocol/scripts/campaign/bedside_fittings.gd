extends "res://scripts/campaign/field_hardware.gd"
## The teal spill is a locator, never a substitute for the original lamp
## or another player's beam. Everything moves with the actual room.
const RED=Color("bd462c")
const SNAP=preload("res://assets/five-day/authored/forecourt-contact.wav")
const RUSTLE=preload("res://assets/five-day/authored/linen-fold.wav")
const KNOCK=preload("res://assets/five-day/authored/laundry-knuckle.wav")
var table: OmniLight3D
var stock: OmniLight3D
var red: OmniLight3D
var rim: StandardMaterial3D
var marker: StandardMaterial3D
var clip_lamp: StandardMaterial3D
var clip: Node3D
var pin: Node3D
var canvas: Node3D
var packing: Node3D
var lid: Node3D
var lever: Node3D
var contact: AudioStreamPlayer3D
var knock: AudioStreamPlayer3D
var last=""
var alarm_at=-100.
var afterbeat=false
var rack: Node3D
var line_lamp: OmniLight3D
var radio_lamp: OmniLight3D
var radio_mark: Node3D
var receiver: Node3D
var speaker: Node3D
var radio_slot: Vector3
var speaker_slot: Vector3
var original_mark: Vector3
var original_speaker: Vector3
var original_pipe: Vector3
var stripe_offset: Vector3

func point_sound(at: Vector3) -> AudioStreamPlayer3D:
	var voice=AudioStreamPlayer3D.new()
	add_child(voice); voice.position=at
	voice.bus="SFX"; voice.unit_size=1.65; voice.max_distance=10.
	return voice

func build(care):
	care.w.root.add_child(self); hide()
	var surface: Vector3=care.surface-Vector3.UP*.035
	# Keep both units on the same rack at dawn. Domestic follows the
	# marker, so its receiver and the hitbox must move together.
	radio_mark=care.c.Layout.house_node(care.c).get_node("Gameplay/RadioBathroom")
	receiver=care.c.targets.pipe; speaker=care.w.refuge_radio.speaker
	original_mark=radio_mark.position
	original_speaker=speaker.position
	original_pipe=receiver.position
	rack=mount(care.w.root,surface+Vector3(-.196,.394,0))
	rack.hide()
	line_lamp=light(rack,Vector3(.29,.21,-.20),Color("ffb77b"),.20,1.2)
	radio_lamp=light(rack,Vector3(.31,.21,.10),Color("83bbff"),.15,1.25)
	plate(rack,Vector3.ZERO,Vector3(.235,.028,.632),CAST)
	for side in [-1,1]:
		plate(rack,Vector3(-.097,-.06,.265*side),Vector3(.02,.142,.027),TRIM)
		plate(rack,Vector3(-.042,-.063,.265*side),Vector3(.025,.15,.02),TRIM).rotation.z=-.86
	lit(plate(rack,Vector3(.092,-.018,0),Vector3(.038,.012,.501),PAPER),GREEN)
	radio_slot=rack.position+Vector3(0,.015,.088)
	speaker_slot=rack.position+Vector3(.038,.115,-.204)
	var corner: Vector3=care.c.targets.five_medical_lamp.position
	var bin=mount(self,care.dirty)
	# Open-sided, below the original hand-off point.
	plate(bin,Vector3(0,-.205,0),Vector3(.39,.025,.39),CAST)
	for side in [-1,1]:
		for i in 2:
			var wall=mount(bin,Vector3.ZERO,i*PI/2)
			plate(wall,Vector3(.185*side,-.076,0),Vector3(.018,.263,.38),Color("642724"))
			plate(wall,Vector3(.187*side,.056,0),Vector3(.031,.038,.407),RED)
			for z in [-.094,0.,.094]:
				plate(wall,Vector3(.196*side,-.055,z),Vector3(.007,.10,.048),INK)
	rim=lit(plate(bin,Vector3(0,.077,.187),Vector3(.194,.006,.025),RED),Color("ff6749"))
	red=light(bin,Vector3(.06,.46,-.02),Color("ff8e65"),.22,1.22)
	# Tape and clasps sit on the existing top without masking the paper.
	var rail=mount(self,surface)
	for z in [-.213,.19]:
		plate(rail,Vector3(0,.002,z),Vector3(.25,.004,.015),TEAL)
	plate(rail,Vector3(.055,.005,0),Vector3(.02,.008,.385),TEAL)
	marker=lit(plate(rail,Vector3(.055,.011,0),Vector3(.014,.005,.22),GREEN),GREEN)
	clip=mount(self,Vector3(corner.x,surface.y,corner.z))
	for z in [-.041,.041]:
		plate(clip,Vector3(0,.024,z),Vector3(.101,.044,.014),PAINT)
		plate(clip,Vector3(0,.047,z),Vector3(.099,.006,.018),GOLD)
	clip_lamp=lit(plate(clip,Vector3(.057,.005,0),Vector3(.017,.008,.101),GOLD),GOLD)
	canvas=mount(self,Vector3.ZERO)
	# The dirty cloth and its destination share a rust-red stripe.
	var cloth: AABB=care.supplies.mesh_bounds(care.models.dirty_canvas)
	canvas.position=Vector3(cloth.get_center().x,cloth.end.y+.006,cloth.get_center().z)
	stripe_offset=canvas.position-care.models.dirty_canvas.position
	for i in [-1,1]:
		plate(canvas,Vector3(0,0,i*.046),Vector3(.189,.007,.018),RED).rotation.y=.12
	plate(canvas,Vector3(0,0,0),Vector3(.089,.009,.086),PAPER)
	for side in [-1,1]:
		plate(canvas,Vector3(0,.006,0),Vector3(.077,.006,.012),RED).rotation.y=side*.78
	var box=care.supplies.homes.medical_kit
	packing=mount(self,box)
	plate(packing,Vector3(.177,-.08,0),Vector3(.212,.018,.026),GOLD)
	plate(packing,Vector3(.27,-.064,0),Vector3(.045,.035,.045),TEAL)
	lid=mount(self,surface+Vector3(.072,.022,.046))
	for i in 3:
		plate(lid,Vector3(-.03+.028*i,.002*i,0),Vector3(.047,.015,.086),PAPER).rotation.y=-.15*i
	# Switch position carries the same colors as the operable A-02 face.
	var housing=mount(self,care.selector.position)
	for side in [-1,1]:
		lit(plate(housing,Vector3(.042*side,.045,0),Vector3(.027,.008,.066),CAST),GOLD if side<0 else GREEN)
	lever=mount(housing,Vector3(0,.045,0))
	plate(lever,Vector3(0,.026,0),Vector3(.018,.06,.018),TRIM)
	plate(lever,Vector3(0,.055,0),Vector3(.033,.02,.056),PAPER)
	pin=mount(self,surface+Vector3(-.2,.052,.24))
	plate(pin,Vector3.ZERO,Vector3(.024,.022,.083),PAINT)
	lit(plate(pin,Vector3(0,.012,0),Vector3(.021,.004,.056),GOLD),GOLD)
	table=light(self,surface+Vector3(.12,.286,-.018),Color("91cbc1"),.12,1.28)
	stock=light(self,box+Vector3(.126,.61,-.23),Color("f7c18a"),.25,1.72)
	contact=point_sound(surface+Vector3.UP*.14)
	knock=point_sound(care.c.targets.bath_door.global_position-care.c.ORIGIN)
	knock.stream=KNOCK; knock.volume_db=-2.

func sync(care,f: Dictionary,s: Dictionary):
	var morning=f.event=="E-01"
	var nursing=f.event=="D5-07" and s.has("supplies")
	var listening=f.event=="D5-05"
	# Mount both receivers before the first wire call. Keep the same
	# shelf through the struggle and dawn, with both hitboxes on the props.
	if listening or f.event=="D5-06" or nursing or morning:
		if not rack.visible:
			radio_mark.global_position=care.c.ORIGIN+radio_slot
			receiver.global_position=care.c.ORIGIN+radio_slot+Vector3.UP*.1
			speaker.position=speaker_slot
			care.c.targets.five_wired_speaker.position=speaker_slot
			rack.show()
		line_lamp.visible=listening
		var calling=care.w.refuge_radio.ringing(care.c.public)
		radio_lamp.visible=calling or listening and care.w.refuge_radio.powered(care.c.public)
		radio_lamp.light_color=Color("ff663c") if calling else Color("83bbff")
		if listening: line_lamp.light_energy=.06 if f.done.has("wire") else .21
		if calling:
			var phase=fmod(float(f.elapsed),2.8)
			radio_lamp.light_energy=.043+.33*exp(-powf((phase-.37)*9.,2.))+.33*exp(-powf((phase-.71)*9.,2.))
		else: radio_lamp.light_energy=.20 if f.done.has("wire") else .035
	elif rack.visible:
		restore()
		care.c.targets.five_wired_speaker.position=original_speaker
	if not morning and not nursing:
		if visible:
			hide(); last=""; afterbeat=false; alarm_at=-100.
		return
	if not visible: show()
	if morning:
		canvas.hide(); lid.hide(); pin.hide(); packing.hide()
		red.light_energy=.015; stock.light_energy=.082; table.light_energy=.13
		clip_lamp.emission_energy_multiplier=.08; marker.emission_energy_multiplier=.11
		rim.emission_energy_multiplier=.03
		return
	var layout=s.supplies
	var pulse=.72+.28*sin(f.event_seconds*4.5)
	var danger=float(f.event_seconds)-alarm_at
	if afterbeat and danger>.36:
		afterbeat=false
		if danger<.76: knock.pitch_scale=.71; knock.play()
	var surge=.27 if (danger>=0. and danger<.12) or (danger>.33 and danger<.46) else 1.
	var lit_work=care.lamp.visible
	var clearing=not s.dirty_separated
	var in_hand=layout.dirty_canvas.mode=="held"
	var fabric=care.models.dirty_canvas
	canvas.visible=fabric.visible
	var relative=fabric.basis*care.supplies.resting_bases.dirty_canvas.inverse()
	canvas.transform=Transform3D(relative,fabric.position+relative*stripe_offset)
	red.light_energy=.37 if in_hand else .06 if clearing else .017
	rim.emission_energy_multiplier=2.1*pulse if in_hand else .18
	clip_lamp.emission_energy_multiplier=2.3*pulse if not clearing and not s.lamp_fixed else .08
	marker.emission_energy_multiplier=1.55 if s.clean and not s.opened else .13
	packing.visible=care.supplies.together(layout) and not s.consumed
	lid.visible=s.opened and not s.consumed and layout.medical_kit.mode=="clean"
	lever.rotation.z=-.74 if s.priority=="camera" else .74 if s.priority=="light" else 0.
	pin.visible=s.consumed and s.record.is_empty() and care.models.card.visible
	table.light_energy=(.035 if lit_work else .096)*surge
	stock.light_energy=(.205 if not s.opened else .13 if care.comfort_ready(care.c.public) else .048)*surge
	var stamp=str(layout.dirty_canvas.mode)+str(layout.medical_kit.mode)+str(layout.dressing.mode)+str(s.opened)+str(s.consumed)+str(s.record.is_empty())+str(s.priority)
	if not last.is_empty() and stamp!=last:
		contact.stream=SNAP if s.consumed or s.opened else RUSTLE
		contact.pitch_scale=.92 if in_hand else 1.12
		contact.volume_db=-7.; contact.play()
	last=stamp

func restore():
	if is_instance_valid(rack): rack.hide()
	if is_instance_valid(radio_mark): radio_mark.position=original_mark
	if is_instance_valid(receiver): receiver.position=original_pipe
	if is_instance_valid(speaker): speaker.position=original_speaker

func at_door(now: float):
	alarm_at=now; afterbeat=true
	knock.pitch_scale=.89; knock.play()
