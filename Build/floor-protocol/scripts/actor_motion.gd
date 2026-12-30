extends RefCounted

# Bake one in-place, retargeted library per fitted rig. The capture supplies
# the performance; authored contacts and hit timing stay in the game layer.
const Style=preload("res://scripts/style_motion.gd")
const HeavySkin=preload("res://scripts/juggernaut_skin.gd")
const Timeline=preload("res://scripts/execution_timeline.gd")
# Invalidate both the packaged residents and the prepared library signatures.
const REVISION=10
const CACHE_LIMIT=32
static var library_cache: Dictionary={}
# Rig-independent angle samples only, bounded by the authored clips and
# known roles. No model, scene, bone index or player input lives here.
static var pose_curves={}

static func samples(role: String,action: String,threat: bool,visitor: bool) -> PackedVector3Array:
	var key=action+":"+role
	if visitor: key+="/tell"
	if threat and role=="head": key+="/threat"
	if pose_curves.has(key): return pose_curves[key]
	var frames=PackedVector3Array()
	var moving=false
	for k in (Style.FRAMES+1 if role!="" else 1):
		var t=float(k)/Style.FRAMES
		var v=visitor_pose(role,t) if visitor else pose(role,action,t,threat)
		if k and v!=frames[0]: moving=true
		frames.append(v)
	if not moving: frames.resize(1)
	pose_curves[key]=frames
	return frames

const DURATIONS={
	"idle":6.4,"walk":.9,"run":.6,"walk_back":1.,"run_back":.65,
	"walk_left":.92,"walk_right":.92,"run_left":.63,"run_right":.63,
	"crouch":1.25,"crouch_idle":4.2,"carry":1.,"carry_idle":4.2,
	"crouch_back":1.25,"crouch_left":1.2,"crouch_right":1.2,
	"carry_back":1.,"carry_left":.9,"carry_right":.9,
	"jump":.72,"land":.19,"board":5.6,"bike":4.2,"pillion":4.2,
	"climb":1.2,"offer":2.,"sleep":4.,"hide_crouch":2.,"hide":2.,"seated":3.2,
	"bag":.65,"bag_hold":1.4,"equip":.46,"battery":.95,"aid":1.25,"lure":.75,
	"scan":.55,"tool":.7,"kill_grab":2.15,"kill_rake":2.15,"kill_slam":2.15,
	"inspect":3.2,"interact":1.4,"windup":1.,"attack":.65,"kill":2.15,"hurt":.5,
	"stun":1.5,"death":1.6,"hatch_trapped":1.5,"bandage_patient":2.,
	"bandage_helper":1.8,"injured_guard":2.8
}
const GAITS=Style.GAITS
const LOOPS=GAITS+Style.RIDES+[
	"hatch_trapped","bandage_patient","bandage_helper","injured_guard",
	"climb","offer","sleep","hide_crouch","hide","seated","bag_hold",
	"inspect","idle","crouch_idle","carry_idle","interact","stun"
]

static func cadence(action: String,speed: float,leg_scale: float=1.) -> float:
	var limit=2.38 if action.ends_with("_left") or action.ends_with("_right") else 1.97
	return clampf(speed*DURATIONS[action]/(leg_scale*Style.stride(action)),.46,limit)

static func tag(name: String) -> String:
	var n=name.to_lower().replace("mixamorig_","").replace("mixamorig:","")
	if n.begins_with("ctrl") or n.ends_with("end") or "twist" in n or "pole" in n or "foot2" in n: return ""
	if "_ik" in n or "finger" in n or "thumb" in n or "index" in n or "middle" in n or "pinky" in n or "ring" in n: return ""
	var side="left" if n.begins_with("left") or n.ends_with(".l") else "right" if n.begins_with("right") or n.ends_with(".r") else ""
	if side!="":
		if "upleg" in n or "thigh" in n or n.begins_with("leg."): return side+"_thigh"
		if "forearm" in n: return side+"_forearm"
		if n in ["leftarm","rightarm"] or "upper_arm" in n or n.begins_with("arm.") or "bicep" in n: return side+"_arm"
		if n in ["leftleg","rightleg"] or "shin" in n or n.begins_with("knee."): return side+"_shin"
		if "foot" in n: return side+"_foot"
		if "hand" in n or n.begins_with("wrist."): return side+"_hand"
	if n in ["head","neck","hips","pelvis","spine","spine1","spine2","chest"]: return "hips" if n=="pelvis" else "chest" if n in ["spine1","spine2"] else n
	return ""

