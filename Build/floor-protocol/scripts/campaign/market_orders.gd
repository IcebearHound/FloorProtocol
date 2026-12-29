extends RefCounted
## One receipt per public order. A parcel may change hands, change route,
## or be refunded. No transit events, identities or time stamps are inferred.
const Glass=preload("res://scripts/campaign/phone_glass_theme.gd")
const Catalog=preload("res://scripts/campaign/item_catalog.gd")
const Market=preload("res://scripts/campaign/phone_market.gd")
const FILTERS=["全部","配送中","待领取","已结束"]
var shelf
var a
var c
var delivery
var filter_name="全部"

func setup(store):
	shelf=store; a=store.a; c=store.c; delivery=store.delivery

func pair(parent: Control,label: String,value: String,tone: Color=Glass.INK,px: int=17):
	var row=a.row(parent)
	shelf.line(row,label,16,Glass.MUTED)
	var detail=a.text(row,value,px,tone)
	detail.autowrap_mode=TextServer.AUTOWRAP_OFF
	detail.size_flags_horizontal=Control.SIZE_SHRINK_END
	detail.vertical_alignment=VERTICAL_ALIGNMENT_CENTER

func amounts(parent: Control,cart: Dictionary,total: int,receipt: Dictionary={}):
	var block=shelf.panel(parent)
	var nameplate=a.row(block)
	shelf.glyph(nameplate,Glass.glyph("shop"),24,Glass.APRICOT)
	shelf.line(nameplate,"槐荫到家",18)
	var count=0
	var subtotal=0
	for key in cart:
		# Old saves can contain a previous tariff, including a different
		# express fare. Never recalculate their receipt with today's prices.
		var price=int(Catalog.DEFINITIONS[key].price) if receipt.is_empty() else delivery.unit_price(receipt,key)
		var quantity=int(cart[key])
		count+=quantity
		subtotal+=price*quantity
		var row=a.row(block)
		shelf.glyph(row,Catalog.ui_icon(key),57).custom_minimum_size.y=57
		var info=VBoxContainer.new()
		info.add_theme_constant_override("separation",2)
		info.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		info.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		row.add_child(info)
		shelf.line(info,Catalog.title(key))
		shelf.line(info,"¥%d  ×  %d"%[price,quantity],15,Glass.MUTED)
		var cost=a.text(row,"¥%d"%(price*quantity),18)
		cost.size_flags_horizontal=Control.SIZE_SHRINK_END
		cost.autowrap_mode=TextServer.AUTOWRAP_OFF; cost.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	shelf.line(nameplate,"共 %d 件"%count,16,Glass.MUTED).horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	block.add_child(HSeparator.new())
	pair(block,"商品金额","¥%d"%subtotal)
	pair(block,"运费","¥%d"%(total-subtotal))
	pair(block,"应付" if receipt.is_empty() else "实付","¥%d"%total,Glass.APRICOT,22)
	if receipt.get("status","")=="refunded": pair(block,"已原路退回","¥%d"%total,Glass.GREEN)
	elif int(receipt.get("equipment_credit",0))>0: pair(block,"重复设备退款","¥%d"%receipt.equipment_credit,Glass.GREEN)

