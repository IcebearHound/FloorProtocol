extends Node
## F9 is local to this disposable source preview. All stops share
## the real loaded neighbourhood. No player profile or shipped menu entry.
const Marks=preload("res://dev/inbreath_cases.gd")
const Portrait=preload("res://scripts/campaign/impact_portrait.gd")
const Skins=preload("res://scripts/campaign/residential_cast.gd").SKINS
const Guest=preload("res://dev/guest_rehearsal.gd")
const INDEX=["槐荫里　／　五日异常","近身袭击　／　街坊","近身袭击　／　夜班","第一卷　／　宅与街","第二卷　／　同行人","第三卷　／　随身行李","迷路　／　走不完的路"]
const COPIES=3
const PAGE_SIZE=9
const CONTACTS=[
	["门缝","她只抓住了你的袖子。","wrist",Skins[1]],
	["熟人","那张脸你在楼里见过。","visitor",Skins[0]],
	["代签","字从面单爬上了她的脸。","receipt",Skins[1]],
	["借气","滚筒下面还有一层水。","drain",""],
	["牵线","路灯下，先断的是他的脖子。","alley",Skins[3]],
	["伞下","伞骨合拢时，把你也收了进去。","umbrella",""],
	["云底的手","一双手从云底伸了下来。","mist",""],
	["响铃","铃声是从喉咙里面传出来的。","bell_keeper",""],
	["让路","前面是一个人，贴近时是三个。","procession",""],
	["盖板","再晚一秒，他就咬住你的手了。","hatch",""],
	["假站台","越过内线，人群忽然转了身。","platform",Skins[3]],
	["营地","离你最近的那个人扑了过来。","camp",Skins[2]],
	["冒名","工牌没错，脸也没错。","borrower",Skins[4]],
	["凝视客","铜猫眼里，第二只眼睛睁开了。","gaze",""],
	["快门","黄衣人把焦距调到了最近。","watcher",""],
	["听筒","电话就在你耳边接通了。","listener",""],
	["票根","那张脸是倒着垂下来的。","stalker",""],
	["破门","门闩弹开的声音响了两次。","brute",""]]
const TITLES=[
	["停电以后","在屋外看看北面的几扇窗。"],
	["代签","等他在门外站定，按 E 开门。"],
	["负一层","烘干机取布后，转身按 E 取自己的外套。"],
	["牵线","按 E 合闸，回头看路灯。手电可以断线。"],
	["倒悬暴雨","雨在往上落。龙卷会把所有人一起吸起来。"],
	["空床调拨","担架经过时，试试移开视线再转回来。"],
	["让路","向前走几步。看见队伍以后，试试停下。"],
	["封窗","按住 E 拉下折帘。留意它旁边的玻璃。"],
	["心室","用手电照住垂下的灯，跟着脉搏走。"],
	["一楼半","上楼回家。记住门前那双红拖鞋。"],
	["下一站","沿大路往前走，看看下一站叫什么。"],
	["第七根横档","按 E 握住梯子，按住 W 爬回卫生间。"]]
var host
var chooser: ColorRect
var rows=[]
var page_index=0
var logo: Label
var heading: Label
var action: Label
var recent=-1
var clip: Portrait
var elapsed=0.
var selected=-1
var baseline={}
var equipment={}
var signal_light=false

func _ready():
	var profile=OS.get_environment("APPDATA").replace("\\","/").simplify_path()
	var isolated=profile.contains("/FloorProtocol-prepare-user-") and OS.get_user_data_dir().simplify_path().begins_with(profile+"/")
	var start=OS.get_environment("FLOOR_PROTOCOL_INBREATH_PREVIEW")
	var limit=Guest.CUTS.size() if "--guest-preview" in OS.get_cmdline_user_args() else TITLES.size()
	if not isolated or not start.is_valid_int() or int(start)<1 or int(start)>limit:
		push_error("Start with Tools/game/Start-InbreathPreview.ps1 in a disposable profile.")
		get_tree().quit(2)
		return
	get_parent().completed.connect(enter)

