extends RefCounted
## The scenery and the native controls share the lifetime of HUD.menu_controls.
## No timer, save mutation, second finish packet or forced cutscene.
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

func install(h,page: Dictionary):
	hud=h
	set_piece=preload("res://scripts/campaign/last_carriage.gd").new()
	set_piece.install(h.menu_controls,page)
	if set_piece.kind in ["voicemail","office"]: h.game.sound.handset_ring()
	gradient=GradientTexture2D.new()
	gradient.gradient=Gradient.new()
	gradient.gradient.offsets=PackedFloat32Array([0.,.29,.56,.84,1.])
	gradient.gradient.colors=PackedColorArray([Color("060a0af5"),Color("060907da"),Color("0910124a"),Color("0a0f130c"),Color("080a0b6f")])
	chapter=str(page.get("chapter","07 回线"))
	note=str(page.get("postscript",""))
	var cut=note.find("。")+1
	lead=note.left(cut); followup=note.substr(cut)
	if followup.length()>21:
		var pause=-1
		var middle=followup.length()*.5
		for i in followup.length():
			if followup[i] in ["，","。","："] and absf(i-middle)<absf(pause-middle): pause=i
		if pause>=0: followup=followup.insert(pause+1,"\n")
	if ACTIONS.has(set_piece.kind):
		target=h.button(h.menu_controls,area(),"",inspect)
		target.name="InspectKeepsake"
		for style in ["normal","hover","pressed","focus","disabled"]: target.add_theme_stylebox_override(style,StyleBoxEmpty.new())
		target.accessibility_name=ACTIONS[set_piece.kind][0]
		nav.append(target)
	var back=choice("返回主菜单",0,h.game.return_menu)
	nav.append(back)
	if not page.get("overview",[]).is_empty() or not page.get("details",[]).is_empty() or not str(page.get("summary","")).is_empty():
		h.closeout_more=choice("交接详情",1,h.toggle_closeout_details)
		h.closeout_more.name="CampaignCloseoutDetails"
		if page.has("ninth"):
			h.closeout_more.accessibility_description=preload("res://scripts/campaign/ninth_stub.gd").readout(page.ninth)
		nav.append(h.closeout_more)
	if h.game.authority:
		var again=choice("开始新旅程…",2,func(): h.request_new_campaign(h.game.campaign.start if h.game.campaign.enabled else h.game.campaign_loading.begin))
		again.name="NewCampaignFromResult"
		nav.append(again)
	if page.has("water_bill"):
		var jump=choice("",nav.size()-int(is_instance_valid(target)),ledger)
		jump.name="LastWaterBill"
		nav.append(jump)
		bill=preload("res://scripts/campaign/last_water_bill.gd").new()
		bill.install(h,page.water_bill,jump)
		bill.closed.connect(put_away)
	for i in nav.size():
		var b=nav[i]
		b.focus_neighbor_top=b.get_path_to(nav[i-1])
		b.focus_previous=b.focus_neighbor_top
		b.focus_neighbor_bottom=b.get_path_to(nav[(i+1)%nav.size()])
		b.focus_next=b.focus_neighbor_bottom
	nav[0].grab_focus.call_deferred()

func ledger():
	if bill==null or hud.closeout_expanded or not hud.modal.is_empty(): return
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

func choice(words: String,slot: int,callback: Callable) -> Button:
	var b=hud.button(hud.menu_controls,Rect2(111,621+slot*55,234,47),words,callback)
	b.alignment=HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size",22)
	b.add_theme_color_override("font_color",Color("cdc8bc"))
	b.add_theme_color_override("font_focus_color",WARM)
	b.add_theme_color_override("font_hover_color",PAPER)
	for style in ["normal","hover","pressed","focus"]:
		var box=StyleBoxFlat.new()
		box.bg_color=Color.TRANSPARENT if style=="normal" else Color("fedea616")
		box.border_width_left=3
		box.border_color=Color("ecdbac42") if style=="normal" else WARM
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
	if not is_instance_valid(target) or hud.game.phase!="result" or not hud.modal.is_empty() or hud.closeout_expanded or reading(): return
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
	hud.rect(Rect2(x-17,y-32,2.*(center-x)+34,52),Color("090f12da"))
	hud.rect(Rect2(x,y-22,30,30),WARM if lit else Color.TRANSPARENT,WARM)
	hud.text(Vector2(x+9,y),"E",20,Color("191512") if lit else WARM)
	hud.text(Vector2(x+44,y+1),label,21,PAPER)

func draw(page: Dictionary):
	var screen=preload("res://scripts/field_frame.gd").screen(hud.canvas)
	hud.canvas.draw_texture_rect(set_piece.view.get_texture(),screen,false)
	hud.canvas.draw_texture_rect(gradient,screen,false)
	if reading():
		hud.rect(screen,Color("070b0c9a"))
		return
	var details=hud.closeout_expanded
	set_piece.details=details
	if details: hud.rect(screen,Color("070b0cdd"))
	var has_prop=is_instance_valid(target)
	hud.rect(Rect2(111,231,29,3),WARM)
	hud.text(Vector2(158,240),"末 班 车    /    交 接 完 成",19,WARM)
	hud.text(Vector2(103,340),chapter,74,PAPER,true)
	var reason=hud.game.state.get("result_reason","")
	if details:
		hud.paragraph(Vector2(111,383),reason,512,23,PAPER)
		hud.text(Vector2(780,183),"交接详情",30,WARM)
		hud._draw_campaign_closeout(page)
		if page.has("ninth"): preload("res://scripts/campaign/ninth_stub.gd").draw(hud.canvas,page.ninth)
		hud.text(Vector2(781,753),"Esc    回到车厢",18,hud.muted)
		return
	if not has_prop:
		hud.paragraph(Vector2(111,383),reason if note.is_empty() else note,514,23,PAPER)
		return
	# Reveal only the part the player has actually turned over.
	var shown=smoothstep(.54,.96,set_piece.lean)
	if set_piece.echo:
		var end=2.86 if set_piece.kind=="window" else 1.04
		shown*=smoothstep(end,end+.42,set_piece.echo.time)
	hud.paragraph(Vector2(111,383),lead,521,24,PAPER)
	if shown>0.:
		hud.paragraph(Vector2(111,437),followup,516,24,Color(WARM,shown))
	hint()