func review(s: Dictionary):
	var fixed=shelf.quote
	var stale=shelf.quote_changed(s)
	var busy=shelf.pending>=0
	if stale:
		var alert=shelf.panel(shelf.contents,13,Color("412c26"))
		a.text(alert,"全队购物车有变动",19,Glass.APRICOT)
		a.text(alert,"下方是上一次核对的商品，不能直接付款。",16)
	var shipping=shelf.panel(shelf.contents)
	var options=a.row(shipping)
	options.add_theme_constant_override("separation",6)
	for rush in [false,true]:
		var title="无人机急送" if rush else "次日自提"
		var price=delivery.EXPRESS if rush else delivery.SHIPPING
		var key=a.action(options,title+" ¥%d"%price,shelf.review_order.bind(fixed.revision,rush))
		key.name="ReviewExpress" if rush else "ReviewStandard"
		key.theme_type_variation=&"PhoneOrder" if fixed.rush==rush else &"PhoneQuiet"
		key.custom_minimum_size.y=44
		key.disabled=stale or busy
		if fixed.rush==rush: key.accessibility_description="已选中"
	var location=a.row(shipping)
	shelf.glyph(location,Glass.glyph("drone" if fixed.rush else "map"),30,Glass.APRICOT)
	var address=VBoxContainer.new()
	address.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	location.add_child(address)
	a.text(address,"家门口  ·  无人机投递" if fixed.rush else "槐荫驿站  ·  到站自提",18)
	a.text(address,"送达后到门外取件" if fixed.rush else "预计第 %d 天到站，可再预约送货"%(int(c.public.day)+1),16,Glass.MUTED)
	amounts(shelf.contents,fixed.cart,fixed.total)
	var wallet=shelf.panel(shelf.contents)
	pair(wallet,"付款方式","巨信零钱")
	pair(wallet,"可用余额",c.social.formatted())
	var difference=c.social.cents()-int(fixed.total)*100
	if difference>=0: pair(wallet,"支付后余额",delivery.Accounts.money(difference),Glass.GREEN)
	if stale:
		var fresh=shelf.pill(shelf.payment,"购物车已空，继续选购" if s.cart.is_empty() else "重新核对购物车",
			shelf.show_goods if s.cart.is_empty() else shelf.review_order.bind(int(s.revision),fixed.rush),true)
		fresh.name="RefreshOrder"
		return
	var issue=shelf.problem(s,fixed.rush)
	var footer=a.row(shelf.payment)
	footer.add_theme_constant_override("separation",7)
	var back=shelf.pill(footer,"返回修改",shelf.back)
	back.name="EditOrder"; back.disabled=busy
	var pay=shelf.pill(footer,"确认支付 ¥%d"%fixed.total if issue.is_empty() else issue,shelf.pay.bind(fixed.revision,fixed.rush),true)
	pay.name="ConfirmOrder"; pay.disabled=not issue.is_empty()
	pay.size_flags_stretch_ratio=1.6
	pay.accessibility_name=issue if pay.disabled else ("无人机急送 共付 ¥" if fixed.rush else "支付额外订单 ¥")+str(fixed.total)

func category(status: String) -> String:
	if status in ["claimed","received","refunded"]: return "已结束"
	if status in ["station","door","express","reserved_local"]: return "待领取"
	return "配送中"

func apply_filter(value: String):
	filter_name=value
	shelf.sync(true)

func index(s: Dictionary):
	var list=shelf.contents
	var f=c.public.five_day
	if shelf.history_only and int(c.public.day)>=5:
		var notice=shelf.panel(list)
		a.text(notice,"配送暂停  ·  街面已被围困",19,Glass.APRICOT)
		a.text(notice,"社区不再接单，便利店与驿站无法正常往返。请查看屋内储备，按已确认的检修资料准备通路。",16)
		if s.orders.any(func(row):return row.status=="refunded"): a.text(notice,"停供退款包含运费。",16,Glass.GREEN)
	var brand=Market.brand(a,list)
	shelf.line(brand,"全队订单",16,Glass.MUTED).horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	if shelf.preview and not shelf.history_only:
		a.card(list,"等待社区来电","回拨核对后，在这里确认首单。确认前可以查看商品的价格、用途和库存。")
		shelf.pill(list,"浏览商品",shelf.show_goods,true)
		return
	delivery.order_verification(a,list,s)
	shelf.strip(list,FILTERS,filter_name,apply_filter,"OrderFilter_")
	var shown=0
	# The parcel at the door takes priority, just as on the original dispatch slip.
	var active=int(s.visit.get("order",0))
	var recent=s.orders.duplicate()
	recent.reverse()
	if active>0:
		var focus=delivery.order(c.public,active)
		if not focus.is_empty():
			recent.erase(focus)
			recent.push_front(focus)
	for record in recent:
		if filter_name!="全部" and category(record.status)!=filter_name: continue
		var count=0
		for n in record.goods.values(): count+=int(n)
		var product=record.goods.keys().front()
		var title=Catalog.title(product)
		if record.goods.size()>1: title=shelf.catalogue.SHORT.get(product,title)+" 等"
		var note="共 %d 件  ·  实付 ¥%d"%[count,int(record.paid)]
		ticket("Order_"+str(int(record.id)),title,record.number,Market.Slip.status_text(record),product,note,
			shelf.open_page.bind("receipt",str(int(record.id))),record.status)
		shown+=1
	for key in ["local_order","order"]:
		if not f.has(key): continue
		var record=f[key]
		var state="reserved_local" if key=="local_order" and record.status=="reserved" else str(record.status)
		if filter_name!="全部" and category(state)!=filter_name: continue
		var local=key=="local_order"
		var note="社区现货预约" if local else "家用摄像头 ×2"+("、侧窗玻璃" if record.get("glass",false) else "")
		ticket("Order_"+key,"社区借用" if local else "社区首单",str(record.get("number","")),Market.story_status(record,int(c.public.day)),
			"spiderbot" if local else "camera",note,shelf.open_page.bind("story",key),state)
		shown+=1
	if shown==0: shelf.empty("暂无相关订单")
	if not shelf.history_only: shelf.pill(list,"继续选购",shelf.show_goods)