static func find_rigs(n: Node,out: Array):
	if n is Skeleton3D: out.append(n)
	for c in n.get_children(): find_rigs(c,out)

static func local_transform(node: Node3D,root: Node3D) -> Transform3D:
	var result=node.transform
	var parent=node.get_parent()
	while parent!=root and parent is Node3D:
		result=parent.transform*result; parent=parent.get_parent()
	return result

static func cache_signature(avatar: Node3D,rigs: Array) -> String:
	# Relative paths, fitted transforms and the complete input bone pose make
	# a cache entry independent of spawn location, actor name and instance IDs.
	var data=[REVISION,avatar.appearance,avatar.uncanny,avatar.get_path_to(avatar.model),avatar.model.transform]
	if avatar.get_meta("visitor_tell",false): data.append("visitor:1")
	for rig in rigs:
		data.append([avatar.get_path_to(rig),local_transform(rig,avatar)])
		for bone in rig.get_bone_count():
			data.append([rig.get_bone_name(bone),rig.get_bone_parent(bone),rig.get_bone_pose_position(bone),rig.get_bone_pose_rotation(bone),rig.get_bone_pose_scale(bone)])
	return var_to_str(data).sha256_text()

# These imported rigs have different elbow axes, hand lengths and hip widths.
# Resting abduction measured against the fitted fingertips and clothed thigh.
# Leave active grips and gestures on their authored trajectories.
static func arm_clearance(key: String) -> float:
	if not key.begins_with("cast/psx/Character_"): return 0.
	match key.get_file().trim_prefix("Character_"):
		"16","21_Police","43_Female": return deg_to_rad(1.)
		"14","22_Female_Firefighter","25_Female_Police","39_Female","Female_10": return deg_to_rad(2.)
		"Female_13","19_Female_Police","24_Female_Doctor","26_Female_Police","44_Female","45_Female","Female_06","Female_12","Female_14","Male_37","Male_40": return deg_to_rad(3.)
		"17_Female_Police","30_Female","Female_05","20_Female_Police","33_Female","Female_16","Male_36","Male_39": return deg_to_rad(4.)
		"23_Female_Doctor","23_Firefighter","29_Female","Female_03","Female_11","40_Female","Male_33","Male_38": return deg_to_rad(5.)
		"32_Female","Female_15","34_Female": return deg_to_rad(6.)
		"Male_35": return deg_to_rad(7.)
		"Female_02","35_Female","37_Female","38_Female": return deg_to_rad(8.)
		"31_Female","Female_04","Female_08","Female_09": return deg_to_rad(9.)
		"Male_34","36_Female","46_Female": return deg_to_rad(10.)
		"32": return deg_to_rad(11.)
		"41_Female","10","11","05","07","08","17_Police","19_Police","42_Female": return deg_to_rad(12.)
		"21_Female_Firefighter","Female_07","26_Doctor": return deg_to_rad(13.)
		"12","06","22_Police": return deg_to_rad(14.)
		"30","09","24_Firefighter": return deg_to_rad(16.)
	return 0.

