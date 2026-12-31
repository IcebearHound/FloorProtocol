extends RefCounted
## Authoritative road contacts. Independent tyre probes can straddle a curb;
## the tall swept hull still sees a closed gate, a rider or a low awning.
const Round=preload("res://scripts/campaign/watch_round.gd")
# The concrete rims around the planted banks rise 25.16 cm above paving.
# The wheel probe, centre support and bottom of the rider sweep must agree.
const STEP=.268
const LIFT=Vector3.UP*1.178
const BLOCKED=Transform3D(Basis.IDENTITY,Vector3.INF)
var c
var space: PhysicsDirectSpaceState3D
var query=PhysicsShapeQueryParameters3D.new()
var ray=PhysicsRayQueryParameters3D.new()
var bike=BoxShape3D.new()
var board=BoxShape3D.new()
var shells={}
var garden_id=0
var car_banks: Array[RID]=[]
var tyre_heights=Vector4.INF
var compression=Vector4.ZERO
var normal=Vector3.ZERO
var soil=RID()

func _init():
	# Keep the actual parked body inside the moving envelope. The old
	# metre-wide box caught pedestrians well outside the handlebars.
	bike.size=Vector3(.74,1.81,2.30)
	board.size=Vector3(.84,1.81,.58)

func setup(chapter):
	c=chapter
	space=c.game.get_world_3d().direct_space_state
	query.collision_mask=11; query.margin=.003
	ray.collision_mask=9
	# A long overhang can meet the next bank before any tyre reaches it,
	# or span two distinct beds. Only the soil meshes are road surfaces.
	var garden=c.map.get_node_or_null("Ground/GardenLandscape")
	if not garden: garden=c.map.get_node_or_null("GardenLandscape")
	var current_id=garden.get_instance_id() if garden else 0
	if current_id==garden_id: return
	garden_id=current_id
	car_banks.clear()
	if garden:
		for bed in garden.find_children("PlantedTerrain_*","MeshInstance3D",false,false):
			for child in bed.get_children():
				if child is StaticBody3D: car_banks.append(child.get_rid())

func except(vehicle) -> Array[RID]:
	var ids: Array[RID]=[]
	if vehicle:
		ids.append(vehicle.body.get_rid())
		for id in vehicle.seats:
			if c.game.players.has(id): ids.append(c.game.players[id].get_rid())
	return ids

func ground(at: Vector3) -> Vector3:
	ray.from=at+Vector3.UP*.29; ray.to=at-Vector3.UP*.33
	var hit=space.intersect_ray(ray)
	if hit.is_empty() or hit.normal.y<.87: return Vector3.INF
	var floor_y=hit.position.y
	if absf(floor_y-at.y)>STEP or floor_y<-.42: return Vector3.INF
	if floor_y>.32:
		if str(hit.collider.get_parent().name).begins_with("PlantedTerrain_"):
			soil=hit.rid
		elif floor_y>.64: return Vector3.INF
	return hit.position+Vector3.UP*.004

# The shop pavement has a narrow expansion joint between two slabs.
# A tyre spans it only with support on BOTH sides of its contact patch.
# The station joint also straddles a 15 cm curb. Both road heights must
# still be within the same step limit; a shaft or wall stays impassable.
func contact(at: Vector3) -> Vector3:
	var middle=ground(at)
	if middle.is_finite() and middle.y>=at.y-.152: return middle
	for span in [Vector3.BACK*.092,Vector3.RIGHT*.092]:
		var a=ground(at+span)
		if not a.is_finite(): continue
		var b=ground(at-span)
		if not b.is_finite() or absf(a.y-b.y)>STEP: continue
		if not middle.is_finite() or minf(a.y,b.y)>middle.y+.05: return (a+b)*.5
	return middle

func drivable(at: Vector3) -> bool:
	if not c.residential_space.contains(c,at): return false
	if not c.residential_space.inside_home(c,at): return true
	var local=at-c.ORIGIN
	return Round.Power.GARAGE.has_point(Vector2(local.x,local.z))

