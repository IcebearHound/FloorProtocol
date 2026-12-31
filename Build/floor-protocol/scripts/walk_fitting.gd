extends RefCounted
## The foyer spindle and the round louvre pull are smaller than the bars
## used by Clutch. Fit in the moving hardware's metres (+Z out of the
## panel), then match the two projections. Nothing moves the world prop.
const LEVER="Fitting/Lever"
const KNOB="Fitting/Knob"
# Follow the rotating leaf until the distal pads have cleared the cap.
const LET_GO=.252
const MIRROR=Transform3D(Basis.FLIP_X,Vector3.ZERO)
const DIGITS=["Index","Middle","Ring","Little","Thumb"]
const LINKS=["Base","Mid","Tip"]
# Rotation vectors (radians) for the two equal halves of each field_hand
# roll/link pair. Across the 24 mm grip the fingers hook behind the lever
# and the thumb closes on the near side. Only three digits pinch the 56 mm
# knob; the last two fold clear of its face, not into the panel.
const HANDLE=[
	Vector3(-.70446,-.09040,-.14839),Vector3(-.11845,-.03086,-.00732),Vector3(-.50730,-.11933,-.01016),
	Vector3(-.73474,-.01012,-.02991),Vector3(-.23586,-.02488,-.01247),Vector3(-.55035,-.04474,.02365),
	Vector3(-.68186,-.01835,.06183),Vector3(-.29770,.00972,.02048),Vector3(-.44991,.00800,.05096),
	Vector3(-.52809,-.00737,.20958),Vector3(-.38363,.14030,.12143),Vector3(-.27826,.07507,.03418),
	Vector3(-.10341,-.47074,.21737),Vector3(-.45326,-.23826,-.80790),Vector3(-.04298,-.23576,-.21159)]
const PINCH=[
	Vector3(-.13329,.01291,-.11589),Vector3(-.23860,-.06876,-.01620),Vector3(-.41007,-.09470,.00080),
	Vector3(-.21744,-.03147,.02535),Vector3(-.41889,-.03966,-.01291),Vector3(-.41681,-.03427,.02455),
	Vector3(-.27018,-.06908,.05990),Vector3(-.48417,.02211,.05652),Vector3(-.58784,.01026,.06765),
	Vector3(-.24217,-.11746,.20533),Vector3(-.41913,.15150,.14084),Vector3(-.41246,.12197,.07582),
	Vector3(.18818,-.70307,.55376),Vector3(-.27198,-.33503,-.41910),Vector3(-.07062,-.07195,-.15414)]
# Flexion released at full aperture. Fan the bases before the tips cross
# the crown, with less travel at the little finger than at the index.
const UNHOOK=[
	Vector3(.36,0,.105),Vector3(.158,0,0),Vector3(.428,0,0),
	Vector3(.36,0,.015),Vector3(.338,0,0),Vector3(.428,0,0),
	Vector3(.315,0,-.054),Vector3(.315,0,0),Vector3(.36,0,0),
	Vector3(.248,0,-.12),Vector3(.248,0,0),Vector3(.27,0,0),
	Vector3(-.18,-.04,.04),Vector3(.13,0,-.09),Vector3(.08,0,-.03)]
const SPREAD=[
	Vector3(.115,0,-.03),Vector3(.13,0,0),Vector3(.11,0,0),
	Vector3(.13,0,0),Vector3(.16,0,0),Vector3(.13,0,0),
	Vector3(.14,0,0),Vector3(.10,0,0),Vector3(.08,0,0),
	Vector3(.08,0,0),Vector3(.06,0,0),Vector3(.075,0,0),
	Vector3(-.12,.04,.05),Vector3(.08,0,-.04),Vector3(.04,0,-.01)]
var clip=""
var seat=Transform3D.IDENTITY
var posed=false
var extended

static func turn(v: Vector3) -> Quaternion:
	return Quaternion(v.normalized(),v.length())

static func install(poses: AnimationPlayer):
	var tracks={}
	for i in DIGITS.size():
		for j in LINKS.size(): tracks[DIGITS[i]+LINKS[j]]=i*3+j
	var library=AnimationLibrary.new()
	for knob in [false,true]:
		var anim: Animation=poses.get_animation(&"Clutch").duplicate()
		var wrist=Vector3(.049742,-.078660,.078351) if knob else Vector3(0,-.008526,.081923)
		var orientation=turn(Vector3(.63502,-1.65401,1.17898) if knob else Vector3(-.96,0,0))
		for i in anim.get_track_count():
			var path=anim.track_get_path(i)
			if not path.get_subname_count(): continue
			var bone=str(path.get_subname(0)).trim_suffix("Roll")
			var type=anim.track_get_type(i)
			if bone=="Socket":
				for k in anim.track_get_key_count(i):
					if type==Animation.TYPE_POSITION_3D: anim.track_set_key_value(i,k,wrist)
					if type==Animation.TYPE_ROTATION_3D: anim.track_set_key_value(i,k,orientation)
			elif type==Animation.TYPE_ROTATION_3D and tracks.has(bone):
				var index=tracks[bone]
				var closed=PINCH[index] if knob else HANDLE[index]
				var spread=SPREAD[index] if knob else UNHOOK[index]
				for k in anim.track_get_key_count(i):
					var t=anim.track_get_key_time(i,k)/anim.length
					anim.track_set_key_value(i,k,turn(closed+spread*(1.-t)))
		library.add_animation(&"Knob" if knob else &"Lever",anim)
	poses.add_animation_library(&"Fitting",library)

