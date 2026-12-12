extends RefCounted
## Existing two-second E holds drive real props and the original nurse rig.
const Motion=preload("res://scripts/actor_motion.gd")
var _clinic: WeakRef
var clinic:
	get: return _clinic.get_ref() if _clinic else null
var dirty: Node3D
var clean: Node3D
var pen: Node3D
var seal: Node3D
var hand=-1
var left=-1
var arm=-1
var write_ik: SkeletonIK3D
var phase=""
var progress=0.0
var homes={}
func setup(owner):
	_clinic=weakref(owner)
	for i in clinic.nurse.skeleton.get_bone_count():
		match Motion.tag(clinic.nurse.skeleton.get_bone_name(i)):
			"right_hand": hand=i
			"left_hand": left=i
			"right_arm": arm=i
	if arm>=0 and hand>=0:
		write_ik=SkeletonIK3D.new(); write_ik.name="OriginalNurseWritingReach"; write_ik.root_bone=clinic.nurse.skeleton.get_bone_name(arm); write_ik.tip_bone=clinic.nurse.skeleton.get_bone_name(hand); write_ik.override_tip_basis=false; clinic.nurse.skeleton.add_child(write_ik)
	dirty=clinic.w.Assets.instantiate("canvas"); clinic.props.add_child(dirty); dirty.scale=Vector3(.22,.22,.22)
	clean=clinic.w.Assets.instantiate("canvas"); clinic.props.add_child(clean); clean.scale=Vector3(.28,.28,.28)
	# The two original cloth instances are local materials, never shared changes.
	for mesh in clean.find_children("*","MeshInstance3D",true,false):
		var mat=StandardMaterial3D.new(); mat.albedo_color=Color("ecf2ed"); mat.roughness=1; mesh.material_override=mat
	pen=clinic.w.visitors.asset("office/pen",.13); clinic.props.add_child(pen)
	# A thin folded flap cut from the same original package mesh represents the
	# demonstration seal; hospital demonstration does not open the reserved kit.
	seal=clinic.w.visitors.asset("medical/Med_14",.15); clinic.props.add_child(seal); seal.scale.y=.09; seal.name="DemonstrationPackageSeal"
	homes={"kit":clinic.kit.position,"dressing":clinic.dressing.position,"card":clinic.card.position,"nurse":clinic.nurse.position,"yaw":clinic.nurse.rotation.y}
	if not clinic.nurse.skeleton.skeleton_updated.is_connected(sync): clinic.nurse.skeleton.skeleton_updated.connect(sync)
func stage(f: Dictionary) -> Dictionary:
	var s=f.world.get("clinic",{})
	for key in ["surface","supplies","record"]:
		if not s.get({"record":"recorded"}.get(key,key),false) and f.holds.has(key): return {"phase":key,"progress":clampf(float(f.holds[key].get("progress",0))/2.0,0,1)}
	return {"phase":"done" if s.get("kit",false) else "recorded" if s.get("recorded",false) else "supplied" if s.get("supplies",false) else "clean" if s.get("surface",false) else "idle","progress":1.0}
