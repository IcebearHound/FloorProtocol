extends "res://scripts/campaign/five_day_wound_visuals.gd"
## Keep the actual table utensils in place. Fit the wrist from the final
## hand skin, not from a second, camera-relative pair of chopsticks.
const China=preload("res://scripts/campaign/opposite_setting.gd")
const Strap=preload("res://scripts/campaign/intake_strap.gd")
const Gauze=preload("res://shaders/intake_gauze.gdshader")
var utensil_error=INF
var bowl_rig: Skeleton3D
var bowl_contact: Vector3
var wrap_front: Vector3

# The healed wrap shares the intake arm's skinned triangles. A rigid pad
# on three sampled sections cannot follow a wrist rolling under a receipt.
func build_patient_arm(p) -> bool:
	for row in meshes:
		if row.has("cloth"): row.cloth.free()
	return super.build_patient_arm(p)

func wrap_arm():
	for original in dressing.get_children(): original.hide()
	for row in meshes:
		var cloth=MeshInstance3D.new()
		dressing.add_child(cloth)
		cloth.mesh=row.copy.mesh
		cloth.skin=row.copy.skin
		cloth.skeleton=cloth.get_path_to(view_rig)
		cloth.layers=row.copy.layers
		cloth.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cloth.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
		var cotton=ShaderMaterial.new()
		cotton.shader=Gauze
		cotton.set_shader_parameter("weave",preload("res://assets/fieldwork/clinic_linen.png"))
		cloth.material_override=cotton
		row.cloth=cloth

func dress_forearm(pose: Transform3D):
	var forearm=view_solver.world_pose(view_solver.chains.right.forearm)
	# The seam stays fixed to the same arm through signing, scan and dinner.
	if not meshes[0].has("cloth"):
		wrap_arm()
		wrap_front=forearm.basis.inverse()*pose.basis.z
	var wrist=view_solver.world_pose(view_solver.chains.right.hand).origin
	var axis=(wrist-forearm.origin).normalized()
	var length=wrist.distance_to(forearm.origin)
	pose.origin=wrist-axis*Strap.dressing_center(length)
	var front=(forearm.basis*wrap_front).slide(axis).normalized()
	pose.basis=Basis(axis.cross(front),axis,front)
	dressing.global_transform=pose
	dressing.show()
	for row in meshes:
		var cloth: MeshInstance3D=row.cloth
		cloth.visible=row.copy.visible
		cloth.global_transform=row.copy.global_transform
		cloth.material_override.set_shader_parameter("mesh_to_wrap",cloth.transform)
		cloth.material_override.set_shader_parameter("wrap_to_mesh",cloth.transform.basis.inverse())

func cradle(dish: Node3D):
	var wrist=view_solver.world_pose(view_solver.chains.right.hand).origin
	if bowl_rig!=view_rig:
		bowl_rig=view_rig
		bowl_contact=fit_bowl(palm_pose.inverse()*wrist)
	palm_pose.origin=wrist+palm_pose.basis*bowl_contact
	dish.global_transform=palm_pose.translated_local(Vector3.DOWN*China.OUTSIDE[0].y)

func fit_bowl(center: Vector3) -> Vector3:
	# The broad foot can rest on a knuckle outside the central palm pad.
	# Use the same stepped underside as the visible ceramic, not a disc
	# hovering above the highest fingertip outside the foot.
	var height=-INF
	for offset in view_solver.palm_points("right",palm_pose.basis):
		var p=center+offset
		var radius=Vector2(p.x,p.z).length()
		for i in range(1,China.OUTSIDE.size()):
			var b=China.OUTSIDE[i]
			if radius>b.x: continue
			var a=China.OUTSIDE[i-1]
			height=maxf(height,p.y-remap(radius,a.x,b.x,a.y,b.y))
			break
	if not is_finite(height): return -center
	return -center+Vector3.UP*(height+China.OUTSIDE[0].y+.0005)

func eat(p,rod: Node3D) -> Transform3D:
	var axes=rod.global_basis.orthonormalized()
	var grip=rod.to_global(Vector3(0.,.0035,.192))
	var target=grip+axes*Vector3(.067,.026,.068)
	var anchor=Vector3(.348,-.285,-.148)
	var approach=(p.camera.to_local(target)-anchor).limit_length(.455)
	var reach=anchor+approach-Vector3(.215,-.16,-.52)
	# The diner leans over a mat with a fixed world position. The well
	# solver supplies the character's sleeve, anatomy and elbow bend.
	patient_arm_pose(p,0.,true,false,null,reach)
	var chain=view_solver.chains.right
	var palm=view_solver.palms.right
	var hand=view_solver.world_pose(chain.hand)
	var elbow=view_solver.world_pose(chain.forearm)
	var axis=(hand.origin-elbow.origin).normalized()
	var y=(axes*Vector3(-.62,-.29,-.73)).normalized()
	var x=(axes*Vector3(-.54,-.83,.03)).slide(y).normalized()
	var frame=Basis(x,y,x.cross(y))
	var from=hand.basis.orthonormalized()*palm.frame.x
	var roll=from.slide(axis).signed_angle_to(x.slide(axis),axis)
	view_solver.orient(chain.forearm,Basis(axis,roll*.69)*elbow.basis.orthonormalized())
	view_solver.orient(chain.hand,frame*palm.frame.inverse())
	for finger in palm.fingers:
		view_rig.reset_bone_pose(finger[0])
	for finger in palm.fingers:
		var bend=[0.,.59,1.24,.84][mini(int(finger[1]),3)]
		view_solver.orient(finger[0],Basis(-frame.z,bend)*view_solver.world_pose(finger[0]).basis.orthonormalized())
	# Keep the wood under the finger pads even for a short avatar or a
	# player standing farther from the table. The sleeve translates with it.
	var at=view_solver.world_pose(chain.hand).origin
	var pad=view_solver.palm_contact("right",axes,1,-1.)
	var change=grip-(at+axes*pad)
	# The upper sleeve must continue through the bottom edge when the
	# dish is at arm's length. Move the shoulder, not the wrist or grip.
	var shoulder=view_solver.world_pose(chain.arm).origin+change
	var edge=p.camera.to_global(anchor)
	var pull=edge-shoulder
	var parent=view_solver.world_pose(view_rig.get_bone_parent(chain.forearm))
	view_rig.set_bone_pose_position(chain.forearm,view_rig.get_bone_pose_position(chain.forearm)-parent.basis.inverse()*pull)
	view_rig.global_position+=change+pull
	for part in meshes: part.copy.global_position+=change+pull
	Jacket.push_up(rolled,view_solver,"right")
	var wrist=view_solver.world_pose(chain.hand).origin
	utensil_error=(wrist+axes*pad).distance_to(grip)
	var center=wrist-axis*Strap.dressing_center(wrist.distance_to(view_solver.world_pose(chain.forearm).origin))
	var towards=(p.camera.global_position-center).slide(axis).normalized()
	return Transform3D(Basis(axis.cross(towards),axis,towards),center)
