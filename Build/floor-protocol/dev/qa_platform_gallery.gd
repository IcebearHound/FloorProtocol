extends "res://dev/qa_route_frames.gd"
## Look away from the station route and back with the same physical viewer.
## None of the dressing or the photographic wall may ride with the carriage.
var gallery: MeshInstance3D
var held_at: Transform3D
var visited=false

func capture_endpoint(tag: String="endpoint"):
	await super.capture_endpoint(tag)
	if tag in ["source-terminal","checkpoint-medical"]:
		var line=c.five_day.evacuation
		var query=line.transfer.query
		var record=c.public.five_day.world.evacuation.sources.terminal
		var used=tag=="checkpoint-medical"
		var confirm=query.phosphor.get_shader_parameter("confirmed")
		check(query.run_id==line.signs.terminal_screen and query.coach.text==record.carriage and query.destination.text==record.destination and query.run_id.text==record.car,"the physical viewer reads all three fields from the terminal")
		check(confirm==used and c.public.five_day.done.has("terminal")==used and is_equal_approx(query.button.position.z,-.012 if used else -.004),"inspection never latches the selector; E does")
		print("QUERY_CONSOLE face=",query.run_id.text," carriage=",query.coach.text," check=",confirm)
	if tag=="train-boarded":
		check(visited and gallery.global_transform==held_at,"transfer gallery stays on the platform")
	if not tag.begins_with("station-actual-platform-leg-") or visited: return
	if absf(p.global_position.x-c.ORIGIN.x-c.five_day.evacuation.entry.x)>.65: return
	gallery=c.map.get_node("B10Concourse/PlatformHardware")
	held_at=gallery.global_transform; visited=true
	check(gallery.is_visible_in_tree() and gallery.mesh.get_surface_count()<=8,"the fitted platform uses a shared static batch")
	var picture=preload("res://assets/fieldwork/cross_tunnel.png")
	var correct=false
	for j in gallery.mesh.get_surface_count():
		var finish=gallery.mesh.surface_get_material(j)
		if finish.emission_texture==picture: correct=finish.emission_operator==BaseMaterial3D.EMISSION_OP_MULTIPLY
	check(correct,"the retaining wall stays legible beyond the last coach")
	var bounds=c.map.global_transform.affine_inverse()
	var car=c.five_day.evacuation.train_copy
	var track=bounds*car.global_transform*car.get_aabb()
	var line=preload("res://scripts/campaign/platform_girders.gd")
	var tail=track.end.x+preload("res://scripts/campaign/five_day_train_departure.gd").DISTANCE
	check(absf(line.TOP-track.position.y)<.001 and line.LAST_X>tail and line.FIRST_X<track.position.x,"coach stays on the railheads for the entire 42 m ride")
	for name in ["MaintenanceLanding","ServiceToPlatformGrade","TunnelServiceLedge"]:
		var item=c.map.get_node("Underground/MetroEnclosure/"+name)
		var b=bounds*item.global_transform*item.get_aabb()
		var center=b.get_center()
		var from=c.map.to_global(Vector3(center.x,-7.,b.position.z+.06))
		var hit=c.map.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from,from-Vector3.UP*5.,1))
		print("SERVICE_GAUGE ",name," gap=",b.position.z-track.end.z," width=",b.size.z," support=",hit.collider.get_parent().name if not hit.is_empty() else "none")
		check(b.position.z>track.end.z+.08 and b.size.z>=1.199 and not hit.is_empty() and item.is_ancestor_of(hit.collider),"moving coach clears the supported service path: "+name)
	var origin=p.position; var prior=Vector2(p.yaw,p.pitch)
	var stops={"glazed":Vector3(52.15,-8.03,-70.65),"portal":Vector3(70.6,-6.97,-79.95),"towards":Vector3(38.4,-6.98,-73.86)}
	for title in stops:
		var point=c.map.to_global(stops[title])
		var direction=(point-p.camera.global_position).normalized()
		p.yaw=atan2(-direction.x,-direction.z); p.pitch=asin(direction.y)
		await step(4)
		await super.capture_endpoint("concourse-"+title)
	p.yaw=prior.x; p.pitch=prior.y
	await step(4)
	print("STATION_WRAPS at=",origin-c.ORIGIN," bounds=",gallery.get_aabb()," finishes=",gallery.mesh.get_surface_count())
	check(p.position.distance_to(origin)<.29,"free look leaves both feet on the standing platform")
