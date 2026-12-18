extends "res://scripts/actor_equipment.gd"
## A visual offer, never an exchange: the real carton stays with its
## carrier until the host accepts a drop or storage. Yield both arms to
## the existing invitation contact, walk and pursuit animations.
const Cast=preload("res://scripts/campaign/casting_surface.gd")
const CORD=Color("a52e21")
var extend_to=0.
var reach=0.
var released=false
var show_key=false
var rung=false
var gripped=false
var delay=-1.
var pair: AudioStreamPlayer3D
var band: MeshInstance3D
var pendant: MeshInstance3D

func attach(avatar):
	actor=avatar
	rig=avatar.skeleton
	for side in ["left","right"]:
		var arm={}
		for i in rig.get_bone_count():
			var tag=avatar.Motion.tag(rig.get_bone_name(i))
			if tag.begins_with(side+"_"): arm[tag.trim_prefix(side+"_")]=i
		if arm.has("arm") and arm.has("forearm") and arm.has("hand"): chains[side]=arm
	influence=0.
	rig.add_child(self)
	name="EmptyHands"
	process_priority=178
	if chains.size()!=2: return
	# A red knot above the hand and two keys on a small brass ring.
	var loop=Cast.new()
	for y in [-.005,.003]:
		loop.turn(Vector3(0,y,0),[Vector2(.035,-.003),Vector2(.039,0),Vector2(.035,.004)],CORD,Cast.PAINT,18)
	loop.box(Vector3(0,0,.04),Vector3(.016,.017,.014),CORD,Cast.PAINT)
	band=loop.attach(actor,"RedKnot")
	var brass=Cast.new()
	brass.turn(Vector3.ZERO,[Vector2(.018,-.002),Vector2(.021,.001),Vector2(.017,.003),Vector2(.015,0),Vector2(.018,-.002)],Color.WHITE,Cast.COPPER,18,Cast.FACE)
	for i in 2:
		brass.pose=Transform3D(Basis(Vector3.BACK,.21 if i else -.22),Vector3(0,-.027,.005 if i else -.005))
		var finish=Cast.ZINC if i else Cast.COPPER
		brass.turn(Vector3.ZERO,[Vector2(.015,-.002),Vector2(.015,.002),Vector2(.005,.002),Vector2(.005,-.002),Vector2(.015,-.002)],Color.WHITE,finish,14,Cast.FACE)
		brass.box(Vector3(0,-.034,0),Vector3(.009,.049,.0038),Color.WHITE,finish)
		for j in 3:
			brass.box(Vector3(.005,-.037-j*.009,0),Vector3(.014 if j!=1 else .009,.005,.004),Color.WHITE,finish)
	pendant=brass.attach(actor,"Keys101")
	band.hide(); pendant.hide()
	pair=AudioStreamPlayer3D.new()
	pair.stream=preload("res://assets/five-day/authored/laundry-bolt.wav")
	pair.bus="SFX"; pair.volume_db=-19.
	pair.unit_size=3.; pair.max_distance=12.
	pair.max_polyphony=2
	pendant.add_child(pair)
	rig.skeleton_updated.connect(hand_frame)

func cue(toward: float,letting_go: bool,nearby: bool,phase: String):
	# Let the same key ring locate the hand even outside the field of view.
	if nearby and is_instance_valid(pair) and ((phase=="holding" and not gripped) or (gripped and phase=="released")):
		pair.pitch_scale=1.22 if gripped else .96
		pair.play()
	gripped=phase=="holding"
	show_key=nearby
	released=letting_go
	extend_to=toward if not released else 0.

func _process(delta: float):
	if not is_instance_valid(pair): return
	reach=move_toward(reach,extend_to,delta*(5.5 if released else 1.06))
	influence=smoothstep(.0,.84,reach)
	if reach<=0.:
		if not show_key: band.hide(); pendant.hide()
		delay=-1.
		return
	if not rung and reach>.68:
		rung=true; delay=.106
		pair.pitch_scale=1.66; pair.play()
	elif delay>=0.:
		delay-=delta
		if delay<0.:
			pair.pitch_scale=1.96; pair.play()

func _process_modification_with_delta(_delta: float):
	if reach<=0. or chains.size()!=2: return
	hand_error=0.
	for side in chains:
		var chain=chains[side]
		var shoulder=world_pose(chain.arm).origin
		var sense=signf(actor.to_local(shoulder).x)
		var distance=.34+reach*.082
		var target=shoulder+actor.global_basis*Vector3(sense*.041,-.243+reach*.062,distance)
		solve(side,target)

func hand_frame():
	# Read the blended hand after all other modifiers, including the grip.
	# The ring hangs vertically instead of twisting with the forearm roll.
	if not show_key or not actor.visible: return
	var arm=chains.right
	var wrist=world_pose(arm.hand).origin
	var axis=(wrist-world_pose(arm.forearm).origin).normalized()
	var side=actor.global_basis.x
	if actor.to_local(wrist).x<0: side=-side
	var along=axis.cross(side)
	if along.length_squared()<.001: return
	along=along.normalized()
	var knot=along.cross(axis)
	band.global_transform=Transform3D(Basis(along,axis,knot),wrist-axis*.037)
	var hang=band.global_position+knot*.045-Vector3.UP*.016
	var swing=sin(reach*PI)*.55+sin(actor.clock*2.53)*.075
	pendant.global_transform=Transform3D(actor.global_basis.orthonormalized()*Basis(Vector3.RIGHT,swing),hang)
	band.show(); pendant.show()
