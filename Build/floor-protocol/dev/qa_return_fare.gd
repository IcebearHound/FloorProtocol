extends "res://dev/qa_five_day_continuous.gd"
## Resume a fourth morning on the way upstairs, with the three first-
## floor shutters already down. The same post-knock save tests restores.
const Ferry=preload("res://scripts/campaign/river_fare.gd")
func inspect(pressed:bool):
	var btn=InputEventMouseButton.new()
	btn.button_index=MOUSE_BUTTON_LEFT
	btn.pressed=pressed
	btn.position=root.get_visible_rect().size*.5
	game.set_process_input(true)
	Input.parse_input_event(btn)
	Input.flush_buffered_events()
	game.set_process_input(false)

func route():
	var board=c.five_day.preparation.boarding
	var boat=board.ferry
	var screen=board.boards.west_front
	var saved=Ferry.kept(c.public)
	if not screen.secured:
		if not check(boat.link.collision_layer==0 and not boat.ticket.visible,"unpunched fare has no target"): return
		c.request(Ferry.ACTION,"take",Ferry.KEY)
		if not check(not Ferry.kept(c.model.data),"no advance fare"): return
		if not await physical("board_west_front"): return
		await step(46)
		await capture_endpoint("first")
		check(screen.prints.size()==1 and boat.hats[0].visible and not boat.hats[1].visible,"the knock releases one peg at a time")
		await step(46)
		check(boat.hats[1].visible and not boat.hats[2].visible,"the second knock")
		await step(51)
		check(boat.hats[2].visible and boat.link.collision_layer==0,"three sailors. No early grab.")
		await capture_endpoint("sail")
		await step(34)
		check(boat.boat.position.x>.01 and boat.boat.position.x<.579 and boat.link.collision_layer==0,"cast off after the last hand")
		await step(104)
	else:
		await step(22)
		check(screen.seated_at<0 and boat.started<0 and not boat.motor.playing,"zero machine sounds on restore")
	if saved:
		if not check(boat.link.collision_layer==0 and not boat.ticket.visible and not boat.hats[0].visible,"no double issuance on load"): return
		await aim(boat.link)
		check(c.aim()!=Ferry.KEY,"no ghost target")
		await capture_endpoint("spent")
		return
	var done=c.public.five_day.done.duplicate()
	var kits=c.public.five_day.world.preparation.board_kits
	check(boat.link.collision_layer==4 and boat.ticket.visible and boat.boat.position.x<.0001,"ship at the stop, slip clear of the feeder")
	await aim(c.targets.five_board_west_front)
	if not check(c.aim()=="five_warm_print","passengers do not mask the original print"): return
	await capture_endpoint("catch")
	c.request(Ferry.ACTION,"take",Ferry.KEY)
	await step(10)
	check(not Ferry.kept(c.model.data),"must actually aim at the ticket")
	await aim(boat.link); await step(11)
	print("BOARDING ",c.aim()," prompt=",c.prompt.text," eye=",p.camera.global_position-c.ORIGIN," slit=",boat.link.global_position-c.ORIGIN)
	await capture_endpoint("ferry")
	if not check(c.aim()==Ferry.KEY and "返程票" in c.prompt.text,"physical sightline and small prompt"): return
	inspect(true); await step(43)
	await capture_endpoint("model")
	inspect(false); await step(22)
	dispatched_key(KEY_E); dispatched_key(KEY_E,false)
	await step(21)
	if not check(Ferry.kept(c.model.data) and Ferry.kept(c.public) and not boat.ticket.visible and boat.link.collision_layer==0,"E tears one pass, answer synchronized"): return
	check(not boat.hats[1].visible and c.aim()!=Ferry.KEY,"occupants retracted and the grip actually left the roller")
	check(done==c.public.five_day.done and c.public.five_day.world.preparation.board_kits==kits,"no board task or inventory changes")
	await capture_endpoint("empty")
	dispatched_key(KEY_J); dispatched_key(KEY_J,false)
	await step(17)
	var book=c.five_day.carbon.page
	if not check(is_instance_valid(book) and book.insert()=="fare" and "004" in book.accessibility_name,"the night book keeps the fare"): return
	await capture_endpoint("insert")
	key(KEY_R); key(KEY_R,false); await step(9)
	check(book.reverse_ticket and "剪票的" in book.accessibility_name,"turn over the fare")
	await capture_endpoint("cut")
	for side in book.leaves():
		var next=book.next_leaf()
		key(KEY_F); key(KEY_F,false); await step(5)
		check(book.insert()==next,"F reaches "+next)
		if next=="sketch": await capture_endpoint("also")
	check(book.insert()=="fare" and not book.reverse_ticket,"one loop returns to the printed side")
	dispatched_key(KEY_J); dispatched_key(KEY_J,false)
	await step(15)
	check(not game.ui_block,"hands released")
