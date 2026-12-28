extends "res://dev/qa_bulletin_relay.gd"
## An ordinary Continue with two residents. One studies a face while the
## other stays at the set. Then both look, but through different lenses.
const Look=preload("res://scripts/campaign/near_callers.gd")
var reader=""
var cinema
func paper() -> Dictionary: return c.public.five_day.world.get("siege",{}).get("portraits",{})
func can_choose() -> bool:
	var plate=cinema.finder.closeups if cinema.active else null
	return is_instance_valid(plate) and plate.visible and plate.neighbours==Look.FULL

func play_scene():
	p=game.local_player; game.pointer.engaged=true
	cinema=c.five_day.tv.cinema
	reader=Look.reader(c)
	if not await wait_for(func():return cinema.active and c.five_day.tv.live() and c.five_day.siege.last_time>=3.,"broadcast knock",65.): return
	if not check(paper().is_empty(),"start without drawings"): return
	if not await join_at("start"): return
	if host:
		await take(KEY_F); await take(KEY_Q)
		if not await wait_for(can_choose,"owner at port",9.): return
		await take(KEY_A)
	else:
		c.request("five_siege","portrait/flower","")
	if not await wait_for(func():return paper().size()==1,"one host sketch",14.): return
	if not check(int(paper().get(reader,0))==(1 if host else 0),"no shared pencil"): return
	if not await join_at("one"): return
	if not host:
		await take(KEY_F); await take(KEY_Q)
		if not await wait_for(can_choose,"guest at port",9.): return
		await take(KEY_D)
	if not await wait_for(func():return paper().size()==2,"two drawings in one household",15.): return
	if not check(int(paper()[reader])==(1 if host else 4) and cinema.at_window and cinema.finder.closeups.selection==(0 if host else 2),"each keeps the chosen subject"): return
	await take(KEY_ESCAPE)
	await take(KEY_J)
	var notebook=c.five_day.carbon.page
	if not check(is_instance_valid(notebook) and notebook.has_sketch() and notebook.show_sketch,"J after real ENet handoff"): return
	if not check(notebook.sheet().portraits==(1 if host else 4) and not notebook.sheet().again,"only one illustration in this copy"): return
	if host:
		var disk=JSON.parse_string(FileAccess.get_file_as_string(c.model.save_path))
		if not check(disk and c.five_day.siege.valid(disk.five_day.world.siege),"loadable siege receipt"): return
		var receipt=disk.five_day.world.siege
		if not check(receipt.get("portraits",{}).size()==2,"two readers on disk"): return
		# JSON numbers return as floats; compare each validated mask as an integer.
		for token in paper():
			check(Look.mark(receipt,token)==int(paper()[token]),"independent mask persisted on host")
	await join_at("ink")