# The wet-street optical duplicate needs just these three clips. Like the
# idle-only camera recording, it must not evict full gameplay libraries.
static func build(avatar: Node3D,idle_only: bool=false,optical_only: bool=false) -> Dictionary:
	var rigs=[]
	find_rigs(avatar.model,rigs)
	var heavy=avatar.appearance.begins_with("cast/juggernaut/")
	if rigs.is_empty():
		auto_skin(avatar.model,heavy)
		find_rigs(avatar.model,rigs)
	for rig in rigs:
		# Old generated A-pose skins ended at the shin. Supply the two
		# ankle targets without renumbering any existing skin or weapon bind.
		if rig.name=="GeneratedRig" and rig.get_bone_count()==13:
			for side in ["left","right"]:
				var shin=rig.find_bone(side+"leg")
				var ankle=rig.get_bone_count()
				rig.add_bone(side+"foot")
				rig.set_bone_parent(ankle,shin)
				rig.set_bone_rest(ankle,Transform3D(Basis.IDENTITY,rig.get_bone_rest(shin).origin*.75))
				rig.reset_bone_pose(ankle)
	var player=AnimationPlayer.new()
	player.name="Motion"
	player.set_meta("motion_revision",REVISION)
	var splay=arm_clearance(avatar.appearance)
	if splay>0.: player.set_meta("relaxed_arms",splay)
	avatar.add_child(player)
	player.root_node=NodePath("..")
	var partial=idle_only or optical_only
	var signature="" if partial else cache_signature(avatar,rigs)
	if not partial and library_cache.has(signature):
		var cached=library_cache[signature]
		library_cache.erase(signature); library_cache[signature]=cached
		# Each actor owns its library; immutable clips are shared. A custom pose
		# must replace its clip with a duplicate before changing keyframes.
		player.add_animation_library("motion",cached.library.duplicate())
		player.play("motion/idle"); player.seek(0,true)
		return {"player":player,"bones":cached.bones,"rigs":rigs.size()}
	var lib=AnimationLibrary.new()
	var bones=0
	var neutral={}
	var leg_scale=1.
	for rig in rigs:
		var bases=[]; var globals=[]
		for i in rig.get_bone_count():
			var q=rig.get_bone_pose_rotation(i); var role=tag(rig.get_bone_name(i))
			var parent=rig.get_bone_parent(i)
			var inherited=globals[parent] if parent>=0 else (avatar.global_basis.inverse()*rig.global_basis).orthonormalized()
			var global_basis: Basis=inherited*Basis(q)
			if role.ends_with("_arm"):
				for child in rig.get_bone_children(i):
					if tag(rig.get_bone_name(child))!=role.replace("_arm","_forearm"): continue
					var direction=(global_basis*rig.get_bone_pose_position(child)).normalized()
					var goal=Vector3(signf(direction.x)*.14,-1,.025).normalized()
					if heavy: goal=Vector3(signf(direction.x)*.33,-1,.12).normalized()
					var correction=Quaternion(direction,goal)
					q=(inherited.inverse()*Basis(correction)*global_basis).get_rotation_quaternion()
			bases.append(q); globals.append(inherited*Basis(q))
		var soles=HeavySkin.sole_points(rig) if heavy and rig.name=="GeneratedRig" and rig.get_child(0).skin.get_bind_count()>=15 else {}
		var legs={}
		var tags=[]
		for i in rig.get_bone_count():
			tags.append(tag(rig.get_bone_name(i)))
			if not tags[i].ends_with("_foot"): continue
			var joint=i
			while joint>=0:
				legs[joint]=true
				joint=rig.get_bone_parent(joint)
		var chain=legs.keys()
		chain.sort()
		var lengths=Style.anatomy(rig,local_transform(rig,avatar),tags)
		var scale_factor=Style.scale_for(lengths)
		if not lengths.is_empty(): leg_scale=scale_factor
		neutral[rig.get_instance_id()]={"bases":bases,"globals":globals,"soles":soles,
			"chain":chain,"tags":tags,"legs":lengths,"scale":scale_factor,"torso":tags.count("chest")+tags.count("spine")}
	var rest_foot=foot_height(avatar,rigs,neutral)
	for action in DURATIONS:
		if idle_only and action!="idle": continue
		if optical_only and action not in ["idle","walk","run"]: continue
		var clip=Animation.new()
		var visitor=action=="windup" and avatar.get_meta("visitor_tell",false)
		var source=Style.source(action,avatar.uncanny)
		var data=Style.take(source)
		var grounded=action in GAITS or action in Style.PLANTED
		clip.set_meta("capture_take",source)
		if action in GAITS: clip.set_meta("leg_scale",leg_scale)
		clip.length=DURATIONS[action]
		clip.loop_mode=Animation.LOOP_LINEAR if action in LOOPS else Animation.LOOP_NONE
		for rig in rigs:
			var baseline=neutral[rig.get_instance_id()]
			baseline.track=clip.get_track_count()
			var feet=Style.fit_feet(baseline.legs,data,baseline.scale) if grounded else {}
			for i in rig.get_bone_count():
				var role=baseline.tags[i]
				if action=="idle" and role!="": bones+=1
				var track=clip.add_track(Animation.TYPE_ROTATION_3D)
				clip.track_set_path(track,NodePath(str(avatar.get_path_to(rig))+":"+rig.get_bone_name(i)))
				bake_joint(clip,track,rig,baseline,i,feet,data,action,avatar.uncanny,visitor,heavy,splay)
		# Only the model moves. The capsule, network frame and jump parabola
		# still belong to physics. A recorded flight phase is not a second jump.
		var track=clip.add_track(Animation.TYPE_VALUE)
		clip.track_set_path(track,NodePath(str(avatar.get_path_to(avatar.model))+":position"))
		for k in Style.FRAMES+1:
			var t=float(k)/Style.FRAMES
			var offset=Vector3.ZERO
			if grounded:
				offset=data.root[k]*leg_scale
				if is_finite(rest_foot): offset.y=rest_foot-foot_height(avatar,rigs,neutral,clip,k)
				if action.begins_with("run"):
					offset.y+=minf(data.left_step[k].y,data.right_step[k].y)*leg_scale
			if action=="hide_crouch" and is_finite(rest_foot): offset.y=rest_foot-foot_height(avatar,rigs,neutral,clip,k)
			if action=="hatch_trapped" or (action.begins_with("crouch") and not is_finite(rest_foot)): offset.y=-.36
			if action=="seated": offset.y=-.58
			if action=="death": offset.y=-.7*smoothstep(.05,.75,t)
			if action.begins_with("kill"): offset=Timeline.body(t*Timeline.DURATION)
			if action=="attack": offset.z=.20*sin(t*PI)
			if visitor: offset.z=-.07*smoothstep(.1,.6,t)+.27*smoothstep(.68,1,t)
			clip.track_insert_key(track,t*clip.length,avatar.model.position+offset)
		lib.add_animation(action,clip)
	player.add_animation_library("motion",lib)
	if partial:
		player.play("motion/idle"); player.seek(0,true)
		return {"player":player,"bones":bones,"rigs":rigs.size()}
	# Imported ankle pivots differ from the visible soles. Seat the actual
	# skinned crouch on the cabinet floor and center its depth, without scaling.
	player.play("motion/hide_crouch"); player.seek(.5,true)
	var bounds=load("res://scripts/cast.gd").posed_bounds(avatar.model,avatar)
	var settle=Vector3(0,.002-bounds.position.y,-bounds.get_center().z)
	var hiding=lib.get_animation("hide_crouch")
	for track in hiding.get_track_count():
		if hiding.track_get_type(track)!=Animation.TYPE_VALUE: continue
		for key in hiding.track_get_key_count(track): hiding.track_set_key_value(track,key,hiding.track_get_key_value(track,key)+settle)
	player.stop(); player.play("motion/idle"); player.seek(0,true)
	if library_cache.size()>=CACHE_LIMIT: library_cache.erase(library_cache.keys()[0])
	library_cache[signature]={"library":lib.duplicate(),"bones":bones}
	return {"player":player,"bones":bones,"rigs":rigs.size()}

