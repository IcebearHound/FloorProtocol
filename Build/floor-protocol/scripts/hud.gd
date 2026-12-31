extends CanvasLayer

const Frame=preload("res://scripts/field_frame.gd")

const Adwit=preload("res://scripts/registry_skin.gd")
const Layout=preload("res://scripts/hud_layout.gd")
const Closeout=preload("res://scripts/campaign/facility_closeout.gd")
const Lost=preload("res://scripts/campaign/lost_departure.gd")
const Archive=preload("res://scripts/shift_archive.gd")
const Wallet=preload("res://scripts/campaign/ticket_wallet.gd")
const CAMPAIGN_OVERWRITE="campaign_overwrite"
const RecaptureMouse=preload("res://scripts/action_glyph_paths.gd")
const FACILITY_RECAPTURE_AREA=Rect2(645,764,150,48)

var backpack=preload("res://scripts/backpack_panel.gd").new()
var recorder=preload("res://scripts/shift_recorder.gd").new()
var tasks=preload("res://scripts/task_transition.gd").new()
var achievements=preload("res://scripts/achievement_layer.gd").new()
var game: Node
var canvas: Frame
var facility_markers
var pursuit_key: String = ""
var font: Font
var menu_controls: Control
var carriage
var closeout_more: Button
var closeout_expanded=false
var facility_failure: Dictionary={}
var modal_controls: Control
var feed: Control
var monitor_panel: Control
var modal=""
var notice=""
var notice_until=0.0
var rules_visible=false
var rules_until=0.0
var now=0.0
var ip_field: LineEdit
var theme: Theme
var accent=Color("e3c6a6")
var pale=Color("f1ede6")
var muted=Color("b7b2ad")
var poster: Texture2D
var cast_view: SubViewportContainer
var cast_index=0
var cast_select: OptionButton
var equip_button: Button
var journal_page=0
var journal_leaf=""
var journal_prints={}
var interaction_indicator: PanelContainer
var survival_overlay: CanvasLayer
var facility_recapture_texture: Texture2D
var facility_release_texture: Texture2D

func _ready():
	backpack.hud=self
	recorder.install(self)
	achievements.install(self)
	tasks.install(self)
	layer=4
	survival_overlay=preload("res://scripts/survival_overlay.gd").new()
	survival_overlay.game=game
	add_child(survival_overlay)
	font=load("res://assets/fonts/NotoSansCJKsc-Regular.otf")
	theme=preload("res://assets/ui/registry/night_registry.tres")
	# Project in viewport pixels, underneath the separately fitted dial.
	facility_markers=preload("res://scripts/facility_markers.gd").new()
	facility_markers.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(facility_markers)
	canvas=Frame.new()
	canvas.size=Frame.REFERENCE
	canvas.mouse_filter=Control.MOUSE_FILTER_IGNORE
	canvas.theme=theme
	canvas.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	canvas.draw.connect(_draw)
	add_child(canvas)
	get_viewport().size_changed.connect(fit_canvas)
	interaction_indicator=preload("res://scripts/interaction_indicator.gd").new()
	canvas.add_child(interaction_indicator)
	if not game.has_meta("boot_loader") or not game.supports_background_loading(): install_monitor()
	show_menu()

func install_monitor():
	if is_instance_valid(monitor_panel): return
	monitor_panel=load("res://scripts/monitor_panel.gd").new()
	monitor_panel.game=game
	monitor_panel.position=Vector2(48,132)
	monitor_panel.size=Vector2(1344,716)
	monitor_panel.visible=false
	canvas.add_child(monitor_panel)
	feed=monitor_panel.feed

func style(color: Color,border: Color=Color.TRANSPARENT) -> StyleBoxFlat:
	var s=StyleBoxFlat.new()
	s.bg_color=color
	s.border_color=border
	s.set_border_width_all(1)
	s.set_corner_radius_all(2)
	s.content_margin_left=18
	s.content_margin_right=18
	return s

func button(parent: Control,rect: Rect2,title: String,callback: Callable,primary: bool=false) -> Button:
	var b=Button.new()
	b.position=rect.position
	b.size=rect.size
	b.text=title
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	if primary: b.theme_type_variation=&"BloodlinesPrimary"
	b.pressed.connect(callback)
	parent.add_child(b)
	return b

func field(parent: Control,rect: Rect2,placeholder: String,value: String="") -> LineEdit:
	var f=LineEdit.new()
	f.position=rect.position
	f.size=rect.size
	f.placeholder_text=placeholder
	f.text=value
	f.add_theme_color_override("font_color",pale)
	parent.add_child(f)
	return f

