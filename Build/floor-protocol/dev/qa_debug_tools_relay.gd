extends "res://dev/qa_kit_relay.gd"
## Fresh local profiles, two real ENet peers. Drive the phone, then compare
## both projections with the host's saved accounts and physical stock.
func control(id: String):
	return c.panel_body.find_child(id,true,false)

func press(id: String) -> bool:
	return await opening_click(control(id),id,control.bind(id))

func f10():
	key(KEY_F10); key(KEY_F10,false)
	await step(38)

func owner_route():
	if "--debug-solo" not in OS.get_cmdline_user_args():
		await super.owner_route()
		return
	await game.campaign_loading.begin(false)
	if not await wait_for(ready,"solo resident",180.): return
	p=game.local_player
	var tools=c.developer_tools
	var balance=c.social.cents()
	var cells=c.campaign_inventory.contents().get("battery",0)
	await f10()
	if not check(game.practice and tools.available() and control("DebugShare")==null,"solo F10 needs no permission"): return
	if not await press("DebugCash1000") or not await press("DebugAdd10"): return
	check(c.social.cents()==balance+100000 and c.campaign_inventory.contents().battery==cells+10,"solo wallet and battery stack")
	var account=c.social.account(1)
	account.cents=99999950
	tools.grant("money",10)
	check(account.cents==99999950,"wallet cannot exceed save limit")
	account.cents=balance+100000
	tools.act("third")
	check(p.dev_third_person and tools.teleport.travel(c,"spawn"),"solo view and travel")
	c.model.data.stage="facility"; c.public=c.model.public_view(); c.enter_facility()
	await step(15)
	if not check(not p.dev_third_person and not tools.teleport.can_return(c),"scene transfer clears view and return point"): return
	await f10()
	if not check(control("DebugAdd1")!=null and control("DebugAdd5")==null,"facility F10 offers individual pieces"): return
	var fuses=game.state.team_fuses
	tools.grant("fuse",1)
	check(p.inventory.amount("fuse",p)==1 and game.state.team_fuses==fuses+1,"one fuse credited to carrier and team")
	tools.grant("fuse",5)
	check(game.state.team_fuses==fuses+1,"cannot exceed facility capacity")
	tools.grant("money",10)
	check(c.social.cents()==balance+101000,"wallet continues in facility")
	await shot("facility")

