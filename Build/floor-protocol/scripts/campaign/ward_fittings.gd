extends "res://scripts/campaign/field_hardware.gd"
## Cart hardware, receiving desk, and the empty corridor behind the patient.
const BUCKLE=preload("res://assets/five-day/authored/ward-snap.wav")
const ROLL=preload("res://assets/five-day/authored/ward-castors.wav")
const RAP=preload("res://assets/five-day/authored/ward-rap.wav")
const STRAP=Color("de8040")
const ENAMEL=Color("d9ded4")
const HOSE=Color("18474a")
var rest: Node3D
var stamp: Node3D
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
var name_tag: Label3D
var active_echo=false
var locked=-1
var latch=0.
var turn=0.
var listener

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
	for x in [-.2,.2]:
		for z in [-.198,.198]:
			plate(cart,Vector3(x,.314,z),Vector3(.029,.39,.029),TRIM)
	plate(cart,Vector3(0,.502,0),Vector3(.687,.038,.47),HOSE)
	plate(cart,Vector3(0,.158,0),Vector3(.419,.058,.381),TEAL)
	for x in [-.245,.245]:
		plate(cart,Vector3(x,.751,-.307),Vector3(.027,.529,.027),TRIM)
		plate(cart,Vector3(x,.526,-.262),Vector3(.033,.055,.11),TEAL)
	plate(cart,Vector3(0,1.,-.307),Vector3(.534,.031,.031),TRIM)
	for x in [-.176,.176]:
		plate(cart,Vector3(x,1.,-.309),Vector3(.158,.042,.042),GOLD)
	# The straps close around one sealed box, never a second copy.
	plate(shell,Vector3(0,.178,0),Vector3(.661,.033,.43),ENAMEL)
	plate(shell,Vector3(0,-.004,-.215),Vector3(.639,.318,.015),TEAL)
	for side in [-1,1]:
		for sign_z in [-1,1]:
			plate(shell,Vector3(side*.236,-.005,sign_z*.225),Vector3(.043,.353,.015),STRAP)
		plate(shell,Vector3(side*.236,.199,.032),Vector3(.043,.01,.37),STRAP)
		var clip=mount(shell,Vector3(side*.236,.2,-.15)); clips.append(clip)
		plate(clip,Vector3(0,0,-.041),Vector3(.052,.014,.113),STRAP)
		plate(clip,Vector3(0,.008,-.085),Vector3(.064,.026,.045),INK)
		var led=plate(clip,Vector3(0,.023,-.087),Vector3(.032,.004,.018),GOLD)
		grips.append(lit(led,GOLD))
	var tag=mount(shell,Vector3(0,.195,0),PI)
	tag.rotation.x=-PI/2
	plate(tag,Vector3.ZERO,Vector3(.357,.26,.005),PAPER)
	plate(tag,Vector3(0,.034,.004),Vector3(.30,.004,.002),TEAL)
	print_on(tag,Vector3(.0,.075,.006),"槐荫   /   洁净物资",.031,CAST)
	print_on(tag,Vector3(0,-.034,.006),"H03-17",.079,INK)
	for i in 21: plate(tag,Vector3(-.09+i*.009,-.095,.005),Vector3(.002+.001*(i%4),.029,.001),CAST)
	var face=mount(shell,Vector3(0,.019,-.227),PI)
	print_on(face,Vector3.ZERO,"H03-17",.081,PAPER)
	light(cart,Vector3(.13,1.42,-.44),Color("ffefce"),.55,1.62)
	snap=sound(cart,BUCKLE,Vector3.UP*.89,-15.)
	for obj in [cart,ward.chair,ward.bed]:
		var s=sound(obj,ROLL,Vector3.UP*.2,-22. if obj!=ward.bed else -13.)
		s.pitch_scale=1. if obj==cart else .89 if obj==ward.chair else 1.27
		wheels.append([s,obj,Vector3.INF,0])
	var desk=ward.c.targets.five_medical_table
	rest=mount(self,desk.position-Vector3.UP*.137,2.36)
	light(rest,Vector3(.35,.53,.52),Color("ffe7bb"),.58,1.1)
	plate(rest,Vector3.ZERO,Vector3(.43,.029,.245),HOSE)
	var sign_face=mount(rest,Vector3(0,.133,-.01)); sign_face.rotation.x=-.22
	plate(sign_face,Vector3.ZERO,Vector3(.454,.268,.02),TEAL)
	plate(sign_face,Vector3(0,.008,.011),Vector3(.426,.22,.004),PAPER)
	print_on(sign_face,Vector3(0,.072,.017),"洁 净 物 资  /  签 收",.038,TEAL)
	clinic_card=print_on(sign_face,Vector3(0,-.025,.017),"H03-17",.097,INK)
	stamp=mount(sign_face,Vector3(.17,-.077,.022)); stamp.rotation.z=.14
	plate(stamp,Vector3.ZERO,Vector3(.124,.058,.006),WIRE)
	print_on(stamp,Vector3(0,0,.006),"送 达",.032)
	cloth=preload("res://scripts/linen_bundle.gd").create(); add_child(cloth)
	cloth.position=desk.position+Vector3(-.6,-.104,-.036)
	cloth.rotation.y=PI*.43
	# Keep this open lane clear: the signal is painted on the floor.
	var lane=ward.c.targets.five_medical_lane.position
	var space=mount(self,Vector3(lane.x,.016,lane.z))
	for x in [-.72,.72]:
		plate(space,Vector3(x,0,0),Vector3(.048,.005,1.51),GOLD)
	for z in [-.73,.73]: plate(space,Vector3(0,0,z),Vector3(1.49,.005,.048),GOLD)
	for i in 3:
		for side in [-1,1]:
			plate(space,Vector3((i-1)*.31,.001,side*.137),Vector3(.062,.004,.337),GOLD).rotation.y=-side*.58
	var building=ward.c.map.get_node_or_null("Buildings/Hospital/药师陈姐")
	if is_instance_valid(building):
		for label in building.find_children("*","Label3D",true,false):
			if label.visible and label.text=="药师陈姐":
				name_tag=label
				var pharmacy=mount(self,desk.position+Vector3(-1.31,-.084,1.072),PI*.5)
				plate(pharmacy,Vector3.ZERO,Vector3(.306,.136,.012),TEAL)
				print_on(pharmacy,Vector3(0,0,.009),"药房   陈药师",.04)
				break
	var gate=ward.c.targets.five_medical_isolation.position
	var outside=gate+Vector3(.73,.2,0)
	knock=sound(self,RAP,outside,-8.)
	relay=light(self,gate+Vector3(.5,.22,0),Color("ff722e"),0,2.6)
	sentry=light(self,Vector3(lane.x,1.7,lane.z),Color("ffbf52"),0.,2.8)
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

