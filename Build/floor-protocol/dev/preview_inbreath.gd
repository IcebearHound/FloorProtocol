extends Node
## F9 is local to this disposable source preview. All nine stops share
## the real loaded neighbourhood. No player profile or shipped menu entry.
const Marks=preload("res://dev/inbreath_cases.gd")
const TITLES=[
	["停电以后","在屋外看看北面的几扇窗。"],
	["代签","等他在门外站定，按 E 开门。"],
	["负一层","对准烘干机按 E 取布。门后有人，先听。"],
	["牵线","按 E 合闸，回头看路灯。手电可以断线。"],
	["倒悬暴雨","天要吸气了。蹲下，或找一片屋檐。"],
	["空床调拨","担架经过时，试试移开视线再转回来。"],
	["让路","向前走几步。看见队伍以后，试试停下。"],
	["封窗","按住 E 拉下折帘。留意它旁边的玻璃。"],
	["心室","用手电照住垂下的灯，跟着脉搏走。"]]
var host
var chooser: ColorRect
var rows=[]
var selected=-1
var baseline={}
var equipment={}
var signal_light=false

func _ready():
	var profile=OS.get_environment("APPDATA").replace("\\","/").simplify_path()
	var isolated=profile.contains("/FloorProtocol-prepare-user-") and OS.get_user_data_dir().simplify_path().begins_with(profile+"/")
	var start=OS.get_environment("FLOOR_PROTOCOL_INBREATH_PREVIEW")
	if not isolated or start not in ["1","2","3","4","5","6","7","8","9"]:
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
	caption(page,"回　潮",10,3,245,62,39,"f0e5cd")
	caption(page,"槐荫里　／　五日异常记录",440,12,325,52,21,"b5cecc").horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	for i in TITLES.size():
		var strip=ColorRect.new()
		strip.position=Vector2(0,76+i*54)
		strip.size=Vector2(774,50)
		page.add_child(strip)
		var day=Marks.STOPS.values()[i].substr(1,1)
		caption(strip,"0"+str(i+1),12,0,50,54,21,"eda66f")
		caption(strip,"第"+day+"天",71,0,83,54,18,"acbdbc")
		caption(strip,TITLES[i][0],167,0,149,54,23,"f0e4cf")
		caption(strip,TITLES[i][1],321,0,441,54,18,"e0e7e3")
		rows.append(strip)
	caption(page,"1 – 9　选场或重玩　　　　Esc　返回",12,576,472,38,19,"e1c59d")
	caption(page,"临时存档 · 退出即清除",508,576,252,38,18,"acbdbc").horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	chooser.hide()

func open():
	host.campaign.paused=true
	host.ui_block=true
	for i in rows.size(): rows[i].color=Color("75422dad") if i==selected else Color("45686630")
	chooser.show()

func resume():
	chooser.hide()
	host.ui_block=false
	host.campaign.paused=false

func _input(event):
	if not is_instance_valid(chooser) or host.phase!="playing" or not host.campaign.active: return
	if not chooser.visible:
		if not event is InputEventKey or not event.pressed or event.echo or event.keycode!=KEY_F9: return
		var p=host.local_player
		if host.ui_block or host.campaign.paused or p.restrained() or p.traversing or p.hidden or p.monitor: return
		get_viewport().set_input_as_handled()
		open()
		return
	get_viewport().set_input_as_handled()
	if not event is InputEventKey or not event.pressed or event.echo: return
	var code=event.keycode
	if code==KEY_ESCAPE or code==KEY_F9: resume()
	elif code>=KEY_1 and code<=KEY_9: play(code-KEY_1)
	elif code>=KEY_KP_1 and code<=KEY_KP_9: play(code-KEY_KP_1)

func leave(c,p):
	var w=c.five_day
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
	Marks.place(c,Marks.STOPS.keys()[i])
	c.remember_member(p.peer_id,false)
	c.model._checkpoint()
	c.five_day.commit()
	get_window().title="本层须知 · 回潮　／　"+TITLES[i][0]+"　　F9 换场"
	c.message(TITLES[i][1]+"　　F9 换场",4.3,"inbreath")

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
			tap(KEY_1+i)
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
	host.request_quit()
