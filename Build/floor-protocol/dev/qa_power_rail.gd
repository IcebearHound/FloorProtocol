extends "res://dev/qa_forecourt.gd"
## D2-03 -> D2-04 with the battery, road, roller door and charge in place.
## Look at the tray before and after using the actual collection input.
var offered=false
var retired=false

func no_proxies() -> bool:
	for prop in c.five_day.physical_sources.values():
		if is_instance_valid(prop) and prop.is_visible_in_tree(): return false
	return true

func fuel_follow_public_map() -> bool:
	if not await super.fuel_follow_public_map(): return false
	var rail=c.five_day.fuel.drawer
	for i in 210:
		if is_equal_approx(rail.pan.position.z,rail.OFFER): break
		await step()
	await capture_endpoint("offered")
	print("POWER_SLIDE open=",rail.pan.position.z," actor=",c.five_day.actors.fuel_staff.rotation.y," eye=",p.camera.global_position-c.ORIGIN," aim=",c.aim())
	if not check(rail.loadout.is_visible_in_tree() and rail.loadout.get_child_count()==4+rail.wedges.size() and rail.wedges.size()==2 and is_equal_approx(rail.pan.position.z,rail.OFFER) and no_proxies(),"the service kit and both wedge positions slide through the window"): return false
	offered=true
	return check(c.aim()=="five_fuel_counter" and is_instance_valid(rail.duty),"employee keeps a hand on the tray in reach")

func physical(task_id: String,move_to_station: bool=true) -> bool:
	if not await super.physical(task_id,move_to_station): return false
	if task_id!="power": return true
	var rail=c.five_day.fuel.drawer
	for i in 120:
		if is_equal_approx(rail.pan.position.z,rail.HOME): break
		await step()
	await capture_endpoint("returned")
	print("POWER_SLIDE closed=",rail.pan.position.z," held=",p.inventory.equipped)
	retired=not rail.loadout.visible and is_equal_approx(rail.pan.position.z,rail.HOME)
	return check(offered and retired and no_proxies() and p.inventory.equipped=="portable_power","attendant retracts the empty drawer after the transfer")

func route():
	await super.route()
	if failures.is_empty(): check(offered and retired,"saw both ends of the rail travel")