func ticket(id: String,title: String,number: String,status: String,product: String,note: String,callback: Callable,state: String):
	var b=a.action(shelf.contents,"",callback)
	b.name=id; b.custom_minimum_size.y=121
	b.accessibility_name="，".join([number,title,status,note,"查看订单详情"])
	b.add_theme_stylebox_override("normal",Glass.plate(Glass.SURFACE,16))
	var col=VBoxContainer.new()
	b.add_child(col)
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	col.offset_left=12; col.offset_right=-12
	col.alignment=BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation",9)
	var row=a.row(col)
	var tone=Glass.GREEN if category(state)=="已结束" else Glass.APRICOT
	shelf.line(row,number,15,Glass.MUTED)
	var right=a.text(row,status,16,tone)
	right.size_flags_horizontal=Control.SIZE_SHRINK_END; right.autowrap_mode=TextServer.AUTOWRAP_OFF
	var body=a.row(col)
	shelf.glyph(body,Catalog.ui_icon(product),64).custom_minimum_size.y=64
	var words=VBoxContainer.new()
	words.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	words.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	body.add_child(words)
	shelf.line(words,title,18).add_theme_font_override("font",Glass.emphasis())
	shelf.line(words,note,16,Glass.MUTED)
	shelf.glyph(body,Glass.glyph("next"),20,Glass.MUTED)
	for node in b.find_children("*","Control",true,false): node.mouse_filter=Control.MOUSE_FILTER_IGNORE

func number_line(parent: Control,number: String):
	var line=a.row(parent)
	shelf.line(line,number,17)
	if not DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD): return
	var copy=a.phone.button("复制",func(): DisplayServer.clipboard_set(number),76)
	copy.icon=null; copy.name="CopyOrderNumber"
	copy.theme_type_variation=&"PhoneQuiet"
	copy.add_theme_font_size_override("font_size",15)
	copy.accessibility_name="复制单号 "+number
	copy.pressed.connect(func(): copy.text="已复制")
	line.add_child(copy)

func story(key: String):
	var f=c.public.five_day
	var record=f.get(key,{})
	if record.is_empty():
		shelf.empty("当前没有这张社区订单。")
		return
	var local=key=="local_order"
	var number=str(record.get("number",""))
	var title="社区应急借用" if local else "社区首单"
	var body=shelf.panel(shelf.contents)
	var header=a.row(body)
	shelf.glyph(header,Catalog.ui_icon("spiderbot" if local else "camera"),69).custom_minimum_size.y=69
	var caption=VBoxContainer.new()
	caption.size_flags_horizontal=Control.SIZE_EXPAND_FILL; caption.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	header.add_child(caption)
	a.text(caption,title,21)
	a.text(caption,Market.story_status(record,int(c.public.day)),17,Glass.APRICOT)
	number_line(body,number)
	body.add_child(HSeparator.new())
	if local:
		a.text(body,str(record.get("description","社区应急设备")),17)
		pair(body,"费用","免费借用",Glass.GREEN)
		if record.status=="reserved" and f.event=="D4-02" and not shelf.history_only:
			pair(body,"取件码",number.trim_prefix("LOCAL-"),Glass.APRICOT,21)
			var station=c.five_day.physical_key("parcel_desk")
			var guide=shelf.pill(shelf.payment,"标出驿站",c.five_day.phone.track.bind(a,station,str(f.event)),true)
			guide.name="LocalPickupMap"
	else:
		pair(body,"家用摄像头","×%d"%int(record.get("camera",2)))
		if record.get("glass",false): pair(body,"侧窗玻璃","×1")
		pair(body,"配送方式","送到家门口")
		pair(body,"送达日期","第 %d 天"%int(record.get("due_day",2)))
		pair(body,"运费","免运费",Glass.GREEN)

