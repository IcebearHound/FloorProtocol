extends RefCounted
## Fitted in moving metal coordinates (+Z out of the leaf), reflected once
## as a left view hand. Neither the camera nor the door motor follows us.
const LEVER="Fitting/Lever"
const ROUND="Fitting/Round"
const KNOB="Fitting/Knob"
const REVERSE="Fitting/FarRim"
const PANEL="Fitting/Panel"
const PULL="Fitting/Pull"
const UPRIGHT="Fitting/UPRIGHT"
const CATCH="Fitting/CATCH"
const BOLT="Fitting/BOLT"
const STOP="Fitting/STOP"
const GATE="Fitting/GATE"
const MIRROR=Transform3D(Basis.FLIP_X,Vector3.ZERO)
const DIGITS=["Index","Middle","Ring","Little","Thumb"]
const LINKS=["Base","Mid","Tip"]
# Rotation vectors (radians) for the two equal halves of each field_hand
# roll/link pair. The flat foyer lever and turned porcelain/wood spindles
# differ by several mm at the distal pads.
const HANDLE=[
	Vector3(-.70446,-.09040,-.14839),Vector3(-.11845,-.03086,-.00732),Vector3(-.50730,-.11933,-.01016),
	Vector3(-.73474,-.01012,-.02991),Vector3(-.23586,-.02488,-.01247),Vector3(-.55035,-.04474,.02365),
	Vector3(-.68186,-.01835,.06183),Vector3(-.29770,.00972,.02048),Vector3(-.44991,.00800,.05096),
	Vector3(-.52809,-.00737,.20958),Vector3(-.38363,.14030,.12143),Vector3(-.27826,.07507,.03418),
	Vector3(-.10341,-.47074,.21737),Vector3(-.45326,-.23826,-.80790),Vector3(-.04298,-.23576,-.21159)]
const BAR=[
	Vector3(-.70256,-.09035,-.14838),Vector3(-.11757,-.03084,-.00732),Vector3(-.5073,-.11933,-.01016),
	Vector3(-.71405,-.01004,-.03013),Vector3(-.22246,-.02479,-.01248),Vector3(-.55035,-.04474,.02365),
	Vector3(-.6745,-.01842,.0617),Vector3(-.29054,.00967,.02043),Vector3(-.44905,.008,.05095),
	Vector3(-.52836,-.00735,.2096),Vector3(-.38448,.14033,.12145),Vector3(-.27844,.07508,.03418),
	Vector3(-.09682,-.4688,.22035),Vector3(-.4507,-.23879,-.80742),Vector3(-.04283,-.23573,-.21157)]
# Two approaches to the same cap, not two hands. Choose the working
# rim before moving. Thumb opposes index and middle below the crown.
const PINCH=[
	Vector3(-.29476,-.06311,-.2727),Vector3(-.3836,-.1175,-.03502),Vector3(-.48591,-.10202,-.00408),
	Vector3(-.40426,.04477,.20662),Vector3(-.62009,-.0511,.03304),Vector3(-.3382,-.06478,.0103),
	Vector3(-.36834,-.07135,.06374),Vector3(-.52356,.02068,.05979),Vector3(-.58442,.00938,.06688),
	Vector3(-.22851,-.10191,.21855),Vector3(-.42539,.16665,.14826),Vector3(-.41868,.12765,.0807),
	Vector3(.105,-.67062,.47434),Vector3(-.07492,-.14372,-.12676),Vector3(-.02679,-.04891,-.10652)]
const FAR_RIM=[
	Vector3(-.16187,.00536,-.13798),Vector3(-.29845,-.07839,-.01906),Vector3(-.43526,-.09674,.00012),
	Vector3(-.2464,-.03112,.03425),Vector3(-.44784,-.04084,-.01203),Vector3(-.42304,-.03507,.02433),
	Vector3(-.27018,-.06908,.0599),Vector3(-.48417,.02211,.05652),Vector3(-.58784,.01026,.06765),
	Vector3(-.24217,-.11746,.20533),Vector3(-.41913,.1515,.14084),Vector3(-.41246,.12197,.07582),
	Vector3(.23943,-.66433,.53506),Vector3(-.18195,-.29046,-.33243),Vector3(-.05438,-.06438,-.14448)]
