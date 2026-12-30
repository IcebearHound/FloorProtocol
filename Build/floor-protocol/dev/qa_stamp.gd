extends "res://dev/qa_maintenance.gd"
## Counter only. Real shift / visitors; stage the local position and
## suspend patrols. Mouse clicks target the artwork, never the button list.
func drill():
	p=game.local_player
	var s=game.state
	if not check(s.has("double_entry") and s.visitor_index==0,"new pair of callers"): return
	game.director.automatic=false; game.monsters.automatic=false
	game.pointer=TestPointer.new(); game.pointer.game=game; game.pointer.focused=true; game.pointer.engaged=true
	var r=game.reception
	var menu=r.textbox.choices
	var original=s.visitor_skin
	game.set_physics_process(false); p.set_physics_process(false)
	floor_test.pose(Vector3(-9.,0.,12.54),game.world.targets.reception.position)
	await floor_test.wait(.35)
	if not check(r.reachable(p) and p.aim_target()=="reception","at the counter"): return
	for i in 2:
		await tap(KEY_E); await floor_test.wait(.48)
		var view=r.pair_card
		if not check(r.talking and is_instance_valid(view) and view.visible and not menu.scroll.visible and menu.optic==view and p.camera!=r.camera,"objects replace list "+str(i)): return
		if not check(view.contacts.has("record") and view.contacts.has("check") and not view.contacts.has("admit") and not view.contacts.has("reject"),"no decision before both checks"): return
		await floor_test.shot("visitor-"+str(i))
		var badge=Vector2(265,302); var slip=Vector2(1185,281)
		if i==0:
			await click(view,Vector2(1067,602))
			if not check(not s.visitor_checked and not s.visitor_crosschecked and s.visitor_index==0,"no invisible stamp"): return
			await click(view,slip); await floor_test.wait(.45)
			await floor_test.shot("slip")
			await click(view,slip)
			if not check(s.visitor_crosschecked and not s.visitor_checked and not view.contacts.has("record") and view.contacts.has("check"),"pulling twice never shines UV"): return
			await tap(KEY_ESCAPE); await floor_test.wait(.22)
			if not check(not r.talking and not view.visible and menu.optic==null and menu.scroll.visible and p.camera.current and not game.ui_block,"leave with half of the comparison"): return
			await tap(KEY_E); await floor_test.wait(.4)
			if not check(view.visible and view.contacts.has("check") and not view.contacts.has("record"),"resume on remaining check"): return
			await click(view,badge)
		else:
			if not check(s.visitor_skin==original and not s.double_entry.first.is_empty(),"same face, mark from last arrival"): return
			await click(view,badge); await floor_test.wait(.31)
			await floor_test.shot("scan")
			if not check(s.visitor_checked and not s.visitor_crosschecked and not view.contacts.has("check"),"badge before slip"): return
			await tap(KEY_1)
		await floor_test.wait(.69)
		if not check(s.visitor_checked and s.visitor_crosschecked and view.contacts.has("admit") and view.contacts.has("reject"),"both physical seals available"): return
		await click(view,badge); await click(view,slip)
		await click(view,Vector2(1110,523))
		if not check(r.talking and s.visitor_index==i,"second click at the former tab cannot stamp"): return
		await tap(KEY_ENTER)
		if not check(menu.rows[menu.selected].id=="talk" and s.visitor_index==i,"documents and default confirm cannot stamp"): return
		await floor_test.wait(.39)
		await floor_test.shot("choose-"+str(i))
		var passable=s.visitor_number%2==s.parity and s.visitor_expected==s.visitor_claim
		await click(view,Vector2(1067 if passable else 1260,604))
		await floor_test.wait(.18)
		await floor_test.shot("ink-"+str(i))
		var speech=game.speech
		if not check(r.overlay.visible and r.caption_serial==s.speech.visitor.serial and (not speech.captions.has("visitor") or not speech.captions.visitor.visible),"one audible reply, no floating duplicate across the slip"): return
		if not check(view.carbon.get("mark","")==("已放行" if passable else "已拒绝") and p.camera.current and not game.ui_block,"impression agrees with server without blocking the aisle"): return
		await floor_test.wait(.6)
		if not check(s.visitor_index==i+1 and not r.talking and not view.visible and p.camera.current,"one imprint, back to aisle"): return
	check(s.reception_done and s.orders[5].seen and not s.orders[5].done and s.visitor_errors==0,"issued 06, not a free exposure")