func enter(game):
	reparent(game)
	host=game
	var c=game.campaign
	game.campaign_loading.select_save_path("user://inbreath-preview.json")
	await game.campaign_loading.begin(false)
	if not c.active or game.phase!="playing":
		push_error("Could not start the neighbourhood preview.")
		get_tree().quit(2)
		return
	baseline=c.model.data.duplicate(true)
	equipment=game.local_player.inventory.snapshot()
	signal_light=game.local_player.flashlight
	menu(c)
	var n=int(OS.get_environment("FLOOR_PROTOCOL_INBREATH_PREVIEW"))-1
	if "--guest-preview" in OS.get_cmdline_user_args():
		play(TITLES.size()+n)
		if "--guest-menu" in OS.get_cmdline_user_args(): open()
		if "--preview-check" in OS.get_cmdline_user_args(): await Guest.tour(self,n)
		return
	play(n)
	if "--preview-check" in OS.get_cmdline_user_args(): await tour(n)

func caption(parent: Control,title: String,x: float,y: float,width: float,height: float,size: int,color: String) -> Label:
	var line=host.campaign.label(title,size)
	line.autowrap_mode=TextServer.AUTOWRAP_OFF
	line.position=Vector2(x,y)
	line.size=Vector2(width,height)
	line.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	line.add_theme_color_override("font_color",Color(color))
	line.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(line)
	return line

func menu(c):
	var layer=CanvasLayer.new()
	layer.layer=70
	add_child(layer)
	chooser=ColorRect.new()
	chooser.color=Color("080f12e5")
	chooser.theme=host.hud.theme
	layer.add_child(chooser)
	chooser.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var page=Control.new()
	chooser.add_child(page)
	page.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	page.offset_left=-387
	page.offset_right=387
	page.offset_top=-307
	page.offset_bottom=307
	logo=caption(page,"回　潮",10,3,245,62,39,"f0e5cd")
	heading=caption(page,"",320,12,444,52,21,"b5cecc")
	heading.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	for i in PAGE_SIZE:
		var strip=ColorRect.new()
		strip.position=Vector2(0,76+i*54)
		strip.size=Vector2(774,50)
		page.add_child(strip)
		strip.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		strip.mouse_entered.connect(func(): strip.self_modulate=Color(1.32,1.46,1.43,1.68))
		strip.mouse_exited.connect(func(): strip.self_modulate=Color.WHITE)
		caption(strip,"0"+str(i+1),12,0,50,54,21,"eda66f")
		rows.append({"strip":strip,"mark":caption(strip,"",71,0,83,54,18,"acbdbc"),
			"title":caption(strip,"",167,0,149,54,23,"f0e4cf"),
			"hint":caption(strip,"",321,0,441,54,18,"e0e7e3")})
	action=caption(page,"",12,576,504,38,19,"e1c59d")
	caption(page,"临时存档 · 退出即清除",508,576,252,38,18,"acbdbc").horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	chooser.hide()

func open():
	host.campaign.paused=true
	host.ui_block=true
	host.pointer.suspend()
	show_page(COPIES+int((selected-TITLES.size())/Guest.LEAVES) if selected>=TITLES.size() else 0)

func show_page(index: int):
	page_index=posmod(index,INDEX.size())
	heading.text="%s　　 %d / %d"%[INDEX[page_index],page_index+1,INDEX.size()]
	var extra=page_index==INDEX.size()-1
	var guest=page_index>=COPIES and not extra
	var contact=page_index>0 and page_index<COPIES
	logo.text="多 一 位" if guest else "回　潮"
	action.text="1 – 9　选场　　←　迷路　　Tab　看袭击　　Esc　返回"
	if contact: action.text="1 – 9　回放　　Tab　翻页　　　Esc　返回"
	if extra: action.text="1 – 3　选场　　Tab　五日异常　　Esc　返回"
	if guest:
		heading.text=INDEX[page_index]
		action.text="1 – 7　选场　　 ← →　翻页　　 Esc　返回"
	for i in rows.size():
		var row=rows[i]
		row.strip.self_modulate=Color.WHITE
		row.strip.position.y=76+i*(68 if guest else 54)
		row.strip.size.y=62 if guest else 50
		for label in row.strip.get_children(): label.position.y=4 if guest else -2
		if guest:
			if i>=Guest.LEAVES:
				row.strip.hide()
				continue
			var take=(page_index-COPIES)*Guest.LEAVES+i
			var cut=Guest.CUTS[take]
			row.strip.show()
			row.title.text=cut[0]
			row.hint.text=cut[1]
			row.mark.text=cut[3]
			row.strip.color=Color("75422dad") if selected==TITLES.size()+take else Color("45686630")
			continue
		var k=(page_index-1)*PAGE_SIZE+i if contact else i+(PAGE_SIZE if extra else 0)
		row.strip.visible=contact or k<TITLES.size()
		if not row.strip.visible: continue
		var item=CONTACTS[k] if contact else TITLES[k]
		row.mark.text="%.2f 秒"%Portrait.duration(item[2]) if contact else "第"+Marks.STOPS.values()[k].substr(1,1)+"天"
		row.title.text=item[0]
		row.hint.text=item[1]
		var current=k==recent if contact else k==selected
		row.strip.color=Color("75422dad") if current else Color("45686630")
	chooser.show()