func candidate(motor: bool,at: Vector3,angle: float,ignore: Array[RID],from=Vector3.INF,previous=Basis.IDENTITY) -> Transform3D:
	normal=Vector3.ZERO
	if not drivable(at): return BLOCKED
	var facing=Basis(Vector3.UP,angle)
	var axle=facing.z*.825 if motor else facing.x*.337
	# Measure a step against each tyre's own last height. The rear tyre
	# may still be on a mound when the front rolls off the far kerb.
	var rise=previous.z.y*.825 if motor else previous.x.y*.337
	soil=RID()
	ray.exclude=ignore
	var front=contact(at-axle-Vector3.UP*rise)
	var back=contact(at+axle+Vector3.UP*rise)
	if not front.is_finite() or not back.is_finite() or absf(front.y-back.y)>(.48 if motor else STEP): return BLOCKED
	var center=contact(at)
	if not center.is_finite(): return BLOCKED
	at.y=(front.y+back.y)*.5
	if absf(center.y-at.y)>STEP: return BLOCKED
	# Substeps bound angular tip travel. Sweep translation and also check
	# the final rotated hull (cast_motion alone skips initial penetrations).
	var hull=bike if motor else board
	var hull_ignore=ignore
	if soil.is_valid():
		hull_ignore=ignore.duplicate()
		hull_ignore.append(soil)
	if not passable(hull,facing,at,LIFT,hull_ignore,from,previous): return BLOCKED
	var slope=atan2(back.y-front.y,axle.length()*2.)
	var slope_axis=Vector3.LEFT if motor else Vector3.BACK
	return Transform3D(facing*Basis(slope_axis,slope),at)

# Four sprung contact patches. Use the axle plane for chassis attitude;
# the residual height at each corner belongs to the suspension only.
func automobile(model: String,at: Vector3,angle: float,ignore: Array[RID],from=Vector3.INF,previous=Basis.IDENTITY,last_heights: Vector4=Vector4.INF) -> Transform3D:
	normal=Vector3.ZERO
	if not drivable(at): return BLOCKED
	var spec=Round.Cars.MODELS[model]
	var ax=spec.axles
	var facing=Basis(Vector3.UP,angle)
	soil=RID(); ray.exclude=ignore
	var h=Vector4.ZERO
	var tracking=last_heights.is_finite()
	for i in 4:
		var wheel=Vector3(-ax.x if i%2==0 else ax.x,0.,ax.z if i<2 else ax.w)
		var probe=at+facing*wheel
		# The fitted plane misses the diagonal suspension travel. On a
		# 25 cm curb that error alone can exceed the remaining step budget.
		probe.y=last_heights[i] if tracking else at.y+(previous*wheel).y
		var point=contact(probe)
		if not point.is_finite(): return BLOCKED
		h[i]=point.y
	var front=(h.x+h.y)*.5
	var rear=(h.z+h.w)*.5
	var span=ax.w-ax.z
	var rise=(rear-front)/span
	var camber=(h.y-h.x+h.w-h.z)/4./ax.x
	at.y=front-ax.z*rise
	var centre=contact(at)
	if not centre.is_finite() or absf(centre.y-at.y)>STEP or absf(rise)>.295 or absf(camber)>.275: return BLOCKED
	var twist=(h.x-h.y-h.z+h.w)*.25
	if absf(twist)>.155: return BLOCKED
	if not shells.has(model):
		var box=BoxShape3D.new()
		box.size=Round.Cars.envelope(model)+Vector3(.028,-.25,.028)
		shells[model]=box
	var hull=shells[model]
	var lift=Vector3.UP*(hull.size.y*.5+STEP+.006)+facing.z*spec.hull.y
	# The five support rays above must still see the soil. Exclude it
	# only from the body sweep, never the kerbs, trunks or lamp posts.
	var hull_ignore=ignore
	if not car_banks.is_empty():
		hull_ignore=ignore.duplicate()
		hull_ignore.append_array(car_banks)
	if not passable(hull,facing,at,lift,hull_ignore,from,previous): return BLOCKED
	tyre_heights=h
	compression=Vector4(twist,-twist,-twist,twist)
	var slope=Basis(Vector3.LEFT,atan(rise))*Basis(Vector3.BACK,atan(camber))
	return Transform3D(facing*slope,at)

func passable(hull,facing: Basis,at: Vector3,lift: Vector3,ignore: Array[RID],from: Vector3,previous: Basis) -> bool:
	if query.shape!=hull: query.shape=hull
	query.exclude=ignore
	query.transform=Transform3D(facing,at+lift)
	query.motion=Vector3.ZERO
	if not space.intersect_shape(query,1).is_empty():
		if not from.is_finite() or not separating(at-from,absf(facing.x.dot(previous.z))<.00001): return false
	if from.is_finite() and from.distance_squared_to(at)>.0000001:
		query.transform.origin=from+lift
		query.motion=at-from
		var sweep=space.cast_motion(query)
		if sweep.size()!=2: return false
		if sweep[0]<.999:
			# A thin obstacle may be hit in transit but not overlap the
			# final box. Only a real contact supplies an impact normal.
			query.transform.origin+=query.motion*sweep[1]
			query.motion=Vector3.ZERO
			var contact_info=space.get_rest_info(query)
			normal=contact_info.get("normal",Vector3.ZERO)
			normal.y=0.; normal=normal.normalized()
			return false
	return true

