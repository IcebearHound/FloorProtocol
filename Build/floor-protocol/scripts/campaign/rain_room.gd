extends Node3D
## Nothing answers this call. Nobody is holding this handle.
## Never seize a phone, open a leaf, or compete with a real operator.
const Trace=preload("res://scripts/campaign/rain_trace.gd")
const Guest=preload("res://scripts/campaign/rain_guest.gd")
const PRESS=preload("res://assets/audio/field/rain_glass.wav")
const DRAG=preload("res://assets/audio/field/rain_slide.wav")
const Desk=preload("res://scripts/campaign/desk_exchange.gd")
const Line=preload("res://scripts/campaign/exchange_line.gd")
const Hardware=preload("res://scripts/world_interaction_audio.gd")
var c
var marks: Array[Trace]=[]
var wet_at=[]
var leaf: Node3D
var age=0.
var prior=0.
var telephone={}
var other: Node3D
var digits=""
var dialling=0
var next=.97
var taps=0
var angle=0.
var free_at=0.
var clips: AudioStreamPlayer3D

func offer(chapter,p,card: String,rng: RandomNumberGenerator,inside: bool) -> bool:
	if not inside: return false
	c=chapter
	if card=="dial": return phone(p)
	leaf=c.door_pivot("home_door")
	if not is_instance_valid(leaf) or absf(leaf.rotation.y)>.022: return false
	var metal=leaf.get_node_or_null("Latch")
	var door=leaf.get_node_or_null("Door")
	if not metal or not door: return false
	var box=door.transform*door.get_aabb()
	# Sight the same spot on the *inside* of the brass as the morning
	# visit. The lip of the letter slot protrudes from the collision slab.
	var center=leaf.to_global(Vector3(box.get_center().x,1.582,-box.size.z*.5-.016))
	var frame=Transform3D(leaf.global_basis.orthonormalized()*Basis(Vector3.UP,PI),center)
	var eye=p.camera.global_position
	if (eye-center).dot(frame.basis.z)<.56 or eye.distance_squared_to(center)>5.4*5.4: return false
	if not c.game.clear_line(eye,center+frame.basis.z*.12): return false
	var side=1. if rng.randf()>.5 else -1.
	var time=.73
	var top=minf(box.end.y-.18,2.25)
	for i in 6:
		var stain=Trace.new()
		var x=side*.189*(1. if i%2 else -1.)
		var height=lerpf(.27,top,float(i)/5.)
		var pose=frame.translated_local(Vector3(x,height-1.582,0))
		stain.press(leaf,pose.rotated_local(Vector3.BACK,(PI if i>2 else 0.)-.19*x),signf(x),5.1)
		stain.hide()
		marks.append(stain)
		wet_at.append(time)
		time+=rng.randf_range(.39,.56) if i!=2 else 1.66
	return true

func phone(p) -> bool:
	var line=c.five_day.exchange
	if not line.line().is_empty() or not line.sets.has(Desk.BED) or not line.sets.has(Desk.HALL): return false
	var eye=p.camera.global_position
	var nearest=5.75
	for key in line.sets:
		var rig=line.sets[key]
		if rig.use or rig.lift>0. or not is_instance_valid(rig.set) or rig.bell.playing: return false
		var at=rig.set.to_global(Vector3(0,.146,0))
		if eye.distance_to(at)<nearest and rig.set.is_visible_in_tree() and c.game.clear_line(eye,at):
			nearest=eye.distance_to(at)
			telephone=rig
			other=line.sets[Desk.HALL if key==Desk.BED else Desk.BED].set
	if telephone.is_empty(): return false
	digits=str(c.public.five_day.codes.repair)
	clips=AudioStreamPlayer3D.new()
	clips.bus="SFX"; clips.max_distance=16.; clips.unit_size=2.8
	clips.stream=Line.TAP; clips.max_polyphony=4; clips.pitch_scale=.78
	clips.volume_db=-11.5
	add_child(clips)
	clips.global_position=telephone.set.global_position
	return true

