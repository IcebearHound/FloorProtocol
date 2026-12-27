extends RefCounted

# In-place, state-driven clips. Source locomotion is preferred; missing actions
# are baked against each rig's own rest axes instead of assuming Mixamo axes.
const HeavySkin=preload("res://scripts/juggernaut_skin.gd")
const Timeline=preload("res://scripts/execution_timeline.gd")
# Revision 9 seats the support shoe instead of burying an extended toe and
# separates waiting with a load or in a crouch from moving in those poses.
const REVISION=9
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
	for k in (33 if role!="" else 1):
		var t=float(k)/32
		var v=visitor_pose(role,t) if visitor else pose(role,action,t,threat)
		if k and v!=frames[0]: moving=true
		frames.append(v)
	if not moving: frames.resize(1)
	pose_curves[key]=frames
	return frames

const DURATIONS={"climb":1.2,"offer":2.0,"sleep":4.0,"hide_crouch":2.0,"hide":2.0,"seated":3.2,"jump":.7,"bag":.65,"bag_hold":1.4,"equip":.46,"battery":.95,"aid":1.25,"lure":.75,"scan":.55,"tool":.7,"kill_grab":2.15,"kill_rake":2.15,"kill_slam":2.15,"inspect":3.2,"idle":2.8,"walk":.9,"run":.6,"crouch":1.25,"crouch_idle":2.8,"carry_idle":2.8,"interact":1.4,"carry":1.0,"windup":1.0,"attack":.65,"kill":2.15,"hurt":.5,"stun":1.5,"death":1.6,"hatch_trapped":1.5,"bandage_patient":2.0,"bandage_helper":1.8,"injured_guard":2.8}
const LOOPS=["hatch_trapped","bandage_patient","bandage_helper","injured_guard","climb","offer","sleep","hide_crouch","hide","seated","jump","bag_hold","inspect","idle","walk","run","crouch","carry","crouch_idle","carry_idle","interact","stun"]

# Half reach / fraction planted / height of hips over ankle / swing lift.
# Dimensionless: evaluate in each rig's own leg lengths. The stance foot
# sweeps backward at constant speed. On return the knee leads the ankle.
const GAITS={
	"walk":Vector4(.423,.5,.95,.156),
	"run":Vector4(.488,.33,.879,.324),
	"carry":Vector4(.383,.51,.94,.123),
	"crouch":Vector4(.284,.53,.60,.092)
}
static func cadence(action: String,speed: float) -> float:
	var gait: Vector4=GAITS[action]
	return clampf(speed*DURATIONS[action]*gait.y/(1.80*gait.x),.54,1.78)

static func leg(action: String,left: bool,t: float) -> Vector3:
	var rest=action=="crouch_idle"
	var style: Vector4=GAITS["crouch" if rest else action]
	var phase=fposmod(t+(.75 if left else .25),1.)
	var flight=maxf(0.,(phase-style.y)/(1.-style.y))
	var forward=2.*smoothstep(0.,1.,flight)-1. if phase>style.y else 1.-2.*phase/style.y
	if rest:
		flight=0.; forward=0.
	var z=style.x*forward
	var swing=pow(sin(PI*flight),2.)
	var down=style.z-(.072 if action!="crouch" else .021)*forward*forward-style.w*swing
	var knee=2.*acos(clampf(Vector2(z,down).length(),.05,1.))
	var hip=-atan2(z,down)-.5*knee
	# Cancel shank pitch while planted. Flex at push-off, lift the toe
	# during recovery; no IK nodes or support raycasts run in the frame.
	var toe=.46*sin(flight*TAU)*swing
	return Vector3(hip,knee,toe-hip-knee)

static func tag(name: String) -> String:
	var n=name.to_lower().replace("mixamorig_","").replace("mixamorig:","")
	if n.begins_with("ctrl") or n.ends_with("end") or "twist" in n: return ""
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

