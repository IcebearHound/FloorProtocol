extends "res://dev/qa_kit_relay.gd"
## Two fresh clients. Step the host's calendar at the same tap; each user
## operates the actual dispenser and flashlight controls through ENet.
const TAP="water_HouseA_0"

func play_scene():
	p=game.local_player; game.pointer.engaged=true
	if not await join_at("entered"): return
	if host:
		var target=c.targets[TAP]
		var at=target.get_parent().to_global(target.get_meta("approach",target.position))
		p.position=at; p.target_pos=at; p.last_safe=at; p.velocity=Vector3.ZERO
		c.Nutrition.state(c.model.data,1).hydration=20.
		c.sync_state()
		await point_at(target)
		if not check(c.aim()==TAP and c.icon_hints.tap.fill,"day one: tap in reach"): return
		await take(MOUSE_BUTTON_LEFT)
	if not await wait_for(func():return c.Nutrition.drawn(c.public,1,TAP),"host filled one bottle",10.): return
	var jug=c.nutrition_view.springs[TAP]
	if not await wait_for(func():return is_equal_approx(jug.volume,7.) and c.nutrition_view.effects.is_empty(),"one serving used",8.): return
	if host:
		await point_at(c.targets[TAP])
		check(c.icon_hints.tap.state=="今日已取" and not c.icon_hints.tap.fill,"no second use today")
		await shot("water")
	if not await join_at("used"): return
	if host:
		# The counter transaction and buyer-only payment run in qa_daily_kit.
		c.model.data.day=2
		c.model.data.revision+=1
		c.sync_state()
	if not await wait_for(func():return c.public.day==2 and is_equal_approx(jug.volume,8.),"refill replicated",8.): return
	for id in game.players:
		check(not c.Nutrition.drawn(c.public,id,TAP),"fresh claim: "+str(id))
		check(Stock.owned(c.public,id).get("flashlight",0)==1,"one personal torch: "+str(id))
	# Don't spend the host's new claim until the guest has observed the
	# untouched jug, even if their refill animation finishes a frame later.
	if not await join_at("refilled"): return
	if host:
		await point_at(c.targets[TAP])
		check(c.icon_hints.tap.drink and c.icon_hints.tap.fill,"next day: both actions available")
		await shot("refill")
		await take(KEY_E)
	if not await wait_for(func():return c.Nutrition.drawn(c.public,1,TAP) and c.Nutrition.state(c.public,1).hydration>60. and c.nutrition_view.effects.is_empty(),"new day: host drank from the same tap",10.): return
	if not await join_at("lights"): return
	await take(KEY_F)
	if not await wait_for(func():return game.players.values().all(func(actor):return actor.effective_flashlight()),"both flashlights work simultaneously",8.): return
	await shot("issue")
	if not await join_at("lit"): return
	if host: await take(KEY_F)
	if not await wait_for(func():return not game.players[1].effective_flashlight(),"host switches off",6.): return
	check(game.players.values().any(func(actor):return actor.effective_flashlight()),"guest beam remains on")
	await join_at("checked")
