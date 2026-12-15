extends RefCounted
## The parcel is a single world object, seen by its carrier, visitors and
## surveillance feeds. Bind both wrists to that same frame, not the camera.
static func carry_pose(player) -> Transform3D:
	var yaw=Basis(Vector3.UP,player.yaw)
	var down=smoothstep(0.,1.,player.held_item.lowered)
	var at=Vector3(0,1.135-(.36 if player.crouching else 0.)-.43*down,-.506+.09*down)
	return Transform3D(yaw*Basis(Vector3.RIGHT,.045),player.position-player.game.campaign.ORIGIN+yaw*at)

static func pose(e) -> bool:
	var p=e.player
	var c=p.game.campaign
	if not is_instance_valid(c) or not c.active or p.inventory.equipped!="parcel" or not c.five_day.carrying(c.public,p.peer_id): return false
	if not e.palms.has("left") or not e.palms.has("right"): return false
	var frame=carry_pose(p).translated(c.ORIGIN)
	# Reuse the clipped sleeves used on the ward trolley. Their cut ends
	# stay below the lens, the actual finger and palm poses stay intact.
	e.push.active=true
	e.push.narrow=true
	e.push.error=0.; e.hand_error=0.
	for side in ["left","right"]:
		var chain=e.chains[side]
		var sign_x=1. if side=="right" else -1.
		var wrist=frame*Vector3(sign_x*.277,-.024,.096)
		var normal=-sign_x*frame.basis.x
		var axis=(frame.basis.y*.47-frame.basis.z).normalized()
		var palm=Basis(normal,axis,normal.cross(axis))
		e.push.targets[side]=wrist
		e.reach_with_clavicle(chain,wrist)
		e.solve(side,wrist)
		e.orient(chain.hand,palm*e.palms[side].frame.inverse())
		e.push.error=maxf(e.push.error,wrist.distance_to(e.world_pose(chain.hand).origin))
	return true
