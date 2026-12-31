extends "res://dev/qa_five_day_continuous.gd"
## Start on the way back from repairing the house. Use the actual two
## stations. Move the needle to the replacement boundary, not the player.
const Meter=preload("res://scripts/campaign/cell_meter.gd")
const Calls=preload("res://scripts/campaign/camera_calls.gd")
const BELL="five_fixed_alarm"
var supply
var prep

func route():
	supply=c.five_day.preparation
	var f=c.model.data.five_day
	prep=f.world.preparation
	if not check(f.event=="D4-04" and prep.backup_connected and f.items.fixed_alarm and supply.cells()>=2,"test house has both devices and two actual batteries"):return
	if not p.effective_flashlight():
		dispatched_key(KEY_F); dispatched_key(KEY_F,false)
		await step(15)
	if not await visit(BELL,"fixed_alarm"): return
	var start=supply.cells()
	if not check(supply.offer(BELL).is_empty() and not shown() and not c.prompt.text.contains("电池"),"no prompt for a working alarm"):return
	await capture_endpoint("working")
	# A public snapshot where the cells belong to someone else must
	# never offer the action, even though the collective count is high.
	var old=c.public
	c.public=old.duplicate(true)
	var ledger=c.public.physical_items
	ledger.bags[ledger.members[str(p.peer_id)]].battery=0
	c.public.five_day.world.preparation.alarm_energy=23.
	c.public.five_day.world.preparation.backup_seconds=420.
	c.public.power=120.
	check(supply.cells()==0 and not Calls.service(c.public,supply.cells()) and int(c.public.supplies.battery)==start,"a teammate's cell cannot service a camera")
	for key in [BELL,"pantry"]:
		check(supply.offer(key).cells==0 and not supply.replace_cell(key),"cannot spend someone else's cell: "+key)
	c.public=old
	check(not supply.low_alarm({"alarm_energy":50.001}) and supply.low_alarm({"alarm_energy":50.}),"including exactly half on the shared alarm")
	check(not supply.low_backup({"backup_connected":true,"backup_seconds":1000.001}) and supply.low_backup({"backup_connected":true,"backup_seconds":1000.}),"include exactly 1000 on backup")
	prep.alarm_energy=50.
	var carry=c.model.data.physical_items
	var bag=carry.bags[carry.members[str(p.peer_id)]]
	bag.battery=0; c.model.data.supplies.battery=0
	c.public=c.model.public_view()
	await step(8)
	if not check(shown() and c.icon_hints.cell.cells==0 and c.icon_hints.cell.hint=="[ 左键 ] 换电池" and not supply.replace_cell(BELL),"empty pocket keeps a grey replacement key"):return
	await spend()
	if not check("备用电池" in c.notice.text and supply.cells()==0 and prep.alarm_energy<=50.,"no-cell click explains the shortage without charging"):return
	await capture_endpoint("no-cell")
	bag.battery=start; c.model.data.supplies.battery=start
	c.public=c.model.public_view()
	await step(8)
	if not check(shown() and c.prompt.text.contains("[ 左键 ] 换电池"),"one-cell replacement shown on the actual bell"): return
	await capture_endpoint("half")
	await spend()
	if not check(supply.cells()==start-1 and prep.alarm_energy==100. and not shown(),"左键 actually recharges the bell once and retires the control"): return
	check(not supply.replace_cell(BELL),"full alarm no longer owns 左键")
	c.request("five_lure","battery","")
	await step(5)
	check(supply.cells()==start-1,"stale action at full charge is not payable")
	for i in 450:
		if c.notice_time<=0: break
		await step()
	if not await visit("pantry","pantry"): return
	prep.backup_seconds=1170.
	c.public=c.model.public_view()
	await step(8)
	if not check(not shown() and not c.prompt.text.contains("补电") and not supply.replace_cell("pantry"),"no kitchen offer when full"):return
	prep.backup_seconds=470.
	c.public=c.model.public_view()
	await step(8)
	if not check(shown() and c.prompt.text.contains("[ 左键 ] 补电") and supply.offer("pantry").goal<100,"meter shows the actual partial charge"):return
	var device=supply.surveillance.power_unit
	if not check(is_instance_valid(device) and device.visible and device.get_node("Charge").text=="%d%%"%supply.offer("pantry").level,"original station on the worktop reads the same charge"): return
	print("PANTRY_AIM ",c.targets.pantry.global_position-c.ORIGIN," delta to power=",device.global_position-c.targets.pantry.global_position," size=",c.targets.pantry.get_child(0).shape)
	await capture_endpoint("backup")
	await aim(device.get_node("Charge"))
	print("POWER_AIM ",c.aim()," ",c.prompt.text)
	if not check(c.aim()=="pantry","the actual gauge is inside the original interaction"):return
	await capture_endpoint("screen")
	await spend()
	check(prep.backup_seconds>1065. and prep.backup_seconds<=1070. and supply.cells()==start-2 and not shown(),"second physical cell adds 600 seconds before live drain")
	check(device.get_node("Charge").text=="89%","live charge remains readable after the control disappears")
	await capture_endpoint("recharged")

func shown() -> bool:
	return c.icon_hints.is_visible_in_tree() and c.icon_hints.get_children().any(func(n):return n.get_script()==Meter and n.visible)

func visit(key_name: String,station: String) -> bool:
	if not await walk_target("meter "+station,key_name,point(station)):return false
	await aim(c.targets[key_name])
	await step(7)
	print("CELL_TARGET ",key_name," at=",p.position-c.ORIGIN," aimed=",c.aim()," text=",c.prompt.text," count=",supply.cells())
	return check(c.aim()==key_name,"real device in reach: "+station)

func spend():
	dispatched_key(MOUSE_BUTTON_LEFT); dispatched_key(MOUSE_BUTTON_LEFT,false)
	await step(16)
	print("CELL_RESULT remaining=",supply.cells()," power=",prep.alarm_energy," backup=",prep.backup_seconds," control=",c.prompt.text)
