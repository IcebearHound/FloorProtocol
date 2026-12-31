extends "res://scripts/campaign/field_hardware.gd"
## The tray strip is a locator, never a substitute for the original lamp
## or another player's beam. Everything moves with the actual room.
const Enamel=preload("res://scripts/campaign/refuge_enamel.gd")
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
var pin: StandardMaterial3D
var switch_light: StandardMaterial3D
var plate_hits={}
var canvas: Node3D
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
	var surface=Vector3(care.surface.x,care.lamp_support.end.y,care.surface.z)
	build_rack(care,surface)
	build_bin(care.dirty)
	build_tray(care,surface)
	build_slots(care.supplies)
	build_board(care.clipboard)
	table=light(self,surface+Vector3(.12,.286,-.018),Color("bcd9ff"),.12,1.28)
	stock=light(self,care.supplies.homes.medical_kit+Vector3(.126,.61,-.23),Color("f7c18a"),.25,1.72)
	contact=point_sound(surface+Vector3.UP*.14)
	knock=point_sound(care.c.targets.bath_door.global_position-care.c.ORIGIN)
	knock.stream=KNOCK; knock.volume_db=-2.

func build_rack(care,surface: Vector3):
	radio_mark=care.c.Layout.house_node(care.c).get_node("Gameplay/RadioBathroom")
	receiver=care.c.targets.pipe; speaker=care.w.refuge_radio.speaker
	original_mark=radio_mark.position
	original_speaker=speaker.position
	original_pipe=receiver.position
	rack=mount(care.w.root,surface+Vector3(-.196,.394,0))
	rack.hide()
	line_lamp=light(rack,Vector3(.29,.21,-.20),Color("ffb77b"),.20,1.2)
	radio_lamp=light(rack,Vector3(.31,.21,.10),Color("83bbff"),.15,1.25)
	radio_slot=rack.position+Vector3(0,.015,.088)
	speaker_slot=rack.position+Vector3(.038,.115,-.204)
	# The ends of the rails meet the existing Landline brackets on the tile.
	var shelf=Castings.new()
	shelf.soft(Vector3.ZERO,Vector3(.235,.028,.632),.018,Color.WHITE,Castings.IRON)
	for side in [-1,1]:
		var z=.265*side
		shelf.rod(Vector3(-.111,-.016,z),Vector3(.087,-.016,z),.009,Color.WHITE,Castings.ZINC)
		shelf.rod(Vector3(-.10,-.013,z),Vector3(-.10,-.117,z),.009,Color.WHITE,Castings.ZINC)
		shelf.rod(Vector3(-.10,-.112,z),Vector3(.058,-.02,z),.007,Color.WHITE,Castings.ZINC)
		shelf.stud(Vector3(.092,.014,z),.61,Basis.IDENTITY)
	for wired in [false,true]:
		var at=Vector3(.123,-.024,-.204 if wired else .088)
		shelf.soft(at-Vector3.RIGHT*.007,Vector3(.198,.012,.081),.011,Color.WHITE,Castings.RUBBER,Enamel.AISLE*Castings.FACE)
		Enamel.fit(rack,"LinePlate" if wired else "RadioPlate",Enamel.AUDIO,at,Enamel.AISLE,Vector2(.202,.084),Enamel.WIRED if wired else Enamel.BATTERY)
		# Reading a face and pointing at the corresponding device are the same
		# action. No extra station, no second host request.
		var area=care.c.targets.five_wired_speaker if wired else receiver
		var hit=CollisionShape3D.new()
		hit.shape=BoxShape3D.new(); hit.shape.size=Vector3(.025,.084,.202)
		hit.disabled=true; area.add_child(hit)
		plate_hits[hit]=rack.to_global(at)
	shelf.attach(rack,"ReceiverShelf")
	build_selector(care.c.targets.five_medical_power.position)

