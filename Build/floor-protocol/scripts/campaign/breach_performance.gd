extends "res://scripts/actor_equipment.gd"
## Add the last few inches of the blow to the resident's own walk/run.
## Resolve the hands after chest rotation. Targets are in the scene, not
## offsets on the camera: they stay on the panel when the shot changes.
const Beat=preload("res://scripts/campaign/breach_rhythm.gd")
const Contacts=preload("res://scripts/campaign/drain_contacts.gd")
var rung_root: Node3D
var neck_joint=-1
var back_joint=-1
var pitch_bias=0.
var twist=0.
var head_cant=0.
var nod=0.
var reach_mode=""
var contact=Vector3.ZERO
var stroke=0.
var preload_arm=0.
var arm_weight=1.
var handle=Vector3.ZERO
var turning=0.

func attach(avatar):
	actor=avatar; rig=actor.skeleton
	name="BreachPerformance"
	for i in rig.get_bone_count():
		var role=actor.Motion.tag(rig.get_bone_name(i))
		if role=="head": neck_joint=i
		elif role=="chest": back_joint=i
		for side in ["left","right"]:
			if role.begins_with(side+"_"):
				if not chains.has(side): chains[side]={}
				chains[side][role.trim_prefix(side+"_")]=i
	for side in chains.keys():
		var bones=chains[side]
		if not bones.has_all(["arm","forearm","hand"]): chains.erase(side)
	influence=0.
	rig.add_child(self)
	set_process(false)

static func swing_at(t: float,at: float) -> float:
	return smoothstep(at-.21,at-.011,t)*(1.-smoothstep(at+.04,at+.34,t))

static func draw_back(t: float,at: float) -> float:
	return smoothstep(at-.47,at-.23,t)*(1.-smoothstep(at-.22,at-.01,t))

func intruder(s: Dictionary,t: float,front: Vector3,bath: Vector3,lever: Vector3):
	stroke=0.; preload_arm=0.
	var outside=t<Beat.SNAP
	var closing=smoothstep(-1.04,-.21,t)
	handle=lever
	turning=smoothstep(-.86,-.38,t)*(1.-smoothstep(.16,.78,t))
	var withdraw=smoothstep(.22,1.16,t-s.changed) if s.phase=="quiet" else 0.
	var entering=1.-smoothstep(Beat.SNAP,Beat.SNAP+.58,t)
	if outside or entering>.0:
		if not s.opened:
			for at in Beat.KNOCKS:
				stroke+=swing_at(t,at); preload_arm+=draw_back(t,at)
	elif s.phase in ["brace","last"]:
		for at in Beat.STRIKES:
			if s.phase=="last" and at>s.changed: break
			stroke+=swing_at(t,at); preload_arm+=draw_back(t,at)
		if s.phase=="last":
			stroke+=swing_at(t,s.changed+1.16); preload_arm+=draw_back(t,s.changed+1.16)
	stroke=clampf(stroke,0.,1.); preload_arm=clampf(preload_arm,0.,1.)
	influence=1.-withdraw
	pitch_bias=.082+.19*stroke-.13*preload_arm+.1*closing+.18*turning
	twist=.34*preload_arm-.32*stroke+.11*sin(t*3.1)
	head_cant=.19*sin(t*1.85)+closing*(.34-.19*stroke)
	nod=.07-.14*stroke+.1*closing
	contact=front if outside or entering>.0 else bath
	arm_weight=maxf(0. if s.opened else entering,closing)
	reach_mode="assault" if arm_weight>0. else ""
	if s.phase=="lost": reach_mode=""; pitch_bias=.36
	elif outside and s.opened: pitch_bias=.27

func press(z: float,weight: float,force: float,drive: float,side: float):
	influence=weight
	reach_mode="block"
	pitch_bias=.29-.17*force+.14*drive; twist=.09*force-.21*side; head_cant=-.09-.13*side; nod=.14+.08*drive
	contact=Vector3(actor.global_position.x,actor.global_position.y+1.28,z)

func ladder(top: Vector3,drop: float,amount: float,rail: Node3D=null):
	influence=amount
	rung_root=rail
	reach_mode="rung"
	pitch_bias=.08; twist=.09*sin(drop*10.); head_cant=.05; nod=-.15
	contact=top+Vector3(.434,-drop,0.)

func _process_modification_with_delta(_delta: float):
	if influence<=0. or not is_instance_valid(actor): return
	var frame=actor.global_basis.orthonormalized()
	if back_joint!=-1:
		var chest=world_pose(back_joint).basis.orthonormalized()
		orient(back_joint,Basis(frame.y,twist)*Basis(frame.x,pitch_bias)*chest)
	if neck_joint!=-1:
		var skull=world_pose(neck_joint).basis.orthonormalized()
		orient(neck_joint,Basis(frame.z,head_cant)*Basis(frame.y,-twist*.65)*Basis(frame.x,nod-pitch_bias*.55)*skull)
	if reach_mode=="": return
	if reach_mode=="rung" and is_instance_valid(rung_root):
		var rail=rung_root.global_transform
		var feet=rail.affine_inverse()*actor.global_position
		Contacts.solve(self,rail,Contacts.rungs(rail,feet,false,1.02))
		return
	hand_error=0.
	for side in chains:
		var chain=chains[side]
		var shoulder=world_pose(chain.arm).origin
		var sign_x=signf(actor.to_local(shoulder).x)
		var at=contact
		var grip=0.
		if reach_mode=="assault":
			var lead=side=="right"
			at+=frame.x*.205*sign_x+Vector3(0.,1.29+(.19 if lead else -.19),.098)
			if lead:
				var cock=shoulder+frame*Vector3(sign_x*.084,.16,.18)
				at=at.lerp(cock,preload_arm)
			else:
				at+=Vector3(0,.21*stroke,.072*(1.-stroke))
			# The near wrist follows the actual moving handle. Choose by
			# world side, so the reverse-angle shot also works on mirrored rigs.
			if shoulder.x>actor.global_position.x and turning>0.:
				grip=turning
				at=at.lerp(handle,grip)
				reach_with_clavicle(chain,at)
		elif reach_mode=="block":
			at+=frame.x*sign_x*.168+Vector3.UP*(.055*sign_x)
		else:
			at+=Vector3(0,1.2 if side=="right" else .91,sign_x*.205)
			at.y=snappedf(at.y,.30)
		if arm_weight<1.: at=world_pose(chain.hand).origin.lerp(at,arm_weight)
		solve(side,at)
		# Spread the fingers up the timber instead of pointing through it.
		if reach_mode=="rung": continue
		for joint in rig.get_bone_children(chain.hand):
			if "middle" in rig.get_bone_name(joint).to_lower():
				var wrist=world_pose(chain.hand).origin
				var from=(world_pose(joint).origin-wrist).normalized()
				var along=(frame*Vector3(.18*sign_x,.96,.22)).lerp(Vector3(.83,-.35,-.39),grip)
				swing(chain.hand,joint,wrist+from.lerp(along,arm_weight))
				break