func clear_menu():
	carriage=null
	closeout_more=null; closeout_expanded=false; facility_failure.clear()
	ip_field=null
	if is_instance_valid(menu_controls):
		menu_controls.queue_free()
		menu_controls=null

func menu_theme() -> Theme:
	return theme

func fit_canvas():
	canvas.fit(game.phase in ["playing","result"])

func show_menu():
	journal_prints.clear()
	tasks.clear()
	fit_canvas()
	recorder.clear()
	clear_menu()
	close_modal(false)
	# The monitor is not installed until the first round.
	if is_instance_valid(feed): feed.hide()
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	menu_controls=Control.new()
	menu_controls.theme=menu_theme()
	menu_controls.mouse_filter=Control.MOUSE_FILTER_IGNORE
	canvas.add_child(menu_controls)
	if is_instance_valid(game.menu_stage): game.menu_stage.present(self)

func show_game():
	facility_markers.chapter=game.campaign
	journal_leaf=""
	journal_prints.clear()
	tasks.clear()
	fit_canvas()
	recorder.clear()
	clear_menu()
	close_modal(false)
	if is_instance_valid(feed): feed.hide()

func toggle_rules():
	rules_visible=not rules_visible
	game.sound.ui("open" if rules_visible else "close")
	rules_until=0
	if rules_visible:
		game.pointer.suspend()
		var shift=preload("res://scripts/shift_log.gd")
		if shift.standalone(game):
			game.guidance.refresh()
			shift.follow(game.guidance)
			if game.world.depth:
				var mark=game.world.depth.enclosure(game.state,game.local_player)
				if game.state.get("imprints",{}).get("notices",{}).has(mark):
					journal_page=3
					journal_leaf="measure:print:"+mark
	else:
		journal_prints.clear()
		game.pointer.resume_from_ui()

func toggle_pause():
	if modal=="settings": close_modal()
	else: open_modal("settings")

func open_modal(kind: String):
	if kind in ["power","reception"] or kind.begins_with("order_"): return
	if is_instance_valid(game.reception): game.reception.finish(false)
	close_modal(false)
	if is_instance_valid(menu_controls): menu_controls.visible=false
	game.sound.ui("open")
	modal=kind
	game.ui_block=true
	if is_instance_valid(game.local_player): game.local_player.monitor=false
	game.pointer.suspend()
	modal_controls=load("res://scripts/shift_tray.gd").new() if kind==CAMPAIGN_OVERWRITE else Control.new()
	if game.phase in ["menu","lobby","connecting"]: modal_controls.theme=menu_theme()
	modal_controls.mouse_filter=Control.MOUSE_FILTER_IGNORE
	canvas.add_child(modal_controls)
	if kind=="tape":
		var room=preload("res://scripts/listening_room.gd").new()
		modal_controls.add_child(room)
		room.open(self)
		return
	if kind=="achievements":
		achievements.show_album(modal_controls)
		return
	if kind=="cg":
		if game.phase=="menu" and is_instance_valid(game.menu_stage):
			game.menu_stage.tv_gallery.open(self)
			return
		var gallery=preload("res://scripts/menu_cg_panel.gd").new()
		modal_controls.add_child(gallery); gallery.build(self)
		return
	if kind=="cast":
		var grid=load("res://scripts/employee_grid.gd").new()
		grid.game=game
		modal_controls.add_child(grid)
		button(modal_controls,Rect2(378,813,315,43),"按岗位自动选装",grid.use_uniform)
		button(modal_controls,Rect2(703,813,353,43),"确认外观 · 返回",close_modal,true)
		return
	if kind==CAMPAIGN_OVERWRITE: return
	if kind=="settings": preload("res://scripts/settings_ui.gd").build(self)
	else: button(modal_controls,Rect2(946,186,55,40),"×",close_modal)

func close_modal(capture_mouse: bool=true):
	var was_open=not modal.is_empty()
	if modal=="tape" and is_instance_valid(modal_controls):
		modal_controls.get_node("ListeningRoom").close()
	var television_open=modal=="cg" and is_instance_valid(game.menu_stage) and game.menu_stage.tv_gallery.active
	if modal=="cg" and is_instance_valid(modal_controls):
		var gallery=modal_controls.get_node_or_null("MenuCGPanel")
		if is_instance_valid(gallery): gallery.stop_playback()
	if is_instance_valid(menu_controls): menu_controls.visible=true
	if television_open: game.menu_stage.tv_gallery.close(capture_mouse)
	if is_instance_valid(modal_controls): modal_controls.queue_free()
	modal_controls=null
	modal=""
	cast_view=null
	cast_select=null
	equip_button=null
	game.ui_block=false
	if capture_mouse and was_open:
		game.sound.ui("close")
		game.pointer.resume_from_ui()

