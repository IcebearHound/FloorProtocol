extends RefCounted
## Posted information only. The original counter, till, courier and their
## server checks remain the sole paths to a purchase, pickup or job.
const FONT=preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
const SPARES="fuel_spares_board"
const SHIPPING="dispatch_enquiries"
const PICKUP_DIRECTIONS="dispatch_101_directions"
const CLOSED="暂停办理"
const COLLECTION="应急物资"
const SHUT=-1.244
var collection: Label3D
var prices: Label3D
var leaf: Node3D
var after_hours: Node3D
var pickup: Label3D
var shipping: Label3D
var clerk: Label3D

static func letter(parent: Node3D,key: String,at: Vector3,words: String,height: float,color: Color) -> Label3D:
	var ink=Label3D.new()
	ink.name=key; ink.font=FONT; ink.font_size=64; ink.pixel_size=height/64.
	ink.outline_size=0; ink.double_sided=false
	ink.modulate=color; ink.text=words
	ink.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ink.visibility_range_end=17.
	parent.add_child(ink); ink.position=at
	return ink

static func contact(c,sign: Label3D,key: String,title: String,approach: Vector3):
	var area=c.map.get_node_or_null(key)
	if not area:
		area=Area3D.new()
		area.name=key; area.collision_layer=4; area.collision_mask=0; area.monitoring=false
		var hit=CollisionShape3D.new()
		hit.shape=BoxShape3D.new()
		hit.shape.size=Vector3(.51,.34,.096)
		area.add_child(hit)
		c.map.add_child(area)
	area.set_meta("campaign_target",key)
	area.set_meta("title",title)
	area.set_meta("approach",c.map.to_local(sign.get_parent().to_global(approach)))
	# A thin readable surface in front of the paper, not a second hit on
	# the original scale or a volume behind the shop's glass collision.
	area.global_transform=sign.global_transform.translated_local(Vector3(0,-.044,.062))
	c.bind_target(area)

func update(c,desk_open: bool,appointment: bool):
	# Retire only this window's directions on the first confirmed pickup
	# frame, including a teammate's collection. A rejected attempt still needs them.
	if c.notice_kind==PICKUP_DIRECTIONS and not awaiting_101(c):
		c.notice.text=""; c.notice_time=0.; c.notice_kind=""
	# Either fixture can arrive after the street during streamed loading.
	if not is_instance_valid(collection):
		var window=c.map.get_node_or_null("CashWindow")
		if window and window.has_node("PriceSign"):
			collection=window.get_node("CollectionState")
			prices=window.get_node("PriceState")
			leaf=window.get_node("SlidingSash")
			after_hours=leaf.get_node("AfterHours")
			contact(c,window.get_node("PriceSign"),SPARES,"备件询价",Vector3(1.302,-1.16,1.23))
	if not is_instance_valid(pickup):
		var depot=c.map.get_node_or_null("Buildings/B07/Depot")
		if depot and depot.has_node("ShippingSign"):
			pickup=depot.get_node("PickupState")
			shipping=depot.get_node("ShippingState")
			clerk=c.map.get_node("Dispatch/Counter/Clerk")
			contact(c,depot.get_node("ShippingSign"),SHIPPING,"寄件与问题件",Vector3(1.975,-.012,-1.05))
	if is_instance_valid(collection):
		var shift=on_shift(c)
		var position_x=0. if shift else SHUT
		if not is_equal_approx(leaf.position.x,position_x): leaf.position.x=position_x
		if after_hours.visible==shift: after_hours.visible=not shift
		set_text(collection,collection_state(c) if shift else COLLECTION)
		set_text(prices,"外场结账" if sales(c) else "暂停销售")
	if is_instance_valid(pickup):
		var title="取件出库" if desk_open else "暂停取件"
		if not desk_open and self_pickup(c): title="自助取件"
		if appointment: title="社区物资领取"
		set_text(pickup,title)
		set_text(shipping,"仅办社区领取" if appointment else ("业务咨询" if desk_open else CLOSED))
		if clerk.visible!=desk_open: clerk.visible=desk_open

