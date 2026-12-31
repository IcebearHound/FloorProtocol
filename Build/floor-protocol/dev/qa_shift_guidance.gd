extends "res://dev/qa_maintenance.gd"
## Use the same fresh facility checkpoint as qa_loose_fuse. Present successive
## replicated inventories to the real navigator, without modifying the save.
func drill():
	p=game.local_player
	game.director.automatic=false
	game.monsters.automatic=false
	await floor_test.wait(.65)
	var live=game.state
	game.state=live.duplicate(true)
	var guide=game.guidance
	var s=game.state
	s.erase("intake_arrival")
	s.power_done=false; s.fuses_installed=false; s.fuses_inserted=0
	s.containers={"supply_campaign":{"items":{"fuse":1,"aid":1}},"supply_6":{"items":{"fuse":1}}}
	s.ground={}; s.ground_serial=0; s.team_fuses=0
	guide.refresh()
	guide.track("supply_campaign")
	check(guide.selected=="supply_campaign" and not guide.current().optional,"pin the fuse, not the optional B-07 deposit")

	# Another player takes the fuse without emptying the drawer. The cabinet
	# can still be selected as a *new* errand but cannot retain the old pin.
	s.containers.supply_campaign.items.fuse=0
	s.team_fuses=1
	guide.refresh()
	check(guide.manual_target.is_empty() and guide.selected=="supply_6" and guide.entry_for("supply_campaign").get("optional",false),"follow the remaining tube")
	check(guide.walking_distance(guide.current())<0,"no straight-line metres to B3 before the first solve")
	guide.update_route()
	if check(guide.routed and not guide.route_points.is_empty(),"find a walking path to the live drawer"):
		var at=guide.route_points[-1]
		check(game.within_reach(at,"supply_6") and guide.can_aim(at,"supply_6"),"the final cell can operate the actual drawer")
		check(guide.walking_distance(guide.current())>p.position.distance_to(guide.current().pos),"the route includes the staircase")
	guide.track("supply_campaign")
	guide.refresh()
	check(guide.selected=="supply_campaign" and guide.current().optional,"explicit supply detour remains available")

	# The public and private surveys can overlap. The same ledger row only
	# becomes a viable destination when lost property removes its walk tag.
	var key="loose_fuse_1"
	var tube={"region":"facility","item":"fuse","at":[-23.,-8.382,-6.],"yaw":0.,"walk":guide.Passage.MAIN}
	s.containers.supply_6.items.fuse=0
	s.ground["1"]=tube
	s.ground_serial=1
	guide.refresh()
	check(guide.destination(key).is_empty() and guide.entry_for(key).is_empty(),"a parcel in another walk is not a public pickup")
	tube.erase("walk")
	s.ground_serial+=1
	guide.refresh()
	guide.track(key)
	guide.update_route()
	if check(guide.selected==key and guide.routed and not guide.route_points.is_empty(),"the returned parcel has a route"):
		var at=guide.route_points[-1]
		var eye=at+Vector3.UP*1.64
		check(eye.distance_to(guide.current().pos)<=game.ground.REACH and guide.can_aim(at,key),"the last cell meets pickup reach from standing eye height")
	tube.at=[-35.5,-8.382,-13.]
	s.ground_serial+=1
	guide.refresh()
	check(guide.selected==key and not guide.routed and guide.route_points.is_empty() and guide.waypoint==guide.current().pos,"a moved parcel keeps its ID but not the old path")
	s.ground.clear()
	s.ground_serial+=1; s.team_fuses=2
	guide.refresh_at=INF
	guide._process(0.)
	check(guide.selected=="power" and guide.manual_target.is_empty() and guide.entry_for(key).is_empty(),"a teammate picking up the tube retires the route before the next poll")
	game.state=live
	guide.reset_round()
