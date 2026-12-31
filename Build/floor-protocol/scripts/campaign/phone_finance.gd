extends RefCounted
const Bank=preload("res://scripts/campaign/neighborhood_bank.gd")
const Cash=Bank.Cash
const PAPER=Color("ffe8b0")

static func red(apps,parent: Control,caption: String,callback: Callable) -> Button:
	var button=apps.action(parent,caption,callback)
	for state in ["normal","hover","pressed"]:
		var paint=StyleBoxFlat.new()
		paint.bg_color=Color({"normal":"a1382e","hover":"bb4835","pressed":"862f29"}[state])
		paint.set_corner_radius_all(10)
		button.add_theme_stylebox_override(state,paint)
		button.add_theme_color_override("font_color" if state=="normal" else "font_"+state+"_color",PAPER)
	return button

static func composer(apps,right: Control,row: Control):
	var c=apps.c
	var group=apps.contact=="team"
	var target=0 if group else int(apps.contact.trim_prefix("peer:"))
	var tray=VBoxContainer.new()
	tray.name="GiftSheet"; tray.hide(); right.add_child(tray)
	var toggle=red(apps,row,"",func():
		if not tray.visible: tray.set_meta("pair",c.social.local_pair(target))
		tray.visible=not tray.visible)
	toggle.name="GivePacket"; toggle.size_flags_horizontal=Control.SIZE_SHRINK_END
	toggle.custom_minimum_size=Vector2(44,46)
	toggle.icon=apps.Glass.glyph("packet")
	toggle.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
	toggle.expand_icon=true; toggle.add_theme_constant_override("icon_max_width",27)
	toggle.tooltip_text="发红包"; toggle.accessibility_name="发红包"
	toggle.autowrap_mode=TextServer.AUTOWRAP_OFF
	toggle.disabled=not apps.phone.online() or (not group and not c.game.players.has(target))
	var caption=apps.text(tray,"",16,PAPER)
	caption.name="GiftLegend"
	var actions=apps.row(tray)
	actions.add_theme_constant_override("separation",8)
	var entry=LineEdit.new()
	entry.placeholder_text="总金额（元）"; entry.max_length=10
	entry.virtual_keyboard_type=LineEdit.KEYBOARD_TYPE_NUMBER_DECIMAL
	entry.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	entry.add_theme_font_size_override("font_size",21)
	entry.custom_minimum_size.y=50
	entry.name="GiftTotal"; actions.add_child(entry)
	var button=red(apps,actions,"塞钱进红包",func():
		var count=c.game.players.size()-1 if group else 1
		var total=Bank.amount(entry.text)
		var pair=c.social.local_pair(target)
		if pair.is_empty() or pair!=tray.get_meta("pair",""):
			tray.get_meta("refresh").call(); return
		if count<=0 or not apps.phone.online() or (not group and not c.game.players.has(target)): return
		if total<count or total>100000000 or total>c.social.cents(): return
		var nonce=Crypto.new().generate_random_bytes(12).hex_encode()
		c.social.request("packet","%d|%d|%s"%[target,total,nonce])
		entry.clear(); tray.hide())
	button.name="SendPacket"
	button.disabled=true
	button.size_flags_horizontal=Control.SIZE_SHRINK_END
	button.custom_minimum_size.x=145
	var detail=apps.text(tray,"",15,apps.MUTED)
	detail.name="GiftSummary"
	var refresh=func():
		if not tray.is_visible_in_tree(): return
		var count=c.game.players.size()-1 if group else 1
		caption.text="等队友加入，就能一起抢红包。" if count<=0 else "拼手气红包  ·  %d 位队友"%count if group else "私聊红包  ·  仅对方可拆"
		var value=Bank.amount(entry.text)
		var enough=value<=c.social.cents()
		button.disabled=count<=0 or value<count or not enough or value>100000000 or not apps.phone.online() or (not group and not c.game.players.has(target))
		detail.text="零钱 "+c.social.formatted()+"   ·   5 分钟后退回未领金额"
		if not entry.text.is_empty() and count>0:
			if value<=0: detail.text="请输入金额，最多两位小数。"
			elif value<count: detail.text="每人至少 ¥0.01，共需 "+Cash.money(count)
			elif not enough: detail.text="零钱不足，还差 "+Cash.money(value-c.social.cents())
			else: detail.text="共发 "+Cash.money(value)+"   ·   发出后剩余 "+Cash.money(c.social.cents()-value)
		var pair=c.social.local_pair(target)
		if pair.is_empty() or pair!=tray.get_meta("pair",""):
			button.disabled=true
			detail.text="队友已变更，请收起红包重新核对。"
		detail.add_theme_color_override("font_color",apps.Glass.DANGER if button.disabled and not entry.text.is_empty() else apps.MUTED)
	entry.text_changed.connect(func(_words): refresh.call())
	tray.visibility_changed.connect(refresh)
	tray.set_meta("refresh",refresh)
	return tray

