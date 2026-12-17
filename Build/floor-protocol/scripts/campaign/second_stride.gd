extends RefCounted
## A private afterimage, not a second hostile NPC. Store a few seconds of
## actual ground travel, never a nav route. Stopping leaves the last few
## contacts hanging in the street. No collider, roster entry or damage.
const Avatar=preload("res://scripts/staff_avatar.gd")
const Rhythm=preload("res://scripts/campaign/drum_rhythm.gd")
const DELAYS=[1.86,.82]
const APPROACH=[10.,36.]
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
		skeleton.set_bone_global_pose(head,pose)

func reset():
	if is_instance_valid(palm): palm.queue_free()
	palm=null; pressed=-1.
	if is_instance_valid(figure): figure.queue_free()
	figure=null; sound=null; bend=null
	tracks.clear(); contacts.clear()
	last=Vector3.INF; stage=0; travel=0.; left_shop=false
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
	if stage>=2 or p.crouching: return
	# Input held against a wall and a discontinuous reset are not footsteps.
	if last.is_finite():
		var gap=p.global_position.distance_to(last)
		if gap<.22: return
		if gap>4.8: tracks.clear(); contacts.clear(); travel=0.
		else: travel+=gap
	last=p.global_position
	if not left_shop or seen_at>=0. or travel<APPROACH[stage]: return
	contacts.append([now,p.global_position,sample])

func retire():
	stage+=1; figure.hide(); figure.moving=false; sound.stop()
	appeared=-1.; seen_at=-1.; away=0.; played=0; travel=0.
	if is_instance_valid(bend): bend.tilt=0.
	tracks.clear(); contacts.clear()

func watching(p,at: Vector3) -> bool:
	var head=at+Vector3.UP*1.63
	return (p.camera.is_position_in_frustum(head) or p.camera.is_position_in_frustum(at+Vector3.UP*.83)) and p.game.clear_line(p.camera.global_position,head)

func tick(w,p,delta: float):
	var c=w.c; var f=c.public.five_day
	if f.event!="D2-03" or f.done.has("register") or not is_instance_valid(p):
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
	if not left_shop:
		if travel<APPROACH[0] or pos.distance_to(c.targets.five_laundry_exit.global_position)<10.: return
		left_shop=true; build(w)
	if not is_instance_valid(figure): return
	if c.game.ui_block or not c.game.pointer.gameplay() or p.camera!=p.get_viewport().get_camera_3d():
		contacts.clear(); tracks.clear()
		return
	if seen_at>=0.:
		var age=now-seen_at
		away=0. if watching(p,figure.global_position) else away+delta
		if away>.22:
			retire(); return
		if is_instance_valid(bend): bend.tilt=(.47 if stage==0 else -.69)*smoothstep(.12,.95,age)
		if played<pattern.size() and age>=pattern[played]:
			sound.play()
			if stage==1:
				if played==0:
					var ward=c.map.get_node_or_null("Buildings/B01/WardRails")
					if ward: palm=ward.impression(figure.global_position)
				pressed=now
			played+=1
		return
	if travel<APPROACH[stage]: return
	var delay=DELAYS[stage]
	if tracks.is_empty() or now-float(tracks.back()[0])>=.04:
		tracks.append([now,pos])
	while tracks.size()>1 and float(tracks[1][0])<=now-delay: tracks.pop_front()
	var step_at=now-delay
	while not contacts.is_empty() and float(contacts.front()[0])<=step_at:
		var hit=contacts.pop_front()
		if step_at-float(hit[0])>.16 or pos.distance_to(hit[1])<1.3: continue
		c.game.sound.spatial(hit[2],hit[1]+Vector3.UP*.1,-15. if stage==0 else -18.)
		echoed+=1
	if tracks.size()<2 or float(tracks[0][0])>step_at: return
	var weight=inverse_lerp(float(tracks[0][0]),float(tracks[1][0]),step_at)
	var trail: Vector3=tracks[0][1].lerp(tracks[1][1],weight)
	var minimum=3.8 if stage==0 else 2.05
	if not figure.visible:
		if pos.distance_to(trail)<minimum or watching(p,trail): return
		figure.global_position=trail; figure.show(); appeared=now
	if watching(p,figure.global_position):
		figure.moving=false; seen_at=now
		return
	if now-appeared>9. or pos.distance_to(figure.global_position)>18.:
		retire(); return
	# Never walk through the resident when they stop, double back or crouch.
	var before=figure.global_position
	if pos.distance_to(trail)>minimum and trail.distance_to(before)<1.25 and c.game.clear_line(before+Vector3.UP,trail+Vector3.UP):
		figure.global_position=trail
	figure.moving=figure.global_position.distance_squared_to(before)>.00005
	var direction=pos-figure.global_position
	figure.rotation.y=atan2(direction.x,direction.z)
