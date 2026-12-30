extends "res://dev/qa_forecourt.gd"
## D2-03 -> D2-04 with the battery, road, roller door and charge in place.
## Look at the tray before and after using the actual collection input.
var offered=false
var retired=false
var checked_prices=false

func aim(target: Node3D):
	if not checked_prices and current_endpoint()=="D2-03" and target==c.targets.five_fuel_counter and not c.public.five_day.done.has("register") and c.Reach.accessible(p,target):
		checked_prices=true
		var rail=c.five_day.fuel.drawer
		var window=c.map.get_node("CashWindow")
		var funds=c.public.funds
		check(rail.pan.position.is_equal_approx(Vector3(0,rail.STOW,rail.HOME)) and is_zero_approx(window.get_node("SlidingSash").position.x),"open window, no kit during registration")
		var staff=c.five_day.actors.get("fuel_staff")
		check(is_instance_valid(staff) and staff.is_visible_in_tree() and staff.avatar.is_visible_in_tree()
				and window.to_local(staff.global_position).distance_to(Vector3(0,-1.16,-.89))<.12
				and not window.get_node("SlidingSash/AfterHours").visible,"on-duty clerk behind the open collection window")
		if check(c.targets.has("fuel_spares_board"),"separate price card"):
			await super.aim(c.targets.fuel_spares_board)
			if check(c.aim()=="fuel_spares_board","right-hand card is readable from the real approach"):
				key(KEY_E); key(KEY_E,false); await step(3)
				check("维修材料" in c.notice.text and "外场" in c.notice.text,"published prices and original till")
				await capture_endpoint("fuel-inquiry")
				key(KEY_Q); key(KEY_Q,false); await step(3)
				check("左边" in c.notice.text and c.public.funds==funds and not c.public.five_day.done.has("register"),"wrong window points left without registering")
	await super.aim(target)
	if checked_prices and target==c.targets.get("five_fuel_counter") and not c.public.five_day.done.has("register"):
		await capture_endpoint("fuel-open")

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
	var home=Vector3(0,rail.STOW,rail.HOME)
	for i in 210:
		if rail.pan.position.is_equal_approx(home): break
		await step()
	await capture_endpoint("returned")
	print("POWER_SLIDE closed=",rail.pan.position.z," held=",p.inventory.equipped)
	retired=not rail.loadout.visible and rail.pan.position.is_equal_approx(home)
	return check(checked_prices and offered and retired and no_proxies() and p.inventory.equipped=="portable_power","attendant stows the empty tray after the transfer")

func route():
	await super.route()
	if failures.is_empty(): check(offered and retired,"saw both ends of the rail travel")
