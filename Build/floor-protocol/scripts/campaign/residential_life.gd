extends Node
## Public scene performance uses replicated chapter time, so cameras and direct
## sight see the same actors. It never decides an identity from a gesture.
var chapter
var previous_time=-1.0
var previous_day=0
var steps={}
var map_id=0
var residents=[]
var authored_routes={}
const Jobs=preload("res://scripts/campaign/neighborhood_jobs.gd")
const Layout=preload("res://scripts/campaign/neighborhood_layout.gd")
const DOORS=["npc_302","npc_303","npc_a_401","","npc_a_402","npc_b_301"]

func home(index: int) -> Vector3:
	if Layout.active(chapter): return chapter.map.to_local(Layout.resident_home(chapter,index))
	if index==3 and chapter.map.has_node("District/SixTwelve/Shopkeeper"):
		return chapter.map.to_local(chapter.map.get_node("District/SixTwelve/Shopkeeper").global_position)
	return Jobs.HOMES[index]

func stair_route(from: float,to: float,offset: Vector3=Vector3.ZERO) -> Array:
	var points=[]; var y=from
	while absf(y-to)>.1:
		if y<to:
			for p in [Vector3(9.6,y,8.7),Vector3(9.6,y,9.8),Vector3(9.6,y+1.6,14.6),Vector3(9.6,y+1.6,15.35),Vector3(12.4,y+1.6,15.35),Vector3(12.4,y+1.6,14.6),Vector3(12.4,y+3.2,9.8),Vector3(12.4,y+3.2,8.7)]: points.append(p+offset)
			y+=3.2
		else:
			for p in [Vector3(12.4,y,8.7),Vector3(12.4,y,9.8),Vector3(12.4,y-1.6,14.6),Vector3(12.4,y-1.6,15.35),Vector3(9.6,y-1.6,15.35),Vector3(9.6,y-1.6,14.6),Vector3(9.6,y-3.2,9.8),Vector3(9.6,y-3.2,8.7)]: points.append(p+offset)
			y-=3.2
	return points

func departure(index: int) -> Array:
	if Layout.active(chapter): return authored_routes.get(index,[home(index)])
	var points=[Vector3(.65,0,7.8)]
	if index==0: points.append(home(index)); return points
	points.append(Vector3(7.25,0,8.2))
	if index in [2,4]:
		points.append_array(stair_route(0,3.2)); points.append(home(index)); return points
	points.append_array(stair_route(0,-6.4))
	points.append(Vector3(15.6,-6.4,8.15))
	if index==1: points.append(home(index)); return points
	for p in [Vector3(17,-6.4,12),Vector3(17,-6.4,20.5),Vector3(-7,-6.4,20.5)]: points.append(p)
	if index==3:
		# The shop opens south onto the pavement; use its doorway instead of its east wall.
		points.append(Vector3(-28,-6.4,23.5)); points.append(Vector3(-28,-6.4,16.7)); points.append(Vector3(-33,-6.4,16.7)); points.append(Vector3(-33,-6.4,9.5)); points.append(Vector3(-36.8,-6.4,9.5)); points.append(home(index))
	else:
		points.append(Vector3(-12,-6.4,20.5)); points.append(Vector3(-12,-6.4,0)); points.append(Vector3(-9,-6.4,0)); points.append(Vector3(-9,-6.4,-11.4)); points.append(Vector3(-12,-6.4,-11.4))
		points.append_array(stair_route(-6.4,0,Vector3(-24,0,-20))); points.append(home(index))
	return points

func along(points: Array,distance: float) -> Vector3:
	for i in range(1,points.size()):
		var length=points[i-1].distance_to(points[i])
		if distance<=length: return points[i-1].lerp(points[i],distance/maxf(length,.001))
		distance-=length
	return points.back()

func ground_position(at: Vector3) -> Vector3:
	var support=-INF
	# Contact footprint anticipates low curbs and stair noses, like the player capsule.
	for offset in [Vector3.ZERO,Vector3(.26,0,0),Vector3(-.26,0,0),Vector3(0,0,.26),Vector3(0,0,-.26)]:
		var ray=PhysicsRayQueryParameters3D.create(at+offset+Vector3.UP*.42,at+offset-Vector3.UP*.45,1)
		var hit=chapter.game.get_world_3d().direct_space_state.intersect_ray(ray)
		if not hit.is_empty() and hit.normal.y>.65: support=maxf(support,hit.position.y)
	if is_finite(support): at.y=support
	return at

func resident_using_door(key: String) -> bool:
	if not Layout.active(chapter) or chapter.public.stage!="home": return false
	var index=3 if key=="service_SixTwelve_Door_Mostrator" else DOORS.find(key)
	if index<0 or not chapter.targets.has(key): return false
	for actor in residents:
		if is_instance_valid(actor) and actor.visible and actor.moving and int(actor.get_meta("resident_index",-1))==index:
			var to_door=chapter.targets[key].global_position-actor.global_position
			if absf(to_door.y)<2 and Vector2(to_door.x,to_door.z).length()<2.5: return true
	return false