func request_campaign():
	_open_books(game.campaign_loading.begin,Archive.Mode.CHOOSE)

func request_resume_campaign():
	_open_books(game.campaign_loading.begin,Archive.Mode.READ_ONLY)

func request_new_campaign(launch: Callable):
	_open_books(launch,Archive.Mode.NEW_ONLY)

func _open_books(launch: Callable,mode: Archive.Mode):
	var source=String(game.phase)
	if not launch.is_valid() or not _can_launch_new_campaign(source) or not modal.is_empty(): return
	if source=="result" and not game.persist_before_leaving(): return
	var path=String(game.campaign.model.save_path)
	var records=Archive.scan(game)
	if mode==Archive.Mode.READ_ONLY:
		var play=records.filter(func(r): return r.ready)
		if play.is_empty():
			notify("没有可继续的调查。")
			return
		if play.size()==1 and not play[0].backup and not play[0].complete and play[0].path==path:
			launch.call(true)
			return
	elif not records.any(func(r): return r.used) and (mode==Archive.Mode.NEW_ONLY or not Wallet.won(Wallet.read(path))):
		game.campaign_loading.select_save_path(Archive.original(path))
		launch.call()
		return
	var focused=get_viewport().gui_get_focus_owner()
	var previous_focus=weakref(focused) if is_instance_valid(focused) else null
	var prints=records.map(func(r): return Archive.imprint(r.path))
	open_modal(CAMPAIGN_OVERWRITE)
	var active_panel=weakref(modal_controls)
	var cancel=func():
		if modal!=CAMPAIGN_OVERWRITE or modal_controls!=active_panel.get_ref(): return
		close_modal()
		var restore_focus=previous_focus.get_ref() if previous_focus else null
		if is_instance_valid(restore_focus) and restore_focus.is_visible_in_tree(): restore_focus.grab_focus()
	var confirm=func(entry,read: bool):
		if modal!=CAMPAIGN_OVERWRITE or modal_controls!=active_panel.get_ref(): return
		if not launch.is_valid() or not _can_launch_new_campaign(source) or game.campaign.model.save_path!=path:
			close_modal()
			return
		var proof=prints[entry.slot-1]
		if proof.is_empty() or proof!=Archive.imprint(entry.path):
			modal_controls.outdated()
			return
		game.campaign_loading.select_save_path(entry.path)
		close_modal(false)
		if read: launch.call(true)
		else: launch.call()
	var reopen=func(doc,pick: Dictionary,confirmed: bool) -> String:
		if mode==Archive.Mode.NEW_ONLY or modal!=CAMPAIGN_OVERWRITE or modal_controls!=active_panel.get_ref(): return doc.STALE
		if not launch.is_valid() or not _can_launch_new_campaign(source) or game.campaign.model.save_path!=path: return doc.STALE
		var chosen=records.find_custom(func(r): return r.complete and r.path==doc.origin)
		if chosen<0 or prints[chosen]!=doc.original_bytes: return doc.STALE
		var trouble=doc.reopen(game.campaign_loading.resume_reader(),pick,confirmed)
		if not trouble.is_empty(): return trouble
		game.campaign_loading.select_save_path(doc.origin+Archive.COPY)
		close_modal(false)
		launch.call(true)
		return ""
	modal_controls.install(self,records,mode,cancel,confirm,reopen)

func _can_launch_new_campaign(source: String) -> bool:
	if source not in ["menu","lobby","result"] or game.phase!=source: return false
	if source!="menu" and not game.authority: return false
	if not is_instance_valid(game.campaign): return false
	return not game.campaign_loading.busy and not game.campaign_loading.foreground_claimed

func input_campaign_overwrite(event: InputEvent) -> bool:
	if modal!=CAMPAIGN_OVERWRITE or not event.is_action_pressed("pause"): return false
	if is_instance_valid(modal_controls.folio):
		return modal_controls.folio.cancel()
	var cancel=modal_controls.get_node_or_null("CancelCampaignOverwrite") as Button
	if is_instance_valid(cancel): cancel.pressed.emit()
	return true

func file_ticket(page: Dictionary):
	if is_instance_valid(game.campaign) and not Wallet.store(game.campaign.model.save_path,page):
		notify("票根没能存下。",4.)

