extends "res://dev/qa_pad_shift.gd"
## Start from the duty desk and use genuine pad edges. Unlike a manual
## _input call this exercises the menus, focus policy and virtual cursor.
const Book=preload("res://scripts/shift_log.gd")

func press_region(area: Rect2,name: String) -> bool:
	for frame in range(480):
		var at=game.hud.canvas.get_global_transform_with_canvas()*area.get_center()
		var d=at-pad.desk.point
		if not pad.desk.active: break
		if d.length()<10.:
			stick(Vector2.ZERO)
			await process_frame
			await tap(JOY_BUTTON_A)
			clicks+=1
			await process_frame
			return true
		stick(d.normalized()*(.34 if d.length()<35. else .55 if d.length()<120. else .85))
		await process_frame
	stick(Vector2.ZERO)
	return check(false,"move to "+name)

func shift() -> bool:
	var desk=game.menu_stage
	if not await until(func(): return desk.room_interactive(),"duty desk ready",60.): return false
	axis(JOY_AXIS_LEFT_X,.4); axis(JOY_AXIS_LEFT_X,0.)
	await process_frame
	pad=game.field_pad
	if not await travel(desk.buttons.modes,"special shifts"): return false
	if not await until(func():return desk.page=="modes","facility night entry"): return false
	var solo=game.hud.menu_controls.find_child("Solo",true,false)
	if not await travel(solo,"solo facility"): return false
	if not await until(func(): return game.phase=="playing" and pad.mode=="field" and game.pointer.gameplay() and game.nav_ready,"hand back control in the facility",160.): return false
	var p=game.local_player
	var guide=game.guidance
	var h=game.hud
	if not check(Book.standalone(game) and not h.rules_visible and guide.selected=="reception","no phone or residual ticket; joint inspection first"): return false
	await shot("start")
	var clock=game.state.elapsed
	await tap(JOY_BUTTON_DPAD_UP)
	if not await until(func():return pad.desk.active and Book.shown(game),"up opens the reader"): return false
	await shot("notice")
	await tap(JOY_BUTTON_RIGHT_SHOULDER)
	if not await until(func():return h.journal_page==1 and not p.monitor and not p.inventory.bag_open,"shoulder opens real orders, not the pack"): return false
	var jobs=Book.tickets(game)
	if not check(jobs.size()==game.state.orders_required and jobs[0].reading.is_empty(),"only assigned papers, no leaked numbers"): return false
	if not await press_region(Book.ticket(0,jobs.size()),"first open ticket"): return false
	if not check(guide.selected==jobs[0].key,"select inspection with the actual pointer"): return false
	await shot("paper")
	await tap(JOY_BUTTON_RIGHT_SHOULDER)
	if not await until(func(): return h.journal_page==2,"route selector"): return false
	if not check(Book.pages(guide)>1,"several stops"): return false
	if not await press_region(Book.NEXT,"next page"): return false
	if not check(guide.page==1,"click jumps to next stops"): return false
	var pick=guide.entries[Book.PER_PAGE].key
	if not await press_region(Book.target(0),"tenth stop"): return false
	if not check(guide.selected==pick and game.state.elapsed>clock,"a new waypoint while time keeps running"): return false
	await shot("bearing")
	await tap(JOY_BUTTON_B)
	if not await until(func():return pad.mode=="field" and game.pointer.gameplay() and h.modal=="" and not h.rules_visible and not p.crouching,"B closes only the book"): return false
	await shot("return")
	# Outside the reader the same bumper opens the pack. Select either
	# item without triggering its former shortcut or spending it.
	if not check(pad.binding(JOY_BUTTON_RIGHT_SHOULDER)==KEY_B and pad.binding(JOY_BUTTON_DPAD_RIGHT)==KEY_G,"field pack and ground bindings"): return false
	var cells=int(p.supplies.get("battery",0))
	var tools=p.tool_charges
	await tap(JOY_BUTTON_RIGHT_SHOULDER)
	var pack=h.backpack
	if not await until(func():return pack.visible and p.inventory.bag_open and pad.desk.active,"RB opens only the facility backpack"): return false
	for item in ["battery","tool"]:
		var slot=p.inventory.ORDER.find(item)
		if not check(slot>=0,"pack entry for "+item): return false
		if not await press_region(pack.cell(slot),"select "+item): return false
		if not check(pack.visible and pack.selected==slot,"reachable through the actual inventory: "+item): return false
	await shot("supplies")
	if not await travel(pack.inspection.lens,"inspect role tool"): return false
	if not await until(func():return pack.inspection.enlarged,"open the lens on the selected tool"): return false
	await shot("role-tool")
	await tap(JOY_BUTTON_B)
	if not await until(func():return pack.visible and not pack.inspection.enlarged and pad.desk.active,"return from the lens without losing selection"): return false
	await tap(JOY_BUTTON_B)
	if not await until(func():return pad.mode=="field" and not pack.visible and not p.inventory.bag_open,"close the pack before monitoring"): return false
	if not check(int(p.supplies.get("battery",0))==cells and p.tool_charges==tools,"browse without spending the battery or role tool"): return false
	await tap(JOY_BUTTON_LEFT_SHOULDER)
	if not await until(func():return p.monitor and h.monitor_panel.visible and pad.desk.active,"LB opens portable console"): return false
	await shot("portable")
	await tap(JOY_BUTTON_B)
	if not await until(func():return not p.monitor and pad.mode=="field","B closes only the monitor"): return false
	print("SHIFT_LIVE stop=",pick," orders=",jobs.size()," count=",clicks)
	return check(not game.pointer.engaged and Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED,"desktop never captured")
