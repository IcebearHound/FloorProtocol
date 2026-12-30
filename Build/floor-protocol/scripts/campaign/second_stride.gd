extends RefCounted
## A private afterimage, not a second hostile NPC. Store a few seconds of
## actual ground travel, never a nav route. Stopping leaves the last few
## contacts hanging in the street. No collider, roster entry or damage.
const Avatar=preload("res://scripts/staff_avatar.gd")
const Rhythm=preload("res://scripts/campaign/drum_rhythm.gd")
const DELAYS=[1.08,.62]
const Space=preload("res://scripts/campaign/campaign_space.gd")
const SECOND_WALK=18.
const COAT="cast/psx/Character_35_Female"
const KNOCK=preload("res://assets/five-day/authored/laundry-knuckle.wav")
var figure
var sound: AudioStreamPlayer3D
var tracks=[]
var contacts=[]
var last=Vector3.INF
var travel=0.
var stage=0
var seen_at=-1.
var away=0.
var appeared=-1.
var echoed=0
var played=0
var pattern=[]
var bend
var left_shop=false
var departed=-1.
var last_walk=-1.
var extra=0
var palm: MeshInstance3D
var pressed=-1.

# The head tilts after the feet stop. Animate the original neck in actor
# space rather than rotating the feet or leaning the whole body out of place.
class Listen extends SkeletonModifier3D:
	var head=-1
	var tilt=0.
	var body: Node3D
	func _process_modification_with_delta(_delta: float):
		var skeleton=get_skeleton()
		if head<0 or is_zero_approx(tilt): return
		var pose=skeleton.get_bone_global_pose(head)
		var axis=(skeleton.global_basis.inverse()*body.global_basis.z).normalized()
		pose.basis=Basis(axis,tilt)*pose.basis
		pose.origin+=skeleton.global_basis.inverse()*body.global_basis.z*(.13*absf(tilt))
		skeleton.set_bone_global_pose(head,pose)

func reset():
	if is_instance_valid(palm): palm.queue_free()
	palm=null; pressed=-1.
	if is_instance_valid(figure): figure.hide(); figure.queue_free()
	figure=null; sound=null; bend=null
	tracks.clear(); contacts.clear()
	last=Vector3.INF; stage=0; travel=0.; left_shop=false
	departed=-1.; last_walk=-1.; extra=0
	appeared=-1.; seen_at=-1.; away=0.; echoed=0; played=0

func build(w):
	figure=Avatar.new(); figure.name="Afterimage04"
	w.root.add_child(figure); figure.hide(); figure.build(false,3,COAT)
	figure.remove_from_group("dialogue_actors")
	figure.add_to_group(preload("res://scripts/campaign/moving_receivers.gd").GHOST)
	figure.scale=Vector3(.99,1.095,.99)
	var skin=figure.skeleton
	if is_instance_valid(skin):
		bend=Listen.new(); bend.body=figure; skin.add_child(bend)
		for index in skin.get_bone_count():
			if figure.Motion.tag(skin.get_bone_name(index))=="head":
				bend.head=index; break
	sound=AudioStreamPlayer3D.new(); sound.stream=KNOCK; sound.bus="SFX"
	sound.max_distance=15.; sound.unit_size=3.; sound.pitch_scale=.78; sound.volume_db=-10.
	sound.max_polyphony=3; sound.position.y=1.26; figure.add_child(sound)
	pattern=Rhythm.reply(w.c.public.five_day.world.get("laundry",{}))

func footfall(p,now: float,sample: String):
	if stage>=2 or not left_shop or p.crouching or seen_at>=0.: return
	if stage==1 and travel<SECOND_WALK: return
	if not contacts.is_empty() and p.global_position.distance_to(contacts.back()[1])<.22: return
	contacts.append([now,p.global_position,sample])

func stand():
	figure.moving=false
	figure.locomotion="idle"

func retire():
	stage+=1; figure.hide(); stand(); sound.stop()
	appeared=-1.; seen_at=-1.; away=0.; played=0; travel=0.
	extra=0
	if is_instance_valid(bend): bend.tilt=0.
	if is_instance_valid(figure.detailed_face):
		figure.detailed_face.set_instance_shader_parameter("expression",0.)
		figure.detailed_face.set_instance_shader_parameter("thirst",0.)
	tracks.clear(); contacts.clear()

func watching(p,at: Vector3) -> bool:
	var head=at+Vector3.UP*1.63
	return (p.camera.is_position_in_frustum(head) or p.camera.is_position_in_frustum(at+Vector3.UP*.83)) and p.game.clear_line(p.camera.global_position,head)