func show_result():
	fit_canvas()
	achievements.result(game.state)
	# Close only the campaign's playing layer and its prior notice. This
	# CanvasLayer is distinct from the result and its native buttons.
	if is_instance_valid(game.campaign) and game.campaign.enabled and not game.campaign.active and is_instance_valid(game.campaign.ui):
		game.campaign.ui.hide()
	notice_until=0.0
	clear_menu()
	close_modal(false)
	if is_instance_valid(feed): feed.hide()
	menu_controls=Control.new()
	canvas.add_child(menu_controls)
	if game.state.get("campaign_mode",false) and game.state.get("result","")=="failed" and is_instance_valid(game.campaign) and game.campaign.enabled and not game.campaign.active:
		show_facility_failure()
		return
	var campaign_win=is_instance_valid(game.campaign) and game.state.has("campaign_closeout") and game.state.get("result","")=="success"
	if campaign_win:
		file_ticket(game.state.campaign_closeout)
		carriage=preload("res://scripts/campaign/carriage_ending.gd").new()
		carriage.install(self,game.state.get("campaign_closeout",{}))
		return
	if game.authority:
		if is_instance_valid(game.campaign) and game.campaign.enabled:
			var wiped=game.campaign.model.facility_snapshot_wiped()
			var at_entry=wiped and game.campaign.model.can_recover_facility_entry(game.reconnect_token.sha256_text())
			if wiped and not at_entry:
				var guidance=Label.new()
				guidance.position=Vector2(166,616); guidance.size=Vector2(545,70)
				guidance.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
				guidance.add_theme_font_size_override("font_size",20)
				guidance.text="没有可用的设施检查点。回到值班室，选「开始调查」另起一卷。"
				menu_controls.add_child(guidance)
			else:
				var caption="从设施入口检查点恢复" if at_entry else "从最近战役检查点恢复"
				button(menu_controls,Rect2(165,624,460,56),caption,func(): game.campaign.start(true,at_entry),true)
		else: button(menu_controls,Rect2(165,624,460,56),"重新交接 · 再值一班",func(): game.start_round(),true)
	button(menu_controls,Rect2(165,698,460,48),"返回主菜单",game.return_menu)

func show_facility_failure():
	var state=game.state
	var overview=[]
	var details=[]
	var seconds=state.get("elapsed")
	if (seconds is int or seconds is float) and is_finite(float(seconds)) and seconds>0:
		var duration=int(seconds)
		overview.append(["本次设施用时","%02d:%02d"%[floori(duration/60.0),duration%60]])
	for entry in [["violations","记录破绽"],["captures","收容次数"],["verified","监控核验"],["supplies_used","物资使用"]]:
		var total=Closeout.count(state.get(entry[0]))
		if total>=0: details.append([entry[1],str(total)])
	if state.get("tapes") is Array: details.append(["封存录音",str(state.tapes.size())])
	var seed=Closeout.count(state.get("seed"))
	facility_failure={"overview":overview,"details":details,"summary":"班次编号    %d"%seed if seed>=0 else ""}
	var action:=facility_recovery_action()
	if action.has("caption"):
		var at_entry: bool=action.entry
		button(menu_controls,Rect2(165,542,460,56),action.caption,func(): game.campaign.start(true,at_entry),true)
	else:
		var guidance=Label.new()
		guidance.position=Vector2(165,473)
		guidance.size=Vector2(460,55)
		guidance.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		guidance.add_theme_font_size_override("font_size",20)
		guidance.add_theme_color_override("font_color",muted)
		guidance.text=action.note
		menu_controls.add_child(guidance)
	var back=button(menu_controls,Rect2(165,615,460,48) if action.has("caption") else Rect2(165,542,460,56),"返回主菜单",game.return_menu,not action.has("caption"))
	if not details.is_empty() or not facility_failure.summary.is_empty():
		closeout_more=button(menu_controls,Rect2(780,615,245,48),"值班详情",toggle_closeout_details)
		closeout_more.name="FacilityFailureDetails"
		back.focus_neighbor_right=back.get_path_to(closeout_more)
		closeout_more.focus_neighbor_left=closeout_more.get_path_to(back)
	var ending=Closeout.loss(state)
	if not ending.is_empty():
		file_ticket(ending)
		var film=Lost.new()
		var again=Lost.replay_button(film.play)
		menu_controls.add_child(again)
		again.position=Vector2(152,681)
		film.install(self,menu_controls,ending,menu_controls.get_children())

func facility_recovery_action() -> Dictionary:
	if not game.authority: return {"note":"仅房主可恢复战役。"}
	# Read through the same primary/backup loader that Start will use, without
	# replacing the live campaign model or the result's attempted-shift stats.
	var model=game.campaign.model
	var saved=preload("res://scripts/campaign/campaign_state.gd").new()
	if not saved.load_game(model.save_path) or saved.data.seed!=model.data.get("seed") or saved.data.stage=="complete":
		return {"note":"没有可恢复的战役存档。"}
	if not saved.facility_snapshot_wiped():
		if game.state.get("facility_wipe",false) and saved.data.stage=="facility":
			return {"caption":"从最近安全点恢复","entry":false}
		return {"caption":"从最近战役检查点恢复","entry":false}
	if saved.can_recover_facility_entry(game.reconnect_token.sha256_text()):
		return {"caption":"从设施入口检查点恢复","entry":true}
	return {"note":"没有可用的设施入口检查点。"}

