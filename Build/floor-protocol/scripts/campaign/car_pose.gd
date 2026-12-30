extends RefCounted
## A doorway in chassis space, shared by local and remote actors. The
## authority chooses the seat, start/landing and direction of traversal.
const Cars=preload("res://scripts/campaign/road_models.gd")

static func start(rec: Dictionary):
	var v=rec.v
	rec.hip=Cars.hip(v.code,rec.seat)
	rec.boarded=v.phases[rec.seat]>=1.
	rec.pitch=-.244
	rec.reverse=0.
	rec.rise=0.

static func passage(rec: Dictionary) -> Dictionary:
	return rec.v.passages.get(rec.seat,{"at":rec.hip,"side":rec.side})

static func position(rec: Dictionary) -> Vector3:
	var t=rec.v.phases[rec.seat]
	var h=rec.hip
	if t>=1.: return h
	var entry=passage(rec)
	if entry.get("swap",false): return entry.at.lerp(h,smoothstep(.0,1.,t))+Vector3.UP*(.082*sin(t*PI))
	var side=entry.side
	var x=rec.v.spec.hull.x*.5
	var outside=entry.at+Vector3.UP*.966
	var pivot=rec.v.hinge[rec.v.door_for(rec.seat,side)].position
	var landing=Vector3(side*(x+.395),.94,pivot.z+.862)
	var step=outside.lerp(landing,smoothstep(0.,.32,t))
	var sill=Vector3(side*(x-.045),minf(h.y+.154,.814),landing.z-.05)
	step=step.lerp(sill,smoothstep(.235,.55,t))
	return step.lerp(h,smoothstep(.445,.792,t))

static func eye(rec: Dictionary,body: Transform3D) -> Vector3:
	return body*(rec.hip+Vector3(0,.646,-.065))