func receipt(s: Dictionary,row: Dictionary,tracking: bool):
	if row.is_empty():
		shelf.empty("这张订单已不在记录中。")
		return
	var rush=row.get("express",false)
	var waybill=shelf.panel(shelf.contents)
	var status=a.row(waybill)
	shelf.glyph(status,Glass.glyph("drone" if rush else "track"),34,Glass.APRICOT)
	shelf.line(status,Market.Slip.status_text(row),21)
	number_line(waybill,str(row.number))
	if int(s.visit.get("order",-1))==int(row.id):
		delivery.order_verification(a,waybill,s)
	if tracking:
		delivery.order_actions(a,row,waybill)
		track(row)
		var link=shelf.pill(shelf.payment,"查看订单明细",shelf.open_page.bind("receipt",str(int(row.id))))
		link.name="ParcelReceipt"
	else:
		delivery.show_order(a,row,shelf.contents)
		amounts(shelf.contents,row.goods,int(row.paid),row)
		var info=shelf.panel(shelf.contents)
		pair(info,"下单日期","第 %d 天"%int(row.day))
		pair(info,"配送方式","无人机急送" if rush else "次日到站")
		var link=shelf.pill(shelf.payment,"查看物流",shelf.open_page.bind("tracking",str(int(row.id))),true)
		link.name="TrackParcel_"+str(int(row.id))
		link.icon=Glass.glyph("track"); link.expand_icon=true
		link.add_theme_constant_override("icon_max_width",25)

func track(row: Dictionary):
	var events=[]
	var status=row.status
	# List only milestones guaranteed by this record. A rejected courier
	# returns to the station; an earlier attempt is not proof of handover.
	match status:
		"refunded": events.append(["订单已退款","停供退款 ¥%d，包含运费，退回原付款账户。"%int(row.paid)])
		"claimed":
			var note="订单已领取，无需再次付款。"
			if row.has("equipment_credit"): note="已有机器狗，设备款 ¥%d 已退回原付款账户。"%int(row.equipment_credit)
			events.append(["已领取",note])
		"express": events.append(["送达家门口","无人机已放下包裹。"])
		"airborne": events.append(["无人机正在配送","从槐荫驿站飞往住宅，降落后才可取件。"])
		"door": events.append(["门边待核验","先核对实物、面单与原站点记录。"])
		"reserved": events.append(["已预约送货","原货保留，来访时请在门内核验。"])
		"queued": events.append(["预约排队中","待门口空闲时送出，也可取消预约改为自提。"])
		"ordered": events.append(["已受理","预计第 %d 天到槐荫驿站，到站后可自提或预约送货。"%int(row.delivery_day)])
	if status in ["station","door","reserved","queued"]:
		events.append(["槐荫驿站已收货","到柜台核对包裹面单后取件。" if status=="station" else "已到达自提站点。"])
	events.append(["订单已支付","第 %d 天  ·  实付 ¥%d（含运费）"%[int(row.day),int(row.paid)]])
	var route=shelf.panel(shelf.contents,15)
	route.name="ParcelTracking"
	route.add_theme_constant_override("separation",0)
	for i in events.size():
		var entry=a.row(route)
		entry.add_theme_constant_override("separation",11)
		var marker=Marker.new()
		marker.first=i==0; marker.last=i==events.size()-1
		marker.custom_minimum_size=Vector2(24,65)
		marker.mouse_filter=Control.MOUSE_FILTER_IGNORE
		entry.add_child(marker)
		var words=VBoxContainer.new()
		words.add_theme_constant_override("separation",6)
		words.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		entry.add_child(words)
		a.text(words,events[i][0],18,Glass.APRICOT if i==0 else Glass.INK)
		a.text(words,events[i][1],16,Glass.MUTED)
		if not marker.last:
			var gap=Control.new(); gap.custom_minimum_size.y=7
			words.add_child(gap)

class Marker extends Control:
	var first=false
	var last=false
	func _draw():
		var y=13.
		var center=Vector2(12,y)
		if not first: draw_line(Vector2(12,0),center,Color("526373"),2.)
		if not last: draw_line(center,Vector2(12,size.y),Color("526373"),2.)
		if first: draw_circle(center,11,Color("5a3929"),true,-1.,true)
		draw_circle(center,6 if first else 4,Glass.APRICOT if first else Glass.MUTED,true,-1.,true)