func pick(i: int):
	if page_index==INDEX.size()-1:
		if i+PAGE_SIZE<TITLES.size(): play(i+PAGE_SIZE)
		return
	if page_index>=COPIES:
		if i<Guest.LEAVES: play(TITLES.size()+(page_index-COPIES)*Guest.LEAVES+i)
		return
	if not page_index:
		play(i)
		return
	# Inspect the game's lens and its sound cues against the current
	# street. Leave the paused encounter, health and equipment alone.
	recent=(page_index-1)*rows.size()+i
	var item=CONTACTS[recent]
	chooser.hide()
	clip=Portrait.new()
	add_child(clip)
	clip.fit(item[2],item[3])
	clip.layer=71
	elapsed=0.
	clip.advance(host,elapsed)

func end_clip():
	clip.hide()
	clip.queue_free()
	clip=null
	show_page(page_index)

func _process(delta: float):
	if not clip: return
	elapsed+=minf(delta,.05)
	if elapsed>=clip.length: end_clip()
	else: clip.advance(host,elapsed)

func resume():
	chooser.hide()
	host.ui_block=false
	host.campaign.paused=false
	host.pointer.resume_from_ui()

func _input(event):
	if not is_instance_valid(chooser) or host.phase!="playing" or not host.campaign.active: return
	if clip:
		get_viewport().set_input_as_handled()
		if event is InputEventKey and event.pressed and event.keycode in [KEY_ESCAPE,KEY_F9]: end_clip()
		return
	if not chooser.visible:
		if not event is InputEventKey or not event.pressed or event.echo or event.keycode!=KEY_F9: return
		var p=host.local_player
		if selected==TITLES.size()+Guest.CUTS.size()-1 and host.campaign.modal_key=="handbook":
			host.campaign.close_panel()
		var riding=selected>=TITLES.size() and (not p.rail_phase.is_empty() or host.campaign.five_day.evacuation.ride.active(host.campaign.public))
		if host.ui_block or host.campaign.paused or p.restrained() or (p.traversing and not riding) or p.hidden or p.monitor: return
		get_viewport().set_input_as_handled()
		open()
		return
	get_viewport().set_input_as_handled()
	if event is InputEventMouseButton and event.pressed:
		if event.button_index==MOUSE_BUTTON_WHEEL_UP: show_page(page_index-1)
		elif event.button_index==MOUSE_BUTTON_WHEEL_DOWN: show_page(page_index+1)
		elif event.button_index==MOUSE_BUTTON_LEFT:
			for i in rows.size():
				var bar=rows[i].strip
				if bar.visible and bar.get_global_rect().has_point(event.position):
					pick(i)
					return
		return
	if not event is InputEventKey or not event.pressed or event.echo: return
	var code=event.keycode
	if code==KEY_ESCAPE or code==KEY_F9: resume()
	elif code in [KEY_TAB,KEY_RIGHT]: show_page(page_index+1)
	elif code==KEY_LEFT: show_page(page_index-1)
	elif code>=KEY_1 and code<=KEY_9: pick(code-KEY_1)
	elif code>=KEY_KP_1 and code<=KEY_KP_9: pick(code-KEY_KP_1)