func tick(w,p,delta: float):
	var c=w.c; var f=c.public.five_day
	var on_street=f.event=="D2-03" and not f.done.has("register")
	var unlocked=f.event=="D2-02" and f.done.has("latch")
	if not (unlocked or on_street) or not is_instance_valid(p):
		if last.is_finite() or left_shop: reset()
		return
	if c.paused or c.failure: return
	if is_instance_valid(palm):
		var dt=float(c.public.total_time)-pressed
		if dt>=9.:
			palm.queue_free(); palm=null
		else:
			palm.mesh.material.set_shader_parameter("breath",1.-smoothstep(2.,9.,dt))
			palm.mesh.material.set_shader_parameter("pressure",1.-smoothstep(.035,.53,dt))
	if stage>=2: return
	if p.downed or p.hidden or p.captured or p.traversing or p.lift_riding or p.dev_noclip:
		reset(); return
	var pos=p.global_position
	var now=float(c.public.total_time)
	# Sample from the glass sill, including silent/crouched travel. A player
	# who takes just two steps and stops can hear a third behind them.
	var sill=c.ORIGIN+Space.point(c,"B04",w.laundry.SILL)
	if not left_shop:
		if pos.z<sill.z+.41 or pos.distance_to(sill)>9.: return
		left_shop=true; departed=now; last_walk=now; last=pos
		tracks.append([now,pos])
		build(w)
	if not is_instance_valid(figure): return
	if c.game.ui_block or not c.game.pointer.gameplay() or p.camera!=p.get_viewport().get_camera_3d():
		contacts.clear(); stand()
		return
	if pos.z<sill.z and absf(pos.x-sill.x)<1.4 and pos.distance_to(sill)<2.:
		reset(); return
	var gap=pos.distance_to(last)
	if gap>4.8:
		reset(); return
	if gap>.038:
		travel+=gap; last=pos; last_walk=now
	if seen_at>=0.:
		var age=now-seen_at
		away=0. if watching(p,figure.global_position) else away+delta
		if away>.22:
			retire(); return
		var listen=smoothstep(.12,.95,age)
		if is_instance_valid(bend): bend.tilt=(.54 if stage==0 else -.79)*listen
		if is_instance_valid(figure.detailed_face):
			figure.detailed_face.set_instance_shader_parameter("expression",-listen)
			figure.detailed_face.set_instance_shader_parameter("thirst",listen*.76)
		if played<pattern.size() and age>=pattern[played]:
			sound.play()
			if stage==1:
				if played==0:
					var ward=c.map.get_node_or_null("Buildings/B01/WardRails")
					if ward: palm=ward.impression(figure.global_position)
				pressed=now
			played+=1
		return
	if stage==1 and travel<SECOND_WALK: return
	if stage==0 and now-departed<.33 and pos.z<sill.z+1.22: return
	var delay=DELAYS[stage]
	if tracks.is_empty() or now-float(tracks.back()[0])>=.04:
		tracks.append([now,pos])
	var step_at=now-delay
	# Preserve a place behind a stopped listener, not the last timestamp
	# (which would put the copy inside the listener's capsule).
	var minimum=2.14 if stage==0 else 1.18
	while tracks.size()>1 and tracks[1][0]<=step_at and pos.distance_to(tracks[1][1])>minimum:
		tracks.pop_front()
	while tracks.size()>64: tracks.remove_at(1)
	while not contacts.is_empty() and contacts.front()[0]<=step_at:
		var hit=contacts.pop_front()
		if step_at-hit[0]>.16 or pos.distance_to(hit[1])<1.06: continue
		c.game.sound.spatial(hit[2],hit[1]+Vector3.UP*.1,-14. if stage==0 else -17.)
		echoed+=1
	if tracks.size()<2 or tracks[0][0]>step_at: return
	var weight=clampf(inverse_lerp(tracks[0][0],tracks[1][0],step_at),0.,1.)
	var trail: Vector3=tracks[0][1].lerp(tracks[1][1],weight)
	if pos.distance_to(trail)<minimum: trail=tracks[0][1]
	if not figure.visible:
		if stage==0 and pos.z<sill.z+1.19 and pos.distance_to(sill)<1.6: return
		# Stopped barely outside, or loaded a checkpoint on the doorstep.
		# Put the still figure against the glass, clear of the swinging door.
		if stage==0 and pos.distance_to(trail)<1.16 and now-last_walk>.27 and pos.distance_to(sill)<3.2:
			trail=sill+Vector3(-1.35 if pos.x>sill.x else 1.35,0.,.53)
			trail.y=pos.y
		if pos.distance_to(trail)<1.05 or watching(p,trail): return
		if not c.game.clear_line(p.camera.global_position,trail+Vector3.UP*1.5): return
		figure.global_position=trail; figure.show(); appeared=now
		c.game.sound.spatial("step_wet",trail+Vector3.UP*.08,-10.)
		extra=1
	if watching(p,figure.global_position):
		stand(); seen_at=now
		return
	if now-appeared>10. or pos.distance_to(figure.global_position)>18.:
		retire(); return
	# Only walk along a traversed segment. Never run a gait into the
	# door, through a corner, or in place once the resident has stopped.
	var before=figure.global_position
	if pos.distance_to(trail)>minimum and c.game.clear_line(before+Vector3.UP,trail+Vector3.UP):
		# If they stopped right at the sill, step out from beside the
		# glass onto their path instead of snapping to it or getting left behind.
		figure.global_position=before.move_toward(trail,delta*6.4)
	figure.moving=figure.global_position.distance_squared_to(before)>.000002
	figure.locomotion="idle"
	var direction=pos-figure.global_position
	figure.rotation.y=atan2(direction.x,direction.z)
	if extra==1 and now-appeared>.41:
		c.game.sound.spatial("step_scrape",figure.global_position+Vector3.UP*.08,-12.)
		extra=2
	elif extra==2 and now-last_walk>.32 and now-appeared>.89:
		c.game.sound.spatial("lung_drag",figure.global_position+Vector3.UP*1.47,-16.)
		extra=3
