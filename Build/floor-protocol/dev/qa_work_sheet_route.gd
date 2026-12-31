extends "res://dev/qa_five_day_continuous.gd"
## Real saved construction jobs. Read the actual phone and follow real map,
## then release all inputs to the ordinary physical-work route.
const Flow=preload("res://scripts/campaign/five_day_workflow.gd")
var checked_doors=false

func route():
	if c.public.five_day.event=="D4-02" and OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_TASK_STOP")=="windows":
		await fourth_day_procurement_route()
		check(c.public.five_day.done.has("windows"),"eight panes and two independent locks secured before the same-event endpoint")
		return
	await super.route()

func tap_named(key_name: String) -> bool:
	var locate=func(): return c.panel_body.find_child(key_name,true,false)
	return await opening_click(locate.call(),key_name,locate)

func worksheet(task_id: String) -> bool:
	if not await acknowledge_items(): return false
	if not c.panel.visible: key(KEY_TAB); key(KEY_TAB,false); await step(6)
	if not await ready_phone(): return false
	if not await phone_back_home(): return false
	var apps=c.panel_body.find_children("*","Button",true,false)
	var entry=apps.filter(func(b): return b.text=="邻里互助")
	if not check(entry.size()==1,"daily work sheet uses the actual phone home"): return false
	if not await opening_click(entry[0],"邻里互助"): return false
	var f=c.public.five_day; var task=c.State.FiveDay.find_task(c.public,task_id)
	var available=c.State.FiveDay.tasks(c.public).filter(func(t):return not Flow.zone(f.event,t.id).is_empty() and not (Flow.template_ready(f) and t.id in Flow.INSPECTIONS))
	if not check(c.panel_body.find_children("WorkPoint_*","Button",true,false).size()==available.size(),"one real work target per available site"): return false
	if f.event=="D4-02":
		for zone in ["锁件","二楼","一楼"]:
			if not await tap_named("WorkZone_"+str(Flow.BOARD_ZONES[zone][0])): return false
			await capture_endpoint("work-"+str(Flow.BOARD_ZONES[zone][0]))
			var visible=c.panel_body.find_children("WorkPoint_*","Button",true,false).filter(func(b):return b.is_visible_in_tree())
			if not check(visible.size()==Flow.BOARD_ZONES[zone].size() and visible.all(func(b):return Flow.zone(f.event,str(b.name).trim_prefix("WorkPoint_"))==zone),"native tap switches floor without changing work: "+zone): return false
	var plan=c.panel_body.find_child("HousePlan_"+Flow.zone(f.event,task_id),true,false)
	if not check(is_instance_valid(plan) and plan.is_visible_in_tree() and plan.size.x>=282,"active floor is visible without expanding details"): return false
	var pins=plan.find_children("WorkPoint_*","Button",false,false)
	for b in pins:
		if not check(plan.get_global_rect().encloses(b.get_global_rect()) and not pins.any(func(other):return b!=other and b.get_global_rect().intersects(other.get_global_rect())),"unobstructed physical map pin: "+str(b.name)): return false
	if f.event=="D4-02" and not check(plan.linked.size()==3 and plan.linked.has(task_id) and plan.message.text.contains("3 扇"),"ground-floor diagram traces the three working catches"):return false
	await capture_endpoint("worksheet-"+str(f.event))
	if not await tap_named("WorkPoint_"+task_id): return false
	var target=c.five_day.physical_key(task.station)
	if not check(c.handbook.page=="map" and c.handbook.destination()==target and not c.public.five_day.done.has(task_id),"tap tracks actual physical site, never installs remotely: "+task_id): return false
	key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(5)
	return check(not c.panel.visible and not game.ui_block,"close map to work")

func fourth_day_procurement_route():
	if not c.public.five_day.done.has("board_east") and not await worksheet("board_east"): return
	await super.fourth_day_procurement_route()

func physical(task_id: String,move_to_station: bool=true) -> bool:
	if c.public.five_day.event=="D3-05" and task_id=="shutter_fit" and not checked_doors:
		checked_doors=true
		if not await worksheet(task_id): return false
	var ok=await super.physical(task_id,move_to_station)
	if ok and task_id in ["board_latch","board_release"]:
		var locks=c.five_day.preparation.boarding.locks
		var latch=task_id=="board_latch"
		var seated=(locks.rear==1. and locks.barrel.position.x<-.02 and locks.barrel.basis.is_equal_approx(Basis(Vector3.RIGHT,2.72))) if latch else (locks.front==1. and locks.cap.visible and not locks.hood.visible and absf(locks.cap.rotation.x)<.01 and locks.pawl.rotation.z< -1.5)
		if not check(seated,"last millimetres physically seated: "+task_id): return false
		await capture_endpoint("seated-"+task_id)
	if ok and task_id=="board_east":
		var next=c.task_focus.current(c)
		if not check(Flow.FRONT.all(func(id):return c.public.five_day.done.has(id)) and not next.is_empty() and not next.id in Flow.FRONT and c.handbook.destination() not in ["five_board_east","five_board_entry_side","five_board_north"],"the HUD and map retire the full ground-floor circuit without a second trip to the phone"): return false
	if ok and task_id=="board_west_front" and not c.public.five_day.done.has("board_south"):
		var before=phone_open_count; var next=c.task_focus.current(c)
		var waypoint=c.handbook.destination()
		if Flow.bank_done(c.public.five_day.done):
			return check(not c.State.FiveDay.find_task(c.public,"board_south").required and c.State.FiveDay.available(c.public,c.State.FiveDay.find_task(c.public,"board_south")) and before==phone_open_count,"witness plus one bank releases the objective; upstairs extras stay playable")
		print("WORK_LINK next=",next.id," goal=",c.goal_text()," station=",next.station," waypoint=",waypoint," requested=",c.handbook.tracked_place)
		return check(Flow.zone("D4-02",next.id)=="二楼" and c.goal_text()==next.title and waypoint==c.five_day.physical_key(next.station) and waypoint!=c.five_day.physical_key("five_"+task_id) and before==phone_open_count,"without reopening phone the real HUD and map pick another unfinished place on the selected floor")
	return ok

func capture_endpoint(tag: String="endpoint"):
	if tag not in ["grip-latch","grip-release"]:
		await super.capture_endpoint(tag)
		return
	var locks=c.five_day.preparation.boarding.locks
	var site=tag.trim_prefix("grip-")
	var part=locks.barrel if site=="latch" else locks.cap
	var stock=c.public.five_day.world.preparation.board_kits
	await super.capture_endpoint(tag)
	var command=MOUSE_BUTTON_LEFT if site=="latch" else KEY_E
	key(command,false,true)
	await step(7)
	var pose=part.global_transform
	var fraction=locks.rear if site=="latch" else locks.front
	await step(11)
	print("LOCK_HOLD ",site," f=",fraction," apparent_tip=",p.camera.unproject_position(locks.contact(site)))
	check(part.is_visible_in_tree() and pose==part.global_transform and fraction>.35 and fraction<1. and stock==c.public.five_day.world.preparation.board_kits,"released hardware stays in its seat without spending a kit: "+site)
	await super.capture_endpoint("released-"+site)
	key(command,true,true); await step(3)
