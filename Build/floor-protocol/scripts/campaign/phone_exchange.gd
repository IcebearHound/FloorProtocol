extends RefCounted
## Keep the trade ticket and focus alive between ticks; only the tape repaints.
const Bank=preload("res://scripts/campaign/neighborhood_bank.gd")
const Cash=Bank.Cash
const Market=Bank.Market
const UP=Color("ff9481")
const DOWN=Color("68dcbb")
const GOLD=Color("f6d596")
var code="612"
var section="快捷"
var kind="限价买"
var chart: Tape
var holding: Label
var balance: Label
var position: Label
var buy: Button
var sell: Button
var quantity: LineEdit
var limit: LineEdit
var pending: VBoxContainer
var memo=""
var network=false

class Tape extends Control:
	var series=[]
	var display=""
	var stamp=-1
	var history=60
	var stock=""
	func update_tape(data: Dictionary,key: String):
		var n=Market.tick(data)
		if n==stamp and key==stock: return
		stamp=n; stock=key
		series.clear()
		for j in range(n-history+1,n+1): series.append(Market.price(int(data.seed),key,j))
		display=Market.TAPE[key][0]+"   HY."+key
		accessibility_name=display+" 现价 "+Cash.money(series.back())
		queue_redraw()

	func _draw():
		if series.is_empty(): return
		var font=get_theme_default_font()
		var w=size.x
		var diff=series.back()-series.front()
		var ink=UP if diff>=0 else DOWN
		var lo=series.min()
		var hi=series.max()
		var change="%+.2f%%"%(100.*diff/series.front())
		draw_string(font,Vector2(0,18),display,HORIZONTAL_ALIGNMENT_LEFT,w-112,18,Color("ebe6db"))
		draw_string(font,Vector2(0,18),"模拟盘  ·  5 秒",HORIZONTAL_ALIGNMENT_RIGHT,w,15,Color("abb8c2"))
		draw_string(font,Vector2(0,57),Cash.money(series.back()),HORIZONTAL_ALIGNMENT_LEFT,w*.65,33,ink)
		draw_string(font,Vector2(0,55),change,HORIZONTAL_ALIGNMENT_RIGHT,w,23,ink)
		var h=size.y-102
		for j in 4:
			var y=75+j*h/3.
			draw_line(Vector2(0,y),Vector2(w-57,y),Color("ffffff1d"))
			draw_string(font,Vector2(w-55,y+5),"%.2f"%((hi-(hi-lo)*j/3.)/100.),HORIZONTAL_ALIGNMENT_RIGHT,55,14,Color("abb8c2"))
		var points=PackedVector2Array()
		var means=PackedVector2Array()
		var rolling=0
		for i in series.size():
			var x=(w-61)*i/(series.size()-1.)
			var scale=h/maxi(1,hi-lo)
			points.append(Vector2(x,75+(hi-series[i])*scale))
			rolling+=series[i]
			if i>=8: rolling-=series[i-8]
			means.append(Vector2(x,75+(hi-float(rolling)/mini(8,i+1))*scale))
		var shade=points.duplicate()
		shade.append(Vector2(points[-1].x,75+h)); shade.append(Vector2(0,75+h))
		draw_colored_polygon(shade,Color(ink,.09))
		draw_polyline(means,GOLD,1.4,true)
		draw_polyline(points,ink,2.5,true)
		draw_circle(points[-1],6,Color(ink,.22))
		draw_circle(points[-1],3.1,ink)
		draw_string(font,Vector2(0,size.y-2),"近 5 分钟",HORIZONTAL_ALIGNMENT_LEFT,115,14,Color("abb8c2"))
		draw_string(font,Vector2(0,size.y-2),"━  8 期均线",HORIZONTAL_ALIGNMENT_CENTER,w,14,GOLD)
		draw_string(font,Vector2(0,size.y-2),"现在",HORIZONTAL_ALIGNMENT_RIGHT,w,14,Color("abb8c2"))

func field(parent: Control,hint: String,value: String) -> LineEdit:
	var node=LineEdit.new()
	node.placeholder_text=hint; node.text=value; node.max_length=8
	node.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	node.custom_minimum_size.y=44
	parent.add_child(node)
	return node

