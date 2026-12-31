extends "res://dev/qa_forecourt.gd"
## D2-03 -> D2-04 with the battery, road, roller door and charge in place.
## Look at the tray before and after using the actual collection input.
var offered=false
var retired=false
var checked_prices=false
var directions=""
var saw_counter=false

func directions_retired() -> bool:
	var row=c.field_calm.lanes.feedback
	return not directions.is_empty() and c.notice.text!=directions and (not row.is_visible_in_tree() or row.signature!=directions)

func watch_counter():
	if saw_counter or c.aim_key!="five_fuel_counter" or "[ E ] 核对社区预约" not in c.prompt.text: return
	saw_counter=true
	check(directions_retired(),"first actionable counter frame retires only the left-window directions")

func aim(target: Node3D):
	var watch_open=false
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
				var prices=c.notice.text
				await capture_endpoint("fuel-inquiry")
				await super.aim(target)
				check(c.aim()=="five_fuel_counter" and c.notice.text==prices,"turning to the clerk keeps the E price quote")
				await super.aim(c.targets.fuel_spares_board)
				check(c.aim()=="fuel_spares_board","左键 still addresses the right-hand card")
				key(MOUSE_BUTTON_LEFT); key(MOUSE_BUTTON_LEFT,false); await step(3)
				check("左边" in c.notice.text and c.public.funds==funds and not c.public.five_day.done.has("register"),"wrong window points left without registering")
				directions=c.notice.text
				await capture_endpoint("fuel-directions")
				watch_open=DisplayServer.get_name()!="headless"
				if watch_open:
					var row=c.field_calm.lanes.feedback
					check(row.is_visible_in_tree() and row.signature==directions,"左键 directions are legible before turning")
					RenderingServer.frame_post_draw.connect(watch_counter)
	await super.aim(target)
	if checked_prices and target==c.targets.get("five_fuel_counter") and not c.public.five_day.done.has("register"):
		await capture_endpoint("fuel-open")
	if watch_open:
		RenderingServer.frame_post_draw.disconnect(watch_counter)
		check(saw_counter,"observed the real registration offer before pressing E")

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
	if task_id=="register":
		return check(c.public.five_day.done.has("register") and directions_retired(),"no stale directions under the clerk's confirmation")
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