func handover():
	if not telephone.is_empty():
		if is_instance_valid(clips) and is_instance_valid(telephone.set):
			if not telephone.turned: Desk.rotate_wheel(telephone.set,0.)
			if not telephone.use: Desk.raise_handset(telephone.set,0.,Desk.ORIGIN)
		telephone={}
	for trace in marks:
		if is_instance_valid(trace):
			trace.hide()
			trace.queue_free()
	marks.clear()

func _exit_tree(): handover()

func dial(p) -> bool:
	if not is_instance_valid(telephone.set) or not is_instance_valid(other): return true
	if telephone.use or telephone.lift>0. or not c.five_day.exchange.line().is_empty(): return true
	var set_body=telephone.set
	if set_body.global_position.distance_to(p.global_position)>7.5: return true
	if prior<.16 and age>=.16: c.game.sound.spatial("bed_ring",other.global_position,-16.)
	if prior<.85 and age>=.85: c.five_day.exchange.play_at(set_body,Line.LIFT,-12.)
	# The instrument dials the real four digits the player read through
	# the door, with the same winding angles and detents as a manual call.
	if dialling<digits.length() and age>=next:
		var i=(int(digits[dialling])+9)%10
		var t=age-next
		angle=Desk.wheel_angle(i,t)
		Desk.rotate_wheel(set_body,angle)
		var clicks=floori(clampf((t-Desk.wind_time(i))/Desk.return_time(i),0.,1.)*(i+1))
		if clicks>taps:
			clips.play(); taps=clicks
		if t>Desk.wind_time(i)+Desk.return_time(i):
			taps=0; dialling+=1
			next=age+.223
			if dialling==digits.length(): free_at=age
	# One end stays close to its fork. The other rises a few centimetres;
	# the exchange's handset mechanism also takes up the slack in the cord.
	var lift=smoothstep(.76,1.24,age)*(.24+.012*sin(age*3.4))
	if free_at>0.:
		var past=age-free_at
		lift*=1.-smoothstep(.96,1.04,past)
		if prior<free_at+.56 and past>=.56: c.game.sound.spatial("five_reverse_breath",set_body.global_position,-16.)
		if prior<free_at+1.04 and past>=1.04: c.five_day.exchange.play_at(set_body,Line.DOWN,-10.)
		if prior<free_at+2.23 and past>=2.23: c.game.sound.spatial("rain_tap",other.global_position,-10.)
		if past>=2.45: return true
	Desk.raise_handset(set_body,lift,Desk.ORIGIN.rotated_local(Vector3.BACK,-1.74))
	return false

func climb() -> bool:
	if not is_instance_valid(leaf) or absf(leaf.rotation.y)>.026: return true
	for i in marks.size():
		var born=wet_at[i]
		marks[i].advance(age-born)
		if prior<born and age>=born:
			if i<4: c.game.sound.spatial("rain_tap",marks[i].global_position,-16.+i*.72)
			elif i==4: Guest.friction(marks[i],Vector3.ZERO,PRESS,2.4,-15.,1.31)
			else: Guest.friction(marks[i],Vector3.ZERO,DRAG,2.4,-13.,.83)
	if prior<wet_at[2]+.54 and age>=wet_at[2]+.54:
		var latch=leaf.get_node("Latch")
		if latch.test_bolt(): Hardware.play(c,latch,"lock_cam",0.,.81)
	if prior<wet_at[-1]+1.29 and age>=wet_at[-1]+1.29:
		var top=marks[-1].global_position+Vector3.UP*.75
		c.game.sound.spatial("step_scrape",top+marks[-1].global_basis.z*1.57,-14.)
	return age>=wet_at[-1]+5.1

func advance(p,dt: float) -> bool:
	prior=age; age+=dt
	return climb() if telephone.is_empty() else dial(p)