func show(apps):
	network=apps.phone.online()
	if not network: apps.offline(); return
	var c=apps.c
	var body=c.panel_body
	var stocks=apps.row(body)
	stocks.add_theme_constant_override("separation",5)
	for symbol in Market.TAPE:
		var button=apps.action(stocks,Market.TAPE[symbol][0].left(3 if symbol=="612" else 2),func(): code=symbol; apps.phone.open("stocks",false))
		button.name="Ticker"+symbol
		if symbol==code: button.add_theme_stylebox_override("normal",apps.Glass.style("selected",8))
	var deck=apps.card(body)
	deck.add_theme_constant_override("separation",7)
	chart=Tape.new()
	chart.mouse_filter=Control.MOUSE_FILTER_IGNORE
	chart.custom_minimum_size.y=198 if section=="快捷" else 160
	deck.add_child(chart)
	holding=apps.text(deck,"",16)
	balance=apps.text(deck,"",16,GOLD)
	apps.tabs(body,["快捷","进阶","持仓委托"],section,func(value): section=value; apps.phone.open("stocks",false))
	if section=="快捷":
		var row=apps.row(body)
		buy=apps.action(row,"一键买入",submit.bind(c,"一键买"))
		buy.name="StockQuickBuy"; buy.theme_type_variation="PhonePrimary"
		sell=apps.action(row,"全部卖出",submit.bind(c,"清仓"))
		sell.name="StockExit"
		apps.text(body,"按现价买整股，每笔最多花 ¥500。",15,apps.MUTED)
	elif section=="进阶":
		var types=GridContainer.new(); types.columns=3
		body.add_child(types)
		for style in Market.KINDS:
			var choice=apps.action(types,style,func(): kind=style; apps.phone.open("stocks",false))
			if kind==style: choice.add_theme_stylebox_override("normal",apps.Glass.style("selected",8))
		var inputs=apps.row(body)
		quantity=field(inputs,"股数","10"); quantity.name="StockQuantity"
		if not kind.begins_with("市价"):
			limit=field(inputs,"触发价（元）","")
			limit.name="StockLimit"
		var send=apps.action(body,"提交"+kind,submit.bind(c,kind))
		send.name="StockSubmit"; send.theme_type_variation="PhonePrimary"
		var help="立即按最新市价成交。" if kind.begins_with("市价") else ("跌至或低于" if kind in ["限价买","止损卖"] else "涨至或高于")+"触发价时按市价成交。挂单不冻结资金和股票，不足时自动撤单。"
		apps.text(body,help,15,apps.MUTED)
	else:
		position=apps.text(body,"",17)
		pending=VBoxContainer.new()
		body.add_child(pending)
	memo=""
	update(apps)

func submit(c,style: String):
	var qty="0"; var trigger=0
	if style in Market.KINDS:
		qty=quantity.text.strip_edges()
		if not qty.is_valid_int() or int(qty)<=0 or qty.length()>6: c.message("请输入正整数股数。"); return
		if not style.begins_with("市价"):
			trigger=Bank.amount(limit.text)
			if trigger<=0: c.message("请输入触发价，最多两位小数。"); return
	c.social.request("trade","|".join([style,code,qty,str(trigger)]))

func update(apps):
	if network!=apps.phone.online(): apps.phone.open("stocks",false); return
	if not network or not is_instance_valid(chart): return
	var c=apps.c
	var a=c.social.own
	var n=Market.tick(c.public)
	var key=str([code,n,c.social.revision])
	if memo==key: return
	memo=key
	chart.update_tape(c.public,code)
	var price=Market.quote(c.public,code)
	var pos=Market.position(a,code)
	var fields="持有 %d 股"%pos.shares
	if pos.shares>0: fields+="    均价 %.2f    浮盈 %+.2f"%[pos.cost/float(pos.shares)/100.,(price*pos.shares-pos.cost)/100.]
	holding.text=fields
	balance.text="可用 "+c.social.formatted()+"    已实现 %+.2f 元"%(a.get("realized",0)/100.)
	if section=="快捷":
		var lots=mini(50000,c.social.cents())/price
		buy.text="一键买入  ·  %d 股"%lots; buy.disabled=lots<=0
		sell.text="清仓  ·  %d 股"%pos.shares; sell.disabled=pos.shares<=0
	elif section=="持仓委托":
		position.text=""
		for ticker in a.get("stocks",{}):
			var p=Market.position(a,ticker)
			var value=Market.quote(c.public,ticker)*p.shares
			position.text+=Market.TAPE[ticker][0]+"   %d 股   市值 %.2f   %+.2f\n"%[p.shares,value/100.,(value-p.cost)/100.]
		if position.text.is_empty(): position.text="暂无持仓"
		for child in pending.get_children(): pending.remove_child(child); child.queue_free()
		if a.has("last_fill"): apps.text(pending,a.last_fill,16,GOLD)
		if a.get("orders",[]).is_empty(): apps.text(pending,"暂无未成交委托",16,apps.MUTED)
		for row in a.get("orders",[]):
			var caption="%s  %s %d 股 @ %.2f   ·   撤单"%[Market.TAPE[row.code][0],row.kind,row.qty,row.limit/100.]
			apps.action(pending,caption,c.social.request.bind("trade","撤单|"+str(int(row.id))))