# A walker can step inside the clearance around a parked or slow bike.
# Only translate OUT of existing overlaps: each pair is a point on our
# hull and the opposing surface. The sweep still vetoes new obstacles.
func separating(travel: Vector3,straight: bool) -> bool:
	var pairs=space.collide_shape(query,8)
	if pairs.is_empty():
		# At world X=3000 a grazing margin can round to zero depth. Get
		# a direction for the retry only, never relax the original test.
		query.margin=.012
		var contact_info=space.get_rest_info(query)
		query.margin=.003
		normal=contact_info.get("normal",Vector3.ZERO)
		normal.y=0.; normal=normal.normalized()
		return false
	var escape=straight and pairs.size()<16
	var deepest=0.
	travel.y=0.
	for i in range(0,pairs.size(),2):
		var push=pairs[i+1]-pairs[i]
		push.y=0.
		if push.dot(travel)<=0.: escape=false
		if push.length_squared()>deepest:
			deepest=push.length_squared()
			normal=push.normalized()
	return escape

func bay(key: String,vehicle=null) -> Transform3D:
	key=Round.kind(key)
	if Round.is_car(key):
		# The 101 forecourt points into a raised planter after six metres.
		# Queue along the through streets instead, clear of both bike routes.
		var ignore=except(vehicle)
		for lane in [Vector3(-26.6,-20.6,0.),Vector3(-27.25,-9.2,PI),Vector3(-36.,-1.6,PI*.5),Vector3(-43.,-1.6,PI*.5),Vector3(-50.,-1.6,PI*.5)]:
			var point=c.ORIGIN+Vector3(lane.x,.16,lane.y)
			var space_at=automobile(key,point,lane.z,ignore)
			if not space_at.origin.is_finite(): continue
			var ahead=space_at.origin-space_at.basis.z*6.
			if automobile(key,ahead,lane.z,ignore,space_at.origin,space_at.basis).origin.is_finite(): return space_at
		return BLOCKED
	var info=Round.INFO[key]
	var result=Transform3D(Basis.IDENTITY,Vector3.INF)
	if key=="board":
		for bed in Round.Power.BEDS:
			if reserved(bed,vehicle): continue
			result=candidate(false,c.ORIGIN+bed,Round.yaw(key),except(vehicle))
			if result.origin.is_finite(): return result
		return BLOCKED
	for offset in [Vector3.ZERO,Vector3.BACK*1.64,Vector3.BACK*3.2,Vector3.BACK*4.7]:
		result=candidate(key=="motorcycle",c.ORIGIN+info.bay+offset,Round.YAW,except(vehicle))
		if result.origin.is_finite(): break
	return result

func tow(vehicle,model="motorcycle") -> Transform3D:
	var ignore=except(vehicle)
	if Round.is_car(model):
		for offset in [0.,.39,-.19]:
			var at=c.ORIGIN+Round.Power.CAR_LANE+Vector3.RIGHT*offset
			var stop=automobile(model,at,PI,ignore)
			if stop.origin.is_finite() and Round.Power.near_pump(stop*Round.Cars.cap(model)-c.ORIGIN,true): return stop
		return BLOCKED
	for offset in [Vector3.ZERO,Vector3.FORWARD*.64,Vector3.BACK*.63]:
		var stop=candidate(true,c.ORIGIN+Round.Power.LANE+offset,PI,ignore)
		if stop.origin.is_finite(): return stop
	return BLOCKED

# Do not rely on the tyre probe hitting a second chassis in the same
# physics step. There is exactly one inductive receiver per bed.
func reserved(at: Vector3,vehicle) -> bool:
	var index=Round.Power.bay(at)
	if index<0: return false
	for other in c.rides.vehicles.values():
		if other!=vehicle and not other.motor and Round.Power.bay(other.frame.origin-c.ORIGIN)==index: return true
	return false

func restore(key: String,park: Array) -> Transform3D:
	if Round.is_car(key):
		var saved=automobile(Round.kind(key),c.ORIGIN+Round.decode(park),park[3],except(null))
		return saved if saved.origin.is_finite() else bay(key)
	if Round.kind(key)=="board" and reserved(Round.decode(park),null): return bay(key)
	var start=candidate(Round.kind(key)=="motorcycle",c.ORIGIN+Round.decode(park),park[3],except(null))
	if not start.origin.is_finite(): start=bay(key)
	return start

