extends RefCounted
## The scenery and the native controls share the lifetime of HUD.menu_controls.
## Replaying a local film never sends a second finish packet or mutates a save.
const Film=preload("res://scripts/campaign/last_frame.gd")
const Pad=preload("res://scripts/pad_caps.gd")
const ACTIONS={
	"bowl":["翻过碗来","放下碗"], "stub":["拼上餐票","分开餐票"],
	"window":["看向车窗","移开视线"], "seam":["挑开红线","收起纸条"],
	"office":["查看来电","放下手机"], "voicemail":["查看留言","放下手机"]
}
const WARM=Color("f1c599")
const PAPER=Color("f4eddd")
var hud
var set_piece
var target: Button
var gradient: GradientTexture2D
var note=""
var lead=""
var chapter=""
var followup=""
var bill
var nav=[]
var receipt: Dictionary
var film
var replay: Button
var exchange: Button
var restore: Control

func install(h,page: Dictionary):
	hud=h
	receipt=page
	set_piece=preload("res://scripts/campaign/last_carriage.gd").new()
	set_piece.install(h.menu_controls,page)
	gradient=GradientTexture2D.new()
	gradient.gradient=Gradient.new()
	gradient.gradient.offsets=PackedFloat32Array([0.,.29,.56,.84,1.])
	gradient.gradient.colors=PackedColorArray([Color("04081afd"),Color("070e26f1"),Color("06133268"),Color("15133708"),Color("08133264")])
	postscript()
	if ACTIONS.has(set_piece.kind):
		target=h.button(h.menu_controls,area(),"",inspect)
		target.name="InspectKeepsake"
		for style in ["normal","hover","pressed","focus","disabled"]: target.add_theme_stylebox_override(style,StyleBoxEmpty.new())
		target.accessibility_name=ACTIONS[set_piece.kind][0]
		nav.append(target)
	choice("返回主菜单",h.game.return_menu)
	if not page.get("overview",[]).is_empty() or not page.get("details",[]).is_empty() or not str(page.get("summary","")).is_empty():
		h.closeout_more=choice("交接详情",h.toggle_closeout_details)
		h.closeout_more.name="CampaignCloseoutDetails"
		if page.has("ninth"):
			h.closeout_more.accessibility_description=preload("res://scripts/campaign/ninth_stub.gd").readout(page.ninth)
	if page.get("finale") in ["south","erased","standin","off_duty"]:
		replay=choice("重看结局",project)
		replay.name="ReplayLastShift"
		replay.accessibility_description=page.get("finale_title",Film.TITLES[page.finale])
	if target and page.get("breakfast") in ["stub","bowl"] and set_piece.kind!=page.breakfast:
		exchange=choice("取出早餐",swap)
		exchange.name="ExchangeKeepsake"
	if page.has("water_bill"):
		var jump=choice("",ledger)
		jump.name="LastWaterBill"
		bill=preload("res://scripts/campaign/last_water_bill.gd").new()
		bill.install(h,page.water_bill,jump)
		bill.closed.connect(put_away)
	if h.game.authority:
		var again=choice("开始新旅程…",func(): h.request_new_campaign(h.game.campaign.start if h.game.campaign.enabled else h.game.campaign_loading.begin))
		again.name="NewCampaignFromResult"
	for i in nav.size():
		var b=nav[i]
		b.focus_neighbor_top=b.get_path_to(nav[i-1])
		b.focus_previous=b.focus_neighbor_top
		b.focus_neighbor_bottom=b.get_path_to(nav[(i+1)%nav.size()])
		b.focus_next=b.focus_neighbor_bottom
	if replay and page.get("premiere",false):
		project(true)
	else:
		if set_piece.kind in ["voicemail","office"]: h.game.sound.handset_ring(h.menu_controls.tree_exiting)
		nav[0].grab_focus.call_deferred()