func toggle_closeout_details():
	if not is_instance_valid(closeout_more) or game.phase!="result" or not modal.is_empty(): return
	if carriage and carriage.reading(): return
	closeout_expanded=not closeout_expanded
	if carriage and is_instance_valid(carriage.target): carriage.target.visible=not closeout_expanded
	if carriage and is_instance_valid(carriage.bill): carriage.bill.jump.disabled=closeout_expanded
	var title="交接详情" if facility_failure.is_empty() else "值班详情"
	closeout_more.text="收起"+title if closeout_expanded else title
	canvas.queue_redraw()

func _unhandled_key_input(event: InputEvent):
	if carriage and carriage.ledger_input(event):
		get_viewport().set_input_as_handled()
		return
	if carriage and is_instance_valid(carriage.target) and carriage.target.is_visible_in_tree() and carriage.set_piece.examining and event.is_action_pressed("pause") and modal.is_empty():
		carriage.inspect()
		get_viewport().set_input_as_handled()
		return
	if not closeout_expanded or not is_instance_valid(closeout_more) or game.phase!="result" or not modal.is_empty(): return
	if event.is_action_pressed("pause"):
		toggle_closeout_details()
		closeout_more.grab_focus()
		get_viewport().set_input_as_handled()

func notify(message: String,duration: float=4):
	if message.begins_with(tasks.PREFIX):
		if game.phase=="playing": tasks.enqueue(message)
		return
	if notice!=message or Time.get_ticks_msec()/1000.0>notice_until: game.sound.ui_notice(message)
	notice=message
	notice_until=Time.get_ticks_msec()/1000.0+duration


func grabbed() -> bool:
	return game.phase=="playing" and game.state.has("grip") and is_instance_valid(game.local_player) and game.state.grip.get(game.local_player.peer_id,0.)>0. and is_instance_valid(game.campaign) and game.campaign.phone_facility.active()

func _process(_delta):
	sync_interaction_indicator()
	backpack.sync_storage()
	if (game.ui_block or backpack.visible) and grabbed(): game.campaign.phone_facility.break_away()
	if backpack.visible and (game.phase!="playing" or not is_instance_valid(game.local_player) or game.local_player.captured or game.local_player.downed or game.local_player.death_until>game.state.get("elapsed",0)): backpack.close(false)
	now=Time.get_ticks_msec()/1000.0
	if rules_until>0 and now>rules_until:
		rules_visible=false
		rules_until=0
	var p=game.local_player
	if is_instance_valid(monitor_panel):
		monitor_panel.visible=game.phase=="playing" and is_instance_valid(p) and p.monitor and modal=="" and not (is_instance_valid(game.campaign) and game.campaign.enabled) and not p.captured and p.death_until<=game.state.get("elapsed",0)
		feed.visible=monitor_panel.visible and not monitor_panel.radar_mode
		monitor_panel.radar.visible=monitor_panel.visible and monitor_panel.radar_mode
		if monitor_panel.visible: feed.channel=p.channel
	game.pointer.refresh()
	canvas.queue_redraw()

func sync_interaction_indicator():
	var p=game.local_player
	if not is_instance_valid(interaction_indicator): return
	if is_instance_valid(game.field_devices) and game.field_devices.pulling():
		interaction_indicator.reset(); return
	if is_instance_valid(game.campaign) and game.campaign.enabled and game.campaign.vitals.view.busy():
		interaction_indicator.reset(); return
	if game.phase!="playing" or not is_instance_valid(p) or game.ui_block or modal!="" or rules_visible or p.captured or p.downed or p.hidden or p.monitor or p.death_until>game.state.get("elapsed",0) or not game.pointer.gameplay() or is_instance_valid(game.campaign) and game.campaign.active:
		interaction_indicator.reset(); return
	var feedback=preload("res://scripts/interaction_feedback.gd")
	var data=feedback.campaign(game.campaign,"") if is_instance_valid(game.campaign) else {}
	if data.is_empty():
		var key=p.aim_target()
		var previous=interaction_indicator.current
		# A loose pickup or teammate owns E and leaves aim_target empty.
		# Don't let a lingering search receipt cover that next command.
		if previous.get("source","")=="facility" and key!=previous.id and (key!="" or str(previous.id).begins_with("supply_")):
			interaction_indicator.reset()
		data=feedback.facility(game,key)
	interaction_indicator.present(data,feedback.outcome(game,interaction_indicator.current))

