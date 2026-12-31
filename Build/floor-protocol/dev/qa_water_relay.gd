extends "res://dev/qa_bedside_relay.gd"
## Use the post-drill save with one unused home dispenser. The real ENet
## guest takes a bottle. Inspect the FIRST completed save, not a later sync.
const SOURCE="water_HouseA_0"
const Items=preload("res://scripts/campaign/physical_items.gd")
const Shelf=preload("res://scripts/campaign/fridge_storage.gd")
var first_deposit={}
var guest_id=0

func expected_event(): return "D4-02"

func owner_route():
	var source=OS.get_environment("FLOOR_RELAY_SAVE")
	if not check(c.model.load_game(source) and c.model.data.five_day.event==expected_event(),"actual checkpoint "+expected_event()): return
	if not check(c.model.data.members.has(game.reconnect_token.sha256_text()) and c.model.save_game(),"preserve the saved household"): return
	game.listen_port=port
	game.boot_args.append("--host-test"); game.host_game(); game.boot_args.remove_at(game.boot_args.size()-1)
	if not check(game.phase=="lobby","network host"): return
	write("lobby")
	if not await wait_for(func():return game.roster.size()==2,"second resident joins"): return
	await game.campaign_loading.begin(true)
	if not await wait_for(func():return ready() and c.ready_peers.size()==1,"both residents arrive",180.): return
	await play_scene()

func observe_write():
	if not first_deposit.is_empty() or not c.Nutrition.drawn(c.model.data,guest_id,SOURCE): return
	var saved=JSON.parse_string(FileAccess.get_file_as_string(c.model.save_path))
	first_deposit={"ok":c.model.deposit.ok,"drawn":c.Nutrition.drawn(saved,guest_id,SOURCE),
		"guest":bottles(saved,guest_id),"host":bottles(saved,1),"remaining":c.Nutrition.source(saved,SOURCE).remaining}

func bottles(data: Dictionary,id: int) -> int:
	return int(Items.owned(data,id).get("water",0))

func play_scene():
	p=game.local_player; game.pointer.engaged=true
	if not await join_at("indoor"): return
	guest_id=game.multiplayer.get_peers()[0] if host else p.peer_id
	var guest=bottles(c.public,guest_id)
	var own=bottles(c.public,1)
	var left=int(c.Nutrition.source(c.public,SOURCE).remaining)
	if not check(left>0 and not c.Nutrition.drawn(c.public,guest_id,SOURCE) and not c.Nutrition.drawn(c.public,1,SOURCE),"unused by both"): return
	if host: c.model.deposit_changed.connect(observe_write)
	if not await join_at("counted"): return
	if not host:
		var target=c.targets[SOURCE]
		var at=target.get_parent().to_global(target.get_meta("approach",target.position))
		if not await walk_target("guest leaves the bedroom for the cooler",SOURCE,at): return
		await point_at(target)
		if not check(c.aim()==SOURCE and c.icon_hints.has_node("DispenserMeter") and c.icon_hints.tap.fill and c.prompt.text.contains("[ 左键 ]"),"guest can take a sealed bottle"): return
		await shot("water")
		await take(MOUSE_BUTTON_LEFT)
	if not await wait_for(func():return c.Nutrition.drawn(c.public,guest_id,SOURCE),"guest's draw replicated",72.): return
	if not check(not c.Nutrition.drawn(c.public,1,SOURCE) and int(c.Nutrition.source(c.public,SOURCE).remaining)==left-1,"one portion; host's turn still available"): return
	if not check(bottles(c.public,guest_id)==guest+1 and bottles(c.public,1)==own,"both see the same personal owner"): return
	if host:
		c.model.deposit_changed.disconnect(observe_write)
		if not check(first_deposit.get("ok",false) and first_deposit.drawn and first_deposit.remaining==left-1 and first_deposit.guest==guest+1 and first_deposit.host==own,"first completed disk write includes the guest's physical bottle"): return
	else:
		await step(32)
		if not check(c.item_intro.pickup.is_visible_in_tree() and not "桶内" in c.notice.text,"one illustrated pickup instead of a conflicting notice"): return
		await shot("receipt")
	var source=c.nutrition_view.springs.get(SOURCE)
	if not check(is_instance_valid(source),"household tap exists on this peer"): return
	if not await wait_for(func():return is_equal_approx(source.volume,float(left-1)) and is_zero_approx(source.lever.rotation.x),"jug settled at the shared mark and valve shut",6.): return
	print("SHARED_WATER ",source.volume," first=",left," guest=",guest_id)
	if not await join_at("verified"): return
	if "--test-withdraw" in OS.get_cmdline_user_args(): await cold_handoff()

func cold_bottles(data: Dictionary) -> int:
	return int(Shelf.contents(data.flags).get("water",0))

func cold_slot(prefix: String):
	for button in c.panel_body.find_children(prefix+"*","Button",true,false):
		if button.item=="water": return button
	return null

# Both peers opt in with --test-withdraw. Use the bottle just collected:
# the guest must keep it even if the host quits before the fridge closes.
func cold_handoff():
	var shelf=cold_bottles(c.public)
	var guest=bottles(c.public,guest_id)
	var own=bottles(c.public,1)
	var total=int(c.public.supplies.water)
	if not check(total<=12 and Shelf.used(Shelf.contents(c.public.flags))<Shelf.CAPACITY,"space to store and reclaim one bottle"): return
	if not await join_at("before-fridge"): return
	if not host:
		var home=c.Layout.house_node(c,"HouseA")
		if not await walk_target("cooler to kitchen","fridge",home.to_global(Vector3(3.595,.504,-2.235))): return
		await point_at(c.targets.fridge)
		if not check(c.aim()=="fridge","guest faces the kitchen fridge"): return
		await take()
		if not await wait_for(func():return c.modal_key=="fridge" and c.public.flags.get("fridge_open",false),"guest opens fridge"): return
		if not await opening_click(cold_slot("Store"),"chill one bottle",cold_slot.bind("Store")): return
	if not await wait_for(func():return cold_bottles(c.public)==shelf+1 and bottles(c.public,guest_id)==guest-1,"shelf received the guest bottle"): return
	var first={}
	var observe=func():
		if not first.is_empty() or cold_bottles(c.model.data)!=shelf: return
		var saved=JSON.parse_string(FileAccess.get_file_as_string(c.model.save_path))
		first.merge({"ok":c.model.deposit.ok,"shelf":cold_bottles(saved),"total":saved.supplies.water,
			"guest":bottles(saved,guest_id),"host":bottles(saved,1)})
	if host: c.model.deposit_changed.connect(observe)
	if not await join_at("chilled"): return
	if not host and not await opening_click(cold_slot("Take"),"reclaim one bottle",cold_slot.bind("Take")): return
	if not await wait_for(func():return cold_bottles(c.public)==shelf and bottles(c.public,guest_id)==guest,"guest reclaimed the bottle"): return
	if host:
		c.model.deposit_changed.disconnect(observe)
		if not check(first.get("ok",false) and first.shelf==shelf and first.total==total and first.guest==guest and first.host==own,"first withdrawal save reconciles both bags and shelf"): return
	else: await take(KEY_ESCAPE)
	await join_at("reclaimed")
