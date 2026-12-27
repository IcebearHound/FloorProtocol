extends RefCounted
## Optical portrait, owned by one local handset. The same wrist carries the
## lens in both views. Never rotate the player, their input or a remote rig.
const EYES=Vector3(0,.067,-.013)
var reach=0.
var clearance=1.
var focus=Vector3.INF
var head=-1
var face: MeshInstance3D
var previous
var ray=PhysicsRayQueryParameters3D.new()

func advance(player,delta: float):
	# Do not push the front camera through a door when extending the arm.
	# Pull back immediately on contact, ease out again in free space.
	var at=player.camera.global_position
	var side=player.global_basis.x*.075
	ray.from=at
	ray.to=at+side-player.global_basis.z*.80+Vector3.UP*.063
	ray.collision_mask=1
	ray.exclude=[player.get_rid()]
	var wall=player.get_world_3d().direct_space_state.intersect_ray(ray)
	var limit=1.
	clearance=1. if wall.is_empty() else (wall.position-at).dot(-player.global_basis.z)
	if not wall.is_empty(): limit=clampf((clearance-.282)/.26,0.,1.)
	reach=minf(limit,reach+delta*6.)

func clear():
	if is_instance_valid(face): face.set_instance_shader_parameter(&"offer",previous)
	face=null; previous=null; head=-1; focus=Vector3.INF; reach=0.; clearance=1.

func bind(eq):
	if is_instance_valid(face) and face==eq.actor.detailed_face: return
	if head>=0: clear()
	var mesh=eq.actor.detailed_face
	if not is_instance_valid(mesh) or not mesh.mesh or not mesh.mesh.has_meta("lip_socket"): return
	for i in eq.rig.get_bone_count():
		if eq.actor.Motion.tag(eq.rig.get_bone_name(i))!="head": continue
		head=i; face=mesh; previous=face.get_instance_shader_parameter(&"offer")
		return

func pose(eq,at: Vector3):
	# From the reading grip (~20 cm from the eye) to a relaxed extension.
	# Keep the existing palm/rail contact and respect short upper arms.
	bind(eq)
	var side=signf(at.x)
	var raised=1.-eq.player.held_item.lowered
	var extension=reach*raised
	# Crouching carries the eyes almost 25 cm forward of the standing
	# axis. Resolve the lens from this pose, not from the player's feet.
	var eyes=at+Vector3(-side*.23,.24,-.2)
	var facing=eq.actor.global_basis.z.normalized()
	if is_instance_valid(face):
		var mouth=eq.world_pose(head)*face.mesh.get_meta("lip_socket")
		eyes=eq.actor.to_local(mouth*EYES)
		facing=mouth.basis.z.normalized()
	at.x-=side*.066*raised
	at.y=lerpf(at.y,eyes.y-.205,extension)
	at.z=minf(lerpf(at.z,eyes.z+.464,extension),maxf(.25,clearance-.036))
	var target=eq.actor.to_global(at)
	var arm=eq.chains.right
	eq.reach_with_clavicle(arm,target)
	# Retain a bend even with the shoulder at its forward limit. It is
	# the lens which comes closer on these rigs, not a stretched forearm.
	var start=eq.world_pose(arm.arm).origin
	var elbow=eq.world_pose(arm.forearm).origin
	var available=start.distance_to(elbow)+elbow.distance_to(eq.world_pose(arm.hand).origin)-.006
	target=start+(target-start).limit_length(available)
	at=eq.actor.to_local(target)
	eq.solve("right",target)
	var axes=eq.actor.global_basis.orthonormalized()
	var yaw=side*lerpf(.29,.15,extension)
	var turn=Basis.from_euler(Vector3(-.092*extension,yaw*raised,0.))
	var palm=axes*turn*Basis(Vector3.FORWARD,Vector3.UP,Vector3.RIGHT)
	eq.orient_grip("right",palm)
	if not is_instance_valid(face): return
	var pivot=eq.world_pose(head)
	var aim=axes*(at+Vector3(-side*.104,.249,-.044)-eyes)
	if aim.length_squared()<.0001: return
	var target_rotation=Quaternion(facing,aim.normalized())
	var amount=minf(.76,.45/maxf(.001,target_rotation.get_angle()))
	var follow=Basis(Quaternion.IDENTITY.slerp(target_rotation,amount*raised))
	eq.orient(head,follow*pivot.basis.orthonormalized())

# Read the final skin pose after locomotion and all modifiers. Independent
# per-eye convergence follows the physical lens, not the screen centre.
func frame(eq,handset):
	if not is_instance_valid(face) or face!=eq.actor.detailed_face or head<0: return
	var lips=eq.world_pose(head)*face.mesh.get_meta("lip_socket")
	var offset=lips.affine_inverse()*handset.front_camera_pose().origin-EYES
	var aim=offset.normalized()*10.6
	var glance=face.get_instance_shader_parameter(&"glance")
	if glance is Vector2: aim-=Vector3(glance.x,glance.y,0.)*.79
	face.set_instance_shader_parameter(&"offer",Vector4(clampf(aim.x,-3.1,3.1),clampf(aim.y,-2.2,1.8),0.,.34/maxf(.33,offset.length())))
	focus=lips*Vector3(0,.018,0)
