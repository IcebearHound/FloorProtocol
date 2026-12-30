extends "res://dev/qa_power_rail.gd"
## Same D2-03 -> D2-04 walk, including the counter, strap swap and live plug.
## Take the exposure off the rendered frame, without delaying the grant.
const StationContact=preload("res://dev/qa_power_station_contact.gd")
var lifting: Image
var seen_tray=false
var seen_lift=false
var saw_load=false

func observe_pack():
	if seen_lift or not p.held_item.shows("portable_power"): return
	var view=p.arm_motion
	var holder=view.item_models.get("portable_power")
	if not is_instance_valid(holder) or not holder.is_visible_in_tree(): return
	var age=float(c.public.total_time)-view.station_grip.lifted
	if age<0. or age>.30: return
	var drawer=c.five_day.fuel.drawer
	var uv=view.view_camera.unproject_position(holder.global_position)/Vector2(view.viewport.size)
	var pair=view.hand.visible() and view.driver_hand.visible() and not drawer.loadout.is_visible_in_tree()
	if age<.10:
		var body=holder.get_child(0)
		var at=drawer.loadout.get_node("portable_power").to_global(body.transform.affine_inverse().origin)
		var expected=p.camera.unproject_position(at)/p.camera.get_viewport().get_visible_rect().size
		if not seen_tray: print("STATION_TAKE age=",age," screen=",uv," tray=",expected)
		seen_tray=seen_tray or (pair and expected.distance_to(uv)<.07)
	if age<.17 or not pair: return
	print("STATION_LIFT age=",age," screen=",uv," right_mm=",view.grip_error*1000.," left_mm=",view.driver_error*1000.)
	check(view.grip_error<.003 and view.driver_error<.003,"both wrist targets stay seated during the transfer")
	seen_lift=true
	lifting=root.get_texture().get_image()

func physical(task_id: String,move_to_station: bool=true) -> bool:
	if task_id!="power": return await super.physical(task_id,move_to_station)
	RenderingServer.frame_post_draw.connect(observe_pack)
	var ok=await super.physical(task_id,move_to_station)
	RenderingServer.frame_post_draw.disconnect(observe_pack)
	if not ok: return false
	check(seen_tray and seen_lift,"one pack comes off the actual tray into two sleeves")
	var path=OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_RESULT")
	if not path.is_empty():
		check(lifting!=null and not lifting.is_empty() and lifting.save_webp(path.get_basename()+"-station-lift-detail.webp",true,.93)==OK,"capture the live handover")
	return true

func capture_endpoint(tag: String="endpoint"):
	if tag not in ["current","fuel-power","fuel-held-strap","outlet"]:
		await super.capture_endpoint(tag)
		return
	var view=p.arm_motion
	if tag=="current":
		var panel=c.five_day.fuel.charge_panel
		var line=panel.plug
		var body=view.item_models.portable_power.get_child(0)
		var level=body.get_meta("meter",-1)
		var miss=line.body.global_position.distance_to(body.to_global(line.Battery.INLET))
		var plug_hand=line.hand!=null and line.hand.visible() and not view.driver_hand.visible()
		print("STATION_LOAD meter=",level," ratio=",panel.last_level," inlet_mm=",miss*1000.," left_plug_only=",plug_hand)
		saw_load=check(plug_hand and view.hand.visible() and view.grip_error<.003 and miss<.001,"spare hand yields to the actual seated plug")
		check(body.get_node("Charge").text=="%d%%"%level and absf(.01*level-panel.last_level)<.035,"visible charge digits track the live controller")
	await super.capture_endpoint(tag)
	if tag=="fuel-power":
		check(view.driver_hand.visible() and view.driver_error<.003,"second hand still bears weight after withdrawal of the tray")
		await StationContact.verify_station(self)
	elif tag=="fuel-held-strap":
		check(not view.driver_hand.visible() and not view.item_models.portable_power.visible and view.hand.clip=="Carry","strap restores its own original one-hand grip")
	elif tag=="outlet":
		check(view.hand.visible() and not view.driver_hand.visible(),"secondary support clears the charging side before the hold")

func route():
	await super.route()
	if failures.is_empty(): check(saw_load,"observed the plug and support together under load")