func postscript():
	chapter=str(receipt.get("chapter","07 回线"))
	note=str(receipt.get("postscript",""))
	if set_piece.kind!=receipt.get("keepsake",""):
		chapter="第十三份早餐"
		note="到站后，行李里多了一只碗。碗底有两个圈。一个是我画的，另一个还没干。" if set_piece.kind=="bowl" else "车停了。有人从座椅背后递来半张餐票，撕口跟我手上的严丝合缝。"
	var cut=note.find("。")+1
	lead=note.left(cut); followup=note.substr(cut)

func swap():
	if busy(): return
	var breakfast=set_piece.kind!=receipt.breakfast
	set_piece.select_prop(receipt.breakfast if breakfast else receipt.keepsake,receipt)
	postscript()
	exchange.text="收起早餐" if breakfast else "取出早餐"
	target.position=area().position; target.size=area().size
	target.accessibility_name=ACTIONS[set_piece.kind][0]
	target.grab_focus()
	hud.game.sound.effect("bag_open",-17)
	hud.canvas.queue_redraw()

func busy() -> bool:
	return is_instance_valid(film) or hud.closeout_expanded or not hud.modal.is_empty() or reading()

func project(first=false):
	if busy(): return
	restore=nav[0] if first else replay
	for control in nav: control.hide()
	set_piece.details=true
	set_piece.view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	film=Film.new()
	film.install(hud,hud.menu_controls,receipt,end_film)

func end_film():
	film=null
	if hud.carriage!=self: return
	set_piece.view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	set_piece.details=false
	for control in nav: control.show()
	restore.grab_focus()
	hud.canvas.queue_redraw()

func ledger():
	if bill==null or is_instance_valid(film) or hud.closeout_expanded or not hud.modal.is_empty(): return
	if bill.visible: bill.leave(); return
	for control in nav: control.hide()
	set_piece.details=true
	bill.open()
	hud.canvas.queue_redraw()

func put_away():
	for control in nav: control.show()
	set_piece.details=false
	bill.jump.grab_focus()
	hud.canvas.queue_redraw()

func reading() -> bool: return is_instance_valid(bill) and bill.visible

func ledger_input(event: InputEventKey) -> bool:
	if bill==null or hud.game.phase!="result" or hud.closeout_expanded or not hud.modal.is_empty() or not hud.menu_controls.is_visible_in_tree(): return false
	var code=event.physical_keycode if event.physical_keycode else event.keycode
	if code==KEY_J and event.pressed and not event.alt_pressed and not event.is_command_or_control_pressed():
		if not event.echo: ledger()
		return true
	return reading() and bill.key(event)

func choice(words: String,callback: Callable) -> Button:
	var slot=nav.size()-int(is_instance_valid(target))
	var b=hud.button(hud.menu_controls,Rect2(111,522+slot*55,234,47),words,callback)
	nav.append(b)
	b.alignment=HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size",22)
	b.add_theme_color_override("font_color",Color("cdc8bc"))
	b.add_theme_color_override("font_focus_color",WARM)
	b.add_theme_color_override("font_hover_color",PAPER)
	for style in ["normal","hover","pressed","focus","disabled"]:
		var box=StyleBoxFlat.new()
		box.bg_color=Color.TRANSPARENT
		box.border_width_left=3
		box.border_color=Color.TRANSPARENT if style in ["normal","disabled"] else WARM
		box.content_margin_left=19.
		b.add_theme_stylebox_override(style,box)
	return b

func area() -> Rect2:
	if set_piece.kind=="window": return Rect2(724,121,617,335)
	if set_piece.examining: return Rect2(750,205,534,604)
	match set_piece.kind:
		"stub": return Rect2(903,452,284,318)
		"bowl": return Rect2(824,477,423,292)
	return Rect2(845,330,372,440)

func inspect():
	if not is_instance_valid(target) or hud.game.phase!="result" or busy(): return
	set_piece.examining=not set_piece.examining
	target.position=area().position; target.size=area().size
	target.accessibility_name=ACTIONS[set_piece.kind][int(set_piece.examining)]
	hud.game.sound.effect("click" if set_piece.kind in ["voicemail","office"] else "cloth",-14)
	target.grab_focus()

