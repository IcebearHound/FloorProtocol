extends "res://dev/qa_bedside_relay.gd"
## Real host and client. Rehouse both on marks just inside their shared room.
func expected_event(): return "E-02"

func play_scene():
	p=game.local_player; game.pointer.engaged=true
	if not await wait_for(func():return c.public.stage=="morning" and c.public.get("safe07",{}).get("live",{}).size()==2,"two assigned beds in the morning",15.): return
	if not await join_at("awake"): return
	var safe=c.safe07; var door=safe.room_for(int(safe.live_row(p.peer_id).bed))
	if host:
		c.rehouse_player(1,c.map.to_global(Vector3(-8.44,.03,-3.29)))
		c.rehouse_player(c.ready_peers.keys()[0],c.map.to_global(Vector3(-7.56,.03,-3.29)))
		c.public=c.model.public_view(); c.sync_state()
	await step(40); await point_at(c.targets[door])
	if not check(c.aim()==door and safe.hint(door).contains("敲门"),"both players can tap from inside"): return
	if not await join_at("ready"): return
	if not host: await take(MOUSE_BUTTON_LEFT)
	if not await wait_for(func():return c.public.safe07.get("knocks",{}).has(door),"guest starts the rhythm",4.): return
	if host:
		await step(20)
		print("SECOND_KNOCK ",c.aim()," gap=",float(c.public.total_time)-float(c.public.safe07.knocks[door].taps.front()))
		await take(MOUSE_BUTTON_LEFT)
		print("HOST_RHYTHM ",c.public.safe07.knocks[door])
	if not await wait_for(func():return c.public.evidence.has("morning_echo"),"one shared reply",6.): return
	await step(42)
	if not is_instance_valid(safe.fittings): return
	var slot=safe.fittings.slots[door]
	if not check(slot.lit==[2,3] and safe.service_view.cuff.visible and slot.paper.visible and not safe.hint(door).contains("敲门"),"two players, two taps, one extra beat"): return
	var diner=safe.live_row(p.peer_id).get("meal",false)
	var paper=safe.service_view
	if not check(paper.ticket.is_visible_in_tree()==diner and (not diner or paper.serial.text==paper.number.text),"only a player who ate holds a personal stub beside the shared ticket"): return
	await shot("echo")
	if not await join_at("echo"): return
	if not host: await take()
	if not await wait_for(func():return c.public.safe07.knocks[door].opened>=0,"guest opens the door",5.): return
	await step(58)
	if not host: await point_at(c.targets[door]); await take()
	if not await wait_for(func():return not c.public.flags[door+"_open"],"guest closes the door",5.): return
	await step(54); await point_at(c.targets[door])
	c.request("safe07","knock",door); await step(12)
	check(c.public.safe07.knocks[door].taps.size()==2 and not safe.hint(door).contains("敲门") and not safe.service_view.cuff.visible and not paper.ticket.visible and c.handbook.destination()=="meal","closing again cannot repeat or trap the party")
	await join_at("done")
	await step(18 if host else 3)