static func build(avatar: Node3D,idle_only: bool=false) -> Dictionary:
	var rigs=[]
	find_rigs(avatar.model,rigs)
	var heavy=avatar.appearance.begins_with("cast/juggernaut/")
	if rigs.is_empty():
		auto_skin(avatar.model,heavy)
		find_rigs(avatar.model,rigs)
	var player=AnimationPlayer.new()
	player.name="Motion"
	player.set_meta("motion_revision",REVISION)
	var splay=arm_clearance(avatar.appearance)
	if splay>0.: player.set_meta("relaxed_arms",splay)
	avatar.add_child(player)
	player.root_node=NodePath("..")
	# An isolated recording only needs the generated idle pose. Never let
	# its partial library replace (or evict) full gameplay animations.
	var signature="" if idle_only else cache_signature(avatar,rigs)
	if not idle_only and library_cache.has(signature):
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
		var soles=HeavySkin.sole_points(rig) if heavy and rig.name=="GeneratedRig" else {}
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
		neutral[rig.get_instance_id()]={"bases":bases,"globals":globals,"soles":soles,"chain":chain,"tags":tags}
	var rest_foot=INF if idle_only else foot_height(avatar,rigs,neutral)
	for action in DURATIONS:
		if idle_only and action!="idle": continue
		var clip=Animation.new()
		var visitor=action=="windup" and avatar.get_meta("visitor_tell",false)
		clip.length=DURATIONS[action]
		clip.loop_mode=Animation.LOOP_LINEAR if action in LOOPS else Animation.LOOP_NONE
		for rig in rigs:
			var baseline=neutral[rig.get_instance_id()]
			baseline.track=clip.get_track_count()
			for i in range(rig.get_bone_count()):
				var role=baseline.tags[i]
				if action=="idle" and role!="": bones+=1
				var base: Quaternion=baseline.bases[i]
				var posed_basis: Basis=baseline.globals[i]
				var axis_x=posed_basis.inverse()*Vector3.RIGHT
				var axis_y=posed_basis.inverse()*Vector3.UP
				var axis_z=posed_basis.inverse()*Vector3.BACK
				var track=clip.add_track(Animation.TYPE_ROTATION_3D)
				clip.track_set_path(track,NodePath(str(avatar.get_path_to(rig))+":"+rig.get_bone_name(i)))
				# Only moving joints require 33 keys. Bind rotations and arm
				# clearance are applied after looking up the common curve.
				var angles_for_role=samples(role,action,avatar.uncanny,visitor)
				var raise_arms=rig.name=="GeneratedRig" and action.begins_with("kill") and role.ends_with("_arm")
				for k in (33 if (heavy and action=="idle") or raise_arms else angles_for_role.size()):
					var t=float(k)/32
					var angles=angles_for_role[0 if angles_for_role.size()==1 else k]
					if splay>0. and role.ends_with("_forearm") and action in ["idle","walk","run","crouch","crouch_idle","hide","hide_crouch","seated","jump"]:
						angles.z+=splay if role=="left_forearm" else -splay
					if heavy and action=="idle": angles+=HeavySkin.breathe(role,t)
					if raise_arms:
						angles.z=(.32 if role.begins_with("left") else -.32)*smoothstep(0,.12,t*Timeline.DURATION)
					clip.rotation_track_insert_key(track,t*clip.length,base*Quaternion(axis_x,angles.x)*Quaternion(axis_y,angles.y)*Quaternion(axis_z,angles.z))
		# Body weight, impact and collapse, without displacing the authoritative root.
		var track=clip.add_track(Animation.TYPE_VALUE)
		clip.track_set_path(track,NodePath(str(avatar.get_path_to(avatar.model))+":position"))
		for k in range(33):
			var t=float(k)/32
			var offset=Vector3.ZERO
			if (GAITS.has(action) or action=="crouch_idle") and is_finite(rest_foot):
				# Keep the support foot at floor level; a fixed positive bob made
				# both feet hover whenever the knees flexed.
				offset.y=rest_foot-foot_height(avatar,rigs,neutral,clip,k)
				if action=="run":
					var lift=clampf((fposmod(t+.25,.5)-GAITS.run.y)/(.5-GAITS.run.y),0.,1.)
					offset.y+=.024*pow(sin(PI*lift),2.)
			if action=="hide_crouch" and is_finite(rest_foot): offset.y=rest_foot-foot_height(avatar,rigs,neutral,clip,k)
			if action=="hatch_trapped" or (action in ["crouch","crouch_idle"] and not is_finite(rest_foot)): offset.y=-.36
			if action=="seated": offset.y=-.58
			if action=="death": offset.y=-.7*smoothstep(.05,.75,t)
			if action.begins_with("kill"): offset=Timeline.body(t*Timeline.DURATION)
			if action=="attack": offset.z=.20*sin(t*PI)
			if visitor: offset.z=-.07*smoothstep(.1,.6,t)+.27*smoothstep(.68,1,t)
			clip.track_insert_key(track,t*clip.length,avatar.model.position+offset)
		lib.add_animation(action,clip)
	if not idle_only: import_native(avatar,lib)
	player.add_animation_library("motion",lib)
	if idle_only:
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

