extends "res://scripts/campaign/field_hardware.gd"
const Visit=preload("res://scripts/campaign/visit_line.gd")
const HIT=preload("res://assets/audio/field/desk_knock.wav")
const Deck=preload("res://scripts/campaign/roller_deck.gd")
const Joinery=preload("res://scripts/campaign/ward_joinery.gd")
var bogie=Deck.new()
const Pharmacy=preload("res://scripts/campaign/ward_room.gd")
var room: Node3D
var ward_owner: WeakRef
## Cart hardware, receiving desk, and the empty corridor behind the patient.
const BUCKLE=preload("res://assets/five-day/authored/ward-snap.wav")
const ROLL=preload("res://assets/five-day/authored/ward-castors.wav")
const RAP=preload("res://assets/five-day/authored/ward-rap.wav")
const HOSE=Color("18474a")
var rest: Node3D
var stamp: Node3D
var envelope: Node3D
var clips=[]
var grips=[]
var snap: AudioStreamPlayer3D
var knock: AudioStreamPlayer3D
var wheels=[]
var clinic_card: Label3D
var cloth: Node3D
var relay: OmniLight3D
var sentry: OmniLight3D
var leaf: Node3D
var shutter: Node3D
var shutter_offset: Transform3D
var slats=[]
var active_echo=false
var locked=-1
var latch=0.
var turn=0.
var listener
var return_tape=[]
var return_heads=[0,0]
var return_time=0.
var return_speakers=[]
var answered=false

# He tries to see who is pushing. The doorway clears his sightline on
# the bend, so letting go also arrests the turn. No time-based cutaway.
class Listener extends SkeletonModifier3D:
	var head=-1
	var spine=-1
	var turn=0.
	func _process_modification_with_delta(_delta: float):
		if turn<=0.: return
		var rig=get_skeleton()
		var up=(rig.global_basis.inverse()*Vector3.UP).normalized()
		for joint in [spine,head]:
			if joint<0: continue
			var bone=rig.get_bone_global_pose(joint)
			bone.basis=Basis(up,(.74 if joint==spine else 1.32)*turn)*bone.basis
			rig.set_bone_global_pose(joint,bone)

func sound(parent: Node3D,clip: AudioStreamWAV,at: Vector3,level: float) -> AudioStreamPlayer3D:
	var s=AudioStreamPlayer3D.new(); parent.add_child(s)
	s.position=at; s.stream=clip; s.volume_db=level; s.bus="SFX"
	s.unit_size=1.8; s.max_distance=15.
	return s