func hint():
	var lit=target.has_focus() or target.is_hovered()
	var center=916 if set_piece.kind=="office" and set_piece.examining else 1039
	var y=437 if set_piece.kind=="window" else (785 if set_piece.examining else 744)
	var label=ACTIONS[set_piece.kind][int(set_piece.examining)]
	var x=center-(hud.font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,21).x+47.)*.5
	var key_at=Vector2(x+15,y-7)
	hud.canvas.draw_circle(key_at,18.,WARM if lit else Color("0b1025"),true,-1.,true)
	hud.canvas.draw_arc(key_at,18.,0.,TAU,40,WARM,2.,true)
	var tint=Color("19152d") if lit else WARM
	if Pad.active: hud.text(Vector2(x+9,y),"A",20,tint)
	else: hud.canvas.draw_texture_rect(preload("res://scripts/action_ui.gd").glyph(&"mouse_left"),Rect2(key_at-Vector2(13,13),Vector2(26,26)),false,tint)
	hud.canvas.draw_string_outline(hud.font,Vector2(x+44,y+1),label,HORIZONTAL_ALIGNMENT_LEFT,-1,21,5,Color("080914df"))
	hud.text(Vector2(x+44,y+1),label,21,PAPER)

func draw(page: Dictionary):
	var screen=preload("res://scripts/field_frame.gd").screen(hud.canvas)
	if is_instance_valid(film):
		hud.rect(screen,Color("030611"))
		return
	hud.canvas.draw_texture_rect(set_piece.view.get_texture(),screen,false)
	hud.canvas.draw_texture_rect(gradient,screen,false)
	if reading():
		hud.rect(screen,Color("070c219a"))
		return
	var details=hud.closeout_expanded
	set_piece.details=details
	if exchange: exchange.disabled=details
	if replay: replay.disabled=details
	if details: hud.rect(screen,Color("070c21dd"))
	var has_prop=is_instance_valid(target)
	var late=page.get("awarded",page.get("premiere",false))
	var heading=page.get("finale_title",Film.TITLES.get(page.get("finale"),chapter)) if late else chapter
	var line="末 班 车    /    交 接 完 成"
	if set_piece.examining and not details: line="后 记    /    "+chapter
	if hud.game.unfiled_closeout(): line="结局尚未保存  ·  离开时重试"
	hud.rect(Rect2(111,152,29,3),WARM)
	hud.text(Vector2(158,161),line,19,WARM)
	hud.text(Vector2(103,266),heading,64 if heading.length()>=8 else 76,PAPER,true)
	var reason=hud.game.state.get("result_reason","")
	if details:
		hud.paragraph(Vector2(111,306),reason,512,23,PAPER)
		hud.text(Vector2(780,183),"交接详情",30,WARM)
		hud._draw_campaign_closeout(page)
		if page.has("ninth"): preload("res://scripts/campaign/ninth_stub.gd").draw(hud.canvas,page.ninth)
		hud.text(Vector2(781,797),Pad.label("Esc")+"    回到车厢",18,hud.muted)
		return
	if not has_prop:
		if not late or not note.is_empty(): hud.paragraph(Vector2(111,310),reason if note.is_empty() else note,514,23,PAPER)
		return
	# Reveal only the part the player has actually turned over.
	var shown=smoothstep(.54,.96,set_piece.lean)
	if set_piece.echo:
		var end=2.86 if set_piece.kind=="window" else 1.04
		shown*=smoothstep(end,end+.42,set_piece.echo.time)
	if not late or set_piece.examining: hud.paragraph(Vector2(111,310),lead,521,24,PAPER)
	if shown>0.:
		hud.paragraph(Vector2(111,364),followup,516,24,Color(WARM,shown))
	hint()