# Read the rotations we just baked. This both captures rig-specific
# corrections and avoids posing fingers, shoulders and eyes to find a shoe.
static func foot_height(avatar,rigs: Array,neutral: Dictionary,clip: Animation=null,frame:=0) -> float:
	var lowest=INF
	for rig in rigs:
		var data=neutral[rig.get_instance_id()]
		var poses={-1:avatar.global_transform.affine_inverse()*rig.global_transform}
		for i in data.chain:
			var rotation: Quaternion=data.bases[i]
			if clip:
				var track=data.track+i
				rotation=clip.track_get_key_value(track,0 if clip.track_get_key_count(track)==1 else frame)
			var local=Transform3D(Basis(rotation).scaled(rig.get_bone_pose_scale(i)),rig.get_bone_pose_position(i))
			var transform=poses[rig.get_bone_parent(i)]*local
			poses[i]=transform
			if not data.tags[i].ends_with("_foot"): continue
			if data.soles.has(i):
				for point in data.soles[i]: lowest=minf(lowest,(transform*point).y)
			else: lowest=minf(lowest,transform.origin.y)
	return lowest

# Convert a motion in actor axes to local bone space by conjugating with
# the fitted bind basis. No source names or skeleton paths leak into a track.
static func bake_joint(clip: Animation,track: int,rig: Skeleton3D,fit: Dictionary,i: int,feet: Dictionary,data: Dictionary,action: String,threat: bool,visitor: bool,heavy: bool,splay: float):
	var role: String=fit.tags[i]
	var base: Quaternion=fit.bases[i]
	if role=="":
		clip.rotation_track_insert_key(track,0.,base)
		return
	var axes: Quaternion=fit.globals[i].get_rotation_quaternion()
	var local=base*axes.inverse()
	if feet.has(i):
		for k in Style.FRAMES+1:
			clip.rotation_track_insert_key(track,clip.length*k/Style.FRAMES,(local*feet[i][k]*axes).normalized())
		return
	var layer=samples(role,action,threat,visitor)
	var channel="spine" if role=="chest" else role
	if rig.name=="GeneratedRig":
		if role.begins_with("left_"): channel=role.replace("left_","right_")
		elif role.begins_with("right_"): channel=role.replace("right_","left_")
	var amount=Style.weight(action,role) if data.has(channel) else 0.
	if channel=="spine": amount/=maxi(1,fit.torso)
	# Seated anchors already contain the bike/bench lean. Apply changes
	# about this captured reference rather than adding a second forward bend.
	var seated=action in ["seated","bike","pillion"]
	var origin: Vector3=data[channel][0] if seated and amount>0. else Vector3.ZERO
	var raise_arms=rig.name=="GeneratedRig" and action.begins_with("kill") and role.ends_with("_arm")
	var clearance=splay>0. and role.ends_with("_forearm") and (action in GAITS or action in ["idle","crouch_idle","hide","hide_crouch","seated","jump","land"])
	var count=Style.FRAMES+1 if amount>0. or raise_arms or (heavy and action=="idle") else layer.size()
	for k in count:
		var t=float(k)/Style.FRAMES
		var angles=layer[0 if layer.size()==1 else k]
		if clearance: angles.z+=splay if role=="left_forearm" else -splay
		if heavy and action=="idle": angles+=HeavySkin.resting_bias(role)
		if raise_arms: angles.z=(.32 if role.begins_with("left") else -.32)*smoothstep(0,.12,t*Timeline.DURATION)
		var delta=Style.turn((data[channel][k]-origin)*amount) if amount>0. else Quaternion.IDENTITY
		if role=="head" and not fit.tags.has("neck"):
			var neck=data.neck[k]-data.neck[0] if seated else data.neck[k]
			delta=Style.turn(neck*amount)*delta
		var accent=Quaternion(Vector3.RIGHT,angles.x)*Quaternion(Vector3.UP,angles.y)*Quaternion(Vector3.BACK,angles.z)
		clip.rotation_track_insert_key(track,t*clip.length,(local*delta*accent*axes).normalized())