func text(pos: Vector2,value: String,font_size: int=20,color: Color=Color("f1ede6"),horror: bool=false):
	canvas.draw_string(preload("res://scripts/horror_typography.gd").FONT if horror else font,pos,value,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,color)

func local_point(point: Vector2) -> Vector2:
	return canvas.get_global_transform_with_canvas().affine_inverse()*point

func rect(area: Rect2,color: Color,border: Color=Color.TRANSPARENT):
	if area==Frame.SHEET: area=Frame.screen(canvas)
	canvas.draw_rect(area,color)
	if border.a>0: canvas.draw_rect(area,border,false,1)

func line(a: Vector2,b: Vector2,color: Color=Color("67615f"),width: float=1):
	canvas.draw_line(a,b,color,width,true)

func paragraph(pos: Vector2,value: String,width: float,font_size: int=18,color: Color=Color("c3bcb5"),horror: bool=false):
	var p=TextParagraph.new()
	p.width=width
	p.break_flags=TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	p.add_string(value,preload("res://scripts/horror_typography.gd").FONT if horror else font,font_size)
	p.draw(canvas.get_canvas_item(),pos,color)

func facility_recapture_available() -> bool:
	if game.phase!="playing" or not game.pointer.focused or game.pointer.engaged or game.pointer.blocked() or preload("res://scripts/pad_motion.gd").active: return false
	if not is_instance_valid(game.guidance) or not (game.guidance.campaign_facility() or game.state.get("metro",{}).has("escort")): return false
	if game.campaign_loading.foreground_claimed or game.campaign.paused or game.campaign.failure: return false
	var player=game.local_player
	return not player.downed and not player.traversing and (not player.hidden or not player.hide_cabinet.is_empty())

func facility_release_mark() -> Texture2D:
	if facility_release_texture!=null: return facility_release_texture
	var svg='<svg xmlns="http://www.w3.org/2000/svg" width="72" height="72" viewBox="0 0 24 24"><g fill="none" stroke="#fff" stroke-width="1.65" stroke-linecap="round" stroke-linejoin="round"><path d="M14 13v4a4 4 0 0 1-4 4H7a4 4 0 0 1-4-4V8a4 4 0 0 1 4-4h3M3 10h7m-2-6v6"/><path d="M11 13l8-8m-5 0h5v5"/></g></svg>'
	var source=Image.new()
	if source.load_svg_from_string(svg)!=OK: return null
	facility_release_texture=ImageTexture.create_from_image(source)
	return facility_release_texture

func facility_recapture_mark() -> Texture2D:
	if facility_recapture_texture!=null: return facility_recapture_texture
	# Keep the current mouse silhouette. A filled left half conveys the
	# actual input in grayscale as well, outside the click target itself.
	var svg='<svg xmlns="http://www.w3.org/2000/svg" width="450" height="144" viewBox="0 0 150 48"><defs><radialGradient id="shadow"><stop offset="0" stop-color="#0b0b0c" stop-opacity=".7"/><stop offset="1" stop-color="#0b0b0c" stop-opacity="0"/></radialGradient></defs><ellipse cx="75" cy="24" rx="75" ry="24" fill="url(#shadow)"/><g transform="translate(32 10) scale(1.13)" fill="none" stroke="#efeadf" stroke-width="1.65" stroke-linecap="round" stroke-linejoin="round"><path d="M6 10V8a5 5 0 0 1 5-5h1v7Z" fill="#e3bd9d" stroke="none"/>'+RecaptureMouse.PATHS["mouse_left"]+'</g><path d="M66 24h14m-4-4 4 4-4 4" fill="none" stroke="#d3cbbd" stroke-width="1.4" stroke-linecap="round" stroke-linejoin="round"/><path d="M8 4H4v4m12-4h4v4M4 16v4h4m12-4v4h-4m-4-11v6m-3-3h6" transform="translate(91 10) scale(1.13)" fill="none" stroke="#eee9df" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/></svg>'
	var source=Image.new()
	if source.load_svg_from_string(svg)!=OK: return null
	facility_recapture_texture=ImageTexture.create_from_image(source)
	return facility_recapture_texture

func _draw_pointer_prompt():
	if game.phase!="playing" or game.pointer.engaged or game.pointer.blocked() or game.pointer.gameplay(): return
	if is_instance_valid(game.guidance) and (game.guidance.campaign_facility() or game.state.get("metro",{}).has("escort")):
		if not facility_recapture_available(): return
		var mark=facility_recapture_mark()
		if mark: canvas.draw_texture_rect(mark,FACILITY_RECAPTURE_AREA,false)
	else:
		var chip=preload("res://scripts/field_prompt.gd")
		var gap=chip.width("鼠标左键","控制视角")+8.
		var at=Vector2(roundf((1440.-gap-chip.width("Esc","暂停"))*.5),764.)
		chip.paint(canvas,at,"鼠标左键","控制视角")
		chip.paint(canvas,at+Vector2(gap,0),"Esc","暂停",false)

