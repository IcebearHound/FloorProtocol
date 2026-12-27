extends "res://dev/qa_five_day_continuous.gd"
## Put the starter pliers low down in a real bag and leave the food tab
## selected. Find them from the book, then continue the unmodified job.
func hit_key(code):
	key(code); key(code,false)
	for frame in 6: await process_frame
	await step(12)

func dropped_tool(key_name: String,work: Dictionary) -> bool:
	var station=c.handbook.navigation_destination()
	if not check(station.get("key","")==work.route and not station.has("recover"),"pliers travel with me before the drop"): return false
	await hit_key(KEY_G)
	await step(35)
	if not check(not c.campaign_inventory.contents().has(key_name),"place just the tool on the ground"): return false
	await hit_key(KEY_ESCAPE)
	var route=c.handbook.navigation_route()
	var id=route.get("recover","")
	if not check(id!="" and route.title.contains("钳") and route.key==work.route,"the marked job points to my own loose tool"): return false
	var target=game.ground.position(game.ground.ledger(true).ground[id])
	check(route.goal.distance_to(target)<.01,"dropped tool retains floor height")
	check(c.objective.text.contains("捡回"),"HUD identifies the missing pliers")
	await capture_endpoint("turn-back")
	await hit_key(KEY_J)
	var task=c.five_day.carbon.page.current()
	check(task.tracked and task.placed and not task.have,"ledger distinguishes a dropped part from an unsourced one")
	await capture_endpoint("on-floor")
	await hit_key(KEY_J)
	var d=target+Vector3.UP*.09-p.camera.global_position
	p.yaw=atan2(-d.x,-d.z); p.pitch=atan2(d.y,Vector2(d.x,d.z).length())
	await step(10)
	if not check(game.ground.target(p)==id,"recover using the normal aim ray"): return false
	await hit_key(KEY_E)
	await step(35)
	route=c.handbook.navigation_destination()
	if not check(not route.has("recover") and route.get("key","")==station.key and route.goal.distance_to(station.goal)<.02,"E returns to the unchanged handoff without completing it"): return false
	if not check(c.campaign_inventory.contents().has(key_name) and not c.public.five_day.done.has("pliers"),"one recovered tool and no free repair"): return false
	await hit_key(KEY_B)
	return true

func d1_repair_tool() -> bool:
	var inv=c.campaign_inventory
	var phone=c.handbook.phone
	var book=c.five_day.carbon
	var pliers="repair_pliers"
	var hand=p.inventory.equipped
	var before=inv.contents().duplicate(true)
	var old=inv.order.find(pliers)
	if not check(old>=0 and inv.order.size()<36,"personal tool with room to move"): return false
	inv.assign("bag",35,{"item":pliers})
	await hit_key(KEY_B)
	if not await opening_click(phone.dividers.tabs[1],"open supplies"): return false
	if not check(not phone.errand.visible and not phone.inventory_bag_slots[35].visible,"no errand on the soup or water"): return false
	await hit_key(KEY_ESCAPE)
	await hit_key(KEY_J)
	var page=book.page
	if not check(is_instance_valid(page) and page.buttons.has("pack") and page.current().gear==pliers,"active workbook entry for Zhou"): return false
	var work=page.current()
	print("ERRAND ",work)
	if not await opening_click(page.buttons.pack,"see the pair of cutters"): return false
	for frame in 7: await process_frame
	var cell=phone.inventory_bag_slots[35]
	var sc=phone.dividers.scroll
	var slip=phone.errand
	print("POCKET cell ",cell.get_global_rect()," in ",sc.get_global_rect()," slip ",slip.get_global_rect()," in ",c.panel_body.get_parent().get_global_rect())
	check(cell.is_visible_in_tree() and cell.highlighted and sc.get_global_rect().grow(1).encloses(cell.get_global_rect()),"changed filter and scrolled to the exact stack")
	if not check(slip.is_visible_in_tree() and slip.assignment==work and slip.caption.text.replace("\n","")==work.title,"same current, actionable objective"): return false
	check(c.panel_body.get_parent().get_global_rect().encloses(slip.get_global_rect()),"entire pocket slip reachable without outer scroll")
	await capture_endpoint("slip")
	if not check(not work.route.is_empty(),"eligible for tracing"): return false
	if not await opening_click(slip,"trace the handoff"): return false
	check(not c.panel.visible and c.handbook.tracked_place==work.route and c.handbook.tracked_event=="D1-01","tracking scoped to today's repair")
	check(p.inventory.equipped==hand and not c.public.five_day.done.has("pliers") and before==inv.contents(),"route selection never equips or spends anything")
	await hit_key(KEY_B)
	check(slip.is_visible_in_tree() and slip.assignment.tracked,"reopened to tracked job")
	if "--recover" in OS.get_cmdline_user_args() and not await dropped_tool(pliers,work): return false
	if not await opening_click(slip,"remove manual tracking"): return false
	check(c.handbook.tracked_place.is_empty() and c.handbook.tracked_event.is_empty() and not c.panel.visible,"tracking cleared")
	inv.assign("bag",old,{"item":pliers})
	return await super.d1_repair_tool()