static func bind(e,rec: Dictionary):
	var v=rec.v; var m=v.motion
	var rig=e.rig; var bones=rec.bones
	var t=v.phases[rec.seat]
	var entry=passage(rec)
	var side=entry.side
	var swap=entry.get("swap",false)
	var base=v.hull.global_transform.orthonormalized()
	var from=e.player.global_basis.orthonormalized()
	var hips=bones.hips
	var parent=rig.get_bone_parent(hips)
	var frame=rig.global_basis if parent<0 else e.world_pose(parent).basis
	var moving=sin(PI*smoothstep(.11,.8,t))
	var swivel=0. if swap else side*(.86*(1.-smoothstep(.0,.38,t))-.94*moving)
	var duck=moving*(.24 if swap else .59 if v.code in ["elva","spagattialfresco"] else .89)
	var body=position(rec)
	var target=rec.hip
	var driver=rec.seat==0
	var settle=smoothstep(.51,.88,t)
	var lean=clampf(.065+m.pitch*1.03-.08*float(not driver),-.14,.19)
	if target.y<.39: lean-=.14
	var sway=-m.bank*1.42+sin(rec.time*2.17)*.008
	var posed=base.basis*Basis(Vector3.UP,swivel)*from.inverse()
	e.orient(hips,posed*e.world_pose(hips).basis.orthonormalized())
	rig.set_bone_pose_position(hips,rig.get_bone_pose_position(hips)+frame.inverse()*(base*body-e.world_pose(hips).origin))
	var spine=bones.spine
	var torso=Basis(base.basis.z,sway)*Basis(base.basis.x,-duck-lean*settle)
	e.orient(spine,torso*e.world_pose(spine).basis.orthonormalized())
	if bones.has("head"):
		var glance=clampf(m.steer*-.236,-.19,.19) if driver else sin(rec.time*.87+rec.seat)*.103
		var focus=Basis(base.basis.y,glance)*Basis(base.basis.x,lean*.64-duck*.29)*Basis(base.basis.z,-sway*.5)
		e.orient(bones.head,focus*e.world_pose(bones.head).basis.orthonormalized())
		# Low coupes require a reclined posture. Preserve the chain lengths
		# and lower the pelvis only by the measured shortfall under the roof.
		if t>.33 and v.code not in ["elva","spagattialfresco"]:
			var crown=(base.affine_inverse()*e.world_pose(bones.head).origin).y+.192
			var limit=Cars.roof(v.code)-.071
			var excess=clampf(crown-limit,0.,.118)
			if excess>.001:
				rig.set_bone_pose_position(hips,rig.get_bone_pose_position(hips)-frame.inverse()*base.basis.y*excess)
	e.hand_error=0.; rec.foot_error=0.
	for key in e.chains:
		var chain=e.chains[key]
		var s=-1. if key=="left" else 1.
		if chain.has("thigh") and chain.has("shin") and chain.has("foot"):
			var planted=entry.at+Vector3(s*.119,.089,0.)
			var legroom=.725 if driver or rec.seat==1 else .536
			var floor_y=maxf(.141,target.y-(.345 if target.y>.56 else .226))
			var ankle=target+Vector3(s*.123,floor_y-target.y,-legroom)
			if driver and s>0.: ankle.z-=m.pedal*.026
			if t<1.:
				var phase=smoothstep(.18,.61,t) if side!=s else smoothstep(.454,.861,t)
				if swap: phase=smoothstep(0.,1.,t)
				var sill=body+Vector3(s*.1,-body.y+.1,-.086)
				var outer=planted.lerp(sill,smoothstep(.04,.41,t))
				if swap: outer=entry.at+Vector3(s*.12,-.22,-.53)
				ankle=outer.lerp(ankle,phase)
				ankle.y+=sin(phase*PI)*(.185 if swap else .39)
			var hip=e.world_pose(chain.thigh).origin
			var foot=hip+(base*ankle-hip).limit_length(bones[key].leg-.008)
			e.bend(chain.thigh,chain.shin,chain.foot,foot,base.basis*Vector3(s*.19,.88,-.54))
			var flat=(rig.global_basis*rig.get_bone_global_rest(chain.foot).basis).orthonormalized()
			e.orient(chain.foot,base.basis*Basis(Vector3.UP,-s*.075)*Basis(Vector3.RIGHT,.34*settle)*from.inverse()*flat)
			rec.foot_error=maxf(rec.foot_error,e.world_pose(chain.foot).origin.distance_to(foot))
		var reach=smoothstep(.552,.905,t)
		var hand=body+Vector3(s*.296,.014,-.092)
		if t<1. and not swap:
			var near=side==s
			var support=Vector3(side*(v.spec.hull.x*.49),maxf(.676,target.y+.251),body.z-(.01 if near else .438))
			if near:
				var door=v.hinge[v.door_for(rec.seat,side)]
				var latch=door.transform*Vector3(side*.012,.47,.75)
				support=support.lerp(latch,1.-smoothstep(.245,.445,t))
			hand=hand.lerp(support,smoothstep(0.,.15,t))
		var shoulder=e.world_pose(chain.arm).origin
		var wrist=base*hand
		if driver and e.palms.has(key):
			var wheel=v.steering.global_transform.orthonormalized()
			var rim=wheel.basis*Basis(Vector3.RIGHT,-atan2(v.wheel_axis.y,v.wheel_axis.z))
			var radius=.17 if v.code=="elva" else .155 if v.code in ["spagattivongola","frackcruiser91baero"] else .181
			var grip=wheel.origin+rim*Vector3(s*radius,.027,.004)
			# The palm faces the hub. Fingers extend toward the dash and
			# curl around the rim, leaving the wrist on the driver's side.
			var normal=-rim.x*s
			var fingers=-rim.z
			var palm=Basis(normal,fingers,normal.cross(fingers))
			var pad=e.push.over_rail(e,key,reach,.017)
			var goal=grip-palm.x*pad.x-palm.y*pad.y
			wrist=wrist.lerp(goal,reach)
			e.reach_with_clavicle(chain,wrist)
			e.bend(chain.arm,chain.forearm,chain.hand,wrist,base.basis*Vector3(s*.39,-.84,.22))
			if reach>.0:
				var natural=e.world_pose(chain.hand).basis.orthonormalized()
				e.orient(chain.hand,natural.slerp(palm*e.palms[key].frame.inverse(),reach))
		else:
			var rest=target+Vector3(s*.135,.152+sin(rec.time*1.55+s)*.008,-.323)
			wrist=wrist.lerp(base*rest,reach)
			wrist=shoulder+(wrist-shoulder).limit_length(bones[key].arm*.983)
			e.solve(key,wrist)
		e.hand_error=maxf(e.hand_error,e.world_pose(chain.hand).origin.distance_to(wrist))
	# Capture during skeleton modification, before the renderer restores
	# the animation track's unmodified standing pose at frame end.
	if rec.has("measure") and bones.has("head"):
		var local=base.affine_inverse()
		rec.measure=[local*e.world_pose(hips).origin,local*e.world_pose(bones.head).origin,e.hand_error,rec.foot_error]
