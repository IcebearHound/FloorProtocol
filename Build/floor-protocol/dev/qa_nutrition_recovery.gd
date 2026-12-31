extends "res://dev/qa_registry_interface.gd"
## Start an isolated campaign, then step the host clocks deterministically.
func inspect_rations(c):
	c.handbook.open("inventory",false); await frames()
	var phone=c.handbook.phone
	for item in ["food","water"]:
		var slots=phone.inventory_bag_slots.filter(func(slot): return slot.item==item)
		await click(slots[0],true); await frames()
		await click(phone.inventory_notes_button); await shot(item)
		var notes=phone.inventory_notes_text
		check(notes.is_visible_in_tree() and "50 点" in notes.text and "每秒恢复 0.5 点生命" in notes.text,item+" notes explain recovery")
	c.close_panel()

func run():
	output=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if output.is_empty() or "--development" not in OS.get_cmdline_user_args():
		quit(2); return
	root.unfocusable=true; root.position=Vector2i(-12000,-12000); root.size=Vector2i(1440,900)
	game=Session.new(); root.add_child(game); await frames(5)
	game.pointer=Pointer.new(); game.pointer.setup(game); game.pointer.focused=true; game.pointer.engaged=true
	var c=game.campaign
	c.model.save_path="user://qa-nutrition-recovery.json"
	await game.campaign_loading.begin(false)
	if DisplayServer.get_name()!="headless": await inspect_rations(c)
	# Keep bodies in the physics space. No frames elapse during these checks.
	var p=game.local_player
	var v=c.vitals
	var data=c.model.data
	var n=c.Nutrition.state(data,p.peer_id)
	check(c.active and game.practice and data.stage=="home","new residential campaign")
	check(p.inventory.amount("water",p)==8 and p.inventory.amount("food",p)==7,"solo starting rations are in the playable backpack")
	n.hunger=100.; n.hydration=100.; p.health=70.
	for i in 60: c.tick(1./60.)
	check(is_equal_approx(p.health,70.5),"one second of live host ticks heals half a point")
	c.Nutrition.tick(data,1199.,game.players)
	check(is_equal_approx(n.hunger,60.) and is_equal_approx(n.hydration,40.),"twenty minutes cost 40 food and 60 water")
	v.deprivation_tick(4.)
	check(is_equal_approx(p.health,70.5),"low water alone stops recovery")
	var bottles=data.supplies.water
	c.Nutrition.consume(c.model,p.peer_id,"water")
	check(data.supplies.water==bottles-1 and is_equal_approx(n.hydration,85.) and is_equal_approx(p.health,70.5),"one bottle restores water, not instant HP")
	v.deprivation_tick(5.)
	check(is_equal_approx(p.health,73.),"drinking re-enables recovery")
	var loaded=c.State.new()
	check(c.model.save_game() and loaded.load_game(c.model.save_path) and is_equal_approx(loaded.data.vitals_profiles[c.member_tokens[p.peer_id]].health,73.),"recovered health survives save/load")
	n.hunger=49.99; n.hydration=100.; p.health=65.
	v.deprivation_tick(4.)
	check(p.health==65.,"low food alone stops recovery")
	n.hunger=50.; n.hydration=50.
	v.deprivation_tick(4.)
	check(p.health==67.,"both at the threshold qualify")
	c.paused=true; v.deprivation_tick(5.); c.paused=false
	game.authority=false; v.deprivation_tick(5.); game.authority=true
	c.failure=true; v.deprivation_tick(5.); c.failure=false
	p.captured=true; v.deprivation_tick(5.); p.captured=false
	p.hurt_until=c.survival.clock()+1.; v.deprivation_tick(.5); p.hurt_until=0.
	check(p.health==67.,"no recovery during pause, client simulation, failure, capture or hit protection")
	p.health=99.9; v.deprivation_tick(2.)
	check(p.health==100.,"recovery stops at normal maximum")
	data.upgrades={"health":3}; c.public=c.model.public_view()
	p.health=159.9; v.deprivation_tick(2.)
	check(p.health==160.,"recovery honors upgraded maximum")
	game.roster[2]=game.roster[1].duplicate(true); game._spawn_player(2)
	var ally=game.players[2]; ally.health=60.
	v.deprivation_tick(1.)
	check(ally.health==60.,"an unbound player cannot heal from default bars")
	c.member_tokens[2]="b".repeat(64); c.Nutrition.bind(data,2,c.member_tokens[2])
	n.hunger=0.; n.hydration=0.; p.health=10.
	v.deprivation_tick(2.)
	check(p.health==6. and ally.health==61. and game._player_snapshots()[2].health==61.,"one depletion penalty and independent replicated ally recovery")
	v.deprivation_tick(3.)
	n.hunger=100.; n.hydration=100.; v.deprivation_tick(5.)
	check(p.downed and p.health==0.,"refilling both bars does not revive a downed player")
	# The checkpoint can itself be one tick away from a starvation wipe.
	p.downed=false; p.health=2.; v.remember(p)
	n.hunger=0.; n.hydration=1.
	ally.health=76.; v.remember(ally)
	var other=c.Nutrition.state(data,2)
	other.hunger=85.; other.hydration=0.
	c.model._checkpoint()
	v.deprivation_tick(45.)
	check(v.team_downed(),"both residents go down from their own depleted need")
	c.failure=true; c.perform(1,"retry","","")
	var fresh=c.Nutrition.state(c.public,p.peer_id)
	var teammate=c.Nutrition.state(c.public,2)
	check(not p.downed and p.health==40 and fresh.hunger==30 and fresh.hydration==30,"retry repairs a depleted checkpoint before the next tick")
	check(not ally.downed and ally.health==76 and teammate.hunger==85 and teammate.hydration==30,"higher checkpoint readings survive the retry")
	v.deprivation_tick(60.)
	check(p.health==40 and ally.health==76,"no repeat death after a minute")
	p.health=12.; v.remember(p)
	c.Nutrition.state(c.model.data,p.peer_id).hydration=2.
	c.attach_member(1,game.reconnect_token)
	check(p.health==12. and c.Nutrition.state(c.model.data,p.peer_id).hydration==2.,"reconnecting is not a revival")
	print("NUTRITION_RECOVERY checks=",checks.size()," failures=",failures.size())
	game.return_menu(); await frames()
	if not failures.is_empty(): quit(1); return
	game.request_quit()
