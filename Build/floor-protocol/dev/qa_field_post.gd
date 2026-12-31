extends "res://dev/qa_field_instruments.gd"
## Text size, actual character coverage and input precedence in the live HUD.
const Caps=preload("res://scripts/pad_caps.gd")
const FIRST="在家吗？帮阿姨拿个快递好不好，我还在城西这边照顾人，今天回不去了"
var feed

func settle_banner():
	for i in 8: await process_frame
	await create_timer(.18).timeout

func expect_lines(expected: int) -> bool:
	if not check(is_instance_valid(feed.toast),"preview still active"): return false
	var label: Label=feed.toast_preview
	var width=label.size.x
	var visible=label.get_visible_line_count()
	var lines=label.get_line_count()
	var rect=feed.toast.get_global_rect()
	print("LINES ",visible," / ",lines," text width ",width," height ",label.size.y," bounds ",rect)
	check(visible==expected and visible==mini(3,lines),"read all "+str(expected)+" preview lines")
	check(rect.position.x>=0. and rect.end.x<=feed.toast.get_parent().size.x and rect.position.y>=0. and rect.end.y<=feed.toast.get_parent().size.y,"within the HUD")
	check(not rect.intersects(c.instrument.get_global_rect()),"clock and message use separate space")
	var aperture=feed.toast.find_child("SourceAperture",true,false)
	if not check(aperture and aperture.clip_contents,"portrait and animated badge share a clipped column"): return false
	for line in [feed.toast.title,label]:
		check(aperture.get_global_rect().end.x<line.global_position.x,"portrait cannot cover a name or the first character")
	var avatar=feed.toast.find_child("ContactAvatar",true,false)
	if avatar: check(avatar.size==Vector2.ONE*feed.toast.SIDE and aperture.get_global_rect().encloses(avatar.get_global_rect()),"registry margins cannot double the portrait")
	return true

func drill():
	await create_timer(.72).timeout
	if c.panel.visible: c.close_panel()
	c.actions.finish()
	feed=c.services.notifications
	feed.clear_toast()
	feed.pending.clear()
	feed.primed=true
	var unread=feed.unread()
	feed.push("qa:two","给我回电话",FIRST,"messages","张阿姨",true,"npc:张阿姨")
	feed.next_toast_at=0
	feed.advance_pending()
	var stamps=game.hud.achievements
	stamps.collect("callback")
	await settle_banner()
	if not expect_lines(2): return
	check(not stamps.receipt.visible and stamps.queue.has("callback") and stamps.time==0.,"no stamp clock spent behind a live message")
	check(feed.toast.title.text=="张阿姨" and feed.toast.find_child("NotificationSource",true,false).text.begins_with("巨信"),"sender and source appear separately")
	check(is_instance_valid(feed.toast.find_child("ContactAvatar",true,false)) and is_instance_valid(feed.toast.find_child("NotificationSourceLogo",true,false)),"conversation has a portrait and app badge")
	check(feed.toast_preview.text==FIRST and feed.toast_until-feed.toast_started>=3500,"complete two-line text with reading time")
	var hint=feed.toast.find_child("OpenPhoneNotificationHint",true,false)
	check(hint.text.begins_with("Tab"),"keyboard way in")
	if DisplayServer.get_name()!="headless": await capture("post")
	Caps.active=true
	check(hint.text.begins_with("LB") and not "退格" in feed.toast_skip.text,"controller changes a live card's keys")
	if DisplayServer.get_name()!="headless": await capture("pad")
	Caps.active=false
	await tap(KEY_BACKSPACE)
	check(not is_instance_valid(feed.toast) and feed.unread()==unread+1 and not c.panel.visible,"shelve without marking read")
	await settle_banner()
	check(stamps.receipt.visible and stamps.time>0.,"the suspended receipt returns after Backspace")
	stamps.read_stamp("callback")
	# Left click belongs to study in the street. Test the close button
	# while an actual phone page exposes the pointer.
	await tap(KEY_TAB)
	await settle_banner()
	if not check(c.panel.visible and c.modal_key=="handbook" and not feed.reading_scene(),"phone exposes the cursor and banner"): return
	feed.show_toast("取件","取件码 0323","messages","张阿姨")
	await settle_banner()
	if not expect_lines(1): return
	check(feed.toast_until-feed.toast_started<=feed.TOAST_MSEC,"only longer messages need extra time")
	await click(feed.toast_skip)
	if not check(not is_instance_valid(feed.toast) and c.panel.visible,"dismiss by pointer"): return
	c.close_panel()
	await settle_banner()
	var note="两通电话，都说自己是桂兰。\n三楼红椅子旁有部电话。\n替老钱听听，哪头是她？"
	feed.show_toast("新短信",note,"messages","林护士","npc:林护士")
	await settle_banner()
	if not expect_lines(1): return
	check(feed.toast_preview.text==note.get_slice("\n",0) and feed.toast.tooltip_text.ends_with(note),"one complete thought on the banner, all the words in the original")
	feed.skip_toast()
	feed.show_toast("记录",FIRST.repeat(4),"notifications","物业值班室")
	await settle_banner()
	if not expect_lines(3): return
	check(feed.toast_until-feed.toast_started<5600 and feed.toast.tooltip_text.ends_with(FIRST.repeat(4)),"long copy bounded with detail preserved")
	if DisplayServer.get_name()!="headless": await capture("long")
	await tap(KEY_TAB)
	await settle_banner()
	check(c.panel.visible and not is_instance_valid(feed.toast),"Tab opens the source and retires the preview")
	c.close_panel()
