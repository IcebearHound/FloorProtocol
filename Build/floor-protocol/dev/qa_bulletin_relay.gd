extends "res://dev/qa_bedside_relay.gd"
## Two local ENet players watch their own twelve cuts. The guest pauses and
## arrives late; neither a first vote nor withdrawing it may end the broadcast.
func expected_event(): return "D5-01"

func owner_route():
	var file=OS.get_environment("FLOOR_RELAY_SAVE")
	if not check(c.model.load_game(file) and c.model.data.five_day.event==expected_event(),"D5 morning checkpoint"): return
	var state=c.model.data
	if not check(c.five_day.tv.Media.matches(state.five_day.codes) and not state.five_day.done.has("broadcast"),"original programme, no prior completion"): return
	if not check(state.members.has(game.reconnect_token.sha256_text()) and c.model.save_game(),"same resident in isolated copy"): return
	game.listen_port=port
	game.boot_args.append("--host-test"); game.host_game(); game.boot_args.remove_at(game.boot_args.size()-1)
	if not check(game.phase=="lobby","local lobby"): return
	write("lobby")
	if not await wait_for(func():return game.roster.size()==2,"both viewers present"): return
	await game.campaign_loading.begin(true)
	if not await wait_for(func():return ready() and c.ready_peers.size()==1,"both residents ready",180.): return
	await play_scene()

func voted(deck,count: int,own: bool) -> bool:
	return is_instance_valid(deck) and deck.finish.visible and deck.party_size==2 and deck.lamps==count and deck.agreed==own and c.modal_key=="five_broadcast_record" and c.five_day.tv.live()

func play_scene():
	p=game.local_player; game.pointer.engaged=true
	var tv=c.five_day.tv
	if not await wait_for(func():return tv.live() and tv.cinema.active and is_instance_valid(tv.cinema.finder.bulletin_key) and tv.cinema.finder.bulletin_key.visible,"live programme offers V",20.): return
	if not await join_at("live"): return
	await shot("live")
	await take(KEY_V)
	var deck=tv.tuner
	if not check(c.modal_key=="five_broadcast_record" and is_instance_valid(deck) and deck.reading_digest() and deck.playing and not deck.finish.visible and not tv.solo_reading(),"V enters a personal cut, no early vote"): return
	var initial=float(c.public.five_day.world.broadcast.elapsed)
	if not host:
		await take(KEY_SPACE)
		if not check(not deck.playing,"guest can pause locally"): return
		await create_timer(2.).timeout
		await take(KEY_SPACE)
		if not check(deck.playing,"guest resumes without stopping the room"): return
	if not await wait_for(func():return voted(deck,0,false) and not deck.playing,"private completion enables a choice",147.): return
	var elapsed=float(c.public.five_day.world.broadcast.elapsed)-initial
	if not check(deck.credited.size()==12 and elapsed>55. and elapsed<148.,"all cuts earned on air: "+str(elapsed)): return
	if not check(c.panel_body.get_parent().get_global_rect().grow(1.).encloses(deck.finish.get_global_rect()),"Enter fits the glass"): return
	await shot("ready")
	if not await join_at("ready"): return
	if host: await take(KEY_ENTER)
	if not await wait_for(func():return voted(deck,1,host),"one lamp on both sets",7.): return
	await shot("one")
	if not await join_at("one"): return
	if host: await take(KEY_ENTER)
	if not await wait_for(func():return voted(deck,0,false),"withdraw on both sets",7.): return
	if not await join_at("withdrawn"): return
	if not host: await take(KEY_ENTER)
	if not await wait_for(func():return voted(deck,1,not host),"only the guest consents",7.): return
	if not await join_at("guest-first"): return
	if host: await take(KEY_ENTER)
	if not await wait_for(func():return c.modal_key!="five_broadcast_record" and (c.public.five_day.event=="D5-02" or c.public.five_day.done.has("broadcast")),"unanimous release closes both tuners",9.): return
	if not check(not c.failure and not c.public.five_day.world.get("broadcast",{}).has("lamps"),"no stale votes after broadcast"): return
	await shot("released")
	await join_at("released")