func build_selector(at: Vector3):
	var housing=mount(rack,at-rack.position,PI/2)
	var body=Castings.new()
	body.casting(Vector3(0,0,-.026),Vector3(.236,.094,.052),.016,Castings.RUBBER)
	for side in [-1,1]:
		var a=Vector3(.082*side,.046,-.035)
		body.rod(a,Vector3(a.x,.161,-.046),.007,Color.WHITE,Castings.ZINC)
		body.rod(a,Vector3(a.x,.06,a.z-.001),.012,Color.WHITE,Castings.COPPER)
	body.rod(Vector3(0,0,-.052),Vector3(0,.156,-.16),.006,Color.WHITE,Castings.RUBBER)
	body.attach(housing,"TransferSwitch")
	Enamel.fit(housing,"CircuitPlate",Enamel.POWER,Vector3.BACK*.001,Basis.IDENTITY,Vector2(.24,.12))
	lever=mount(housing,Vector3.ZERO)
	var stem=Castings.new()
	stem.rod(Vector3.ZERO,Vector3.BACK*.04,.006,Color.WHITE,Castings.ZINC,16)
	stem.rod(Vector3.BACK*.028,Vector3.BACK*.052,.012,Color.WHITE,Castings.ORANGE,16)
	stem.rod(Vector3.BACK*.05,Vector3.BACK*.055,.01,Color.WHITE,Castings.COPPER,16)
	stem.attach(lever,"Toggle")
	switch_light=lit(plate(lever,Vector3.BACK*.055,Vector3(.01,.01,.002),PAPER),GOLD)

func build_bin(at: Vector3):
	var bin=mount(self,at)
	var tub=Castings.new()
	# Raised runners, an open mouth and real slots between the ribs. The
	# folded canvas sits on the inside floor, never on an invisible lid.
	for x in [-.134,.134]:
		tub.soft(Vector3(x,-.192,0),Vector3(.035,.014,.344),.01,Color.WHITE,Castings.RUBBER)
	tub.soft(Vector3(0,-.179,0),Vector3(.37,.012,.37),.028,RED)
	for side in [-1,1]:
		for plane in [Basis.IDENTITY,Basis(Vector3.UP,PI/2)]:
			var z=.18*side
			tub.soft(plane*Vector3(0,-.149,z),Vector3(.374,.062,.015),.007,Color("912b24"),tub.PAINT,plane)
			for j in range(-5,6):
				var p=plane*Vector3(.034*j,-.12,z)
				tub.rod(p,p+Vector3.UP*.136,.009,RED,tub.PAINT,8)
			for y in [.007,.06]:
				tub.soft(plane*Vector3(0,y,z),Vector3(.389,.025,.028),.011,RED,tub.PAINT,plane)
			for x in [-.137,.137]:
				tub.soft(plane*Vector3(x,.033,z),Vector3(.10,.04,.018),.008,RED,tub.PAINT,plane)
			tub.rod(plane*Vector3(-.078,.06,z),plane*Vector3(.078,.06,z),.016,Color.WHITE,Castings.RUBBER,12)
	tub.attach(bin,"LinenBasket")
	rim=lit(plate(bin,Vector3(0,.076,.18),Vector3(.136,.003,.013),RED),Color("ff6749"))
	red=light(bin,Vector3(.06,.46,-.02),Color("ff8e65"),.22,1.22)

