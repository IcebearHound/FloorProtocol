extends "res://scripts/campaign/five_day_wound_visuals.gd"
## Keep the actual table utensils in place. Fit the wrist from the final
## hand skin, not from a second, camera-relative pair of chopsticks.
var utensil_error=INF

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
	var wrist=view_solver.world_pose(chain.hand).origin
	utensil_error=(wrist+axes*pad).distance_to(grip)
	var center=wrist-axis*.146
	var towards=(p.camera.global_position-center).slide(axis).normalized()
	return Transform3D(Basis(axis.cross(towards),axis,towards),center)