# Shallow 16 mm cabinet rail and five open pads against an unhandled stile.
const SLIM=[
	Vector3(-.26768,.0061,-.13385),Vector3(-.36416,-.07865,-.01855),Vector3(-.43193,-.09654,.00026),
	Vector3(-.24235,-.03268,.03417),Vector3(-.46218,-.04404,-.01256),Vector3(-.40943,-.03502,.02378),
	Vector3(-.26782,-.06838,.06079),Vector3(-.48378,.02328,.05668),Vector3(-.58827,.01036,.06772),
	Vector3(-.2456,-.11814,.20422),Vector3(-.4224,.15069,.14068),Vector3(-.41294,.1219,.07575),
	Vector3(.22177,-.71622,.37886),Vector3(-.12978,-.24244,-.24243),Vector3(-.0271,-.04791,-.12647)]
const BRACE=[
	Vector3(-.10203,-.00063,-.13929),Vector3(-.04785,-.00055,.00009),Vector3(-.03968,-.00012,.00001),
	Vector3(-.06506,.00006,-.03513),Vector3(-.05152,.00005,-.00002),Vector3(-.073,.00002,0),
	Vector3(-.0435,.00023,.06461),Vector3(-.06304,.00008,-.00003),Vector3(-.04604,.00005,0),
	Vector3(-.07239,-.00018,.12982),Vector3(-.07754,-.0001,-.00004),Vector3(-.07913,-.00003,0),
	Vector3(.22941,-.28296,.3162),Vector3(-.12108,-.13789,-.32095),Vector3(-.10193,-.01923,-.0033)]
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
# Section of the security pull, hatch crosspiece, vertical bolt and two
# grades of knurled gate bar. Origins are on the bore, not the marker face.
const BOOTH=[
	Vector3(-.53936,-.08803,-.14994),Vector3(-.06462,-.02861,-.00702),Vector3(-.50211,-.11932,-.01016),
	Vector3(-.56911,-.0107,-.03343),Vector3(-.12331,-.02422,-.01307),Vector3(-.52765,-.04447,.0236),
	Vector3(-.53685,-.02044,.05448),Vector3(-.14618,.00899,.01888),Vector3(-.41422,.00797,.05075),
	Vector3(-.38858,-.01334,.19279),Vector3(-.27021,.13678,.11771),Vector3(-.25888,.07517,.03421),
	Vector3(-.18167,-.44056,.33076),Vector3(-.49731,-.23954,-.85312),Vector3(-.0593,-.23703,-.21885)]
const CROSS=[
	Vector3(-.53095,-.08781,-.15009),Vector3(-.06301,-.02845,-.00701),Vector3(-.50211,-.11932,-.01016),
	Vector3(-.56152,-.0111,-.034),Vector3(-.1164,-.0241,-.01342),Vector3(-.52607,-.04439,.02348),
	Vector3(-.53027,-.02097,.05377),Vector3(-.14319,.00874,.01839),Vector3(-.41319,.00787,.05058),
	Vector3(-.38085,-.01388,.19199),Vector3(-.26655,.13648,.11743),Vector3(-.25881,.07513,.03415),
	Vector3(-.21335,-.43239,.34901),Vector3(-.50615,-.23198,-.84645),Vector3(-.05784,-.2384,-.21806)]
const RIBBED=[
	Vector3(-.54797,-.088,-.15022),Vector3(-.08304,-.02868,-.00705),Vector3(-.50608,-.11936,-.01016),
	Vector3(-.56641,-.01108,-.03393),Vector3(-.12286,-.02412,-.01341),Vector3(-.52735,-.04439,.02348),
	Vector3(-.53257,-.02094,.05386),Vector3(-.14622,.00876,.01842),Vector3(-.41388,.00788,.05058),
	Vector3(-.41057,-.01298,.19387),Vector3(-.2996,.13714,.11794),Vector3(-.26691,.07535,.03422),
	Vector3(-.18022,-.44586,.32966),Vector3(-.49211,-.2317,-.83947),Vector3(-.05755,-.23882,-.2179)]