func leave(c,p):
	var w=c.five_day
	if selected>=TITLES.size(): Guest.clear(c)
	if p.advert.active: p.advert.unwind(p)
	if is_instance_valid(w.rain.weather): w.rain.weather.cancel()
	if w.actors.has("alley_figure"):
		w.alley.strings.present(w.alley,w.actors.alley_figure,{"phase":"left"},{"lamps":0},c.public.total_time)
		w.alley.strings.previous=-1
		w.alley.strings.beat=-1
	for actor in w.actors.values():
		if is_instance_valid(actor):
			actor.hide()
			actor.collision_layer=0
			actor.queue_free()
	w.actors.clear()
	w.foot_clocks.clear()
	w.inputs.clear()
	w.local_hold=""
	w.hold_event=""
	w.clear_hold_attempt()
	w.interaction.reset()
	w.skill_checks.reset()
	c.vitals.cancel(p.peer_id)
	c.actions.finish(true)
	c.close_panel()
	c.services.notifications.clear_toast()
	c.services.notifications.pending.clear()
	p.impact.release()
	p.health=100.
	p.hurt_until=0.
	p.stamina=p.MAX_STAMINA
	p.battery=100.
	p.flashlight=signal_light
	p.inventory.restore(equipment,host.state.get("elapsed",0.))
	c.model.data=baseline.duplicate(true)

func play(i: int):
	var c=host.campaign
	var p=host.local_player
	if selected>=0: leave(c,p)
	selected=i
	resume()
	var guest=i>=TITLES.size()
	var title=Guest.CUTS[i-TITLES.size()] if guest else TITLES[i]
	if guest: Guest.place(c,title[2])
	else: Marks.place(c,Marks.STOPS.keys()[i])
	c.remember_member(p.peer_id,false)
	c.model._checkpoint()
	c.five_day.commit()
	get_window().title="本层须知 · "+("多一位" if guest else "回潮")+"　／　"+title[0]+"　　F9 换场"
	if guest and title[2]=="Negative":
		c.handbook.phone.open("evidence")
		return
	var intro="单击画面接管视角。 " if guest and not host.pointer.gameplay() else ""
	c.message(intro+title[1]+"　　F9 换场",5.3 if not intro.is_empty() else 4.3,"inbreath")

func tap(code: int):
	var ev=InputEventKey.new()
	ev.keycode=code
	ev.physical_keycode=code
	ev.pressed=true
	get_viewport().push_input(ev,true)
	ev.pressed=false
	get_viewport().push_input(ev,true)

func tour(first: int):
	var c=host.campaign
	var captures=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	var photo=DisplayServer.get_name()!="headless" and not captures.is_empty()
	for n in TITLES.size()+1:
		var i=(first+n)%TITLES.size()
		if n:
			tap(KEY_F9)
			if not chooser.visible or not c.paused:
				push_error("Could not enter the selector from "+TITLES[selected][0])
				get_tree().quit(2)
				return
			if photo and n==1:
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png(captures.path_join("stops.png"))
			if i>=PAGE_SIZE: tap(KEY_LEFT)
			tap(KEY_1+i%PAGE_SIZE)
		for frame in 51: await get_tree().physics_frame
		var p=host.local_player
		var k=Marks.STOPS.keys()[i]
		if selected!=i or c.public.five_day.event!=Marks.STOPS[k] or not p.grounded or p.restrained() or c.failure or c.paused or host.ui_block or chooser.visible:
			push_error("Preview %s not playable: %s"%[k,[selected,c.public.five_day.event,p.grounded,p.position,c.failure,c.paused,host.ui_block,c.modal_key]])
			get_tree().quit(2)
			return
		print("INBREATH_PREVIEW_OK ",k," feet=",p.position-c.ORIGIN)
		if photo and n<TITLES.size():
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(captures.path_join("preview-"+k+".png"))
	tap(KEY_F9)
	var player=host.local_player
	var hp=player.health
	var at=player.position
	var tried=[]
	for i in CONTACTS.size():
		if i%9==0: tap(KEY_TAB)
		if photo and i==9:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(captures.path_join("contacts.png"))
		tap(KEY_1+i%9)
		if not clip or clip.profile!=CONTACTS[i][2] or not c.paused or chooser.visible or clip.profile in tried:
			push_error("Could not replay "+CONTACTS[i][2])
			get_tree().quit(2)
			return
		tried.append(clip.profile)
		while clip: await get_tree().process_frame
		if not chooser.visible or player.health!=hp or player.position.distance_to(at)>.05 or player.restrained():
			push_error("Preview changed the player during "+CONTACTS[i][2])
			get_tree().quit(2)
			return
		print("INBREATH_CONTACT_OK ",CONTACTS[i][2])
	for i in INDEX.size()-page_index: tap(KEY_TAB)
	tap(KEY_ESCAPE)
	if page_index!=0 or c.paused or host.ui_block or chooser.visible:
		push_error("Preview did not return to the street")
		get_tree().quit(2)
		return
	host.request_quit()
