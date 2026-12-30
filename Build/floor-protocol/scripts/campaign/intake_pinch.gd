extends RefCounted
## A two-sided pinch on the view arm only. Several of the residents have
## one finger chain and no thumb joint. The cast tailor still marks the
## separate thumb and fingers in millimetres on their actual skin (hand.py).
const Palm=preload("res://scripts/campaign/ward_push.gd")
const Stock=preload("res://scripts/campaign/counterfoil_stock.gd")
const BACK=Stock.HALF+Stock.CARBON+.0001
const FACE=.0017
var rig: Skeleton3D
var thumb:=PackedByteArray()
var links: Array
var frame: Basis
var corner: Vector3
var fitted=false
var curl={}

func fit(arm):
	var solver=arm.view_solver
	rig=solver.rig
	fitted=false
	curl.clear()
	var palm=solver.palms.right
	links=Palm.edges(palm)
	var wrist=solver.world_pose(solver.chains.right.hand)
	var axes=wrist.basis.orthonormalized()
	var joints=arm.thumb_joints.duplicate()
	for finger in palm.fingers: joints.append(finger[0])
	for bone in joints:
		rig.reset_bone_pose(bone)
		curl[bone]=rig.get_bone_pose_rotation(bone)
	var points=solver.palm_points("right",axes)
	thumb.resize(points.size())
	thumb.fill(0)
	# Recover the length and breadth axes by fitting the two tailor
	# coordinates to the relaxed hand. Bone axes vary across imports.
	var total=Vector3.ZERO
	var span=Vector3.ZERO
	var reach=Vector3.ZERO
	var sum=Vector2.ZERO
	var n=0
	for panel in palm.panels:
		var mesh=panel[0]
		if not mesh is ArrayMesh or mesh.surface_get_name(panel[1])!="garment": continue
		var uv: PackedVector2Array=mesh.surface_get_arrays(panel[1])[Mesh.ARRAY_TEX_UV2]
		for vertex in panel[2]:
			var mark=uv[vertex]
			if mark.y>=0.: continue
			var index=panel[2][vertex]
			var p=points[index]
			total+=p; span+=p*mark.x; reach-=p*mark.y
			sum+=mark; n+=1
			thumb[index]=int(mark.x>49. and mark.y> -143.)
	if n==0 or not thumb.has(1): return
	var across=(span-total*(sum.x/n)).normalized()
	var normal=across.cross(reach+total*(sum.y/n)).normalized()
	if normal.is_zero_approx(): return
	var along=normal.cross(across)
	# Oppose the thumb where its joints exist. The outer fingers relax
	# farther under the corner than the index. Cache local rotations, not
	# world directions, so the grip follows a turning wrist.
	for finger in palm.fingers:
		var name=rig.get_bone_name(finger[0]).to_lower()
		var bend=[0.,.032,.077,.105][finger[1]]
		if "pinky" in name or "ring" in name: bend*=1.6
		bend_joint(solver,finger[0],axes*across,bend)
	for i in arm.thumb_joints.size():
		bend_joint(solver,arm.thumb_joints[i],axes*(-along if i==0 else -across),.21 if i==0 else .14)
	points=solver.palm_points("right",axes)
	# Fingers run just behind the sheet, not parallel to the eye plane.
	var right=(-along-.055*across-.205*normal).normalized()
	var front=right.cross(across).normalized()
	frame=Basis(right,front.cross(right),front)
	seat_stock(points)

func seat_stock(points: PackedVector3Array):
	var inverse=frame.transposed()
	var edge=INF
	for i in points.size():
		points[i]=inverse*points[i]
		if thumb[i]: edge=minf(edge,points[i].x+.018)
	# Never insert stock through the web where the two sides meet.
	for pair in links:
		if thumb[pair.x]!=thumb[pair.y]:
			edge=minf(edge,minf(points[pair.x].x,points[pair.y].x)-.001)
	# The 77 mm ticket and the longer receipt share a lower right corner.
	# Leave 11 mm above the thumb on the narrower of the two.
	var bottom=-INF
	for i in points.size():
		if thumb[i] and points[i].x<=edge: bottom=maxf(bottom,points[i].y-.066)
	if not is_finite(bottom): return
	var pads=[PackedVector2Array(),PackedVector2Array()]
	for i in points.size():
		var p=points[i]
		if p.x<=edge and p.y>=bottom: pads[thumb[i]].append(Vector2(p.y,p.z))
	# Cut the long triangles at both stock edges. The closest part of
	# a knuckle is often between two vertices, especially on short rigs.
	for pair in links:
		var a=points[pair.x]; var b=points[pair.y]
		var side=thumb[pair.x]
		if (a.x<=edge)!=(b.x<=edge):
			var cut=a.lerp(b,(edge-a.x)/(b.x-a.x))
			if cut.y>=bottom: pads[side].append(Vector2(cut.y,cut.z))
		if (a.y>=bottom)!=(b.y>=bottom):
			var cut=a.lerp(b,(bottom-a.y)/(b.y-a.y))
			if cut.x<=edge: pads[side].append(Vector2(bottom,cut.z))
	if pads[0].is_empty() or pads[1].is_empty(): return
	# Roll about paper X until a thumb pad sits on the print and the
	# opposing fingers touch the back. The fit is constant through the
	# whole offer, stamp and return; no per-frame mesh reads or sliding.
	var lo=-.55; var hi=.55
	for i in 13:
		var angle=(lo+hi)*.5
		var axis=Vector2(sin(angle),cos(angle))
		var rear=-INF; var tip=INF
		for p in pads[0]: rear=maxf(rear,axis.dot(p))
		for p in pads[1]: tip=minf(tip,axis.dot(p))
		var gap=tip-rear-BACK-FACE
		if absf(gap)<.00005:
			frame=frame*Basis(Vector3.RIGHT,-angle)
			corner=Vector3(edge,(bottom-axis.x*rear)/axis.y,rear+BACK)
			fitted=true
			return
		if gap<0.: lo=angle
		else: hi=angle

func bend_joint(solver,bone: int,axis: Vector3,angle: float):
	var rest=solver.world_pose(bone).basis.orthonormalized()
	solver.orient(bone,Basis(axis,angle)*rest)
	curl[bone]=rig.get_bone_pose_rotation(bone)

func hold(arm,piece: Node3D,size: Vector2,face: Basis,overhang: float) -> bool:
	var solver=arm.view_solver
	var chain=solver.chains.right
	if rig!=arm.view_rig: fit(arm)
	for bone in curl: rig.set_bone_pose_rotation(bone,curl[bone])
	if not fitted: return false
	var hand=solver.world_pose(chain.hand)
	var elbow=solver.world_pose(chain.forearm)
	var axis=(hand.origin-elbow.origin).normalized()
	var basis=face*frame.transposed()
	var palm=solver.palms.right.frame.x
	var before=hand.basis.orthonormalized()*palm
	var roll=before.slide(axis).signed_angle_to((basis*palm).slide(axis),axis)
	solver.orient(chain.forearm,Basis(axis,roll*.72)*elbow.basis.orthonormalized())
	solver.orient(chain.hand,basis)
	var center=corner+Vector3(-size.x*.5,size.y*.5+overhang,0.)
	piece.global_transform=Transform3D(face,solver.world_pose(chain.hand).origin+face*center)
	piece.show()
	return true