const STOPPER=[
	Vector3(-.54958,-.08801,-.15021),Vector3(-.0843,-.02869,-.00705),Vector3(-.50614,-.11935,-.01016),
	Vector3(-.53686,-.01107,-.03424),Vector3(-.09659,-.02404,-.01347),Vector3(-.52551,-.0444,.02348),
	Vector3(-.49902,-.02111,.05284),Vector3(-.11909,.00876,.01825),Vector3(-.41056,.0079,.05057),
	Vector3(-.42936,-.01268,.19462),Vector3(-.3098,.13717,.11799),Vector3(-.26812,.07532,.0342),
	Vector3(-.1843,-.4413,.33347),Vector3(-.49583,-.23554,-.84354),Vector3(-.0575,-.23894,-.2179)]
const YOKE=[
	Vector3(-.55134,-.08801,-.1502),Vector3(-.08534,-.02869,-.00704),Vector3(-.50601,-.11934,-.01016),
	Vector3(-.52747,-.01104,-.03432),Vector3(-.08914,-.02401,-.01348),Vector3(-.52539,-.0444,.02347),
	Vector3(-.48879,-.02113,.05257),Vector3(-.1118,.00878,.01821),Vector3(-.40995,.00792,.05057),
	Vector3(-.43519,-.01261,.19481),Vector3(-.31198,.13714,.11797),Vector3(-.26813,.07529,.03419),
	Vector3(-.18441,-.44075,.33381),Vector3(-.49614,-.23604,-.844),Vector3(-.05749,-.23895,-.2179)]
const POSES={
	UPRIGHT:[Vector3(0,-0.004592,0.085638),Vector3(-0.931252,0.059619,0.051947),BOOTH,UNHOOK],
	CATCH:[Vector3(0,-0.002521,0.087085),Vector3(-0.908997,0.054588,0.071489),CROSS,UNHOOK],
	BOLT:[Vector3(0,0.001496,0.087505),Vector3(-0.868487,0.045719,0.057231),RIBBED,UNHOOK],
	STOP:[Vector3(0,0.01387,0.105435),Vector3(-0.722015,0.052812,0.05239),STOPPER,UNHOOK],
	GATE:[Vector3(0,0.017576,0.114156),Vector3(-0.672185,0.054168,0.050583),YOKE,UNHOOK],
	LEVER:[Vector3(0,-.008526,.081923),Vector3(-.96,0,0),HANDLE,UNHOOK],
	ROUND:[Vector3(0,-.008555,.081825),Vector3(-.96144,.00450,.00216),BAR,UNHOOK],
	KNOB:[Vector3(.075124,-.087886,.052898),Vector3(-.16547,.72622,-.11427),PINCH,SPREAD],
	REVERSE:[Vector3(.026424,-.060830,.099061),Vector3(-.45070,-.25523,.02945),FAR_RIM,SPREAD],
	PULL:[Vector3(.025626,-.068686,.090074),Vector3(-.35877,-.13905,.10007),SLIM,SPREAD],
	PANEL:[Vector3(.038,-.131,.045045),Vector3(-.04572,-.03855,.30989),BRACE,SPREAD]
}
var clip=""
var face=Basis.IDENTITY
var pull=false
var seat=Transform3D.IDENTITY
var posed=false
var extended
var dressed
var release_at=.203
const RETURN=.25
var unloading=false
var start_aim=Transform3D.IDENTITY
var start_curl=-1.
var last_aim=Transform3D.IDENTITY
var last_curl=0.

# Run after the leaf and return spring, in the *same* process-group queue
# as Skeleton3D. A regular call_deferred runs after that queue has drained:
# the model root moves this frame but the renderer keeps the previous skin.
class AfterLeaf extends Node:
	func solve(job: Callable):
		job.call()

