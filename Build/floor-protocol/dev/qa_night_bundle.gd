extends "res://dev/qa_five_day_continuous.gd"
## Resume the natural D3-06 checkpoint. Go through the breach and wrapping,
## then put the parcel down once before walking to the original driveway bins.
const BUNDLE="contaminated_parcel"
const Physical=preload("res://scripts/campaign/physical_items.gd")

func route():
	if not check(current_endpoint()=="D3-06" and not c.public.five_day.done.has("wrap"),"start before the real canvas wrap"): return
	await third_day_route()

func night_door(task: Dictionary) -> bool:
	# The inherited route checks the hold and animation once E has closed it.
	if task.id in ["glass","bolt"]:
		var door=c.five_day.physical_key(task.station)
		var hint=c.five_day.hint(door)
		if not check(c.model.flag(door+"_open") and c.five_day.interaction.primary(door).is_empty() and "[ E ] 先合上" in hint and "左键" not in hint,"the open leaf offers closure, not a rejected repair hold: "+door): return false
	return await super.night_door(task)

func custody(holder: int) -> bool:
	var view=c.model.data
	if int(view.five_day.world.night.carrier)!=holder: return false
	# This is a story prop. Loose inventory, ground records and the actual
	# carrier must never represent independent copies of it.
	for row in view.physical_items.get("ground",{}).values():
		if row.item==BUNDLE: return false
	for bag in view.physical_items.bags.values():
		if int(bag.get(BUNDLE,0))!=0: return false
	for id in game.players:
		if int(Physical.owned(view,id).get(BUNDLE,0))!=int(id==holder): return false
	return true

func physical(task_id: String,move_to_station: bool=true) -> bool:
	if task_id!="dispose" or current_endpoint()!="D3-06": return await super.physical(task_id,move_to_station)
	if not await take_out_owned(BUNDLE): return false
	await step(10)
	var world=c.five_day
	var parcel=world.night.package
	var target=c.targets.five_night_chicken
	if not check(custody(p.peer_id) and parcel.visible and target.collision_layer==0,"one wrapped parcel in hand, not an extra pickup"): return false
	key(KEY_G); key(KEY_G,false); await step(16)
	if not check(custody(0) and p.inventory.equipped=="none" and parcel.visible and target.collision_layer==4,"G releases the conserved prop and clears the hands"): return false
	await aim(target); await step(4)
	if not check(c.aim()=="five_night_chicken" and c.prompt.text=="[ E ] 接手污染包裹","the real ray finds the original bundle and offers E"): return false
	if not check(c.handbook.destination()=="five_night_chicken" and "捡回" in c.goal_text() and "[ 按住 E ]" not in world.hint("five_night_bin"),"guidance returns to the parcel instead of offering an empty bin hold"): return false
	await capture_endpoint("bundle-drop")
	key(KEY_E); key(KEY_E,false); await step(14)
	if not check(custody(p.peer_id) and p.inventory.equipped==BUNDLE and not c.panel.visible and parcel==world.night.package and parcel.visible and target.collision_layer==0,"E takes the same parcel back into both hands without another introduction"): return false
	if not check(c.handbook.destination()=="five_night_bin" and "垃圾桶" in c.goal_text() and not c.public.five_day.done.has("dispose"),"taking it back restores the physical disposal step, not its completion"): return false
	await capture_endpoint("bundle-return")
	if not await super.physical(task_id,move_to_station): return false
	return check(custody(0) and c.public.five_day.world.night.disposed and c.public.five_day.done.has("dispose") and target.collision_layer==0,"the chosen driveway bin consumes the one bundle and the ground stays clear")