func build_tray(care,surface: Vector3):
	var rail=mount(self,surface)
	var bench=Castings.new()
	bench.soft(Vector3(.019,.002,-.104),Vector3(.51,.004,.286),.022,Color("a2b8d2"),Castings.IRON)
	for z in [-.245,.037]:
		bench.rod(Vector3(-.215,.006,z),Vector3(.25,.006,z),.004,Color.WHITE,Castings.ZINC)
	bench.attach(rail,"CleanTray")
	marker=lit(plate(rail,Vector3(.268,.006,-.104),Vector3(.009,.003,.22),PAPER),GREEN)
	var corner: Vector3=care.c.targets.five_medical_lamp.position
	var clip=mount(self,Vector3(corner.x,surface.y,corner.z),.6435)
	var clamp=Castings.new()
	clamp.soft(Vector3(0,.004,0),Vector3(.105,.008,.118),.012,Color.WHITE,Castings.RUBBER)
	for x in [-.041,.041]:
		clamp.soft(Vector3(x,.025,0),Vector3(.014,.044,.097),.007,Color.WHITE,Castings.ORANGE)
		clamp.rod(Vector3(x,.047,-.045),Vector3(x,.047,.045),.007,GOLD,clamp.PAINT)
	clamp.attach(clip,"TorchClamp")
	clip_lamp=lit(plate(clip,Vector3(.05,.008,0),Vector3(.009,.006,.084),GOLD),GOLD)
	canvas=mount(self,Vector3.ZERO)
	var cloth: AABB=care.supplies.boxes.dirty_canvas
	stripe_offset=cloth.get_center()
	var binding=Castings.new()
	for x in [-.103,.103]:
		var half=cloth.size*.5
		binding.soft(Vector3(x,half.y-.004,0),Vector3(.021,.006,cloth.size.z-.012),.003,RED)
		for side in [-1,1]:
			binding.rod(Vector3(x,half.y-.007,side*(half.z-.012)),Vector3(x,-half.y+.01,side*(half.z-.008)),.008,RED,binding.PAINT)
	binding.attach(canvas,"IsolationBands")

func build_slots(supplies):
	# Empty locating clips still show where a mis-picked object goes back.
	var stops=Castings.new()
	for item in ["medical_kit","dressing","water"]:
		var b: AABB=supplies.boxes[item]
		var at=supplies.homes[item]+Vector3(b.get_center().x,b.position.y,b.get_center().z)
		if item=="water":
			stops.turn(at,[Vector2(.035,-.002),Vector2(.035,.006),Vector2(.039,.006),Vector2(.039,-.002)],Color.WHITE,Castings.RUBBER,24)
			continue
		for side in [-1,1]:
			var end=at+Vector3(side*(b.size.x*.5-.01),.002,0)
			for edge in [-1,1]:
				var lip=end+Vector3(0,0,(b.size.z*.5+.003)*edge)
				stops.rod(lip-Vector3.RIGHT*.01,lip+Vector3.RIGHT*.01,.004,Color.WHITE,Castings.COPPER)
	stops.attach(self,"LidClips")

func build_board(at: Vector3):
	var board=mount(self,at,PI/2)
	var binder=Castings.new()
	binder.soft(Vector3(0,-.005,0),Vector3(.277,.009,.218),.011,Color("899bd3"),Castings.IRON)
	binder.soft(Vector3(0,.002,-.101),Vector3(.104,.006,.016),.005,Color.WHITE,Castings.ZINC)
	for side in [-1,1]:
		var x=.044*side
		binder.stud(Vector3(x,.005,-.101),.32,Basis.IDENTITY)
		binder.rod(Vector3(x,.01,-.101),Vector3(x,.004,-.088),.002,Color.WHITE,Castings.COPPER)
	binder.rod(Vector3(-.044,.004,-.088),Vector3(.044,.004,-.088),.002,Color.WHITE,Castings.COPPER)
	binder.rod(Vector3(-.069,.004,.102),Vector3(.071,.004,.102),.0045,GOLD,binder.PAINT,6)
	binder.rod(Vector3(.071,.004,.102),Vector3(.079,.004,.102),.0048,Color.WHITE,Castings.ZINC)
	binder.rod(Vector3(-.077,.004,.102),Vector3(-.069,.004,.102),.002,INK,binder.PAINT,6)
	binder.attach(board,"RecordClipboard")
	pin=lit(plate(board,Vector3(0,.006,-.101),Vector3(.061,.003,.008),GOLD),GOLD)

