extends "res://dev/qa_hallway_hud.gd"
## The hallway fixture supplies a private save and a virtual window focus.
## Let the real fixed and idle loops run; sample raw values, not rounded HUD text.

func clocks() -> Array:
	var s=game.state
	var values=[s.elapsed,s.remaining,p.stamina]
	if c.enabled:
		values.append_array([c.phone_power.level(),c.phone_power.cellular_remaining()])
	if c.active:
		var d=c.model.data
		values.append_array([d.clock,d.total_time,d.five_day.elapsed,d.five_day.event_seconds])
	return values

func wait_ticks():
	for i in 6: await physics_frame
	await process_frame

func check_pause(place: String):
	p.stamina=35.
	var charge=c.phone_power.level() if c.enabled else 0.
	var before=clocks()
	game.pointer.lose_focus()
	await wait_ticks()
	check(clocks()==before and not game.ui_block,place+": background holds time without opening a menu")
	if c.active: check(not c.campaign_inventory.belt.visible,"pending wheel cancelled before focus returns")
	game.pointer.gain_focus()
	await wait_ticks()
	check(game.state.elapsed>before[0] and not game.pointer.engaged,place+": focus restores time, not mouse capture")
	if not c.active: check(game.state.remaining<before[1],place+": countdown resumes")
	if c.enabled: check(c.phone_power.level()<charge,place+": phone battery resumes")

	await tap(KEY_ESCAPE)
	var open=c.paused and c.modal_key=="pause" if c.active else game.hud.modal=="settings"
	if not check(open and game.ui_block,place+": Esc opens the real pause menu"): return
	before=clocks()
	await wait_ticks()
	game.pointer.lose_focus()
	await wait_ticks()
	game.pointer.gain_focus()
	await wait_ticks()
	check(clocks()==before and game.ui_block,place+": returning cannot cancel Esc")
	await tap(KEY_ESCAPE)
	await wait_ticks()
	check(not game.ui_block and game.state.elapsed>before[0],place+": Esc resumes")

func drill():
	await wait_ticks()
	c.phone_power.state().cellular_seconds=60.
	var bag=c.campaign_inventory
	var original=p.inventory.equipped
	if not check(bag.belt.advance(bag,1,1.,Time.get_ticks_msec()) and bag.belt.deadline>0,"pending change before focus loss"): return
	await check_pause("home")
	check(not bag.belt.visible and p.inventory.equipped==original,"blur cancels the wheel without equipping a new item")
	await tap(KEY_B)
	var t=game.state.elapsed
	await wait_ticks()
	check(c.modal_key=="handbook" and game.state.elapsed>t,"ordinary inventory is not pause")
	await tap(KEY_ESCAPE)

	game.director.automatic=false; game.monsters.automatic=false
	c.model.data.stage="facility"; c.public=c.model.public_view()
	c.enter_facility()
	await wait_ticks()
	await check_pause("facility")
	game.start_solo()
	p=game.local_player
	await wait_ticks()
	await check_pause("night shift")

	# Use the host mode flag with an empty peer list. A one-person room
	# still runs when its host opens settings or switches windows.
	game.practice=false
	await tap(KEY_ESCAPE)
	game.pointer.lose_focus()
	t=game.state.elapsed
	await wait_ticks()
	check(game.hud.modal=="settings" and game.state.elapsed>t,"host keeps time without guests")
	game.pointer.gain_focus()
	await tap(KEY_ESCAPE)
	game.practice=true

	# The rescue window runs even when there are no standing players and
	# the ordinary round clock has already stopped.
	c.vitals.down(p)
	await tap(KEY_ESCAPE)
	var left=p.rescue_left
	await wait_ticks()
	check(game.hud.modal=="settings" and p.rescue_left==left,"Esc also holds rescue time")
	await tap(KEY_ESCAPE)
	await wait_ticks()
	check(p.rescue_left<left,"rescue resumes")
