extends Node3D

const WATCHER=preload("res://scripts/watch_glass.gd").KEY

var actor
var rig: Skeleton3D
var hand=-1
var correction=Basis.IDENTITY
var asset_key=""
var blade_tip=Vector3.ZERO
var particles: CPUParticles3D
var last_execution=-1.0
var burst_count=0

func build(owner):
	actor=owner; name="HeldWeapon"
	var rigs=[]; actor.Motion.find_rigs(actor.model,rigs)
	var elbow=-1
	for candidate in rigs:
		for i in range(candidate.get_bone_count()):
			if actor.Motion.tag(candidate.get_bone_name(i))=="right_hand": rig=candidate; hand=i
	if not rig: return
	for i in range(rig.get_bone_count()):
		if actor.Motion.tag(rig.get_bone_name(i))=="right_forearm": elbow=i
	var bone=rig.global_transform*rig.get_bone_global_pose(hand)
	var forward=actor.global_basis.z.normalized()
	var limb=(bone.origin-(rig.global_transform*rig.get_bone_global_pose(elbow)).origin).normalized() if elbow>=0 else -actor.global_basis.y.normalized()
	var y=(forward*.92+limb*.38).normalized()
	var x=actor.global_basis.x.normalized(); var z=x.cross(y).normalized(); x=y.cross(z).normalized()
	correction=bone.basis.orthonormalized().inverse()*Basis(x,y,z)
	asset_key="survival/Axe" if "juggernaut" in actor.appearance or "frankie" in actor.appearance else "survival/Knife"
	var library=load("res://scripts/asset_library.gd").new()
	var prop=library.instantiate(asset_key)
	add_child(prop)
	var tip=library.manifest.weapon_profiles[asset_key].tip
	blade_tip=Vector3(tip[0],tip[1],tip[2])
	if actor.appearance==WATCHER: seat_watcher_knife(prop,bone)
	particles=CPUParticles3D.new(); particles.name="ImpactSpray"; particles.top_level=true
	particles.amount=24; particles.lifetime=.48; particles.one_shot=true; particles.explosiveness=1
	particles.emitting=false; particles.local_coords=false
	particles.direction=Vector3(0,.3,1); particles.spread=58
	particles.initial_velocity_min=.8; particles.initial_velocity_max=2.1; particles.gravity=Vector3(0,-5,0)
	particles.scale_amount_min=.45; particles.scale_amount_max=1.5
	var mesh=SphereMesh.new(); mesh.radius=.004; mesh.height=.011; mesh.radial_segments=6; mesh.rings=3
	var material=StandardMaterial3D.new(); material.albedo_color=Color("641017"); material.roughness=.35
	mesh.material=material; particles.mesh=mesh; particles.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(particles)
	rig.skeleton_updated.connect(sync)
	sync()

# The Watcher's wrist +X points toward the index finger, +Y toward the
# knuckles and +Z into the curl. Its fingers keep this closed pose across
# all motion clips, so solve in wrist space once, not on each animation tick.
func seat_watcher_knife(prop: Node3D,wrist: Transform3D):
	var middle=rig.find_bone("mixamorig_RightHandMiddle1")
	if middle<0: return
	var reach=(wrist.basis*rig.get_bone_pose_position(middle)).length()
	var seat=Vector3(0,.68,.27)*reach
	# Reverse grip: the blade exits by the little finger, pointing down at
	# rest and forward on the strike. Narrow the section, not the blade length.
	var axes=Basis(Vector3.BACK,.11)*Basis(Vector3.UP,Vector3.LEFT,Vector3.BACK)
	var shape=axes*Basis.from_scale(Vector3(.76,1.,.72))
	# Centre the straight wooden section (local Y -53.7 .. +86.3 mm).
	var grip=Vector3(-.0026,.0163,0)
	var local=Transform3D(shape,seat-shape*grip)
	var offset=Transform3D(correction.inverse(),Vector3.ZERO)*local
	prop.transform=offset*prop.transform
	blade_tip=offset*blade_tip

func sync():
	if not is_inside_tree() or not is_instance_valid(rig) or not rig.is_inside_tree() or hand<0: return
	var bone=rig.global_transform*rig.get_bone_global_pose(hand)
	global_transform=Transform3D(bone.basis.orthonormalized()*correction,bone.origin)

func tip() -> Vector3:
	return global_transform*blade_tip

func burst():
	if not is_instance_valid(particles): return
	sync(); particles.global_position=tip()
	particles.layers=2 if actor.get_parent().name=="ViewStage" else 1
	particles.restart(); particles.emitting=true; burst_count+=1

func execution_time(t: float):
	if t<last_execution: last_execution=-1
	for impact in actor.Motion.Timeline.IMPACTS:
		if last_execution<impact and t>=impact and t-impact<.22: burst()
	last_execution=t

func _process(_delta): sync()