var after_leaf: AfterLeaf

static func turn(v: Vector3) -> Quaternion:
	return Quaternion(v.normalized(),v.length())

# Only construct the requested track, once per hand. No scene-wide changes
# to Clutch (tools, loose stock and passenger grips share that resource).
static func install(poses: AnimationPlayer,key: String):
	var tracks={}
	for i in DIGITS.size():
		for j in LINKS.size(): tracks[DIGITS[i]+LINKS[j]]=i*3+j
	var pose=POSES[key]
	var anim: Animation=poses.get_animation(&"Clutch").duplicate()
	for i in anim.get_track_count():
		var path=anim.track_get_path(i)
		if not path.get_subname_count(): continue
		var bone=str(path.get_subname(0)).trim_suffix("Roll")
		var type=anim.track_get_type(i)
		if bone=="Socket":
			for k in anim.track_get_key_count(i):
				if type==Animation.TYPE_POSITION_3D: anim.track_set_key_value(i,k,pose[0])
				if type==Animation.TYPE_ROTATION_3D: anim.track_set_key_value(i,k,turn(pose[1]))
		elif type==Animation.TYPE_ROTATION_3D and tracks.has(bone):
			var index=tracks[bone]
			for k in anim.track_get_key_count(i):
				var t=anim.track_get_key_time(i,k)/anim.length
				# For a push the relaxed fingers curl on the way in, then flatten.
				var spread=pose[3][index]*(-.64 if key==PANEL else 1.)
				anim.track_set_key_value(i,k,turn(pose[2][index]+spread*(1.-t)))
	if not poses.has_animation_library(&"Fitting"):
		poses.add_animation_library(&"Fitting",AnimationLibrary.new())
	poses.get_animation_library(&"Fitting").add_animation(key.get_slice("/",1),anim)

func reset():
	if dressed!=null and is_instance_valid(dressed.rig): dressed.restore_sleeve()
	dressed=null
	if extended!=null and is_instance_valid(extended.rig):
		extended.rig.set_bone_pose_scale(extended.sleeve,Vector3.ONE)
	extended=null; clip=""; posed=false; release_at=.203
	unloading=false; start_curl=-1.; pull=false

func draw(view,reach):
	view.fit_hand(view.player.equipment)
	var palm=view.driver_hand
	if not is_instance_valid(palm.model): palm.build(view.player)
	palm.model.hide()
	palm.match_sleeve(view.hand)
	# The right-hand item gets its own transform later in bind_sleeve.
	view.hand.model.hide()
	if not palm.poses.has_animation(clip): install(palm.poses,clip)
	view.player.held_arms.show()
	if not is_instance_valid(after_leaf):
		after_leaf=AfterLeaf.new()
		palm.model.add_child(after_leaf)
	after_leaf.call_deferred_thread_group(&"solve",fit.bind(view,reach,palm,reach.part,reach.age))

