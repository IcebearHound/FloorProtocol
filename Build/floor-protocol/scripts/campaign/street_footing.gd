extends RefCounted
## The street spawn leaves 35 mm under the fitted soles. Lower only the
## waiting rig in the two window shots; keep its real shadows and lighting.
const CLEARANCE=.035
const DROP=CLEARANCE-.003
const SAMPLES=[Vector3.ZERO,Vector3(-.24,0,-.24),Vector3(-.24,0,.24),Vector3(.24,0,-.24),Vector3(.24,0,.24)]

var camera: Camera3D
var sites={}
var step=0.

func clear():
	if is_instance_valid(camera) and camera.tree_exiting.is_connected(clear):
		camera.tree_exiting.disconnect(clear)
	camera=null
	for rig in sites:
		var drop=sites[rig].drop
		if is_instance_valid(rig) and drop>0. and is_equal_approx(rig.position.y,-drop):
			rig.position.y=0.
	sites.clear()

func watching(c,peek,cinema) -> bool:
	var lens=peek
	if cinema.active: lens=cinema.camera if cinema.finder.street else null
	if c.public.five_day.event!="D5-01" or not is_instance_valid(lens) or not lens.current or lens.is_queued_for_deletion():
		if camera: clear()
		return false
	var p=c.game.local_player
	if c.paused or c.failure or not is_instance_valid(p) or p.hidden or p.downed or p.traversing:
		if camera: clear()
		return false
	if camera!=lens:
		clear()
		camera=lens
		camera.tree_exiting.connect(clear)
	step=clampf(c.get_process_delta_time(),0.,.035)*.24
	return true

func level(c,at: Vector3) -> bool:
	if c.residential_space.inside_home(c,at): return false
	# Sample the turning footprint once. Reject kerbs, steps, ramps,
	# missing support and mobile surfaces even when the centre is clear.
	var space=c.map.get_world_3d().direct_space_state
	var ray=PhysicsRayQueryParameters3D.new(); ray.collision_mask=1; ray.hit_from_inside=true
	for offset in SAMPLES:
		ray.from=at+offset+Vector3.UP*.35
		ray.to=at+offset-Vector3.UP*.12
		var hit=space.intersect_ray(ray)
		if hit.is_empty() or hit.normal.y<.9999 or absf(at.y-hit.position.y-CLEARANCE)>.003: return false
		if not hit.collider is StaticBody3D or hit.collider is AnimatableBody3D: return false
	return true

func seat(c,body,state):
	var rig=body.avatar
	var site=sites.get(rig)
	if site!=null and (not site.flat or not is_equal_approx(rig.position.y,-site.drop)): return
	var still=state!=null and state.phase=="siege_wait" and not state.has("tell")
	still=still and not (body.moving or body.hopping or state.moving or state.chasing or state.get("hopping",false))
	if still:
		var home=state.get("home")
		still=home!=null and home.size()==3 and body.position.distance_squared_to(Vector3(home[0],home[1],home[2]))<.000001 and rig.is_visible_in_tree()
	if site==null:
		if not still or rig.position.y!=0. or not camera.is_position_in_frustum(body.global_position+Vector3.UP*.9): return
		site={"drop":0.,"floor":body.global_position.y-CLEARANCE,"flat":level(c,body.global_position)}
		sites[rig]=site
		if site.flat: site.drop=DROP; rig.position.y=-DROP
		return
	# Motion can already snap the capsule down in the first pursuit tick.
	# Cancel that much of our offset at once; otherwise ease out over 133 ms.
	var next=move_toward(site.drop,DROP if still else 0.,step)
	if not still: next=minf(next,maxf(0.,body.global_position.y-site.floor-.003))
	if next!=site.drop:
		site.drop=next
		rig.position.y=-next
