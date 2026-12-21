extends RefCounted
## Use the heel and the bend of the fingers to support a round object.
## Display and world cameras see one piece of fruit on one animated rig.
const Fruit=preload("res://scripts/campaign/still_life.gd")
const Relax=preload("res://scripts/campaign/parcel_hold.gd")
var pad=Vector3.ZERO
var hand_pose=Basis.IDENTITY
var radius=0.
var palm_gap=INF
var lip=Vector3.INF
var center=Vector3.ZERO
var advance=0.
var twist=0.

# The shared mitt starts bending in the middle of the palm. Aim its
# first segment along the cheek, not into the flesh. Some ring and index
# bones point back towards the wrist; keep those on their rest chain.
func close_fingers(e,palm: Basis):
	Relax.relax(e,"right")
	var inv=palm.inverse()
	var roots=e.grip_pose.digits
	var tilt=Vector3(.18,.66,1.14) if roots.size()>1 else Vector3(.10,.611,1.37)
	for chain in roots:
		if chain.size()<2: continue
		var axis=inv*(e.world_pose(chain[1]).origin-e.world_pose(chain[0]).origin)
		if axis.y<=0.: continue
		for n in mini(3,chain.size()-1):
			var bone=chain[n]
			var delta=inv*(e.world_pose(chain[n+1]).origin-e.world_pose(bone).origin)
			var angle=tilt[n]-atan2(delta.x,delta.y)
			e.orient(bone,Basis(-palm.z,angle)*e.world_pose(bone).basis.orthonormalized())
	var thumb=e.grip_pose.thumb
	if thumb.size()>1:
		var bone=thumb[0]
		e.orient(bone,Basis(palm.x,-.317)*e.world_pose(bone).basis.orthonormalized())

func fit(e,palm: Basis):
	var points=e.palm_points("right",palm)
	var longest=0.
	for v in points: longest=maxf(longest,v.y)
	var reach=clampf(longest*.377,.053,.101)
	var cheek=radius*.925
	var depth=.014
	for v in points:
		var span=cheek*cheek-pow(v.y-reach,2.)-v.z*v.z
		if span>0.: depth=maxf(depth,v.x+sqrt(span))
	pad=Vector3(depth,reach,0.)

func pose(e,p,fx: Dictionary):
	var time=float(fx.time)
	var frame: Basis=p.avatar.global_basis.orthonormalized()
	var chain=e.chains.right
	advance=smoothstep(.38,.90,time)*(1.-smoothstep(.98,1.31,time))
	twist=advance*.122-.12
	# Local minus X is the character's right, not the viewer's left.
	var normal=Vector3(.711,.698,-.083).normalized()
	var fingers=Vector3(.232,0.,1.).slide(normal).normalized()
	var grip=frame*Basis(Vector3.BACK,twist)*Basis(normal,fingers,normal.cross(fingers))
	var rig_grip=e.flashlight_skin_to_rig()*grip
	hand_pose=rig_grip*e.palms.right.frame.inverse()
	if pad==Vector3.ZERO:
		radius=Fruit.RADIUS[Fruit.TARGETS.find(fx.station)]
		var base=e.world_pose(chain.hand).basis.orthonormalized()*e.palms.right.frame
		close_fingers(e,base)
		fit(e,base)
	lip=e.pizza_mouth().get("point",p.avatar.to_global(Vector3(0,1.55,.144)))
	var serve=p.avatar.to_global(Vector3(-.138,1.336,.439))
	var take=fx.source+Vector3.UP*(radius*.78)
	# Walking away or turning mid-pickup must not drag the arm behind us.
	var close=p.avatar.to_local(take)
	close.x=clampf(close.x,-.35,.21)
	close.z=clampf(close.z,.301,.62)
	close.y=clampf(close.y,1.046,1.414)
	take=p.avatar.to_global(close)
	var bite=lip+frame*Vector3(-.004,-.012,radius)
	var carry=take.lerp(serve,smoothstep(0.,.35,time))
	var goal=carry.lerp(bite,advance)
	goal.y+=.068*sin(PI*smoothstep(.0,.35,time))
	goal.y-=.32*smoothstep(1.30,1.5,time)
	var wrist=goal-grip*pad
	e.solve("right",wrist)
	e.orient(chain.hand,hand_pose)
	close_fingers(e,rig_grip)

func attach(e,p,prop: Node3D):
	var frame=p.avatar.global_basis.orthonormalized()
	var skin=e.flashlight_skin_contact()
	if skin.is_empty(): return
	var wrist: Transform3D=skin.skin_hand
	var palm=wrist.basis.orthonormalized()*e.palms.right.frame
	center=wrist.origin+palm*pad
	prop.global_transform=Transform3D(frame,center-Vector3.UP*radius*.78)
	palm_gap=INF
	for v in skin.points: palm_gap=minf(palm_gap,center.distance_to(v)-radius*.968)