func fit(view,reach,palm,part,age: float):
	if clip.is_empty() or reach.age!=age or not is_instance_valid(part) or reach.part!=part or not part.is_inside_tree() or not is_instance_valid(palm.model): return
	var cam=view.player.camera
	var focal=cam.get_camera_projection().y.y
	var plane=Vector3(0,1,-1./focal).normalized()
	var pose=POSES[clip]
	if reach.swing!=null:
		fit_lever(view,reach,palm,part,age,plane,pose)
		return
	if age<=release_at+.093 or not posed:
		var hardware=Transform3D(part.global_basis.orthonormalized()*face,part.to_global(reach.center))
		var next=MIRROR*cam.get_camera_transform().affine_inverse()*hardware*MIRROR
		var distance=plane.dot(next*pose[0])
		var facing=next.basis.z.dot(-next.origin.normalized())
		# Release on the approaching grazing angle, never chase the back
		# of a swinging door. A distant accepted E is not arm extension.
		if not posed and (distance>.76 or -next.origin.z<.15 or -next.origin.z>1.78):
			reach.finish(); return
		# A closing mirror is coming IN from edge-on. Its pads should
		# load as the front turns into view, not release at first touch.
		if not reach.stroke and age>.103 and ((facing<.22 and not reach.closing_storage) or distance>.66 or -next.origin.z<.32):
			release_at=minf(release_at,age)
		# No frozen intermediate pose: follow the actual new transform
		# until the pads open. Never show a closed fist at the old point.
		seat=next
		posed=true
	var extend=smoothstep(0.,.084,age)
	var retract=smoothstep(release_at+.069,reach.LIFE,age)
	var travel=extend*(1.-retract)
	var close=smoothstep(.045,.105,age)*(1.-smoothstep(release_at,release_at+.067,age))
	var curl=close+.30*(1.-smoothstep(0.,.047,age))+.27*smoothstep(.327,.41,age)
	var loose=1.-close
	var lever=clip in [LEVER,ROUND,UPRIGHT,CATCH,BOLT,STOP,GATE]
	# Lift the hooked pads over a lever. Clear a knob along its normal
	# first; rolling about the bore during release would shear the thumb.
	var clearance=Vector3(0,.023,.047)*loose*loose if lever else Vector3(0,0,.049)*loose
	var aim=seat.translated_local(clearance)
	var unwind=1.-travel
	var wrist=aim*pose[0]
	var rest=Vector3(.314,-.59,-.26)
	wrist=rest.lerp(wrist,travel)+Vector3(.061,.004,.082)*sin(PI*travel)
	var neutral=Basis.from_euler(Vector3(-.46,.22,.32))*Basis(turn(pose[1])).inverse()
	aim.basis=aim.basis.slerp(neutral,unwind)
	aim.origin=wrist-aim.basis*pose[0]
	palm.pose_grip(aim,clip,curl)
	if not sleeve(palm,plane):
		reach.finish(); return
	present(view,reach,palm,aim,wrist)

func present(view,reach,palm,aim: Transform3D,wrist: Vector3):
	view.driver_error=palm.bone_pose(palm.wrist).origin.distance_to(wrist)
	if reach.stroke: view.grip_error=view.driver_error
	var focal=view.player.camera.get_camera_projection().y.y
	var ratio=focal/view.view_camera.get_camera_projection().y.y
	var project=Transform3D(Basis.from_scale(Vector3(ratio,ratio,1.)),Vector3.ZERO)
	# Only very distant jamb interactions exceed the equipment far plane.
	# A uniform eye-space rescale preserves every projected contact pixel.
	if -aim.origin.z>2.6: project.basis=project.basis.scaled(Vector3.ONE*(2.6/-aim.origin.z))
	palm.model.global_transform=view.view_camera.get_camera_transform()*project*MIRROR*aim
	palm.model.show()