func play_scene():
	if not await wait_for(func():return game.players.size()==2,"two residents",15.): return
	p=game.local_player
	var peer=game.players.keys().filter(func(id):return id!=1)[0]
	var tools=c.developer_tools
	var wallet=c.social.cents()
	var before=c.campaign_inventory.contents()
	var here=p.position
	if not await join_at("ready"): return
	await f10()
	if not check(c.panel.visible and c.handbook.page=="debug" and tools.available()==host,"F10 opens; host controls access"): return
	if not host:
		check(control("DebugCash100")==null and control("DebugShare")==null,"closed guest has no grant or permission control")
		tools._request.rpc_id(1,c.session_clock_epoch,c.map_kind,"grant","money",100,"")
	if not await join_at("closed"): return
	if host:
		await shot("host")
		if not await press("DebugShare"): return
	if not await wait_for(func():return tools.shared and control("DebugItem")!=null,"both phones see access",8.): return
	if not check(c.social.cents()==wallet,"closed request made no credit"): return
	if not await press("DebugCash10" if host else "DebugCash100"): return
	var balance=wallet+(1000 if host else 10000)
	if not await wait_for(func():return c.social.cents()==balance,"personal wallet credited once",6.): return
	var picker=control("DebugItem")
	var item="battery" if host else "bread"
	var count=1 if host else 5
	for i in picker.item_count:
		if picker.get_item_metadata(i)==item:
			picker.select(i); picker.item_selected.emit(i); break
	if not check(tools.item==item,"catalogue selection"): return
	if not await press("DebugAdd"+str(count)): return
	if not await wait_for(func():return c.campaign_inventory.contents().get(item,0)==before.get(item,0)+count,"personal stack updated",6.): return
	await shot("stock")
	if not host:
		tools._request.rpc_id(1,c.session_clock_epoch,c.map_kind,"grant","sealed_file",1,"")
		tools._request.rpc_id(1,c.session_clock_epoch,c.map_kind,"grant","bread",-1,"")
		tools._request.rpc_id(1,c.session_clock_epoch-1,c.map_kind,"grant","money",100,"")
	if not await join_at("stock"): return
	await step(18)
	var other_item="bread" if host else "battery"
	check(c.campaign_inventory.contents().get(other_item,0)==before.get(other_item,0),"other player's item did not leak")
	check(c.social.cents()==balance and not c.campaign_inventory.contents().has("sealed_file"),"stale credit and story item rejected")
	check(int(Stock.owned(c.public,peer).get("bread",0))==5 and c.public.supplies.bread==5,"both views agree on recipient and total")
	if host:
		c.remember_members()
		var saved=c.State.new()
		if not check(c.model.save_game() and saved.load_game(c.model.save_path),"new save decodes"): return
		var account=saved.data.personal_wallets[c.member_tokens[peer]]
		check(account.ledger[0].delta==10000 and account.ledger[0].title=="开发调试" and saved.data.physical_items.bags[c.member_tokens[peer]].bread==5,"guest ledger and custody survive save")
		check(not saved.data.has("debug_shared"),"room permissions never enter save")
	if not host:
		if not await press("DebugTab传送"): return
		var picker2=control("TeleportDestination")
		for i in picker2.item_count:
			if picker2.get_item_metadata(i)=="target:records":
				picker2.select(i); picker2.item_selected.emit(i); break
		await shot("travel")
		if not check(tools.teleport.selected=="target:records","guard target exists"): return
		if not await press("TeleportGo"): return
	if not await wait_for(func():return game.players[peer].position.distance_to(here)>4,"authoritative guest teleport",8.): return
	if host: check(p.position.distance_to(here)<.25,"host stayed in place")
	if not await join_at("away"): return
	if not host:
		await f10()
		tools.travel("back")
		if not await wait_for(func():return not c.panel.visible and p.position.distance_to(here)<1,"guest returns safely",6.): return
		await f10()
		if not await press("DebugTab角色"): return
		for button in ["Debug_speed","Debug_fly","Debug_noclip","Debug_third"]:
			if not await press(button): return
		await shot("motion")
		if not check(p.dev_third_person,"local third person"): return
		await f10()
		game.pointer.engaged=true
		key(KEY_SPACE); await step(16); key(KEY_SPACE,false)
		await step(24)
	if not await wait_for(func():return game.players[peer].dev_flying and game.players[peer].dev_speed==2 and game.players[peer].dev_noclip and game.players[peer].position.y>here.y+1,"flight reaches both peers without snapback",8.): return
	if not await join_at("flying"): return
	if host and not await press("DebugShare"): return
	if not await wait_for(func():return not tools.shared and not game.players[peer].dev_flying and game.players[peer].dev_speed==1. and not game.players[peer].dev_noclip,"revocation resets motion",7.): return
	if not host:
		check(not p.dev_third_person and not tools.available(),"guest controls revoked")
		if not await wait_for(func():return p.grounded and p.position.distance_to(here)<1,"landed after revocation",6.):
			print("LANDING expected=",here," received=",p.position," grounded=",p.grounded," revision=",p.trail_revision)
			return
	if not await join_at("grounded"): return
	# The facility uses the Game snapshots and its own inventory rather
	# than the street's stock projection. Exercise both sides of the handoff.
	if host:
		var story=preload("res://scripts/campaign/developer_story.gd")
		var reason=story.jump(c,story.current(c),"facility",c.session_clock_epoch)
		if not check(reason.is_empty(),"host jumps the party into the facility "+reason): return
	if not await wait_for(func():return c.phone_facility.active() and game.state.get("campaign_mode",false) and not game.campaign_loading.busy,"facility handoff",60.): return
	p=game.local_player
	await step(30)
	await f10()
	if not await join_at("facility"): return
	if host and not await press("DebugTab补给"): return
	if host and not await press("DebugShare"): return
	if not await wait_for(func():return tools.shared and control("DebugItem")!=null,"facility permissions replicated",8.): return
	var fuses=game.state.team_fuses
	if not await join_at("baseline"): return
	if not host:
		tools.grant("fuse",1)
		tools.grant("money",10)
		if not await wait_for(func():return c.social.cents()==balance+1000,"guest facility wallet credited",6.): return
	if not await wait_for(func():return game.state.team_fuses==fuses+1 and game.players[peer].inventory.amount("fuse",game.players[peer])==1,"guest facility fuse replicated",7.): return
	if host: check(c.social.cents()==balance and p.inventory.amount("fuse",p)==0,"facility grants do not land on host")
	if not await press("DebugTab任务"): return
	if not check((control("DebugSkip")!=null)==host and (control("DebugJump")!=null)==host,"shared tools never grant plot control"): return
	await f10()
	key(KEY_ESCAPE); key(KEY_ESCAPE,false)
	await step(12)
	var sheet=game.hud.modal_controls.find_child("WatchBreak",true,false)
	if not check(sheet and sheet.vote and (sheet.save!=null)==host,"same ticket, host-only save"): return
	if not await join_at("ticket"): return
	if host and not await opening_click(sheet.vote,"request pause"): return
	if not await wait_for(func():return not c.paused and sheet.vote.text==("撤回投票" if host else "同意暂停"),"one vote keeps the floor live",8.): return
	if not await join_at("one-vote"): return
	if not host and not await opening_click(sheet.vote,"accept pause"): return
	if not await wait_for(func():return game.facility_paused() and sheet.vote.text=="恢复世界","both clients frozen",8.): return
	var frozen_at=game.state.elapsed
	await step(24)
	if not check(game.state.elapsed==frozen_at,"clock held through snapshots"): return
	if not await join_at("held"): return
	if not host and not await opening_click(sheet.vote,"guest resume"): return
	if not await wait_for(func():return not game.facility_paused() and game.state.elapsed>frozen_at,"guest resumes both clocks",8.): return
	await join_at("done")