func visible(p,vehicle) -> bool:
	var start=p.global_position+Vector3.UP*1.1
	var end=vehicle.body.global_position+Vector3.UP*(.79 if vehicle.motor else .17)
	ray.from=start; ray.to=end; ray.exclude=[p.get_rid(),vehicle.body.get_rid()]
	return space.intersect_ray(ray).is_empty()

func exit_for(p,vehicle,seat: int,taken: Vector3=Vector3.INF) -> Vector3:
	var at=vehicle.body.global_position
	var face=Basis(Vector3.UP,vehicle.motion.yaw)
	var avoid: Array[RID]=[p.get_rid(),vehicle.body.get_rid()]
	var side=-1. if seat==0 else 1.
	var seat_at=at+face.z*(.72 if seat==1 else .24) if vehicle.motor else at
	var choices=[]
	var half=vehicle.footprint.size.x*.5
	var z=0.
	if vehicle.car:
		var hip=Round.Cars.hip(vehicle.code,seat)
		side=-1. if hip.x<0. else 1.
		z=hip.z
		seat_at=at+face*Vector3(hip.x,0.,z)
	if not vehicle.powered:
		# No way to reposition. Try the door side first, including narrower
		# gaps, then the other side and the ends of this same chassis.
		for direction in [side,-side]:
			for offset in [0.,.68,-.68,1.28,-1.28,1.86,-1.86]:
				if absf(z+offset)>vehicle.footprint.size.z*.5+.67: continue
				for width in [half+.591,half+.38]:
					choices.append(Vector2(direction*width,z+offset))
		for end in [vehicle.footprint.end.z+.61,vehicle.footprint.position.z-.61]:
			for x in [0.,side*half,-side*half]:
				choices.append(Vector2(x,end))
		if not vehicle.motor:
			choices.append(Vector2(0.,1.64))
			choices.append(Vector2(0.,-1.64))
	elif vehicle.car:
		for offset in [0.,.65,-.65,1.24,-1.24]:
			for direction in [side,-side]:
				choices.append(Vector2((half+.591)*direction,z+offset))
		choices.append(Vector2(0.,vehicle.footprint.end.z+.65))
		choices.append(Vector2(0.,vehicle.footprint.position.z-.65))
	else:
		choices=[Vector2(side*.96,0),Vector2(-side*.96,0),Vector2(side*.96,-.59),Vector2(-side*.96,-.59),Vector2(side*.96,.59),Vector2(-side*.96,.59),Vector2(0,1.64),Vector2(0,-1.64)]
		if taken.is_finite():
			choices.insert(2,Vector2(side*.96,.68))
			choices.insert(3,Vector2(-side*.96,.68))
	if not vehicle.motor:
		# Prefer stepping clear of the pull, without losing the last safe exit.
		var service=c.rides.service
		var bed=service.capture_bay(c.rides,vehicle,service.open_bays(c.rides))
		if bed>=0:
			var centre=c.ORIGIN+Round.Power.BEDS[bed]
			for offset in choices.duplicate():
				var landing=at+face*Vector3(offset.x,0,offset.y)
				if landing.distance_squared_to(centre)<.8*.8:
					choices.erase(offset); choices.append(offset)
	var q=c.residential_space.query(seat_at) if vehicle.powered else c.residential_space.standing_probe(p)
	if not vehicle.powered: avoid=except(vehicle)
	for local in choices:
		var target=at+face*Vector3(local.x,0,local.y)
		ray.exclude=avoid
		var spot=ground(target)
		if not spot.is_finite() or not c.residential_space.contains(c,spot): continue
		spot+=Vector3.UP*.028
		if taken.is_finite() and spot.distance_squared_to(taken)<.59*.59: continue
		q.collision_mask=11; q.exclude=[p.get_rid()]
		if vehicle.powered:
			q.motion=Vector3.ZERO; q.transform.origin=spot+Vector3.UP*.89
			if not space.intersect_shape(q,1).is_empty(): continue
			q.collision_mask=9
		else:
			if not c.residential_space.can_walk_away(c,q,spot): continue
			# cast_motion ignores initial overlaps, including a thin closed leaf.
			ray.from=seat_at+Vector3.UP; ray.to=spot+Vector3.UP
			if not space.intersect_ray(ray).is_empty(): continue
		q.exclude=avoid
		q.transform.origin=seat_at+Vector3.UP*1.08; q.motion=spot-seat_at
		var sweep=space.cast_motion(q)
		if sweep.size()==2 and sweep[0]>=.999: return spot
	return Vector3.INF