# A familiar raised hand, a head tilt, then a sudden change of weight.
# End on the contact pose, not the start of a second windup.
static func visitor_pose(b: String,t: float) -> Vector3:
	var raised=Vector3.ZERO
	match b:
		"head": raised=Vector3(.12,-.10,-.48)
		"spine": raised=Vector3(-.18,.28,.05)
		"right_arm": raised=Vector3(-.92,0,-.38)
		"right_forearm": raised=Vector3(-1.5,.12,0)
		"right_hand": raised=Vector3(.3,.18,0)
		"left_arm": raised=Vector3(.55,0,.27)
	raised*=smoothstep(0,.37 if b=="head" else .54,t)
	return raised.lerp(pose(b,"attack",.5,false),smoothstep(.68,1,t))

static func pose(b: String,a: String,t: float,uncanny: bool) -> Vector3:
	var p=Vector3.ZERO
	var left=b.begins_with("left")
	var side=1 if left else -1
	if a in ["hatch_trapped","bandage_patient","bandage_helper","injured_guard"]:
		# Hold the bitten right forearm forward. Separate caregiver motion winds
		# the dressing while the patient keeps the wound stable.
		var phase=t*TAU+(0 if left else PI)
		if b=="right_arm": p.x=-1.02; p.z=-.20
		if b=="right_forearm": p.x=-.72
		if b=="left_arm": p.x=-.45 if a=="hatch_trapped" else -.8
		if b=="left_forearm": p.x=-1.25
		if b=="head": p.x=.30
		if b=="spine": p.x=.15
		if a=="hatch_trapped":
			if b.ends_with("_thigh"): p.x=-.65
			if b.ends_with("_shin"): p.x=1.10
			if b=="right_arm": p.x+=.09*sin(phase)
			if b=="spine": p.z=.035*sin(phase)
		if a=="bandage_helper":
			if b.ends_with("_arm"): p.x=-1.12+.12*sin(phase); p.z=side*.14
			if b.ends_with("_forearm"): p.x=-.9+.16*sin(phase+PI/2)
		if a=="injured_guard" and b=="spine": p.x=.08
		return p
	if a=="climb":
		# Raise the HighKnees performance to the handhold. Fence grips
		# refine these reaches after the character animation is applied.
		if b.ends_with("_arm"): p.x=-2.35; p.z=side*.15
		if b.ends_with("_forearm"): p.x=-.55
		if b.ends_with("_thigh"): p.x=-.32
		if b.ends_with("_shin"): p.x=.55
		if b=="spine": p.x=.18
		return p
	if b=="head" and uncanny: p.z=.15
	if a in ["idle","walk","walk_left","walk_right","walk_back"] and b.ends_with("_forearm"): p.x=-.058
	if a in ["hide","hide_crouch"]:
		# Still, arms down, no gait or broad idle gesture inside a narrow cabinet.
		if b=="head": p=Vector3.ZERO
		if b.ends_with("_forearm"): p.x=-.08
	if a=="hide_crouch":
		if b.ends_with("_thigh"): p.x=-1.0
		if b.ends_with("_shin"): p.x=1.55
		if b=="spine": p.x=.15
	if a=="offer":
		if b=="right_arm": p.x=-1.05; p.z=-.12
		if b=="right_forearm": p.x=-.42
		if b=="left_forearm": p.x=-.12
		if b=="head": p.x=.08
	if a=="sleep":
		if b.ends_with("_arm"): p.z=side*.10
		if b.ends_with("_forearm"): p.x=-.12
		if b.ends_with("_shin"): p.x=.08
	if a=="seated":
		if b.ends_with("_thigh"): p.x=-1.45
		if b.ends_with("_shin"): p.x=1.48
		if b.ends_with("_arm"): p.x=-.22
		if b.ends_with("_forearm"): p.x=-.65
	if a.begins_with("crouch"):
		# Clear the knees in the deeper game crouch.
		if b.ends_with("_arm"): p.x=-.34; p.z=side*.11
		if b.ends_with("_forearm"): p.x=-.88
		if b=="head": p.x=-.19
	if a=="interact" or a.begins_with("carry"):
		if b.ends_with("_arm"): p.x=-.75+(sin(t*TAU)*.09 if a=="interact" else 0)
		if b.ends_with("_forearm"): p.x=-.6
	if a in ["bag","bag_hold","equip","battery","aid","lure","scan","tool"]:
		var reach=sin(t*PI) if a!="bag_hold" else .8
		if b=="head": p.x=.25*reach
		if b=="spine": p.x=.12*reach
		if b.ends_with("_arm"):
			p.x=(-.45 if a in ["bag","bag_hold","equip"] else -1.0)*reach
			p.z=side*.18*reach
		if b.ends_with("_forearm"):
			p.x=-(1.45 if a in ["aid","battery"] else .85)*reach
		if a=="lure" and not left and b.ends_with("_arm"): p.x=-1.6*sin(t*PI)
		if a=="aid" and b=="left_forearm": p.x=-1.8*reach
	if a=="inspect" and b=="head": p.x=.15
	if a=="windup":
		if b.ends_with("_arm"): p.x=.8*t; p.z=side*.3*t
		if b=="spine": p.x=-.22*t
		if b=="head": p.x=.2*t
	if a=="attack":
		var strike=sin(t*PI)
		if b.ends_with("_arm"): p.x=-1.18*strike; p.z=-side*.22*strike
		if b.ends_with("_forearm"): p.x=-.32*strike
		if b=="spine": p.x=.42*strike
	if a.begins_with("kill"):
		return Timeline.bone(b,a.trim_prefix("kill_"),t*Timeline.DURATION)
	if a in ["hurt","stun"]:
		if b=="spine": p.x=-.28*sin(t*PI)
		if b=="head": p.z=.24*sin(t*TAU)
		if b.ends_with("_arm"): p.z=side*.2
	if a=="death":
		if b=="hips": p.x=-1.3*smoothstep(0,.75,t)
		if b.ends_with("_thigh"): p.x=.6*t
		if b.ends_with("_shin"): p.x=-.85*t
		if b.ends_with("_arm"): p.z=side*.5*t
	return p