func sync(care,f: Dictionary,s: Dictionary):
	var morning=f.event=="E-01"
	var nursing=f.event=="D5-07" and s.has("supplies")
	var listening=f.event=="D5-05"
	# Mount both receivers before the first wire call. Keep the same
	# shelf through the struggle and dawn, with both hitboxes on the props.
	if f.event.begins_with("D5-") or morning:
		if not rack.visible:
			radio_mark.global_position=care.c.ORIGIN+radio_slot
			receiver.global_position=care.c.ORIGIN+radio_slot+Vector3.UP*.1
			speaker.position=speaker_slot
			care.c.targets.five_wired_speaker.position=speaker_slot
			rack.show()
			for hit in plate_hits:
				hit.global_transform=Transform3D(Basis.IDENTITY,plate_hits[hit])
				hit.disabled=false
		var radio=care.w.refuge_radio
		var goal=radio.listening_goal(f) if listening else ""
		var calling=(listening or nursing) and radio.ringing(care.c.public)
		var wire=goal in ["wire","archive"]
		line_lamp.visible=listening
		line_lamp.light_energy=.22 if wire and not calling else .035
		radio_lamp.visible=calling or ((listening or (morning and not f.done.has("radio"))) and radio.powered(care.c.public))
		radio_lamp.light_color=Color("ff663c") if calling else Color("83bbff")
		if calling:
			var phase=fmod(float(f.elapsed),2.8)
			radio_lamp.light_energy=.043+.33*exp(-pow((phase-.37)*9.,2.))+.33*exp(-pow((phase-.71)*9.,2.))
		else: radio_lamp.light_energy=.22 if morning or goal in ["radio","wait","correction"] else .035
		var priority=s.get("priority","") if nursing or morning else ""
		lever.rotation.y=.72 if priority=="camera" else -.72 if priority=="light" else 0.
		switch_light.emission=Color("80c7ff") if priority=="camera" else GOLD
		switch_light.emission_energy_multiplier=1.7 if not priority.is_empty() else .1
	elif rack.visible:
		restore()
		care.c.targets.five_wired_speaker.position=original_speaker
	if not morning and not nursing:
		if visible:
			hide(); last=""; afterbeat=false; alarm_at=-100.
		return
	if not visible: show()
	if morning:
		canvas.hide(); pin.emission_energy_multiplier=.035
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
	# The clipboard remains under the player's reticle after picking up the
	# only sheet. Its clip goes steady once the injury is registered.
	pin.emission_energy_multiplier=2.2*pulse if s.consumed and s.record.is_empty() else .09
	table.light_energy=(.035 if lit_work else .096)*surge
	stock.light_energy=(.205 if not s.opened else .13 if care.comfort_ready(care.c.public) else .048)*surge
	var stamp=str(layout.dirty_canvas.mode)+str(layout.medical_kit.mode)+str(layout.dressing.mode)+str(s.opened)+str(s.consumed)+str(s.record.is_empty())+str(s.priority)
	if not last.is_empty() and stamp!=last:
		contact.stream=SNAP if s.consumed or s.opened else RUSTLE
		contact.pitch_scale=.92 if in_hand else 1.12
		contact.volume_db=-7.; contact.play()
	last=stamp

func _exit_tree():
	# The pipe belongs to the original house and can outlive this chapter.
	for hit in plate_hits:
		if is_instance_valid(hit): hit.queue_free()
	plate_hits.clear()

func restore():
	for hit in plate_hits:
		if is_instance_valid(hit): hit.disabled=true
	if is_instance_valid(rack): rack.hide()
	if is_instance_valid(radio_mark): radio_mark.position=original_mark
	if is_instance_valid(receiver): receiver.position=original_pipe
	if is_instance_valid(speaker): speaker.position=original_speaker

func at_door(now: float):
	alarm_at=now; afterbeat=true
	knock.pitch_scale=.89; knock.play()