static func set_text(ink: Label3D,words: String):
	if ink.text!=words: ink.text=words

static func sales(c) -> bool:
	return c.Till.Rules.available(c.public,"gas_service")

static func awaiting_101(c) -> bool:
	return c.State.FiveDay.active(c.public) and c.public.five_day.event=="D1-02" and not c.public.five_day.done.has("parcel")

static func self_pickup(c) -> bool:
	# A prepaid parcel may still be on the scale after the staffed shift.
	var order=c.targets.get("five_extra_pickup")
	return is_instance_valid(order) and order.collision_layer==4

static func on_shift(c) -> bool:
	return c.State.FiveDay.active(c.public) and c.public.five_day.event=="D2-03"

static func collection_state(c) -> String:
	var done=c.public.five_day.done
	if done.has("power"): return "已领取"
	if done.has("isolate"):
		var tray=c.five_day.fuel.drawer
		return "请领取" if tray and tray.ready(c.public) else "正在备货"
	if done.has("empty") and not done.has("manager"): return "值班问询"
	return "已登记" if done.has("register") else "预约登记"

static func hint(c,key: String) -> String:
	if key==SPARES:
		var text="[ E ] 查备件价格" if sales(c) else "[ E ] 看停售通知"
		if on_shift(c): text+="  [ Q ] 问社区领取"
		return text
	if key==SHIPPING:
		return "[ E ] 咨询寄件  [ Q ] 查取件进度" if c.State.Jobs.open(c.public) else "[ E ] 看业务通知"
	return ""

static func notice(c,key: String,code: int) -> String:
	if key==SPARES:
		if code==KEY_Q and on_shift(c):
			match collection_state(c):
				"已领取": return "应急电源已经领走，这里只查备件价格。"
				"正在备货": return "电源正在备货。请到左边领取窗等值班员递出来。"
				"已登记": return "社区预约已登记，不用再买电源。请按值班员的交代办。"
				_: return "领社区应急电源？请到左边领取窗找值班员，不用付钱。"
		if code!=KEY_E: return ""
		if not sales(c): return "备件暂停销售。社区预约和备件零售分开办理。"
		var rules=c.Till.Rules
		var lines=PackedStringArray()
		for item in rules.goods(c.public,"gas_service"):
			var product=rules.Catalog.DEFINITIONS[item]
			lines.append("%s ¥%d"%[rules.LABELS.get(item,product.name),product.price])
		return "　".join(lines)+"\n购买请到外场值班台。"
	if key!=SHIPPING: return ""
	var data=c.public
	if not c.State.Jobs.open(data):
		if code!=KEY_E: return ""
		if c.State.FiveDay.active(data) and data.five_day.event=="D4-02":
			return "寄件暂停。社区物资请到左边秤台核对预约。"
		if self_pickup(c): return "人工服务已结束。已到站的订单可到左边秤台核对面单后自提。"
		return "驿站已停办取件和寄件。请保留取件短信和运单号。"
	if code==KEY_E: return "寄件先别封箱，验视后再打包称重。破损件请保留外包装和面单。"
	if code!=KEY_Q: return ""
	if c.State.FiveDay.active(data) and data.five_day.event=="D1-02":
		var done=data.five_day.done
		if done.has("parcel"): return "101 的包裹已经出库。面单有误请保留原包装。"
		if not done.has("sms"): return "先看张阿姨发来的取件短信，再到左边秤台核对取件码。"
		return "101 的件在左边秤台。请出示短信里的取件码，核对面单后再取走。"
	if self_pickup(c): return "有订单已到站。请到左边秤台核对面单后自提。"
	var job=c.State.Jobs.state(data,"sorting")
	if job.get("accepted",false) and not job.get("paid",false):
		var count=c.State.Jobs.JOBS.sorting.steps-job.get("completed",[]).size()
		return "右后方还有 %d 箱待上架。取件请到左边秤台。"%count if count else "三箱都已上架，请到左边找小方结算。"
	return "取件请到左边秤台。找不到件，先核对短信上的驿站名和运单尾号。"