static func packets(apps,parent: Control,inbox: bool):
	var c=apps.c
	for item in c.social.own.get("packets",[]):
		if inbox and not item.pending: continue
		if not inbox and item.contact!=apps.contact: continue
		var caption="群红包" if item.group else "私聊红包"
		var status=""
		if item.mine:
			status="已发 "+Cash.money(item.amount)+"    %d / %d 已领"%[item.count-item.remaining,item.count]
		else:
			status=item.label+("   ·   拆开" if item.pending else "   ·   已领取")
		var b=apps.action(parent,"",open_packet.bind(apps,item))
		b.name="OpenGift"+str(item.id)
		b.custom_minimum_size=Vector2(0 if inbox else 298,94)
		if not inbox: b.size_flags_horizontal=Control.SIZE_SHRINK_END if item.mine else Control.SIZE_SHRINK_BEGIN
		b.accessibility_name=caption+"，"+status
		var fill=Color("b24330") if item.pending else Color("723b32")
		for state in ["normal","hover","pressed"]:
			var tone=fill.lightened(.12) if state=="hover" else fill.darkened(.2) if state=="pressed" else fill
			b.add_theme_stylebox_override(state,apps.Glass.plate(tone,15))
		var row=apps.row(b)
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row.offset_left=15; row.offset_right=-15
		var icon=TextureRect.new()
		icon.texture=apps.Glass.glyph("packet"); icon.modulate=PAPER
		icon.custom_minimum_size.x=41
		icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row.add_child(icon)
		var words=VBoxContainer.new()
		words.size_flags_horizontal=Control.SIZE_EXPAND_FILL; words.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		row.add_child(words)
		apps.text(words,caption,20,PAPER)
		var summary=apps.text(words,status,16,Color("ffdfcb"))
		summary.autowrap_mode=TextServer.AUTOWRAP_OFF
		summary.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		for child in b.find_children("*","Control",true,false): child.mouse_filter=Control.MOUSE_FILTER_IGNORE

static func open_packet(apps,item: Dictionary):
	var j=apps.phone.juxin
	var pane=j.sheet("GiftDetail",306)
	var symbol=TextureRect.new()
	symbol.texture=apps.Glass.glyph("packet"); symbol.modulate=PAPER
	symbol.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	symbol.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED; symbol.custom_minimum_size.y=52
	pane.add_child(symbol)
	var title=apps.text(pane,("发给" if item.mine else "来自")+str(item.label),20)
	title.autowrap_mode=TextServer.AUTOWRAP_OFF; title.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var caption=Cash.money(item.amount) if item.mine else "拼手气红包" if item.group else "私聊红包"
	apps.text(pane,caption,25,PAPER).horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	apps.text(pane,"已领取 %d / %d"%[int(item.count)-int(item.remaining),int(item.count)],16,apps.MUTED).horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	if item.pending:
		var open=red(apps,pane,"拆红包",func():
			j.close_tools()
			if apps.phone.online(): apps.c.social.request("unpack",str(item.id)))
		open.name="UnpackGift"; open.custom_minimum_size.y=48
		open.disabled=not apps.phone.online()
		if open.disabled: open.text="联网后可领取"
	else:
		apps.text(pane,"未领取的金额将原路退回" if item.mine and int(item.remaining)>0 else "已领取",16,PAPER).horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	apps.action(pane,"关闭",j.close_tools).theme_type_variation=&"PhoneQuiet"

static func loans(app):
	var phone=app.phone
	var apps=phone.apps
	var c=phone.c
	var a=c.social.own
	var body=c.panel_body
	var heading=apps.card(body,"借款与抵押","可用零钱  "+c.social.formatted())
	var debt=0
	for amount in a.get("loans",{}).values(): debt+=int(amount)
	apps.text(heading,"待还  "+Cash.money(debt),23,PAPER)
	apps.text(heading,"信用借款免进门费。抵押车或房后，你每次回家扣 ¥50，多笔不叠加。不足部分记入欠款，还清全部抵押后停收。",16)
	apps.text(heading,"车辆仍可全队骑行。每项资产只能抵押一次。",15,apps.MUTED)
	for key in a.get("collateral",["credit","home"]):
		var due=int(a.get("loans",{}).get(key,0))
		var busy=key in a.get("pledged",[]) and due==0
		var line=apps.row(body)
		var info=apps.text(line,Bank.title(key),17)
		info.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		var caption="队友已抵押" if busy else "还清 "+Cash.money(due) if due>0 else ("借入 " if key=="credit" else "抵押借 ")+Cash.money(Bank.principal(key))
		var button=apps.action(line,caption,c.social.request.bind("repay" if due>0 else "borrow",key))
		button.name="Loan_"+key
		button.disabled=busy or not phone.online() or due>c.social.cents()
		button.custom_minimum_size.x=194
		if due>0: button.theme_type_variation="PhonePrimary"
	if not phone.online(): apps.text(body,"连接网络后可借款、还款。",16,PAPER)
	var tips=apps.card(body,"不想借钱？")
	apps.text(tips,"骑车去北门或西门巡线，平稳停靠多拿 ¥80。也可以打开「任务」，看看哪些事标了社区悬赏。",16)
	apps.action(tips,"查看模拟股市",phone.open.bind("stocks"))