func build(ward):
	name="WardCrossing"
	var cart=ward.cart
	var shell=cart.get_child(1)
	var rack=cart.get_child(2)
	rack.rotation.y=PI
	bogie.fit(rack,"clinic")
	var stand=Deck.new()
	stand.treatment()
	stand.attach(cart,"InstrumentTray")
	# Snap over the two existing blue bands of the same portable cooler.
	for side in [-1,1]:
		var clip=mount(shell,Vector3(side*.19,.19,-.061)); clips.append(clip)
		var lever=Deck.new()
		lever.toggle()
		lever.attach(clip,"CamLatch")
		var led=plate(clip,Vector3(0,.017,-.087),Vector3(.032,.004,.018),GOLD)
		grips.append(lit(led,GOLD))
	preload("res://scripts/campaign/post_carton.gd").sterile(shell.get_child(0))
	# The little brown letter rides under the near edge of a blue strap.
	envelope=mount(shell,Vector3(-.052,.181,-.013),PI+.038)
	envelope.rotation.x=-PI*.5
	plate(envelope,Vector3.ZERO,Vector3(.249,.142,.0012),Color("cfa971"))
	plate(envelope,Vector3(.0,.049,.0009),Vector3(.201,.002,.0004),WIRE)
	for i in 5:
		plate(envelope,Vector3(-.1,.037-.017*i,.001),Vector3(.012,.011,.001),Color("e6cb95"))
	print_on(envelope,Vector3(-.012,0,.0026),"给 老 钱",.033,Color("19435f"))
	print_on(envelope,Vector3(.047,-.048,.0026),"006",.016,WIRE)
	light(cart,Vector3(.13,1.42,-.44),Color("ffefce"),.55,1.62)
	snap=sound(cart,BUCKLE,Vector3.UP*.89,-15.)
	for obj in [cart,ward.chair,ward.bed]:
		var s=sound(obj,ROLL,Vector3.UP*.2,-22. if obj!=ward.bed else -13.)
		s.pitch_scale=1. if obj==cart else .89 if obj==ward.chair else 1.27
		wheels.append([s,obj,Vector3.INF,0])
	var desk=ward.c.targets.five_medical_table
	rest=mount(self,desk.position-Vector3.UP*.137,2.36)
	light(rest,Vector3(.35,.53,.52),Color("ffe7bb"),.23,1.1)
	plate(rest,Vector3.ZERO,Vector3(.43,.029,.245),HOSE)
	var sign_face=mount(rest,Vector3(0,.133,-.01)); sign_face.rotation.x=-.22
	var frame=Joinery.new(); frame.desk_holder(); frame.attach(sign_face,"Counterfoil")
	print_on(sign_face,Vector3(0,.072,.017),"物 资 核 验  /  签 收",.038,TEAL)
	clinic_card=print_on(sign_face,Vector3(0,-.025,.017),"H03-17",.097,INK)
	var memo=mount(sign_face,Vector3(-.062,-.091,.022))
	memo.rotation.z=-.031
	plate(memo,Vector3.ZERO,Vector3(.25,.052,.002),Color("ffe9a6"))
	print_on(memo,Vector3(0,0,.003),"06 床　找桂兰",.028,Color("203d69"))
	stamp=mount(sign_face,Vector3(.17,-.077,.022)); stamp.rotation.z=.14
	plate(stamp,Vector3.ZERO,Vector3(.124,.058,.006),WIRE)
	print_on(stamp,Vector3(0,0,.006),"送 达",.032)
	cloth=preload("res://scripts/linen_bundle.gd").create(); add_child(cloth)
	cloth.position=desk.position+Vector3(-.6,-.104,-.036)
	cloth.rotation.y=PI*.43
	ward_owner=weakref(ward)
	# Keep this open lane clear: the signal is painted on the floor.
	var lane=ward.c.targets.five_medical_lane.position
	var space=mount(self,Vector3(lane.x,.016,lane.z))
	for x in [-.72,.72]:
		plate(space,Vector3(x,0,0),Vector3(.048,.005,1.51),GOLD)
	for z in [-.73,.73]: plate(space,Vector3(0,0,z),Vector3(1.49,.005,.048),GOLD)
	for i in 3:
		for side in [-1,1]:
			plate(space,Vector3((i-1)*.31,.001,side*.137),Vector3(.062,.004,.337),GOLD).rotation.y=-side*.58
	var gate=ward.c.targets.five_medical_isolation.position
	var outside=gate+Vector3(.73,.2,0)
	knock=sound(self,RAP,outside,-8.)
	for point in [ward.c.targets.five_medical_phone.position,gate+Vector3(-.53,.21,0)]:
		var speaker=sound(self,HIT,point,-7.)
		speaker.max_polyphony=3; speaker.max_distance=7.5
		return_speakers.append(speaker)
	relay=light(self,gate+Vector3(.5,.22,0),Color("ff722e"),0,2.6)
	sentry=light(self,Vector3(lane.x,1.7,lane.z),Color("ffbf52"),0.,2.8)
	# An unframed print between his thumbs. It stays on his lap when
	# one hand leaves the armrest and reaches for his chest.
	var lap=mount(ward.patient,Vector3(.008,.572,.23))
	lap.rotation=Vector3(-1.43,.124,0.)
	plate(lap,Vector3.ZERO,Vector3(.248,.167,.002),PAPER)
	var print_face=MeshInstance3D.new()
	var photo=QuadMesh.new()
	photo.size=Vector2(.234,.156)
	var gloss=StandardMaterial3D.new()
	gloss.albedo_texture=preload("res://assets/clinic_2013/window_seat.png")
	gloss.roughness=.45
	photo.material=gloss
	print_face.mesh=photo; print_face.position.z=.0015
	print_face.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lap.add_child(print_face)
	# Repeat the patient's location on the chair's back, facing the helper.
	var rig=ward.patient.skeleton
	if is_instance_valid(rig):
		listener=Listener.new()
		for i in rig.get_bone_count():
			match ward.patient.Motion.tag(rig.get_bone_name(i)):
				"spine": listener.spine=i
				"head": listener.head=i
		rig.add_child(listener)
	var tag_back=mount(ward.chair,Vector3(0,.935,-.506)*ward.CHAIR_SCALE,PI)
	plate(tag_back,Vector3.ZERO,Vector3(.286,.106,.009),PAPER)
	print_on(tag_back,Vector3(0,0,.006),"观察区  /  06",.037,INK)
	light(ward.chair,Vector3(.14,1.17,-.86),Color("fff6de"),.24,.73)

func fit_leaf(pivot: Node3D):
	if not is_instance_valid(pivot): return
	var panel=pivot.get_node_or_null("Door_swing") as MeshInstance3D
	if panel==null: return
	leaf=pivot
	# Fit the closed face of the actual hinged mesh even on open-door loads.
	# This rig follows the hinge without extending its collision or click area.
	var closed=leaf.get_parent().global_transform*Transform3D(Basis.from_scale(leaf.scale),leaf.position)
	var box=closed*panel.transform*panel.get_aabb()
	var at=box.get_center(); at.x=box.position.x-.007; at.y=box.position.y+1.655
	shutter_offset=closed.affine_inverse()*Transform3D(Basis(Vector3.UP,-PI*.5),at)
	shutter=mount(self,Vector3.ZERO)
	shutter.global_transform=leaf.global_transform*shutter_offset
	room.isolation(panel,shutter,box.size.z)
	print_on(shutter,Vector3(-.127,0,.032),"06",.122,TEAL)
	print_on(shutter,Vector3(.096,.032,.024),"观 察 区",.052)
	print_on(shutter,Vector3(.096,-.051,.024),"请走侧门",.035,GOLD)
	# A louvred speaking grille catches the two knocks. Only the reflected
	# light moves; there is no second patient behind the glass.
	for i in 6:
		var y=-.231-.029*i
		var slit=plate(shutter,Vector3(0,y-.009,.018),Vector3(.247,.007,.003),INK)
		var mat=lit(slit,Color("ff842f")); mat.emission_energy_multiplier=0; slats.append(mat)