static func auto_skin(model: Node3D,heavy: bool=false):
	# Default unrigged meshes are in an A-pose with lowered arms.
	var meshes=[]
	collect_meshes(model,meshes)
	if meshes.is_empty(): return
	var avatar=model.get_parent() as Node3D
	var b=load("res://scripts/cast.gd").posed_bounds(model,avatar)
	var h=b.size.y
	var center=b.get_center()
	var rig=Skeleton3D.new()
	rig.name="GeneratedRig"
	model.add_child(rig)
	rig.transform=model.transform.affine_inverse()
	var shoulder=clampf(b.size.x/h*.28,.13,.25)
	var names=["hips","spine","head","leftarm","leftforearm","rightarm","rightforearm","leftupleg","leftleg","rightupleg","rightleg","lefthand","righthand"]
	var points=[Vector3(0,.46,0),Vector3(0,.65,0),Vector3(0,.87,0),Vector3(-shoulder,.76,0),Vector3(-shoulder*1.25,.57,0),Vector3(shoulder,.76,0),Vector3(shoulder*1.25,.57,0),Vector3(-.10,.44,0),Vector3(-.10,.22,0),Vector3(.10,.44,0),Vector3(.10,.22,0),Vector3(-shoulder*1.4,.40,.015),Vector3(shoulder*1.4,.40,.015)]
	var parents=[-1,0,1,1,3,1,5,0,7,0,9,4,6]
	if heavy: points=HeavySkin.POINTS
	else: points.append_array([Vector3(-.10,.055,0),Vector3(.10,.055,0)])
	names.append_array(["leftfoot","rightfoot"])
	parents.append_array([8,10])
	var globals=[]
	for i in range(names.size()):
		rig.add_bone(names[i])
		if parents[i]>=0: rig.set_bone_parent(i,parents[i])
		var p=points[i]*h+Vector3(center.x,b.position.y,center.z)
		globals.append(Transform3D(Basis.IDENTITY,p))
		rig.set_bone_rest(i,globals[parents[i]].affine_inverse()*globals[i] if parents[i]>=0 else globals[i])
	rig.reset_bone_poses()
	var skin=Skin.new()
	for i in range(names.size()): skin.add_bind(i,globals[i].affine_inverse())
	for mesh_node in meshes:
		var baked=ArrayMesh.new()
		var xform=avatar.global_transform.affine_inverse()*mesh_node.global_transform
		var normal_transform=xform.basis.inverse().transposed()
		for surface in range(mesh_node.mesh.get_surface_count()):
			var arrays=mesh_node.mesh.surface_get_arrays(surface)
			var verts=arrays[Mesh.ARRAY_VERTEX]
			var normals=arrays[Mesh.ARRAY_NORMAL]
			var ids=PackedInt32Array(); var weights=PackedFloat32Array()
			for i in range(verts.size()):
				verts[i]=xform*verts[i]
				if normals!=null and normals.size()>i: normals[i]=(normal_transform*normals[i]).normalized()
				var v=(verts[i]-Vector3(center.x,b.position.y,center.z))/h
				var body=1 if v.y>.55 else 0
				if heavy:
					HeavySkin.bind_vertex(v,surface,ids,weights)
				elif v.y>.81:
					var blend=smoothstep(.81,.88,v.y)
					ids.append_array([2,1,0,0]); weights.append_array([blend,1-blend,0.0,0.0])
				elif v.y<.30 or (v.y<.43 and absf(v.x)<shoulder*.9):
					var thigh=7 if v.x<0 else 9
					var blend=1-smoothstep(.20,.28,v.y)
					var ankle=1.-smoothstep(.035,.095,v.y)
					ids.append_array([thigh,thigh+1,13 if thigh==7 else 14,0])
					weights.append_array([1.-blend,blend-ankle,ankle,0.])
				else:
					var upper=3 if v.x<0 else 5
					var blend=1-smoothstep(.52,.64,v.y)
					var arm=smoothstep(shoulder*.65,shoulder*1.12,absf(v.x))*(1-smoothstep(.76,.83,v.y))
					ids.append_array([upper,upper+1,body,0]); weights.append_array([arm*(1-blend),arm*blend,1-arm,0.0])
			arrays[Mesh.ARRAY_VERTEX]=verts; arrays[Mesh.ARRAY_NORMAL]=normals
			arrays[Mesh.ARRAY_BONES]=ids; arrays[Mesh.ARRAY_WEIGHTS]=weights
			baked.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
			baked.surface_set_material(surface,mesh_node.get_active_material(surface))
		var replacement=MeshInstance3D.new()
		rig.add_child(replacement)
		replacement.mesh=baked; replacement.skin=skin; replacement.skeleton=NodePath("..")
		mesh_node.visible=false

static func collect_meshes(n: Node,out: Array):
	if n is MeshInstance3D and n.mesh: out.append(n)
	for c in n.get_children(): collect_meshes(c,out)