func visuals():
	if not is_instance_valid(clinic.nurse): return
	var f=clinic.c.public.five_day; var s=f.world.get("clinic",{}); var active=f.event=="D3-02"; var row=stage(f)
	phase=row.phase; progress=row.progress
	var origin=homes.card
	dirty.visible=active; clean.visible=active and phase!="idle"; seal.visible=active and phase in ["supplies","supplied","record","recorded"]
	pen.visible=active and phase in ["record","recorded"]
	var clean_progress=progress if phase=="surface" else 1.0 if s.get("surface",false) else 0.0
	dirty.position=origin+Vector3(.04,.0,-.10).lerp(Vector3(-.44,0,-.12),smoothstep(0,1,clean_progress)); clean.position=origin+Vector3(0,-.005,-.16)
	clinic.kit.position=homes.kit; clinic.dressing.position=homes.dressing; seal.position=homes.dressing+Vector3(0,.07,0); seal.rotation=Vector3.ZERO; pen.position=origin+Vector3(.1,.012,.07)
	clinic.kit.visible=active and not s.get("kit",false); clinic.dressing.visible=active and not s.get("kit",false) and phase!="idle"
	if active and phase not in ["idle","done"]:
		clinic.nurse.locomotion="interact" if phase in ["surface","supplies","record"] else "idle"
		var work_at=origin+Vector3(.42,-origin.y,.12)
		clinic.nurse.position=homes.nurse.lerp(work_at,smoothstep(0,.35,progress)) if phase=="surface" else work_at; clinic.nurse.rotation.y=-PI/2
	elif s.get("kit",false):
		var patient_at=clinic.chair.position+Vector3(-.65,0,-.5); patient_at.y=homes.nurse.y
		var return_progress=clampf(float(f.get("event_seconds",0))/1.5,0,1) if f.event in ["D3-02","D3-03"] else 1.0
		clinic.nurse.position=(origin+Vector3(.42,-origin.y,.12)).lerp(patient_at,smoothstep(0,1,return_progress)); clinic.nurse.rotation.y=atan2(clinic.chair.position.x-clinic.nurse.position.x,clinic.chair.position.z-clinic.nurse.position.z); clinic.nurse.locomotion="idle" if return_progress<1 else "interact"
	else:
		clinic.nurse.locomotion="idle"; clinic.nurse.position=homes.nurse; clinic.nurse.rotation.y=homes.yaw
	if active and not s.get("kit",false):
		clinic.medical_card.place("clinic",clinic.props,origin,s.get("surface",false) or phase=="surface")
		clinic.medical_card.demo_record(s.get("recorded",false) or phase=="record" and progress>.72)
	elif clinic.medical_card.owner=="clinic": clinic.card.hide()
	sync()
	# Solve once after prop placement. Skeleton callbacks only synchronize
	# props; they never restart IK or recursively update the original rig.
	if is_instance_valid(write_ik):
		if active and phase=="record": write_ik.target=Transform3D(Basis.IDENTITY,pen.global_position+Vector3(0,.02,0)); write_ik.start(true)
		else: write_ik.stop()
func bone_at(index: int) -> Vector3:
	return (clinic.nurse.skeleton.global_transform*clinic.nurse.skeleton.get_bone_global_pose(index)).origin if index>=0 else clinic.nurse.global_position+Vector3.UP*1.1
func sync():
	if clinic==null or not is_instance_valid(pen) or clinic.c.public.five_day.event!="D3-02": return
	var origin: Vector3=clinic.props.to_global(homes.card)
	if phase=="surface":
		# The nurse's original animated hand carries the cloth away from the
		# demonstrated clean half, then leaves it on the dirty side.
		if progress<.6: dirty.global_position=bone_at(hand).lerp(origin+Vector3(-.44,0,-.12),smoothstep(.25,.6,progress))
	elif phase=="supplies":
		var take=smoothstep(0,.35,progress); var release=smoothstep(.65,1,progress)
		clinic.dressing.global_position=clinic.props.to_global(homes.dressing).lerp(bone_at(left),take).lerp(origin+Vector3(0,.025,-.12),release)
		seal.global_position=clinic.dressing.global_position+Vector3(.03, .015+sin(progress*PI)*.035,0); seal.rotation.z=lerpf(0,-1.3,smoothstep(.25,.75,progress)); seal.position.x+=.12*smoothstep(.25,.75,progress)
	elif phase=="record":
		pen.global_position=origin+Vector3(lerpf(-.09,.07,progress),.013,.06); pen.rotation=Vector3(.1,0,-.35)
func restore():
	if clinic!=null and is_instance_valid(clinic.nurse) and clinic.nurse.skeleton.skeleton_updated.is_connected(sync): clinic.nurse.skeleton.skeleton_updated.disconnect(sync)
	if is_instance_valid(write_ik): write_ik.stop()
	_clinic=null; dirty=null; clean=null; pen=null; seal=null; write_ik=null; homes={}; hand=-1; left=-1; arm=-1; phase=""; progress=0