func _exit_tree():
	if is_instance_valid(name_tag): name_tag.show()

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
	plate(shutter,Vector3.ZERO,Vector3(.492,.259,.023),TRIM)
	plate(shutter,Vector3(0,0,.015),Vector3(.468,.236,.012),HOSE)
	plate(shutter,Vector3(-.127,0,.025),Vector3(.17,.184,.005),PAPER)
	print_on(shutter,Vector3(-.127,0,.029),"06",.122,TEAL)
	print_on(shutter,Vector3(.096,.032,.024),"观 察 区",.052)
	print_on(shutter,Vector3(.096,-.044,.024),"请走侧门",.029,GOLD)
	for x in [-.225,.225]:
		for y in [-.106,.106]: plate(shutter,Vector3(x,y,.023),Vector3(.009,.009,.005),TRIM)
	# A louvred speaking grille catches the two knocks. Only the reflected
	# light moves; there is no second patient behind the glass.
	plate(shutter,Vector3(0,-.303,0),Vector3(.302,.21,.023),TRIM)
	plate(shutter,Vector3(0,-.303,.013),Vector3(.272,.183,.006),INK)
	for i in 6:
		var y=-.231-.029*i
		var slit=plate(shutter,Vector3(0,y-.009,.018),Vector3(.247,.007,.003),INK)
		var mat=lit(slit,Color("ff842f")); mat.emission_energy_multiplier=0; slats.append(mat)
		plate(shutter,Vector3(0,y,.025),Vector3(.257,.014,.024),CAST).rotation.x=.27
	for x in [-.208,.208]:
		plate(shutter,Vector3(x,-.605,.017),Vector3(.047,.052,.045),TRIM)
	plate(shutter,Vector3(0,-.605,.045),Vector3(.51,.045,.032),TRIM)
	plate(shutter,Vector3(0,-.605,.045),Vector3(.326,.048,.036),TEAL)


func echo():
	if active_echo or not is_visible_in_tree(): return
	active_echo=true; knock.play()

func refresh(f: Dictionary,s: Dictionary,pivot: Node3D):
	if is_instance_valid(name_tag): name_tag.hide()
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
	sentry.light_energy=1.53 if s.bed_crossing and not s.bed_clear else 0.

func _process(delta):
	if not is_visible_in_tree() or locked<0: return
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
