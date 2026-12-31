extends AudioListener3D
## Only the local player has ears. A camera boom, rear lens or head tilt
## must not change the listener's distance to a stationary sound.

# At the project's 0.5 global pan, even a source hard to one side keeps
# 82% of the near channel's amplitude in the other ear. A wider spread
# across surround speakers keeps the front pair audible for rear sources.
static func steady_pan() -> float:
	return .36 if AudioServer.get_speaker_mode()==AudioServer.SPEAKER_MODE_STEREO else .12

func _ready():
	# Update before 3D players sample the viewport in their physics callbacks.
	process_physics_priority=-1
	sync_view()

static func position_for(p) -> Vector3:
	var ear=p.get("hearing")
	if is_instance_valid(ear): return ear.ear_position()
	var camera=p.get("camera")
	return camera.global_position if is_instance_valid(camera) else p.global_position+Vector3.UP*1.6

# Spatial effects are culled before Godot mixes them. Match sync_view():
# an observer or device lens takes over, but a chase boom never moves
# the rider's ears. Physical interactions still use position_for().
static func spatial_origin(p) -> Vector3:
	if p.is_inside_tree():
		var lens=p.get_viewport().get_camera_3d()
		if is_instance_valid(lens) and lens!=p.get("camera"): return lens.global_position
	return position_for(p)

func ear_position() -> Vector3:
	var p=get_parent()
	if p.traversing and is_instance_valid(p.game.campaign) and p.game.campaign.active:
		var ride=p.game.campaign.rides.riders.get(p.peer_id)
		if ride!=null:
			# The exhaust moves with the interpolated shell; bike motors
			# live on the physics body. Use the same frame as each emitter.
			var frame=ride.v.model if ride.v.car else ride.v.body
			return frame.to_global(ride.cabin.eye)
	if p.perch.active():
		return p.global_position+Vector3.UP*(2.28 if p.perch.rider else 1.59)
	if p.dev_third_person: return p.global_position+Vector3.UP*1.64
	return p.global_position+Vector3.UP*p.camera.position.y

func sync_view():
	var camera: Camera3D=get_parent().camera
	if not camera.current:
		# Spectating and scripted cameras keep their own listening point.
		if is_current(): clear_current()
		return
	var right=camera.global_basis.x.slide(Vector3.UP).normalized()
	if right.is_zero_approx(): right=get_parent().global_basis.x
	var pose=Transform3D(Basis(right,Vector3.UP,right.cross(Vector3.UP)),ear_position())
	if global_transform!=pose: global_transform=pose
	if not is_current(): make_current()

func _physics_process(_delta: float):
	sync_view()
