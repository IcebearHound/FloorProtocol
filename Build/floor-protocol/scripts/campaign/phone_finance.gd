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
	var toggle=red(apps,row,"",func(): tray.visible=not tray.visible)
	toggle.name="GivePacket"; toggle.size_flags_horizontal=Control.SIZE_SHRINK_END
	toggle.custom_minimum_size=Vector2(44,46)
	toggle.icon=apps.Glass.glyph("packet")
	toggle.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
	toggle.expand_icon=true; toggle.add_theme_constant_override("icon_max_width",27)
	toggle.tooltip_text="发红包"; toggle.accessibility_name="发红包"
	toggle.autowrap_mode=TextServer.AUTOWRAP_OFF
	toggle.disabled=not apps.phone.online() or (not group and not c.game.players.has(target))
	var count=c.game.players.size()-1 if group else 1
	var caption="群红包  ·  %d 位队友拼手气"%count if group else "私聊红包  ·  仅对方可拆"
	apps.text(tray,caption+"  ·  5 分钟未领退回" if count>0 else "等队友加入，就能一起抢红包。",15,PAPER)
	var actions=apps.row(tray)
	var entry=LineEdit.new()
	entry.placeholder_text="总金额（元）"; entry.max_length=10
	entry.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	entry.name="GiftTotal"; actions.add_child(entry)
	var button=red(apps,actions,"塞钱进红包",func():
		var total=Bank.amount(entry.text)
		if count<=0: c.message("等队友加入再发群红包。"); return
		if total<count or total>c.social.cents(): c.message("请核对零钱与金额，每人至少 0.01 元。"); return
		var nonce=Crypto.new().generate_random_bytes(12).hex_encode()
		c.social.request("packet","%d|%d|%s"%[target,total,nonce])
		entry.clear(); tray.hide())
	button.name="SendPacket"
	button.disabled=count<=0
	button.size_flags_horizontal=Control.SIZE_SHRINK_END
	button.custom_minimum_size.x=132
	return tray

static func packets(apps,parent: Control,inbox: bool):
	var c=apps.c
	for item in c.social.own.get("packets",[]):
		if inbox and not item.pending: continue
		if not inbox and item.contact!=apps.contact: continue
		var caption=("群红包" if item.group else "私聊红包")+"  ·  "
		if item.mine:
			caption+="已发 "+Cash.money(item.amount)+"    %d / %d 已领"%[item.count-item.remaining,item.count]
		else:
			caption+=item.label+("    拆开" if item.pending else "    已领取")
		if item.pending:
			var button=red(apps,parent,caption,c.social.request.bind("unpack",str(item.id)))
			button.name="OpenGift"+str(item.id)
			button.disabled=not apps.phone.online()
		else: apps.text(parent,caption,16,PAPER)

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
	apps.text(tips,"骑车跑北门或西门巡线，平稳停靠多拿 ¥80。核实冒名线索、记录街景异常、拍下锁罩也能拿到社区悬赏。",16)
	apps.action(tips,"查看模拟股市",phone.open.bind("stocks"))
