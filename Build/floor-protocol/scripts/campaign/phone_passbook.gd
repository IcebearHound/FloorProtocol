extends RefCounted
## An index into the current private account, not a second wallet history.
## Rows are displayed in server order. A detail survives a newer transaction
## arriving above it. Nothing here sends an approval or mutates a balance.
const Money=preload("res://scripts/campaign/phone_accounts.gd")
const Type=preload("res://scripts/registry_skin.gd")
const ACCENTS=[Color("eeddb7"),Color("91ddc4"),Color("f4b69b")]
const MODES=["全部","收入","支出"]
const INK=Color("233f3d")
const PARCHMENT=Color("eee3c7")
var focus=""
var mode=0
var offset=0

static func receipt_key(row: Dictionary) -> String:
	if not row.has("id"): return ""
	return "wallet:"+str(row.id).trim_suffix(".0")

static func signed_amount(change: int) -> String:
	return ("+" if change>0 else "−" if change<0 else "")+Money.money(absi(change))

static func preview(row: Dictionary) -> String:
	# Keep both money fields on their own baseline, even on a two-line
	# product title. Never split a decimal amount to fit the item above.
	return str(row.title).replace("\n"," ")+"\n"+signed_amount(int(row.delta))+"    余额 "+Money.money(int(row.balance))

static func matches(row: Dictionary,body: String) -> bool:
	if preview(row)==body: return true
	var legacy=str(row.title)+" · "+Money.money(int(row.delta))+" · 余额 "+Money.money(int(row.balance))
	return legacy==body

static func find(ledger: Array,key: String) -> Dictionary:
	if key.begins_with("wallet:"):
		key=key.trim_suffix(".0")
		for row in ledger:
			if receipt_key(row)==key: return row
	return {}

func reset(key: String=""):
	focus=key if key.begins_with("wallet:") else ""
	mode=0; offset=0

func change(app,selected: int):
	mode=selected; offset=0
	app.c_scroll().scroll_vertical=0
	app.phone.open("juxin",false)

func read(app,key: String):
	var scroller=app.c_scroll()
	offset=scroller.scroll_vertical
	focus=key
	scroller.scroll_vertical=0
	app.phone.open("juxin",false)

func back(app):
	focus=""
	app.phone.open("juxin",false)
	app.c_scroll().set_deferred("scroll_vertical",offset)

func build(app) -> Label:
	var phone=app.phone
	var c=phone.c
	var a=phone.apps
	var ledger=c.social.own.get("ledger",[])
	if not focus.is_empty():
		var item=find(ledger,focus)
		if not item.is_empty():
			receipt(app,item)
			return null
		focus=""
	var cover=Panel.new()
	cover.add_theme_stylebox_override("panel",a.Glass.plate(Color("0b3c33"),20))
	cover.clip_children=CanvasItem.CLIP_CHILDREN_AND_DRAW
	cover.name="Passbook"; cover.custom_minimum_size.y=114
	c.panel_body.add_child(cover)
	var art=TextureRect.new()
	art.texture=load("res://assets/ui/registry/juxin_balcony.png")
	art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.mouse_filter=Control.MOUSE_FILTER_IGNORE
	cover.add_child(art); art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var heading=a.text(cover,"我的零钱",18,Color("eed9a6"))
	heading.position=Vector2(22,12); heading.size=Vector2(170,31)
	var balance=a.text(cover,c.social.formatted(),41 if c.social.formatted().length()<10 else 31,Color("fff8e0"))
	balance.position=Vector2(20,38); balance.size=Vector2(360,62)
	balance.autowrap_mode=TextServer.AUTOWRAP_OFF
	var actions=a.row(c.panel_body)
	actions.add_theme_constant_override("separation",8)
	for kind in ["pay","receive"]:
		var button=a.action(actions,"支付" if kind=="pay" else "收款",app.show_code.bind(kind),"share_"+kind)
		button.name="Passbook_"+kind
		button.theme_type_variation=&"PhoneMint"
		button.disabled=not phone.online()
	a.action(actions,"借款抵押",app.borrow_page,"wallet").name="Borrow"
	a.action(actions,"模拟股市",app.visit_app.bind("stocks"),"stocks")
	for button in actions.get_children():
		button.custom_minimum_size.y=70
		button.expand_icon=true
		button.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
		button.vertical_icon_alignment=VERTICAL_ALIGNMENT_TOP
		button.add_theme_constant_override("icon_max_width",27)
		button.add_theme_font_size_override("font_size",16)
		button.add_theme_constant_override("v_separation",3)
	if not phone.online():
		a.text(c.panel_body,"联网后才能收付款。账单可以离线看。",15,a.MUTED)
	for item in c.social.pending:
		var body=a.card(c.panel_body,item.name+" 请求收款",Money.money(int(item.cents)))
		var row=a.row(body)
		a.action(row,"确认支付",func(): c.social.request("approve",str(item.id)))
		a.action(row,"拒绝",func(): c.social.request("decline",str(item.id)))
	if ledger.is_empty():
		var empty=a.text(c.panel_body,"暂无交易记录",16,a.MUTED)
		empty.custom_minimum_size.y=90
		empty.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		empty.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		return balance
	var strip=a.row(c.panel_body); strip.add_theme_constant_override("separation",3)
	for i in 3:
		var choice=a.action(strip,MODES[i],change.bind(app,i))
		choice.name="PassbookFilter"+str(i); choice.custom_minimum_size.y=42
		choice.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
		choice.add_theme_color_override("font_color",ACCENTS[i] if mode==i else a.MUTED)
		if mode==i:
			var mark=StyleBoxFlat.new()
			mark.border_width_bottom=2; mark.border_color=ACCENTS[mode]; mark.bg_color=Color(ACCENTS[mode],.055)
			choice.add_theme_stylebox_override("normal",mark)
			choice.accessibility_name=MODES[i]+"，已选中"
	var list=VBoxContainer.new(); list.name="PassbookRows"; list.add_theme_constant_override("separation",2)
	c.panel_body.add_child(list)
	var count=0
	for item in ledger:
		var incoming=int(item.delta)>0
		if (mode==1 and not incoming) or (mode==2 and incoming): continue
		line(app,list,item)
		count+=1
	if count==0: a.text(list,"暂时没有"+MODES[mode]+"记录",17,a.MUTED)
	return balance

