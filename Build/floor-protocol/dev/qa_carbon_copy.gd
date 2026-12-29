extends "res://dev/qa_five_day_continuous.gd"
## Start at the actual pause-menu checkpoint made at the end of the repair.
## Walk from the closed door to the porch. No station, angle, inventory or
## story prefill bypasses the host's reach, ownership or chapter checks.
const Record=preload("res://scripts/campaign/meter_record.gd")

func button(name: String) -> bool:
	var page=c.five_day.carbon.page
	if not check(is_instance_valid(page) and page.buttons.has(name) and page.buttons[name].is_visible_in_tree(),"has action "+name): return false
	await click_card(page.buttons[name])
	return true

func click_card(tile: Button):
	var at=tile.get_global_transform_with_canvas()*(tile.size*.5)
	for pressed in [true,false]:
		var event=InputEventMouseButton.new()
		event.position=at; event.global_position=at; event.button_index=MOUSE_BUTTON_LEFT; event.pressed=pressed
		root.push_input(event,true)
		await process_frame
	await step(8)

func turn_to(target: Node3D):
	await aim(target)
	await step(16)
	var carbon=c.five_day.carbon
	print("PORCH ",target.name," feet=",p.position-c.ORIGIN," eye=",p.camera.global_position-c.ORIGIN," target=",target.global_position-c.ORIGIN," glimpse=",carbon.spot," phase=",carbon.phase," door=",c.model.flag("home_door_open")," can_read=",carbon.can_read())

func press(code: int):
	key(code); key(code,false)
	await step(9)

func route():
	await step(65)
	var carbon=c.five_day.carbon
	var story=c.public.five_day
	if not check(story.event=="D1-02" and Record.phase(c.public)=="letter","first handoff unlocked the letter"): return
	if not check(carbon.slot!=null and carbon.meter!=null,"fitted slot and register"): return
	var before=story.done.duplicate()
	var supplies=c.public.supplies.duplicate()
	var money=c.public.funds
	var leaf=carbon.slot.fitting
	var meter=carbon.meter.assembly
	await aim(leaf)
	p.yaw+=PI
	await step(16)
	await press(KEY_J)
	if not check(c.modal_key==carbon.MODAL and is_instance_valid(carbon.page),"read the guide without facing the door"): return
	var guide=carbon.page
	if guide.insert()!="slip":
		if not await button("slip"): return
	check(guide.showing_notice() and guide.slip.has("guide") and not guide.nearby,"letter explains the indoor approach")
	check(not guide.buttons.has("take") and not guide.buttons.has("paper"),"no remote pickup through either control")
	await capture_endpoint("letter-guide")
	await press(KEY_ESCAPE)
	await turn_to(leaf)
	await capture_endpoint("first-letter")
	c.request(carbon.ACTION,"heard")
	c.request(carbon.ACTION,"copy",Record.digits(c.public))
	check(not c.model.has_fact(Record.KNOCK) and not c.model.has_fact(Record.COPY),"cannot skip ahead")
	await press(KEY_J)
	if not check(c.modal_key==carbon.MODAL and c.panel.visible and game.ui_block,"J opens the paper notebook"): return
	await capture_endpoint("letter-open")
	if not await button("prev"): return
	check(carbon.page.sheet().id=="D1-01" and not carbon.page.sheet().live,"yesterday's work is not an active job")
	if not await button("last"): return
	if not check(carbon.page.buttons.has("take") and carbon.page.buttons.has("paper"),"the printed bill and the take button are available at the slot"): return
	if not await button("paper"): return
	if not check(c.model.has_fact(Record.SLIP) and not c.model.flag("home_door_open"),"retrieving the sheet cannot admit a visitor"): return
	check(carbon.page.showing_notice() and carbon.page.slip.state=="read" and not carbon.page.entering(),"show the outdoor locator, not the drums")
	check(not carbon.page.buttons.has("take") and not carbon.page.buttons.has("paper"),"no stale pickup after detaching the bill")
	await capture_endpoint("detached")
	c.request(carbon.ACTION,"copy",Record.digits(c.public))
	check(not c.model.has_fact(Record.COPY),"cannot read through the front wall")
	await press(KEY_ESCAPE)
	check(not c.panel.visible and not game.ui_block and not is_instance_valid(carbon.veil),"Esc restores the exact owner")
	await aim(c.targets.home_door)
	await press(KEY_E)
	await step(96)
	if not check(c.model.flag("home_door_open"),"E is still the real door"): return
	if not await walk("out to the porch",leaf.get_parent().global_position+Vector3(-.41,.015,1.27)): return
	await turn_to(meter)
	await capture_endpoint("meter")
	if not check(carbon.spot==Record.METER,"front of the physical meter"): return
	await press(KEY_J)
	if not check(is_instance_valid(carbon.page) and carbon.page.entering(),"inspection shows four writable black drums"): return
	await capture_endpoint("dial")
	if not await button("counter0"): return
	check(carbon.page.value.begins_with("0"),"clicking a blank drum can enter a leading zero")
	if not await button("clear"): return
	var truth=Record.digits(c.public)
	var wrong="9999" if truth!="9999" else "1111"
	for digit in wrong: await press(KEY_0+int(digit))
	await press(KEY_ENTER)
	if not check(carbon.page.correction!="" and not c.model.has_fact(Record.COPY),"wrong number stays editable"): return
	c.request(carbon.ACTION,"copy",wrong)
	check(not c.model.has_fact(Record.COPY),"host independently checks the number")
	if not await button("clear"): return
	for digit in truth: await press(KEY_0+int(digit))
	if not check(carbon.page.value==truth,"numbers go to the sheet, never to quick slots"): return
	if not await button("copy"): return
	if not check(Record.phase(c.public)=="wait" and c.model.has_fact(Record.COPY),"first copy retained"): return
	await capture_endpoint("counterfoil")
	await press(KEY_J)
	check(not c.panel.visible and not game.ui_block,"J closes")
	check(c.public.five_day.done==before and c.public.funds==money and c.public.supplies==supplies,"no progress, fees or consumption on the main errand")
	var revision=c.public.revision
	c.request(carbon.ACTION,"copy",truth)
	check(c.public.revision==revision,"a repeat does not write twice")
	await press(KEY_TAB)
	if not await ready_phone(): return
	c.handbook.open("tasks")
	await step(24)
	var notes=c.panel_body.find_child("NightNotes",true,false)
	if not check(is_instance_valid(notes) and notes.is_visible_in_tree(),"action app also exposes the paper book"): return
	var host=c.panel_body.get_parent()
	if host is ScrollContainer: host.ensure_control_visible(notes)
	await step(12)
	await capture_endpoint("actions")
	await click_card(notes)
	if not check(c.modal_key==carbon.MODAL and carbon.page.slip.state=="wait","phone button reopens the same counterfoil"): return
	await press(KEY_ESCAPE)
	check(not game.ui_block and not c.panel.visible,"paper to world leaves no phone cursor")
	print("CARBON_ROUTE ",checks," checks ",failures.size()," failures")