# A committed swing has a distinct reach, loaded arc and follow-through.
# Solve in the spring frame, after both the leaf and the lever have moved.
# In particular an incoming handle is farthest and most oblique on frame 1.
func fit_lever(view,reach,palm,part: Node3D,age: float,plane: Vector3,pose: Array):
	var eye=view.player.camera.get_camera_transform().affine_inverse()
	if age<release_at+.078 or not posed:
		var metal=Transform3D(part.global_basis.orthonormalized()*face,part.to_global(reach.center))
		var next=MIRROR*eye*metal*MIRROR
		if -next.origin.z<.14:
			reach.finish(); return
		var incidence=next.basis.z.dot(-next.origin.normalized())
		if age>reach.swing.TAKE_UP and age<release_at and incidence<.035:
			# Release a departing face before the wrist wraps through the
			# slab. Never reject an approaching face for being edge-on.
			if reach.swing.opening or (incidence<-.04 and incidence<seat.basis.z.dot(-seat.origin.normalized())):
				unloading=true
				release_at=age
		seat=next
		posed=true
	var returning=age>release_at
	var lift=smoothstep(0.,.168,age)
	var lower=smoothstep(release_at+.052,release_at+RETURN,age)
	var travel=lift*(1.-lower)
	var load_grip=smoothstep(.102,.194,age)
	if start_curl>=0.: load_grip=lerpf(start_curl,1.,load_grip)
	var pressure=load_grip*(1.-smoothstep(release_at,release_at+.082,age))
	var curl=pressure+.24*smoothstep(.34,1.,lower)
	if start_curl<0.: curl+=.24*(1.-smoothstep(0.,.087,age))
	var loose=1.-pressure
	var aim=seat.translated_local(Vector3(0,.031,.061)*loose*loose)
	# Hook lower for the return stroke. Roll about the bore itself; the
	# clearance vector and the face test still belong to the door panel.
	if pull: aim.basis*=Basis(Vector3.RIGHT,.49)
	var neutral=Basis.from_euler(Vector3(-.57,.21,.34))*Basis(turn(pose[1])).inverse()
	var wrist=aim*pose[0]
	if start_curl>=0. and age<.194:
		# A reversal while loaded keeps the same grasp; a reversal halfway
		# through withdrawal turns the wrist around from that exact pose.
		wrist=(start_aim*pose[0]).lerp(wrist,lift)
		aim.basis=start_aim.basis.slerp(aim.basis,lift)
		travel=lerpf(start_curl,1.,lift)
	else:
		var rest=Vector3(.277,-.465,-.345)
		# Ease the projected path too. Linear eye-space motion would put
		# a distant wrist on the handle in the first few pixels of travel.
		var weight=travel*rest.z/lerpf(minf(-.04,wrist.z),rest.z,travel)
		var arc=sin(PI*travel)
		wrist=rest.lerp(wrist,lerpf(travel,weight,.69))
		wrist+=arc*(Vector3(.064,-.018,.105) if returning else Vector3(.073,.061,.037))
		aim.basis=neutral.slerp(aim.basis,travel)
	aim.origin=wrist-aim.basis*pose[0]
	last_aim=aim; last_curl=curl
	palm.pose_grip(aim,clip,curl)
	coat(palm,plane,travel)
	present(view,reach,palm,aim,wrist)

# Counter the forearm at Wrist so fitting the elbow never offsets the pads.
func fold_arm(palm,anchor: Transform3D,direction: Vector3,scale: float) -> Transform3D:
	var fold=Quaternion(Vector3.DOWN,anchor.basis.inverse()*direction)
	var rig=palm.rig
	dressed=palm
	palm.tailored=true
	rig.set_bone_pose_position(palm.forearm,(fold*rig.get_bone_rest(palm.forearm).origin)*scale)
	rig.set_bone_pose_rotation(palm.forearm,fold)
	rig.set_bone_pose_scale(palm.forearm,Vector3.ONE*scale)
	rig.set_bone_pose_rotation(palm.wrist,fold.inverse())
	rig.set_bone_pose_scale(palm.wrist,Vector3.ONE/scale)
	return palm.bone_pose(palm.forearm)

