extends RefCounted
## The same carton is seen by the courier, its carrier and the cameras.
## Calibrate to the two original hand skins, once per wardrobe change.
const RIM=.251 # including the seam tape
const RISE=.085
const REAR=.163
const TIP=.16

static func carry_pose(player) -> Transform3D:
	return carry_frame(player,smoothstep(0.,1.,player.held_item.lowered))

static func carry_frame(player,down: float) -> Transform3D:
	var yaw=Basis(Vector3.UP,player.yaw)
	var step=0.
	if player.game.head_bob and player.grounded:
		step=player.avatar.stride_lift()*clampf(Vector2(player.velocity.x,player.velocity.z).length()*.39,0.,1.)
	# On looking down, draw the parcel in and let the elbows unbend. Use
	# the actual replicated pitch: the carton, hand skins and other cameras
	# all retain the same pose. Keep the original low equipment swap endpoint.
	var look=smoothstep(.055,.415,-player.pitch)*(1.-down)
	var at=Vector3(0,1.135+.012*step-(.36 if player.crouching else 0.)-.43*down,-.506+.09*down)
	at+=Vector3(0.,-.076,.096)*look
	# Clear the lip before taking the load. Both palms and the one
	# world carton share this draw curve, including a reversed switch.
	var lift=sin(PI*down)
	var settle=sin(PI*smoothstep(0.,.28,down))
	at+=Vector3(0.,.025*lift-.014*settle,.039*lift)
	var tilt=.045+.009*step+.084*lift-.026*settle
	return Transform3D(yaw*Basis(Vector3.RIGHT,tilt),player.position-player.game.campaign.ORIGIN+yaw*at)

static func relax(e,side: String):
	# The idle and run clips clench the fingers through the side panel.
	# Reset only the descendants of this hand; preserve the wrist and stride.
	var palm=e.palms[side]
	if not palm.has("carton_digits"):
		var stack=Array(e.rig.get_bone_children(e.chains[side].hand))
		var digits=[]
		while not stack.is_empty():
			var index=stack.pop_back()
			digits.append(index)
			stack.append_array(Array(e.rig.get_bone_children(index)))
		palm.carton_digits=digits
	for index in palm.carton_digits: e.rig.reset_bone_pose(index)

static func fit(e,side: String) -> Vector2:
	var palm=e.palms[side]
	if palm.has("carton_pad"): return palm.carton_pad
	var hand=e.world_pose(e.chains[side].hand)
	var points=e.palm_points(side,hand.basis.orthonormalized()*palm.frame)
	# Tilt the hand until the high points of the heel and fingers share
	# a support plane. A mitt has no separate finger bones, but a real skin.
	var split=0.
	for point in points: split=maxf(split,point.y*.49)
	var lo=-.38
	var hi=.38
	var angle=0.
	var thickness=0.
	for i in 10:
		angle=(lo+hi)*.5
		var axis=Vector3(cos(angle),-sin(angle),0)
		var back=-INF
		var tip=-INF
		for point in points:
			if point.y>split: tip=maxf(tip,point.dot(axis))
			else: back=maxf(back,point.dot(axis))
		if tip>back: lo=angle
		else: hi=angle
	# Bias the load onto the pads. The heel blends with the rotating
	# forearm when crouching whereas the fingertips stay in this frame.
	angle-=.105
	var support=Vector3(cos(angle),-sin(angle),0.)
	var along=Vector3(sin(angle),cos(angle),0.)
	var ahead=Vector3(0,TIP,-1).normalized()
	var cross=(Vector3.LEFT if side=="right" else Vector3.RIGHT).cross(ahead)
	for point in points:
		# A thumb above the top fold cannot prop up a vertical side.
		var offset=ahead*point.dot(along)+cross*point.z
		if absf(RISE+offset.y)>.1505 or absf(REAR+offset.z)>.1805: continue
		thickness=maxf(thickness,point.dot(support))
	palm.carton_pad=Vector2(angle,RIM+thickness+.00155)
	return palm.carton_pad

static func pose(e) -> bool:
	var p=e.player
	var c=p.game.campaign
	if not is_instance_valid(c) or not c.active or p.inventory.equipped!="parcel" or not c.five_day.carrying(c.public,p.peer_id): return false
	if not e.palms.has("left") or not e.palms.has("right"): return false
	var frame=carry_pose(p).translated(c.ORIGIN)
	e.push.active=true
	e.push.narrow=true
	e.push.error=0.; e.hand_error=0.
	for side in ["left","right"]:
		var chain=e.chains[side]
		var sign_x=1. if side=="right" else -1.
		relax(e,side)
		var pad=fit(e,side)
		var wrist=frame*Vector3(sign_x*pad.y,RISE,REAR)
		var normal=-sign_x*frame.basis.x
		var axis=(frame.basis.y*TIP-frame.basis.z).normalized()
		var palm=Basis(normal,axis,normal.cross(axis))*Basis(Vector3.BACK,pad.x)
		e.push.targets[side]=wrist
		e.reach_with_clavicle(chain,wrist)
		e.solve(side,wrist)
		e.orient(chain.hand,palm*e.palms[side].frame.inverse())
		e.push.error=maxf(e.push.error,wrist.distance_to(e.world_pose(chain.hand).origin))
	return true
