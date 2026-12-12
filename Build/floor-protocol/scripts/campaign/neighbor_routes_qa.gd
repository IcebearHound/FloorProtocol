extends "res://scripts/campaign/home_upgrade_qa.gd"
func run():
	output="res://qa/v088-neighbor-jobs"; DirAccess.make_dir_recursive_absolute(output)
	game.campaign.model.save_path="user://qa-neighbor-routes-v088.json"; game.start_campaign(); c=game.campaign; p=game.local_player; p.set_physics_process(false); c.paused=true
	await settle()
	var shop=c.map.get_node("District/SixTwelve/AutomaticDoors"); shop.set_physics_process(false)
	shop.get_node("Left").position.x=-1.14; shop.get_node("Right").position.x=1.14; await settle()
	for index in range(6):
		var path=c.residential_life.departure(index); var bad=[]; var count=0
		for segment in range(1,path.size()):
			for i in range(ceili(path[segment-1].distance_to(path[segment])/.25)+1):
				var at=path[segment-1].move_toward(path[segment],i*.25)+c.ORIGIN
				var ray=PhysicsRayQueryParameters3D.create(at+Vector3.UP*.42,at-Vector3.UP*.5,1)
				var hit=game.get_world_3d().direct_space_state.intersect_ray(ray); count+=1
				if hit.is_empty() or hit.normal.y<.65:
					if bad.size()<10: bad.append(str(at-c.ORIGIN)+" no support")
					continue
				at=c.residential_life.ground_position(at); at.y+=.025
				if not c.residential_space.clear_position(c,at) and bad.size()<10: bad.append(str(at-c.ORIGIN)+" obstruction")
		check(bad.is_empty(),"resident %s departure route %s supported capsule samples; %s"%[index,count,bad])
	var visitor=c.targets.neighbor_3.get_parent(); visitor.position=Vector3(-28,-6.4,20.8); visitor.visible=true; shop.hold=0; shop._physics_process(.1)
	check(shop.hold>0,"shop doors detect approaching resident without a player")
	var nav=c.handbook.navigation; nav.build(c)
	for pair in [[Vector3(0,0,4),Vector3(-28,0,-15)],[Vector3(-28,0,-15),Vector3(13,-6.4,41)],[Vector3(4,0,12),Vector3(-4,3.2,4)]]:
		nav.plan(c,pair[0],pair[1]); check(not nav.route.is_empty(),"navigation connects buildings and storeys "+str(pair))
		if pair[0].x< -16 and pair[0].y==0: check(nav.route.any(func(v): return v.y< -6),"second building route descends before crossing street")
	var report={"checks":checks.size(),"failures":failures,"details":checks}; FileAccess.open(output.path_join("routes.json"),FileAccess.WRITE).store_string(JSON.stringify(report,"\t")); print("NEIGHBOR_ROUTES_QA ",report)
	game.return_menu(); await settle(); get_tree().quit(0 if failures.is_empty() else 1)