func _draw():
	if not font: return
	if game.phase in ["menu","connecting","lobby"]: _draw_menu()
	elif game.phase=="playing": _draw_game()
	elif game.phase=="result": _draw_result()
	if modal!="": _draw_modal()
	backpack.draw()
	if game.phase=="playing" and is_instance_valid(game.subway) and is_instance_valid(game.local_player) and not game.local_player.captured:
		game.subway.draw(self)
		if not game.reception.talking and game.reception.ending_until==0:
			game.speech.draw(self)
	_draw_pointer_prompt()
	var phone_up=game.phase=="playing" and is_instance_valid(game.campaign) and game.campaign.enabled and is_instance_valid(game.campaign.panel) and game.campaign.panel.visible
	if now<notice_until and modal!=CAMPAIGN_OVERWRITE and not phone_up and not (game.phase=="playing" and is_instance_valid(game.reception) and game.reception.talking):
		var y=98 if game.phase=="playing" else 31
		if is_instance_valid(monitor_panel) and monitor_panel.visible: y=31
		elif rules_visible and preload("res://scripts/shift_log.gd").standalone(game): y=744
		if game.phase=="playing" and is_instance_valid(game.campaign) and game.campaign.enabled and not game.campaign.active and is_instance_valid(game.local_player) and game.local_player.monitor: y=22
		var width=564.
		var left=422.
		var lines=ceili(notice.length()/36.0)
		if game.phase=="playing" and is_instance_valid(game.local_player) and game.guidance.campaign_facility() and not game.local_player.monitor:
			# Leave the fuse lights exposed and fit short reports to their contents.
			width=clampf(font.get_string_size(notice,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x+4.,164.,494.)
			left=704.-width*.5
			lines=ceili(notice.length()/floorf(width/16.))
		var height=20+mini(3,lines)*24
		rect(Rect2(left,y,width+32,height),Color(0.024,0.023,0.023,.86))
		line(Vector2(left,y+5),Vector2(left,y+height-5),accent,2)
		paragraph(Vector2(left+17,y+10),notice,width,16,Color("cbc9b4"))

func _draw_menu():
	if is_instance_valid(game.menu_stage): return
	for i in range(60):
		var a=clampf(1.0-float(i)/60,0,1)*.965
		rect(Rect2(i*15,0,15,900),Color(.015,.035,.027,a))
	line(Vector2(66,71),Vector2(464,71),Color("8f8c89"))
	text(Vector2(98,107),"夜 间 管 理 处   /   第 07 层",18,accent,true)
	text(Vector2(93,219),"本层",88,Color("f1ede6"),true)
	text(Vector2(93,320),"须知",88,Color("f1ede6"),true)
	text(Vector2(99,355),"F L O O R   P R O T O C O L",20,muted,true)
	text(Vector2(99,388),"先核验，再相信。",21,accent,true)
	if game.phase=="menu":
		paragraph(Vector2(992,547),"当前："+game.cast.display_name(game.selected_skin),368,15,muted)
		text(Vector2(99,608),"身份登记",15,muted)
		text(Vector2(99,818),"1 人夜班  /  2–8 人局域网合作",17,muted)
	elif game.phase=="connecting":
		text(Vector2(99,471),"正在接通夜班线路…",25,accent)
	elif game.phase=="lobby":
		text(Vector2(99,435),"交接名单  %s / 8" % game.roster.size(),23,accent)
		var y=473
		var employee_index=1
		for id in game.roster:
			var member=game.roster[id]
			text(Vector2(99,y),"%02d   %s  /  %s" % [employee_index,member.name,game.ROLES[int(member.role)]],18)
			y+=27
			employee_index+=1
		if not game.authority: text(Vector2(99,684),"等待房主完成交接。",19,accent)
		else:
			var addresses: Array=[]
			for address in IP.get_local_addresses():
				if address.contains(".") and not address.begins_with("127.") and not address.begins_with("169.254."): addresses.append(address)
			text(Vector2(99,686),"UDP 24572  /  "+(", ".join(addresses.slice(0,2)) if addresses.size()>0 else "127.0.0.1"),15,accent)
	line(Vector2(98,845),Vector2(432,845))
	text(Vector2(99,873),"07 回线  "+game.VERSION,13,muted)
	text(Vector2(1006,76),"NIGHT SHIFT   /   SECTOR 07",15,muted)
	if game.phase!="menu":
		rect(Rect2(992,685,368,129),Color(0.036,0.035,0.036,.78),Color("5f5c59"))
		text(Vector2(1014,721),"值班提示  01",17,accent,true)
		paragraph(Vector2(1014,738),"它记住了同事说过的话。\n上车前，请再核对一次身份。",325,22,pale,true)
	text(Vector2(1157,861),"F11  全屏",15,muted)

func _draw_game():
	Layout.draw(self)

func _draw_modal():
	if modal in ["cg","achievements","tape"]: return
	if modal=="cast":
		_draw_cast()
		return
	rect(Rect2(0,0,1440,900),Color(0.02,0.02,0.02,.63))
	if modal=="settings": return
	if modal==CAMPAIGN_OVERWRITE: return
	canvas.draw_style_box(Adwit.box("panel"),Rect2(407,176,626,544))
	var titles={"settings":"夜 班 设 置"}
	text(Vector2(440,224),titles.get(modal,""),29,accent)
	line(Vector2(440,245),Vector2(1000,245))
	if modal=="settings":
		text(Vector2(440,699),"Esc  返回",16,muted)

func _draw_cast():
	rect(Rect2(0,0,1440,900),Color(0.021,0.02,0.021,.94))
	canvas.draw_style_box(Adwit.box("panel"),Rect2(352,47,730,827))
	text(Vector2(378,88),"员 工 身 份  /  9 × 9",27,accent)
	text(Vector2(912,88),"选择即保存",15,muted)

func _draw_result():
	if carriage:
		carriage.draw(game.state.get("campaign_closeout",{}))
		return
	var s=game.state
	var success=s.get("result","")=="success"
	rect(Rect2(0,0,1440,900),Color("#101114ee"))
	rect(Rect2(165,145,7,24),Adwit.RED)
	canvas.draw_string(Adwit.INDEX,Vector2(187,166),"SHIFT RECORD   /   CLOSEOUT",HORIZONTAL_ALIGNMENT_LEFT,-1,20,pale)
	line(Vector2(165,190),Vector2(1275,190),Adwit.RULE)
	var title="交接完成" if success else "身份注销"
	var m=s.get("metro",{})
	if not success and m.has("escort") and m.stage=="ambush":
		title=Closeout.TITLES.companion if m.get("finale")=="companion" else "没有南出口"
		if not closeout_expanded: preload("res://scripts/campaign/pulse_ticket.gd").cancelled(self,m)
	text(Vector2(160,327),title,76,pale,true)
	paragraph(Vector2(165,364),s.get("result_reason",""),460,21,muted)
	if not facility_failure.is_empty():
		_draw_campaign_closeout(facility_failure)
		return
	text(Vector2(165,553),"交接评级    "+str(s.get("shift_grade","")),20,Adwit.WARM)
	var duration=int(s.get("elapsed",0))
	var rows=[
		["值班用时","%02d:%02d"%[duration/60,duration%60]],["记录破绽",str(s.get("violations",0))],
		["收容次数",str(s.get("captures",0))],["现场核验",str(s.get("verified",0))],
		["物资使用",str(s.get("supplies_used",0))],["封存录音",str(s.get("tapes",[]).size())]]
	for i in rows.size():
		var y=277+i*62
		text(Vector2(780,y),rows[i][0],18,muted)
		canvas.draw_string(Adwit.INDEX,Vector2(992,y+2),rows[i][1],HORIZONTAL_ALIGNMENT_RIGHT,280,28,pale)
		line(Vector2(780,y+20),Vector2(1275,y+20),Adwit.RULE)
	paragraph(Vector2(780,684),str(s.get("campaign_summary","班次编号    "+str(s.get("seed",0)))),490,18,muted)

func _draw_campaign_closeout(receipt: Dictionary):
	var y=260.0
	for row in receipt.get("overview",[]):
		_draw_closeout_row(row,y,22)
		y+=56.0
	if not closeout_expanded: return
	y+=18.0
	for row in receipt.get("details",[]):
		_draw_closeout_row(row,y,19)
		y+=39.0
	var archived=str(receipt.get("summary",""))
	if not archived.is_empty(): paragraph(Vector2(780,y-6),archived,490,18,muted)

func _draw_closeout_row(row: Array,y: float,point: int):
	text(Vector2(780,y),row[0],18,muted)
	canvas.draw_string(font,Vector2(992,y+1),row[1],HORIZONTAL_ALIGNMENT_RIGHT,280,point,pale)
	line(Vector2(780,y+14),Vector2(1275,y+14),Adwit.RULE)