static func day_text(item: Dictionary) -> String:
	return "第 %d 天"%int(item.day) if item.has("day") and str(item.day).is_valid_float() else "往期"

func line(app,list,item: Dictionary):
	var a=app.phone.apps
	var key=receipt_key(item)
	var title=str(item.title)
	var amount=signed_amount(int(item.delta))
	var balance=Money.money(int(item.balance))
	var button=Button.new()
	button.name="Receipt_"+key.trim_prefix("wallet:")
	button.custom_minimum_size.y=69
	button.tooltip_text=title+"\n"+amount+"  ·  余额 "+balance
	button.accessibility_name=day_text(item)+"，"+button.tooltip_text
	list.add_child(button)
	button.add_theme_stylebox_override("normal",a.Glass.style("panel",4))
	if not key.is_empty():
		button.pressed.connect(read.bind(app,key))
		button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	else:
		button.disabled=true
	var lines=VBoxContainer.new()
	lines.mouse_filter=Control.MOUSE_FILTER_IGNORE; lines.add_theme_constant_override("separation",3)
	button.add_child(lines); lines.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lines.offset_left=13; lines.offset_right=-13; lines.offset_top=7
	var top=a.row(lines)
	top.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var nameplate=a.text(top,title,18)
	nameplate.autowrap_mode=TextServer.AUTOWRAP_OFF
	nameplate.clip_text=true; nameplate.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	nameplate.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	var total=a.text(top,amount,20,ACCENTS[1] if int(item.delta)>0 else a.INK)
	total.autowrap_mode=TextServer.AUTOWRAP_OFF; total.size_flags_horizontal=Control.SIZE_SHRINK_END
	var meta=a.row(lines); meta.mouse_filter=Control.MOUSE_FILTER_IGNORE
	a.text(meta,day_text(item),15,a.MUTED)
	var value=a.text(meta,"余额 "+balance,15,a.MUTED)
	value.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	value.autowrap_mode=TextServer.AUTOWRAP_OFF

func receipt(app,item: Dictionary):
	var a=app.phone.apps
	var c=app.phone.c
	c.services.notifications.read_receipt(item)
	var tags=PanelContainer.new(); tags.name="PocketReceipt"
	c.panel_body.add_child(tags)
	var paper=StyleBoxFlat.new(); paper.set_content_margin_all(27)
	paper.bg_color=PARCHMENT; paper.border_width_top=7; paper.border_color=Color("25705e")
	paper.set_corner_radius_all(5)
	tags.add_theme_stylebox_override("panel",paper)
	var body=VBoxContainer.new(); body.add_theme_constant_override("separation",16); tags.add_child(body)
	var heading=a.row(body)
	var id=focus.trim_prefix("wallet:").trim_suffix(".0").pad_zeros(5)
	a.text(heading,"巨信收支凭条",21,INK).add_theme_font_override("font",Type.DISPLAY)
	var serial=a.text(heading,"NO.  "+id,17,INK)
	serial.add_theme_font_override("font",Type.INDEX)
	serial.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	serial.size_flags_horizontal=Control.SIZE_SHRINK_END; serial.autowrap_mode=TextServer.AUTOWRAP_OFF
	var amount=int(item.delta); var after=int(item.balance)
	var price=a.text(body,signed_amount(amount),36,INK if amount>0 else Color("913c2b"))
	price.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var title=a.text(body,str(item.title),21,INK)
	title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var divider=ColorRect.new(); divider.custom_minimum_size.y=1; divider.color=Color(INK,.4); body.add_child(divider)
	for pair in [["入账" if amount>0 else "支出",day_text(item)],["交易前",Money.money(after-amount)],["交易后",Money.money(after)]]:
		var fields=a.row(body)
		a.text(fields,pair[0],18,INK)
		var amount_label=a.text(fields,pair[1],19,INK)
		amount_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		amount_label.autowrap_mode=TextServer.AUTOWRAP_OFF
	a.action(c.panel_body,"返回明细",back.bind(app),"back").name="BackToPassbook"
