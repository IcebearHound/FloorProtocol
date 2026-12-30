extends RefCounted
## A two-sided pinch on the view arm only. Several of the residents have
## one finger chain and no thumb joint. The cast tailor still marks the
## separate thumb and fingers in millimetres on their actual skin (hand.py).
const Palm=preload("res://scripts/campaign/ward_push.gd")
const Stock=preload("res://scripts/campaign/counterfoil_stock.gd")
const BACK=Stock.HALF+Stock.CARBON+.0001
const FACE=.0017
const CONTACT_TOLERANCE=.00005
var rig: Skeleton3D
var thumb:=PackedByteArray()
var links: Array
var frame: Basis
var corner: Vector3
var fitted=false
var curl={}
var ticket=false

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
		# Even the single-chain hands need a bent middle joint. On the
		# articulated hands the outside fingers close progressively.
		var bend=[0.,.14,.395,.32][finger[1]]
		if "pinky" in name: bend*=1.8
		elif "ring" in name: bend*=1.55
		elif "middle" in name: bend*=1.24
		bend_joint(solver,finger[0],axes*across,bend)
	for i in arm.thumb_joints.size():
		bend_joint(solver,arm.thumb_joints[i],axes*(-along if i==0 else -across),.21 if i==0 else .14)
	points=solver.palm_points("right",axes)
	# A tangent at a clipped triangle alone can leave every finger pad
	# behind the stock. Pitch about the grip until both a distal pad and
	# the edge support it. Reuse the fit for the entire hand-off.
	var right=(-along+.045*across).normalized()
	var front=right.cross(across).normalized()
	var flat=Basis(right,front.cross(right),front)
	var best=INF
	# A coarse hand can have a long facet under the trim. Seat the corner
	# a few mm deeper in that case, still within the unprinted margin.
	for inset in [.016,.0195,.013]:
		var low=-.08; var high=.80
		for pass_index in 8:
			var pitch=(low+high)*.5
			var plane=flat*Basis(Vector3.UP,pitch)
			var seat=seat_stock(Transform3D(plane.transposed(),Vector3.ZERO)*points,inset)
			if seat.is_empty():
				high=pitch
				continue
			if seat.cost<best:
				best=seat.cost
				frame=plane*Basis(Vector3.RIGHT,-seat.roll)
				corner=seat.corner
				fitted=true
			if best<.00035: return
			if seat.distal>seat.rim: low=pitch
			else: high=pitch
		if best<.0009: break

func seat_stock(points: PackedVector3Array,inset: float) -> Dictionary:
	var edge=INF
	for i in points.size():
		if thumb[i]: edge=minf(edge,points[i].x)
	var tip_x=edge
	edge+=inset
	# Never insert stock through the web where the two sides meet.
	for pair in links:
		if thumb[pair.x]!=thumb[pair.y]:
			edge=minf(edge,minf(points[pair.x].x,points[pair.y].x)-.001)
	# Let the middle finger disappear behind the longer sheet. Keep the
	# thumb below the perforated top of the shorter dinner ticket.
	var bottom=-INF
	for i in points.size():
		if thumb[i] and points[i].x<=edge: bottom=maxf(bottom,points[i].y)
	if not is_finite(bottom): return {}
	bottom-=.066 if ticket else .078+inset
	var pads=[PackedVector3Array(),PackedVector3Array()]
	for i in points.size():
		var p=points[i]
		if p.x<=edge and p.y>=bottom: pads[thumb[i]].append(p)
	var vertices=pads[0].size()
	# Cut the long triangles at both stock edges. The closest part of
	# a knuckle is often between two vertices, especially on short rigs.
	for pair in links:
		var a=points[pair.x]; var b=points[pair.y]
		var side=thumb[pair.x]
		if (a.x<=edge)!=(b.x<=edge):
			var cut=a.lerp(b,(edge-a.x)/(b.x-a.x))
			if cut.y>=bottom: pads[side].append(cut)
		if (a.y>=bottom)!=(b.y>=bottom):
			var cut=a.lerp(b,(bottom-a.y)/(b.y-a.y))
			if cut.x<=edge: pads[side].append(cut)
	if vertices==0 or pads[1].is_empty(): return {}
	# Roll about paper X until a thumb pad sits on the print and the
	# opposing fingers touch the back. The fit is constant through the
	# whole offer, stamp and return; no per-frame mesh reads or sliding.
	var back=BACK-Stock.CARBON if ticket else BACK
	var lo=-.55; var hi=.55
	for i in 13:
		var angle=(lo+hi)*.5
		var axis=Vector3(0,sin(angle),cos(angle))
		var rear=-INF; var tip=INF
		for p in pads[0]: rear=maxf(rear,axis.dot(p))
		for p in pads[1]: tip=minf(tip,axis.dot(p))
		var gap=tip-rear-back-FACE
		var seated=absf(gap)<CONTACT_TOLERANCE
		if seated or i==12:
			var distal=rear-.08; var rim=rear-.08; var inside=rear-.08
			var closest=INF
			for j in pads[0].size():
				var p=pads[0][j]
				var h=axis.dot(p)
				if p.x>edge-.012: rim=maxf(rim,h)
				else: distal=maxf(distal,h)
				if j>=vertices: continue
				closest=minf(closest,Vector2(edge-p.x,rear-h).length())
				# Do not rely on a vertex sitting exactly on either trim:
				# the live player may be kilometres from the world origin.
				if p.x<edge-.0008 and p.y>bottom+.001:
					inside=maxf(inside,h)
			# If no roll can close the grip yet, the high side still
			# tells the pitch search which way to turn.
			var error=rear-inside+maxf(0.,closest-.008)+.12*(rear-distal)
			error+=maxf(0.,.012-(edge-tip_x))
			if not seated: error=INF
			return {"roll":angle,"corner":Vector3(edge,(bottom-axis.y*rear)/axis.z,rear+back),
				"cost":error,"distal":distal,"rim":rim}
		if gap<0.: lo=angle
		else: hi=angle
	return {}

func bend_joint(solver,bone: int,axis: Vector3,angle: float):
	var rest=solver.world_pose(bone).basis.orthonormalized()
	solver.orient(bone,Basis(axis,angle)*rest)
	curl[bone]=rig.get_bone_pose_rotation(bone)

func hold(arm,piece: Node3D,size: Vector2,face: Basis,overhang: float) -> bool:
	var solver=arm.view_solver
	var chain=solver.chains.right
	if rig!=arm.view_rig or ticket!=(overhang==0.):
		ticket=overhang==0.
		fit(arm)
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
