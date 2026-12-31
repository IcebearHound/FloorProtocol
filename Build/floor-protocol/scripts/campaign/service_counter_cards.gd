extends RefCounted
## Posted information only. The original counter, till, courier and their
## server checks remain the sole paths to a purchase, pickup or job.
const FUEL=preload("res://assets/fieldwork/fuel_plates.png")
const DEPOT=preload("res://assets/fieldwork/depot_plates.png")
# Inside the rolled rims on the two original 1448 x 1086 sheets. The hand-set
# rows have different heights; keep the gutter out of the trilinear footprint.
const WINDOW={
	"社区领取":Rect2(10,8,705,184), "备件询价":Rect2(733,8,706,184),
	"应急物资":Rect2(10,211,705,165), "预约登记":Rect2(733,211,706,165),
	"已登记":Rect2(10,396,705,160), "值班问询":Rect2(733,396,706,160),
	"正在备货":Rect2(10,577,705,159), "请领取":Rect2(733,577,706,159),
	"已领取":Rect2(10,757,705,145), "外场结账":Rect2(733,757,706,145),
	"暂停销售":Rect2(10,922,705,153), "暂停办理":Rect2(733,922,706,153)
}
const COUNTER={
	"寄件·问题件":Rect2(11,13,703,159), "业务咨询":Rect2(734,13,702,159),
	"仅办社区领取":Rect2(11,194,703,158), "暂停办理":Rect2(734,194,702,158),
	"取件出库":Rect2(11,374,703,158), "自助取件":Rect2(734,374,702,158),
	"社区物资领取":Rect2(11,555,703,156), "暂停取件":Rect2(734,555,702,156),
	"待分拣":Rect2(11,733,703,159), "当班 / 小方":Rect2(734,733,702,159),
	"请出示取件码":Rect2(11,915,703,157), "槐荫驿站":Rect2(734,915,702,157)
}
const SPARES="fuel_spares_board"
const SHIPPING="dispatch_enquiries"
const PICKUP_DIRECTIONS="dispatch_101_directions"
const CLOSED="暂停办理"
const COLLECTION="应急物资"
const SHUT=-1.244
var collection: MeshInstance3D
var prices: MeshInstance3D
var leaf: Node3D
var after_hours: Node3D
var pickup: MeshInstance3D
var shipping: MeshInstance3D
var clerk: MeshInstance3D
var overhead: MeshInstance3D

static func plate(parent: Node3D,key: String,at: Vector3,size: Vector2,sheet: Texture2D,words: String) -> MeshInstance3D:
	var face=MeshInstance3D.new()
	var quad=QuadMesh.new()
	quad.size=size
	face.mesh=quad
	face.name=key
	face.position=at
	face.visibility_range_end=17.
	glaze(face,sheet,words)
	parent.add_child(face)
	return face

static func glaze(face: MeshInstance3D,sheet: Texture2D,words: String):
	# Only the frame has a back. Ink faces +Z and never shines in a blackout.
	var enamel=StandardMaterial3D.new()
	enamel.albedo_texture=sheet
	enamel.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	enamel.texture_repeat=false
	enamel.roughness=.63
	enamel.metallic_specular=.22
	face.material_override=enamel
	face.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	insert(face,words)

static func insert(face: MeshInstance3D,words: String):
	var enamel=face.material_override as StandardMaterial3D
	var tile: Rect2=WINDOW[words] if enamel.albedo_texture==FUEL else COUNTER[words]
	var corner=Vector3(tile.position.x/1448.,tile.position.y/1086.,0.)
	if enamel.uv1_offset.is_equal_approx(corner): return
	var replacing=not enamel.uv1_offset.is_zero_approx()
	enamel.uv1_scale=Vector3(tile.size.x/1448.,tile.size.y/1086.,1.)
	enamel.uv1_offset=corner
	if replacing and face.is_visible_in_tree() and RenderingServer.render_loop_enabled and face.get_viewport().scaling_3d_mode==Viewport.SCALING_3D_MODE_FSR2:
		refresh_print(enamel,corner)

static func refresh_print(enamel: StandardMaterial3D,corner: Vector3):
	# A UV cut on a stationary opaque quad has zero velocity. Forward+ uses
	# the transparent pass's alpha as the FSR2 reactive mask. Both sheets are
	# RGB: the new ink is 100% opaque immediately, including its depth prepass.
	enamel.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	for frame in 4:
		await RenderingServer.frame_post_draw
		if not enamel.uv1_offset.is_equal_approx(corner): return
	# Once the old print has cleared, recover full temporal detail at rest.
	enamel.transparency=BaseMaterial3D.TRANSPARENCY_DISABLED

static func staff_badge(counter: Node3D) -> MeshInstance3D:
	return plate(counter,"Clerk",Vector3(.015,.12,-.152),Vector2(.236,.048),DEPOT,"当班 / 小方")

static func contact(c,sign: MeshInstance3D,key: String,title: String,approach: Vector3):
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
	# A thin readable surface in front of the enamel, not a second hit on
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
			overhead=c.map.get_node("Dispatch/Counter/Magpie")
			contact(c,depot.get_node("ShippingSign"),SHIPPING,"寄件与问题件",Vector3(1.975,-.012,-1.05))
	if is_instance_valid(collection):
		var shift=on_shift(c)
		var position_x=0. if shift else SHUT
		if not is_equal_approx(leaf.position.x,position_x): leaf.position.x=position_x
		if after_hours.visible==shift: after_hours.visible=not shift
		insert(collection,collection_state(c) if shift else COLLECTION)
		insert(prices,"外场结账" if sales(c) else "暂停销售")
	if is_instance_valid(pickup):
		var title="取件出库" if desk_open else "暂停取件"
		if not desk_open and self_pickup(c): title="自助取件"
		if appointment: title="社区物资领取"
		insert(pickup,title)
		insert(shipping,"仅办社区领取" if appointment else ("业务咨询" if desk_open else CLOSED))
		# The self-service and community cases do not ask for Xiao Fang's SMS code.
		insert(overhead,"请出示取件码" if desk_open and not appointment else "槐荫驿站")
		if clerk.visible!=desk_open: clerk.visible=desk_open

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
		if on_shift(c): text+="  [ 左键 ] 问社区领取"
		return text
	if key==SHIPPING:
		return "[ E ] 咨询寄件  [ 左键 ] 查取件进度" if c.State.Jobs.open(c.public) else "[ E ] 看业务通知"
	return ""

static func notice(c,key: String,code: int) -> String:
	if key==SPARES:
		if code==MOUSE_BUTTON_LEFT and on_shift(c):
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
	if code!=MOUSE_BUTTON_LEFT: return ""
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
