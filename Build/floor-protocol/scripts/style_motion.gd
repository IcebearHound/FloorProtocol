extends RefCounted
## The 100STYLE Dataset — Ian Mason, CC BY 4.0. See dev/import_100style.py.
## The bank is in actor space (+Z forward, +X anatomical left), in metres
## and rotation vectors. AnimationPlayer only sees the final local tracks.
const BANK=preload("res://assets/motion/100style.tres")
const FRAMES=32
const LEG=.86958
const FORWARD=["walk","run","carry","crouch"]
const GAITS=FORWARD+[
	"walk_back","walk_left","walk_right","run_back","run_left","run_right",
	"carry_back","carry_left","carry_right","crouch_back","crouch_left","crouch_right"
]
const RIDES=["board","bike","pillion"]
const PLANTED=["idle","carry_idle","crouch_idle","jump","land","inspect"]
# 100STYLE contains locomotion, not the game's props or interaction beats.
# The authored layer supplies contact targets and timed gameplay accents.
const LAYERS={
	"seated":"bike","sleep":"relaxed","hide":"relaxed","hide_crouch":"crouch_idle",
	"bag":"slump","bag_hold":"slump","battery":"slump","aid":"slump","tool":"slump",
	"equip":"relaxed","lure":"guard","scan":"inspect",
	"kill":"guard","kill_grab":"guard","kill_rake":"guard","kill_slam":"guard",
	"windup":"guard","attack":"strike","hurt":"guard","stun":"slump","death":"slump",
	"injured_guard":"guard","bandage_patient":"guard","hatch_trapped":"guard",
	"bandage_helper":"slump","interact":"relaxed","offer":"relaxed",
}

static func source(action: String,threat: bool=false) -> String:
	if action=="idle" and threat: return "slump"
	if BANK.has_meta(action): return action
	return LAYERS[action]

static func take(key: String) -> Dictionary:
	return BANK.get_meta(key)

static func sample(curve: PackedVector3Array,phase: float) -> Vector3:
	var at=clampf(phase,0.,1.)*FRAMES
	var i=mini(floori(at),FRAMES-1)
	return curve[i].lerp(curve[i+1],at-i)

static func turn(v: Vector3) -> Quaternion:
	var angle=v.length()
	return Quaternion(v/angle,angle) if angle>.000001 else Quaternion.IDENTITY

static func stride(action: String) -> float:
	return take(action).stride

# Keep the authored wrists on their targets; share the recorded spine arc
# across one-, two- and three-link torso hierarchies.
static func weight(action: String,role: String) -> float:
	if role=="hips" and action not in PLANTED and action not in GAITS and action not in RIDES: return 0.
	var arm=role.ends_with("_arm") or role.ends_with("_forearm") or role.ends_with("_hand")
	if action.begins_with("carry"): return .12 if arm else 1.
	if action.begins_with("crouch"): return .83 if arm else 1.
	if action=="attack": return .46 if arm else .7
	if action=="inspect": return .52 if arm else 1.
	if action in ["seated","bike","pillion"]: return .45 if arm else 1.
	if action in GAITS or action in PLANTED or action=="board": return 1.
	if action in ["hide","hide_crouch"]: return 0. if arm else .08
	if action in ["hurt","stun","death"]: return .3 if arm else .53
	if action=="climb": return .75 if arm else 1.
	if action in ["offer","interact","hatch_trapped","bandage_helper","bandage_patient","injured_guard"]:
		return 0. if arm else .22
	if action.begins_with("kill"): return 0. if arm else .08
	# Bags and tool use have exact wrist targets.
	return 0. if arm else .32

static func anatomy(rig: Skeleton3D,frame: Transform3D,tags: Array) -> Array:
	var legs=[]
	var root=tags.find("hips")
	if root<0: return legs
	var hips=frame*rig.get_bone_global_pose(root).origin
	for prefix in ["left_","right_"]:
		var thigh=tags.find(prefix+"thigh")
		var shin=tags.find(prefix+"shin")
		var foot=tags.find(prefix+"foot")
		if mini(thigh,mini(shin,foot))<0: continue
		var hip=frame*rig.get_bone_global_pose(thigh).origin
		var knee=frame*rig.get_bone_global_pose(shin).origin
		var ankle=frame*rig.get_bone_global_pose(foot).origin
		var upper=knee-hip
		var lower=ankle-knee
		var a=upper.length()
		var b=lower.length()
		if minf(a,b)<.001: continue
		# Older generated skins labelled the negative-X leg "left".
		var side="left_" if hip.x>hips.x else "right_"
		legs.append({"thigh":thigh,"shin":shin,"foot":foot,"side":side,"socket":hip-hips,
			"upper":upper,"lower":lower,"a":a,"b":b,"length":a+b,"target":Vector3.ZERO})
	return legs

static func scale_for(legs: Array) -> float:
	if legs.is_empty(): return 1.
	var total=0.
	for leg in legs: total+=leg.length
	return total/(legs.size()*LEG)

# Two-bone retargeting is done at clip creation, never per rendered frame.
# Fit the captured ankle paths to the actual socket and unequal bone lengths.
# Solve the common pelvis drop before either leg, so neither shoe floats and
# a short leg never stretches. Weapons and scene transforms are not inputs.
static func fit_feet(legs: Array,data: Dictionary,scale_factor: float) -> Dictionary:
	var turns={}
	for leg in legs:
		for joint in [leg.thigh,leg.shin,leg.foot]:
			turns[joint]=[]
	for k in FRAMES+1:
		var hips=turn(data.hips[k])
		var shift: Vector3=data.root[k]*scale_factor
		for leg in legs:
			var socket: Vector3=leg.socket
			var step=Vector3.ZERO
			if data.has(leg.side+"step"): step=data[leg.side+"step"][k]*scale_factor
			var rest: Vector3=leg.upper+leg.lower
			# A bind can already have one foot a quarter metre behind the
			# other. Measured excursions are about the socket, not that split.
			if data.has(leg.side+"step"): rest.z=0.
			var goal: Vector3=rest+step+socket-hips*socket
			goal.x-=shift.x; goal.z-=shift.z
			var reach=leg.length-.002
			var depth=sqrt(maxf(0.,reach*reach-goal.x*goal.x-goal.z*goal.z))
			# Round the transition to a nearly straight knee instead of
			# snapping from flexion to full extension at a heel strike.
			var cap=goal.y+depth
			var margin=maxf(0.,.027-absf(shift.y-cap))
			shift.y=minf(shift.y,cap)-margin*margin/.108
			leg.target=goal
		for leg in legs:
			var goal: Vector3=leg.target-Vector3.UP*shift.y
			var axis=goal.normalized()
			var d=clampf(goal.length(),absf(leg.a-leg.b)+.0001,leg.length-.0001)
			var along=(leg.a*leg.a-leg.b*leg.b+d*d)/(2.*d)
			var pole=Vector3.BACK
			var sole=Quaternion.IDENTITY
			if data.has(leg.side+"knee"):
				var bend: Vector3=data[leg.side+"knee"][k]
				pole.x=clampf(bend.x*5.,-.55,.55)
				sole=turn(data[leg.side+"foot"][k])
			var joint=axis*along+pole.slide(axis).normalized()*sqrt(maxf(0.,leg.a*leg.a-along*along))
			var upper=Quaternion(leg.upper.normalized(),joint.normalized())
			var lower=Quaternion((upper*leg.lower).normalized(),(goal-joint).normalized())*upper
			turns[leg.thigh].append(hips.inverse()*upper)
			turns[leg.shin].append(upper.inverse()*lower)
			turns[leg.foot].append(lower.inverse()*sole)
	return turns