func echo():
	if active_echo or not is_visible_in_tree(): return
	active_echo=true; knock.play()

func refresh(f: Dictionary,s: Dictionary,pivot: Node3D):
	# The crate is loaded with the rest of the district on D1, but the
	# room itself is not in use until the real D3 handoff.
	if not is_instance_valid(room):
		room=Pharmacy.new(); add_child(room); room.install(ward_owner.get_ref(),self)
	room.sync(f,s)
	if is_instance_valid(listener):
		var glance=smoothstep(.48,1.49,-float(s.get("chair_yaw",0.)))
		listener.turn=glance*smoothstep(.12,1.18,absf(pivot.rotation.y)) if is_instance_valid(pivot) else glance
	if not is_instance_valid(leaf): fit_leaf(pivot)
	var next=1 if s.get("crate_loaded",false) or s.get("delivered",false) else 0
	if locked!=next:
		if locked==0: snap.play()
		else: latch=float(next)
		locked=next
		for mat in grips: mat.emission=GREEN if next else GOLD
	cloth.visible=f.world.get("hospital_visit",{}).get("donated",false)
	stamp.visible=f.done.has("label") or s.get("isolated",false)
	envelope.visible=not stamp.visible
	sentry.light_energy=1.53 if s.bed_crossing and not s.bed_clear else 0.

	# A local, one-pass exchange on the player's return from the wards.
	# No extra objective, client verdict or auto-completion at this desk.
	if not answered and f.event=="D3-02" and not Visit.result(f).is_empty():
		var ward=ward_owner.get_ref()
		var p=ward.c.game.local_player
		if is_instance_valid(p) and not ward.c.game.ui_block and is_instance_valid(ward.phone):
			var from_phone=p.global_position-ward.phone.global_position
			if absf(from_phone.y+1.05)<.84 and Vector2(from_phone.x,from_phone.z).length()<4.6:
				return_tape=Visit.downstairs(f)
				answered=true

func playback(delta: float):
	var ward=ward_owner.get_ref()
	if not ward or not is_instance_valid(ward.phone): return
	return_time+=delta
	var now=roundi(return_time*1000.)
	var switches=[ward.phone.spill,relay]
	for i in 2:
		var row=return_tape[i]
		var head=return_heads[i]
		while head<row.size() and row[head]<=now:
			if now-row[head]<150:
				var speaker=return_speakers[i]
				speaker.pitch_scale=1.17 if i==0 else .93
				speaker.play()
			head+=1
		return_heads[i]=head
		var glow=0. if head==0 else 1.-smoothstep(48.,175.,float(now-row[head-1]))
		switches[i].light_energy=.107+.67*glow if i==0 else 1.42*glow
		if i==1:
			for slit in slats: slit.emission_energy_multiplier=glow*1.42
	if now>return_tape[1].back()+200: return_tape.clear()

func _process(delta):
	if not is_visible_in_tree() or locked<0: return
	if not return_tape.is_empty(): playback(delta)
	bogie.roll()
	if is_instance_valid(leaf): shutter.global_transform=leaf.global_transform*shutter_offset
	latch=move_toward(latch,float(locked),delta*3.1)
	for i in clips.size(): clips[i].rotation.x=1.12*(1.-smoothstep(.0 if i==0 else .45,.61 if i==0 else 1.,latch))
	for row in wheels:
		var noise=row[0]; var at=row[1].position
		var distance=at.distance_squared_to(row[2])
		row[2]=at
		if distance>.000005 and distance<1.:
			row[3]=Time.get_ticks_msec()
			if not noise.playing: noise.play()
		elif noise.playing and Time.get_ticks_msec()-row[3]>120:
			noise.stop()
	if active_echo:
		turn+=delta
		var pulse=exp(-turn*3.)+exp(-absf(turn-.22)*12.)
		relay.light_energy=2.9*pulse
		for i in slats.size():
			var passing=smoothstep(.12,.36,absf(float(i)*.064+.58-turn))
			slats[i].emission_energy_multiplier=0. if turn>2. else (pulse*1.5+.6)*passing*(1.-smoothstep(1.1,1.92,turn))
		if turn>2.: relay.light_energy=0.; active_echo=false; turn=0.