# In the reflected working frame +X is the player's left. Lead the elbow
# out and down, then bring it in as the wrist reaches the lever. The hand
# and forearm retain their lengths even when the door is at full travel.
func coat(palm,plane: Vector3,travel: float):
	palm.fit_coat()
	var anchor=palm.bone_pose(palm.socket)
	var shoulder=Vector3(.32,-.48,-.11)
	var line=(shoulder-anchor.origin).normalized()
	var outside=Vector3(.87,-.83,0.).slide(line).normalized()
	var lead=(line+outside*lerpf(1.08,.72,travel)).normalized()
	# On a distant pull the two arm segments used to project onto one
	# straight line. Lead sideways with the elbow, then tuck it in as the
	# grip approaches the lower edge of the view. Never zoom the camera.
	var reach_out=smoothstep(.46,1.06,plane.dot(anchor.origin)) if pull else 0.
	if reach_out>0.: lead=lead.slerp(Vector3(.78,-.64,.41).normalized(),reach_out)
	var back=-anchor.basis.y
	var direction=back.slerp(lead,minf(1.,.86/maxf(.001,back.angle_to(lead))))
	const LENGTH=1.24
	var elbow=fold_arm(palm,anchor,direction,LENGTH)
	var upper=(shoulder-elbow.origin).normalized()
	var bend=direction.angle_to(upper)
	if bend>1.05: upper=direction.slerp(upper,1.05/bend)
	# Keep the upper hem below the lower frustum edge, with room for
	# the *whole* cross section. Never drop the pose to hide a shortfall.
	var height=maxf(0.,plane.dot(elbow.origin)+.113)
	var drop=clampf(height/.49,0.,.82+.125*reach_out)
	if -upper.dot(plane)<drop:
		upper=upper.slide(plane).normalized()*sqrt(1.-drop*drop)-plane*drop
	var width=1.58+.23*smoothstep(.29,.84,height)+.05*reach_out
	var length=maxf(.49,height/maxf(.01,-upper.dot(plane)))
	var local=elbow.basis.orthonormalized().inverse()*upper
	palm.rig.set_bone_pose_rotation(palm.sleeve,Quaternion(Vector3.DOWN,local))
	palm.rig.set_bone_pose_scale(palm.sleeve,Vector3(width,length/.322,width)/LENGTH)
	if pull:
		# Lean the working arm's projection towards the bore, not the
		# player's camera. The approaching handle takes over continuously
		# at normal reach. Take the excess back out of the upper sleeve so
		# the hem ends just below frame at the new apparent elbow depth.
		var bore=palm.mesh.global_transform
		var lean=clampf(1.-.89/maxf(.89,-bore.origin.z),0.,.54)*smoothstep(.38,.81,plane.dot(anchor.origin))
		var take_in=clampf(plane.dot(bore.origin)*lean/maxf(.01,-upper.dot(plane)),0.,length-.49)
		var tuck=bore.basis.inverse()*upper*take_in
		palm.finish.set_shader_parameter("lever_projection",Vector4(tuck.x,tuck.y,tuck.z,lean))

# The cuff, the folds below it and the back of the elbow all keep their
# cross section. Scale uniformly, counter it at Wrist, and solve the bend
# with a bounded reach instead of stretching the upper sleeve downwards.
func sleeve(palm,plane: Vector3) -> bool:
	var anchor=palm.bone_pose(palm.socket)
	var height=plane.dot(anchor.origin)
	var effort=smoothstep(.46,.72,height)
	var girth=1.21+.13*effort
	var upper=1.25+.15*effort
	var back=-anchor.basis.y
	var rest=Vector3(.39,-.69,.61).normalized().slerp(-plane,.78*effort)
	var direction=back.slerp(rest,minf(.94,.87/maxf(.001,back.angle_to(rest))))
	var rig=palm.rig
	var elbow=fold_arm(palm,anchor,direction,girth)
	var drop=(plane.dot(elbow.origin)+.069)/(.328*upper)
	if drop>=1.: return false
	var shoulder=(Vector3(.28,-.47,.05)-elbow.origin).normalized()
	if clip==KNOB or clip==REVERSE:
		# As the cap comes in, the shoulder target can fold the upper
		# sleeve back across the forearm. Ease that turn from 54 to 65
		# degrees, leaving the elbow, cuff and loaded pads in place.
		var bend=direction.angle_to(shoulder)
		if bend>.94:
			var flex=.94+.19*tanh((bend-.94)/.19)
			shoulder=direction.slerp(shoulder,flex/bend)
	if -shoulder.dot(plane)<drop:
		shoulder=shoulder.slide(plane).normalized()*sqrt(1.-drop*drop)-plane*drop
	var local=elbow.basis.orthonormalized().inverse()*shoulder
	rig.set_bone_pose_rotation(palm.sleeve,Quaternion(Vector3.DOWN,local))
	rig.set_bone_pose_scale(palm.sleeve,Vector3.ONE*(upper/girth))
	return true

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
