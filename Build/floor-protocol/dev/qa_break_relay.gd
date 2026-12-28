extends "res://dev/qa_meter_relay.gd"
## The two desks use real menu buttons, independent settings and one
## shared clock. No votes are injected into either local dictionary.
const Ballot=preload("res://scripts/campaign/rest_ballot.gd")
var sheet
func voting() -> Button:
	return c.panel_body.find_child("RestBallot",true,false)

func open_desk() -> bool:
	await take(KEY_ESCAPE)
	if not await wait_for(func(): return c.modal_key=="pause" and voting(),"two-player pause controls",6.): return false
	sheet=c.panel_body.find_child("WatchBreak",true,false)
	if not check(sheet and sheet.is_visible_in_tree() and sheet.header.heading=="值班中","no false local pause"): return false
	if not check(c.panel.get_global_rect().encloses(voting().get_global_rect()),"pause vote on screen"): return false
	var n=c.services.notifications
	if not is_instance_valid(n.toast): n.show_toast("交班","测试","wallet","巨信钱包")
	if not check(is_instance_valid(n.toast) and not n.open_toast(),"the banner under a live vote is inert"): return false
	await take(KEY_TAB)
	if not check(c.modal_key=="pause" and is_instance_valid(sheet),"Tab cannot follow a covered invitation"): return false
	return true

func button_reads(caption: String) -> bool:
	return await wait_for(func():return voting() and voting().text==caption,"button: "+caption,7.)

func play_scene():
	p=game.local_player
	game.pointer.engaged=true
	await step(30)
	if not await join_at("field"): return
	if host:
		if not await open_desk(): return
		if not await opening_click(voting(),"ask for time"): return
		if not await button_reads("撤回投票"): return
	else:
		if not await wait_for(func(): return c.objective.text.contains("暂停 1/2"),"other player sees request before opening menu",10.): return
		if not await open_desk(): return
		if not await button_reads("同意暂停"): return
		await take(KEY_E)
		if not check(c.panel_body.find_child("DetailPage",true,false).is_visible_in_tree(),"E selects graphics in the guest menu"): return
	var t=c.public.total_time
	await create_timer(.5).timeout
	if not check(not c.paused and c.public.total_time>t,"one vote has no power over the room"): return
	if not await join_at("hold"): return
	if host:
		if not await opening_click(voting(),"withdraw"): return
	if not await button_reads("全体暂停投票"): return
	if not check(not c.paused and Ballot.count(c)==0,"retracted at both ends"): return
	if not await join_at("withdrawn"): return
	if not host:
		if not await opening_click(voting(),"guest proposes"): return
		if not await button_reads("撤回投票"): return
	else:
		if not await button_reads("同意暂停"): return
	if not await join_at("two"): return
	if host and not await opening_click(voting(),"agree"): return
	if not await button_reads("恢复世界"): return
	if not check(c.paused and is_instance_valid(sheet) and sheet.is_visible_in_tree()==host,"live tabs survive the reliable pause packet"): return
	c.request("pause_vote","support","pause")
	var frozen=c.public.total_time
	await create_timer(.7).timeout
	if not check(c.paused and is_equal_approx(frozen,c.public.total_time),"shared simulation still frozen after late second support"): return
	if host:
		c.request("save","","pause")
		var data=JSON.parse_string(FileAccess.get_file_as_string(c.model.save_path))
		if not check(data and not data.has("pause_hands") and not data.has("paused"),"a new shift cannot inherit this pause"): return
	if not await join_at("still"): return
	if not host:
		if not await opening_click(voting(),"guest resumes the world"): return
	if not await button_reads("全体暂停投票"): return
	if not await wait_for(func():return not c.paused and c.public.total_time>frozen,"both clocks restart",6.): return
	if not check(is_instance_valid(sheet) and sheet.is_visible_in_tree()==host,"no menu rebuild during resume"): return
	await take(KEY_ESCAPE)
	if not check(not c.panel.visible and not c.paused and not game.ui_block,"Escape hands back control"): return
	await join_at("out")