static func import_native(avatar,lib: AnimationLibrary):
	if not avatar.native_player or not ("wrapper" in avatar.appearance or "radiation" in avatar.appearance): return
	var source=avatar.native_player
	var source_root=source.get_node(source.root_node)
	for name in source.get_animation_list():
		var low=name.to_lower()
		var action="walk" if "walk" in low else "run" if "run" in low else "idle" if "idle" in low else "attack" if "attack" in low else "hurt" if "hit reaction" in low else "stun" if "recover" in low else "death" if "dead" in low else ""
		if action=="": continue
		var clip=source.get_animation(name).duplicate(true)
		var duration=DURATIONS[action]
		var ratio=duration/maxf(.01,clip.length)
		for track in range(clip.get_track_count()-1,-1,-1):
			var path=clip.track_get_path(track)
			var node=source_root.get_node_or_null(NodePath(path.get_concatenated_names()))
			if not node is Skeleton3D or path.get_subname_count()==0 or clip.track_get_type(track)!=Animation.TYPE_ROTATION_3D:
				clip.remove_track(track)
				continue
			clip.track_set_path(track,NodePath(str(avatar.get_path_to(node))+":"+path.get_concatenated_subnames()))
			var times=[]
			for k in range(clip.track_get_key_count(track)): times.append(clip.track_get_key_time(track,k)*ratio)
			var order=range(times.size())
			if ratio>1: order.reverse()
			for k in order: clip.track_set_key_time(track,k,times[k])
		if clip.get_track_count()==0: continue
		clip.length=duration
		clip.loop_mode=Animation.LOOP_LINEAR if action in LOOPS else Animation.LOOP_NONE
		var reset=clip.add_track(Animation.TYPE_VALUE)
		clip.track_set_path(reset,NodePath(str(avatar.get_path_to(avatar.model))+":position"))
		clip.track_insert_key(reset,0,avatar.model.position)
		lib.remove_animation(action)
		lib.add_animation(action,clip)
		if action=="attack" and "wrapper" in avatar.appearance:
			# This wrapped body has a constrained source rig. Retimed native strikes
			# preserve its binding and shoulder controls throughout the execution.
			for name_key in ["kill","kill_grab","kill_rake","kill_slam"]:
				var sequence=Animation.new(); sequence.length=Timeline.DURATION
				for source_track in range(clip.get_track_count()):
					if clip.track_get_type(source_track)!=Animation.TYPE_ROTATION_3D: continue
					var track=sequence.add_track(Animation.TYPE_ROTATION_3D)
					sequence.track_set_path(track,clip.track_get_path(source_track))
					for k in range(87):
						var seconds=k/86.0*Timeline.DURATION
						var sample=Timeline.curve(seconds,[[0,.04],[.12,.40],[.45,.18],[.64,.06],[.78,.44],[1.10,.2],[1.29,.06],[1.43,.47],[2.15,.64]])
						sequence.rotation_track_insert_key(track,seconds,clip.rotation_track_interpolate(source_track,sample))
				var shift=sequence.add_track(Animation.TYPE_VALUE)
				sequence.track_set_path(shift,NodePath(str(avatar.get_path_to(avatar.model))+":position"))
				for k in range(87):
					var seconds=k/86.0*Timeline.DURATION
					sequence.track_insert_key(shift,seconds,avatar.model.position+Timeline.body(seconds))
				lib.remove_animation(name_key); lib.add_animation(name_key,sequence)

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
	var phase=t*TAU+(0 if left else PI)
	var gait=sin(phase)
	if a in ["hatch_trapped","bandage_patient","bandage_helper","injured_guard"]:
		# Hold the bitten right forearm forward. Separate caregiver motion winds
		# the dressing while the patient keeps the wound stable.
		if b=="right_arm": p.x=-1.02; p.z=-.20
		if b=="right_forearm": p.x=-.72
		if b=="left_arm": p.x=-.45 if a=="hatch_trapped" else -.8
		if b=="left_forearm": p.x=-1.25
		if b=="head": p.x=.30
		if b=="spine": p.x=.15
		if a=="hatch_trapped":
			if b.ends_with("_thigh"): p.x=-.65
			if b.ends_with("_shin"): p.x=1.10
			if b=="right_arm": p.x+=.09*gait
			if b=="spine": p.z=.035*gait
		if a=="bandage_helper":
			if b.ends_with("_arm"): p.x=-1.12+.12*gait; p.z=side*.14
			if b.ends_with("_forearm"): p.x=-.9+.16*sin(phase+PI/2)
		if a=="injured_guard" and b=="spine": p.x=.08+.012*gait
		return p
	if a=="climb":
		if b.ends_with("_arm"): p.x=-2.35+.28*gait; p.z=side*.15
		if b.ends_with("_forearm"): p.x=-.55-.3*gait
		if b.ends_with("_thigh"): p.x=-.85-.55*gait
		if b.ends_with("_shin"): p.x=1.15+.5*gait
		if b=="spine": p.x=.18
		return p
	var walk=GAITS.has(a)
	if b=="head": p.z=sin(t*TAU)*.025+(.15 if uncanny else 0)
	if a=="idle":
		var breath=sin(TAU*t-.16)-.13*sin(2.*TAU*t)
		if b=="spine": p.x=-.013*breath
		if b=="head": p.x=.009*breath
		if b.ends_with("_forearm"): p.x=-.058+.012*breath
	if walk or a=="crouch_idle":
		if b.ends_with("_thigh"): p.x=leg(a,left,t).x
		if b.ends_with("_shin"): p.x=leg(a,left,t).y
		if b.ends_with("_foot"): p.x=leg(a,left,t).z
	if walk:
		if b.ends_with("_arm"): p.x=gait*(.38 if a=="run" else .22)
		if b.ends_with("_forearm"): p.x=-1.05+.10*gait if a=="run" else -.18
		if b=="spine": p.x=.21 if a=="run" else .052
		if a in ["run","walk"]:
			var twist=sin(TAU*t)*(.135 if a=="run" else .081)
			if b=="spine": p.y=twist
			if b=="head": p.y=-twist; p.x=-.14 if a=="run" else -.03
		if b=="hips": p.z=sin(t*TAU)*.014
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
		if b=="head": p.x=.08+sin(t*TAU)*.02
	if a=="sleep":
		if b.ends_with("_arm"): p.z=side*.10
		if b.ends_with("_forearm"): p.x=-.12
		if b.ends_with("_shin"): p.x=.08
		if b=="spine": p.x=sin(t*TAU)*.014
	if a=="seated":
		if b.ends_with("_thigh"): p.x=-1.45
		if b.ends_with("_shin"): p.x=1.48
		if b.ends_with("_arm"): p.x=-.22
		if b.ends_with("_forearm"): p.x=-.65
	if a=="jump":
		if b.ends_with("_thigh"): p.x=-.28
		if b.ends_with("_shin"): p.x=.42
		if b.ends_with("_arm"): p.z=side*.16
		if b=="spine": p.x=.08
	if a in ["crouch","crouch_idle"]:
		if b=="spine": p.x=.46
		if b=="head": p.x=-.32
		if b.ends_with("_arm"): p.x=-.61+(.21*gait if walk else .08*side); p.z=side*.11
		if b.ends_with("_forearm"): p.x=-1.15+.08*side
	if a in ["interact","carry","carry_idle"]:
		if b.ends_with("_arm"): p.x=-.75+(sin(t*TAU)*.09 if a=="interact" else 0)
		if b.ends_with("_forearm"): p.x=-.6
	if a in ["bag","bag_hold","equip","battery","aid","lure","scan","tool"]:
		var reach=sin(t*PI) if a!="bag_hold" else .8+sin(t*TAU)*.06
		if b=="head": p.x=.25*reach
		if b=="spine": p.x=.12*reach
		if b.ends_with("_arm"):
			p.x=(-.45 if a in ["bag","bag_hold","equip"] else -1.0)*reach
			p.z=side*.18*reach
		if b.ends_with("_forearm"):
			p.x=-(1.45 if a in ["aid","battery"] else .85)*reach
		if a=="lure" and not left and b.ends_with("_arm"): p.x=-1.6*sin(t*PI)
		if a=="aid" and b=="left_forearm": p.x=-1.8*reach
	if a=="inspect":
		if b=="head": p.x=.20; p.z=.25*sin(t*TAU)
		if b=="spine": p.x=.18
		if b.ends_with("_arm"): p.x=-.38
	if a=="windup":
		if b.ends_with("_arm"): p.x=.8*t; p.z=side*.3*t
		if b=="spine": p.x=-.22*t
		if b=="head": p.x=.2*t
	if a=="attack":
		var strike=sin(t*PI)
		if b.ends_with("_arm"): p.x=-1.65*strike; p.z=-side*.3*strike
		if b.ends_with("_forearm"): p.x=-.65*strike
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
	if heavy:
		points=HeavySkin.POINTS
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
					ids.append_array([thigh,thigh+1,0,0]); weights.append_array([1-blend,blend,0.0,0.0])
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