func reset():
	if extended!=null and is_instance_valid(extended.rig):
		extended.rig.set_bone_pose_scale(extended.sleeve,Vector3.ONE)
	extended=null; clip=""; posed=false

func draw(view,reach):
	view.fit_hand(view.player.equipment)
	var palm=view.driver_hand if reach.left else view.hand
	if reach.left:
		if not is_instance_valid(palm.model): palm.build(view.player)
		palm.match_sleeve(view.hand)
		view.hand.model.hide()
	if not palm.poses.has_animation(clip): install(palm.poses)
	palm.model.show()
	view.player.held_arms.show()
	# The leaf motor and the latch spring can tick after the player. Use
	# their final transforms in this idle frame, not the previous frame's UV.
	fit.call_deferred(view,reach,palm,reach.part,reach.age)

func fit(view,reach,palm,part: Node3D,age: float):
	if clip.is_empty() or reach.age!=age or not is_instance_valid(part) or reach.part!=part or not part.is_inside_tree() or not is_instance_valid(palm.model): return
	var cam=view.player.camera
	var knob=clip==KNOB
	var flip=MIRROR if reach.left else Transform3D.IDENTITY
	if age<=LET_GO or not posed:
		var frame=part.global_basis.orthonormalized()
		if reach.center.z<0.: frame*=Basis(Vector3.UP,PI)
		var hardware=Transform3D(frame,part.to_global(reach.center))
		seat=flip*cam.get_camera_transform().affine_inverse()*hardware*flip
		posed=true
	var approach=smoothstep(0.,.071,age)
	var withdraw=smoothstep(.24,reach.LIFE,age)
	var travel=approach*(1.-withdraw)
	var close=smoothstep(.044,.105,age)*(1.-smoothstep(.193,.276,age))
	var curl=close+.32*(1.-smoothstep(.0,.048,age))+.24*smoothstep(.30,.405,age)
	var open=1.-close
	# Clear the lever from above. The knob is approached edge first, with
	# a small supination on the pull. At load the bore is the exact pivot.
	var offset=Vector3(0,-.008,.035) if knob else Vector3(0,.022,.044)
	var aim=seat.translated_local(offset*open*open)
	var rest=Vector3(.29,-.56,-.34)
	aim.origin=rest.lerp(aim.origin,travel)+Vector3(.047,.031,.094)*sin(PI*travel)
	aim.basis*=Basis(Vector3.BACK,(-.19 if knob else .15)*open*(1.-2.*withdraw))
	var error=palm.place(aim,clip,curl,true)
	if reach.left: view.driver_error=error
	else: view.grip_error=error
	var focal=cam.get_camera_projection().y.y
	cover_elbow(palm,Vector3(0,1,-1./focal).normalized())
	# Hardware lives in the walking camera; the arm has a separate depth
	# buffer. Match the entire silhouette, not just the centre pixel.
	var ratio=focal/view.view_camera.get_camera_projection().y.y
	var project=Transform3D(Basis.from_scale(Vector3(ratio,ratio,1.)),Vector3.ZERO)
	# At the very end of interaction range the fitting can outlive the
	# shorter viewmodel far plane. Contract all axes along the same rays.
	if -aim.origin.z>2.6: project.basis*=2.6/-aim.origin.z
	palm.model.global_transform=view.view_camera.get_camera_transform()*project*flip*aim

# A long reach must not drag the pads off the fitting. Only the hidden
# upper sleeve may need extra length to cross the bottom frustum plane.
func cover_elbow(palm,plane: Vector3,radius: float=.069):
	if extended!=null:
		palm.rig.set_bone_pose_scale(palm.sleeve,Vector3.ONE)
		extended=null
	var elbow=palm.bone_pose(palm.forearm)
	var height=plane.dot(elbow.origin)+radius
	var back=-palm.bone_pose(palm.sleeve).basis.y
	if height+plane.dot(back)*.335<=0.: return
	var drop=clampf(height/.335,-.94,.94)
	var shoulder=back.slide(plane).normalized()*sqrt(1.-drop*drop)-plane*drop
	palm.rig.set_bone_pose_rotation(palm.sleeve,Quaternion(Vector3.DOWN,elbow.basis.inverse()*shoulder))
	if height>.335*.94:
		palm.rig.set_bone_pose_scale(palm.sleeve,Vector3(1.,height/(.335*.94),1.))
		extended=palm
