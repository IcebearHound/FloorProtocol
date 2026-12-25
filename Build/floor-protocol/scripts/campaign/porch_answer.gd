extends "res://scripts/campaign/welcome_at_101.gd"
## The neighbour who reached for the parcel has copies on the pavement.
## Each copy makes the same offer, with her same pair of keys. The broadcast
## is already synchronised: no animation player, local timer or second receipt.
var chorus=0
var skull=-1
var shoulder_height=0.
var answered=false

func listen(avatar,voice: int):
	attach(avatar)
	name="Answer101"
	set_process(false)
	chorus=voice
	for i in rig.get_bone_count():
		if avatar.Motion.tag(rig.get_bone_name(i))=="head": skull=i
	if not is_instance_valid(band): return
	# A torn end of the red braid, hanging from the original brass ring.
	var fray=Cast.new()
	for side in [-1.,1.]:
		var strip=Vector3(.007*side,-.012,.012)
		for i in 9:
			var next=strip+Vector3(side*(.002+.002*sin(i*1.2)),-.013,.004*sin(i*.73))
			fray.box((next+strip)*.5,Vector3(.013-i*.0008,.016,.003),CORD if i!=6 else Cast.BELT,Cast.CLOTH,Basis(Vector3.BACK,.19*side))
			strip=next
	fray.attach(pendant,"Braid")

func answer(since: float,idle: bool):
	if not is_instance_valid(band): return
	show_key=idle
	reach=smoothstep(.02,.83,since) if idle else 0.
	influence=reach
	answered=reach>.99
	# Only the existing tracking arms participate. Release them to the
	# actual outdoor chase as soon as the actor leaves her waiting pose.
	if not idle:
		band.hide(); pendant.hide()

func _process_modification_with_delta(_delta: float):
	if reach<=0. or chains.size()!=2: return
	hand_error=0.
	var shoulder=world_pose(chains.right.arm).origin
	var sign_x=signf(actor.to_local(shoulder).x)
	# The head tilts toward the window just as the loaded wrist stops.
	if skull!=-1:
		var frame=world_pose(skull).basis.orthonormalized()
		orient(skull,Basis(actor.global_basis.z.normalized(),sign_x*.168)*frame)
	# Palm held out so the ring clears the lapel and remains silhouetted.
	var motion=sin(reach*PI)
	var offer=Vector3(sign_x*.036,.076+.038*motion,.317+.067*motion)
	solve("right",shoulder+actor.global_basis*offer)
	shoulder_height=world_pose(chains.right.hand).origin.y-shoulder.y
	var other=world_pose(chains.left.arm).origin
	solve("left",other+actor.global_basis*Vector3(sign_x*.119,-.207,.19))
