extends "res://dev/qa_rest_frame.gd"
## Let the first fade play in real time. Advance just the three presentation
## clocks thereafter; don't touch the story clock or the player's real profile.
func pressed(k:int):
	stroke(k)
	for i in 7: await process_frame

func layers():
	return Vector3(c.survival.health_bar.modulate.a,c.campaign_inventory.slots.modulate.a,c.field_calm.detail.modulate.a)

func quiet():
	var calm=c.field_calm
	calm.hand=0.
	calm.dial=0.
	calm.route=0.
	for i in 4: await process_frame

func pad(k:int):
	for down in [true,false]:
		var edge=InputEventJoypadButton.new()
		edge.device=9
		edge.button_index=k
		edge.pressed=down
		root.push_input(edge,true)
	for i in 4: await process_frame

func drill():
	await create_timer(.83).timeout
	if not check(game.auto_watch and layers()==Vector3.ONE,"fresh profile begins with a full glance"): return
	await pressed(KEY_ESCAPE)
	var button=at("AutoWatch")
	if not check(c.paused and button.is_visible_in_tree() and button.button_pressed,"adaptive mode on the live carbon slip"): return
	await click(button)
	game.auto_watch=true
	game._load_settings()
	if not check(not game.auto_watch,"explicit always-on preference survives the new default"): return
	await click(button)
	if not check(game.auto_watch and not button.hint.text.is_empty() and c.panel.get_global_rect().encloses(button.get_global_rect()),"local preference and glance legend"): return
	await capture("choice")
	game.auto_watch=false
	game._load_settings()
	if not check(game.auto_watch,"preference persisted outside campaign"): return
	await pressed(KEY_E)
	if not check(not button.is_visible_in_tree() and not button.hint.is_visible_in_tree() and at("RevertDetail").is_visible_in_tree(),"status switch never overlaps settings tools"): return
	await pressed(KEY_Q)
	await pressed(KEY_ESCAPE)
	if not check(layers()==Vector3.ONE and not c.paused,"each resume affords a glance"): return
	await capture("ordinary")
	var fading=false
	var timeout=create_timer(12.)
	while timeout.time_left>0.:
		if layers().x>0. and layers().x<1.: fading=true
		if layers()==Vector3.ZERO: break
		await process_frame
	print("STILL ",layers()," ",c.field_calm.dial," ",c.field_calm.route," ",c.field_calm.hand," ",p.stamina," ",c.handbook.stamina.max_value)
	if not check(fading and layers()==Vector3.ZERO,"fade the corners without dismissing their readouts"): return
	check(c.instrument.is_visible_in_tree() and c.instrument.modulate.a==1. and c.objective.is_visible_in_tree() and not c.objective.text.is_empty(),"first operation and its dial survive the fold")
	check(not c.field_calm.detail.is_visible_in_tree(),"no empty line between the heading and the action")
	check(c.handbook.quickbar.modulate.a==0. and c.handbook.stamina.modulate.a==0. and c.survival.needs_bars.hydration.modulate.a==0.,"no orphaned indicators")
	await capture("quiet")
	await pressed(KEY_F2)
	if not check(layers()==Vector3.ONE and c.field_reason.is_visible_in_tree() and not game.ui_block,"direct look, no menu"): return
	await quiet()
	await pad(JOY_BUTTON_BACK)
	if not check(is_instance_valid(game.field_pad) and game.field_pad.receiver.opened and layers()==Vector3.ONE,"quick selector calls the same readout"): return
	await pad(JOY_BUTTON_B)
	if not check(not game.field_pad.receiver.opened and layers()==Vector3.ONE,"still legible on returning to the room"): return
	await quiet()
	await pressed(KEY_6)
	if not check(layers()==Vector3(0,1,0) and c.campaign_inventory.buttons.all(func(b): return b.visible),"slot change wakes only the belt"): return
	await capture("change")
	await create_timer(1.52).timeout
	await quiet()
	p.health-=6.
	for i in 4: await process_frame
	if not check(layers()==Vector3(1,0,0),"incoming damage wakes only vital signs"): return
	await capture("impact")
	await quiet()
	p.stamina=55.
	for i in 4: await process_frame
	if not check(c.handbook.stamina.modulate.a==1. and layers().x==1.,"exertion remains readable"): return
	p.stamina=p.max_stamina()
	await quiet()
	p.health=27.
	for i in 6: await process_frame
	await quiet()
	if not check(layers().x==1.,"low health cannot fade"): return
	p.health=91.
	await aim_at(c.Layout.home_point(c,"EntryInside","HouseA"),"home_door")
	await quiet()
	await capture("door")
	if not check(c.icon_hints.is_visible_in_tree() and "看猫眼" in c.prompt.text and "[ E ]" in c.prompt.text and c.crosshair.modulate.a>0. and c.aim()=="home_door","door and aiming survive"): return
	c.field_calm.previous_goal="earlier task"
	for i in 4: await process_frame
	check(layers().z==1.,"a change to the current instruction restores the objective")
	await quiet()
	await pressed(KEY_ESCAPE)
	await click(at("AutoWatch"))
	await pressed(KEY_ESCAPE)
	if not check(not game.auto_watch and layers()==Vector3.ONE,"leave the preference off"): return
	await quiet()
	check(layers()==Vector3.ONE,"old timeout can never hide a persistent HUD")
