extends RefCounted
const Action=preload("res://scripts/action_ui.gd")
const UI=preload("res://scripts/icon_ui.gd")
const Signs=preload("res://scripts/campaign/wayfinding.gd")
const Catalog=preload("res://scripts/campaign/item_catalog.gd")
const HomeLink=preload("res://scripts/campaign/home_link.gd")
const DebugStory=preload("res://scripts/campaign/phone_debug_story.gd")
const APPS=[["juxin","巨信"],["camera","相机"],["video","视频"],["news","新闻"],["map","地图"],["tasks","邻里互助"],["records","记录与核验"],["terminal","家庭"],["shop","商店"],["inventory","背包"],["notifications","通知中心"],["stocks","股市"],["arcline","弧光 4S"],["drone","载具与设备"],["network","联机管理"],["achievements","成就"],["settings","设置"]]
const WIDE_APPS=["drone","map","news","records","monitor","gate_monitor","spiderbot","gallery","video","network"]
const DOCK=["juxin","shop","map","video","camera"]
const QUICK=["notifications","achievements","settings"]
const InventorySkin=preload("res://scripts/campaign/inventory_skin.gd")
const POCKET_PATCHES=preload("res://assets/fieldwork/pocket_pair.png")
const INSPECTION_HEIGHT=222.0
static var backpack_preview_scene: PackedScene
static var backpack_preview_bounds=AABB()
var c
var apps=preload("res://scripts/campaign/phone_apps.gd").new()
var task_sheet=preload("res://scripts/campaign/task_action_sheet.gd").new()
var settings=preload("res://scripts/campaign/phone_settings.gd").new()
var network=preload("res://scripts/campaign/phone_network.gd").new()
var juxin=preload("res://scripts/campaign/phone_juxin.gd").new()
var lock=preload("res://scripts/campaign/phone_lock.gd").new()
var exchange=preload("res://scripts/campaign/phone_exchange.gd").new()
var app_icons={}
var handset_profile=[]
var debug_money: Label
var debug_count: Label
var debug_receipt: Label
var device
var camera_app
var news=preload("res://scripts/campaign/phone_news.gd").new()
var status: Label
var wide_clock: Label
var wide_status: Control
var revision=-1
var selected_item=""
const MonitorHood=preload("res://scripts/campaign/monitor_hood.gd")
var backdrop: MonitorHood
var content_signature=0
var network_seen=false
var pickup_page=""
var kit_trail: Array[String]=[]
var return_gear=""
var return_boot=-1
var return_peer=0
var pickup_sound=true
var pickup_until=0
var inventory_detail: Label
var inventory_preview_box: Control
var inventory_heading: Label
var inventory_rule: HSeparator
var inventory_inspection
var pocket_hint: InventorySkin.BeltLegend
var quick_legend: HBoxContainer
var context_use: HBoxContainer
var double_click_hint: Label
var inventory_drop: Button
var field_benefit: Control
var errand: Button
var inventory_actions: HBoxContainer
var inventory_quiet_action: StyleBoxFlat
var inventory_notes_panel: ScrollContainer
var inventory_notes_text: Label
var notes_caption: Label
var notes_icon: TextureRect
var inventory_notes_button: Button
var notes_for=""
var inventory_use: Button
var inventory_equip: Button
var inventory_give: Button
var inventory_view: VBoxContainer
var dividers: HBoxContainer
var inventory_count: Label
var pack_lid
var inventory_bag_slots=[]
var inventory_seal
var inventory_shortcuts: HBoxContainer
var inventory_quick_slots=[]
var inventory_preview_viewport: SubViewport
var response_profile={}
var response_mark=0
func trace_response(section: String):
	if response_mark==0: return
	var now=Time.get_ticks_usec()
	response_profile[section]=(now-response_mark)/1000.0; response_mark=now
static func prepare_inventory_preview():
	if backpack_preview_scene!=null: return
	backpack_preview_scene=load(preload("res://scripts/carried_backpack.gd").ASSET)
	var model=backpack_preview_scene.instantiate()
	backpack_preview_bounds=preload("res://scripts/asset_library.gd").new().bounds(model)
	model.free()
func dispose():
	if is_instance_valid(backdrop): backdrop.hide()
	juxin.clear_chrome()
	# RefCounted applications point back to this owner. Break those cycles
	# when the chapter is destroyed, after its child views leave the tree.
	for connection in settings.version_taps.secret_spam_triggered.get_connections():
		settings.version_taps.secret_spam_triggered.disconnect(connection.callable)
	settings.clear_view()
	lock.security.lock=null
	apps.phone=null; apps.c=null; news.phone=null; settings.phone=null; network.phone=null; juxin.phone=null; lock.phone=null
	device=null; camera_app=null; backdrop=null; c=null

func signature() -> int:
	# Only switching to paper or entering/leaving the two-stamp errand
	# changes the sheet. Preserve a live search and pan across route updates.
	if c.handbook.page=="map":
		return hash([needs_phone("map"),c.public.get("five_day",{}).get("event","")=="D1-05"])
	if c.handbook.page=="pocket": return int(can_open_unpowered("map"))
	if c.handbook.page in ["achievements","video"]: return int(c.phone_power.level()>0)
	if c.handbook.page=="debug" and c.developer_tools.section=="任务":
		var train=c.game.state.get("metro",{})
		return hash([c.session_clock_epoch,DebugStory.Story.current(c),train.get("stage"),train.get("cycle"),not c.game.guidance.selected.is_empty()])
	if c.handbook.page=="terminal": return hash(HomeLink.readout(c))
	if c.handbook.page=="shop" and is_instance_valid(apps.market_shelf):
		var f=c.public.five_day
		return hash([online(),c.public.stage,c.public.day,f.event,f.has("order")])
	if c.handbook.page=="shop" and apps.store_section=="玩家升级":
		return hash([c.social.cents(),c.public.get("upgrades",{}),online()])
	if c.handbook.page=="tasks" and c.phone_facility.route_tasks_active(): return c.game.guidance.presentation_signature()
	# The transfer print can be filed by a teammate with the desk already
	# open. Refresh on the actual frame, not on changes to carried items.
	if c.handbook.page=="records" and not c.active and apps.records_tab in ["线索对照","对话与通话"]:
		var shift=c.game.state
		var filed=is_instance_valid(c.facility_story) and c.facility_story.manifest_frame()!=null
		return hash([c.public.get("evidence",{}),c.services.photos,c.public.get("dialogue_serial",0),
			shift.get("dialogue_log",[]),shift.get("orders",[]),shift.get("rules",[]),shift.get("tapes",[]),filed,c.phone_power.level()>0])
	# A read receipt, a teammate's inventory or a new text must not fold
	# the open pass or separate the two sheets currently being compared.
	if c.handbook.page in ["tasks","records"] and c.active and c.public.get("stage","") in c.SafeGuide.STAGES:
		var facts=c.public.get("evidence",{})
		if c.handbook.page=="tasks":
			var row=c.public.get("safe07",{}).get("live",{}).get(str(c.game.multiplayer.get_unique_id()),{})
			return hash([c.public.stage,c.public.code,row,c.safe_guidance(),facts.size(),c.phone_power.level()>0])
		if apps.records_tab in ["线索对照","对话与通话"]:
			return hash([c.public.stage,facts,c.services.photos,c.public.get("dialogue_serial",0),c.phone_power.level()>0])
	# A hand changing from torch to phone, hunger ticking, or another
	# player's movement must not destroy the active still or tape player.
	if c.handbook.page=="records" and apps.records_tab==apps.line_page.TAB and c.five_day.enabled():
		return hash([apps.line_page.signature(c.public),c.phone_power.level()>0])
	if c.handbook.page=="records" and apps.records_tab in ["线索对照","对话与通话"] and c.five_day.enabled():
		var f=c.public.five_day
		var facts=c.public.get("evidence",{})
		# The next morning’s motion recorder publishes batches of exposures.
		# None of those frames belongs to the desk until verification.
		var footage=f.world.get("group_visit",{}).get("frames",[]).size() if facts.has("five_group_camera") else 0
		return hash([facts,c.services.photos,c.public.get("dialogue_serial",0),
			f.event,f.world.has("broadcast"),f.items.get("blueprint",false),footage,c.phone_power.level()>0])
	# Do not discard an endorsed slip on unrelated roster, food or dialogue
	# changes. A payment, transfer or connection change must requote it.
	if c.handbook.page=="shop" and apps.store_section=="商城" and c.five_day.enabled() and c.public.five_day.event=="D1-04":
		var f=c.public.five_day
		return hash([f.event,f.done,f.branches,f.world.get("community_call",{}).get("incident",""),f.world.get("window",{}).get("measurement",[]),c.social.cents(),online()])
	var laundry=c.State.Jobs.state(c.public,"laundry")
	var washing=ceili(maxf(0,float(laundry.get("ready_at",0))-float(c.public.get("total_time",0)))) if c.handbook.page=="tasks" and laundry.get("completed",[]).size()==2 else 0
	# The first draw already includes the current power source. Compare
	# that snapshot here instead of rebuilding the launcher on the first tick.
	var energy=[]
	if c.handbook.page=="home":
		var battery=c.phone_power.state()
		energy=[c.phone_power.level()<=0,battery.get("source",""),battery.get("bank_uses",0),c.game.hud.achievements.ledger.unlocked.size()]
	var street=[]
	if c.handbook.page=="home" and c.five_day.enabled() and c.public.five_day.event=="D4-02":
		street=[c.public.five_day.done,c.public.supplies,c.public.five_day.world.get("reserve",{}).get("goods",{}),c.game.players.size()]
	if c.handbook.page=="tasks" and c.five_day.enabled() and c.public.five_day.event=="D4-02":
		street=preload("res://scripts/campaign/daylight_list.gd").live_status(c)
	var pets_clock=0
	return hash([online(),device_online(c.handbook.page),c.services.revision,c.game.roster,energy,street,washing,pets_clock,c.public.get("revision",0),c.campaign_inventory.contents(),c.game.state.get("dialogue_log",[]),c.game.state.get("monitor_log",[]),c.game.state.get("orders",[]),c.game.state.get("facility_done",{})])
func setup(chapter,handbook):
	c=chapter; apps.c=c; apps.phone=self; news.phone=self; settings.setup(self); network.phone=self; juxin.phone=self; lock.phone=self
	for app in APPS: app_icons[app[0]]=apps.Glass.glyph(app[0],true)
	device=preload("res://scripts/campaign/phone_device.gd").new(); c.panel.get_parent().add_child(device); c.panel.get_parent().move_child(device,c.panel.get_index()); device.setup(self)
	prepare_camera(c)
	backdrop=MonitorHood.new(); backdrop.color=MonitorHood.DIM; backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); backdrop.mouse_filter=Control.MOUSE_FILTER_STOP; c.panel.get_parent().add_child(backdrop); c.panel.get_parent().move_child(backdrop,device.get_index()); backdrop.hide()

func prepare_camera(chapter):
	c=chapter
	if is_instance_valid(camera_app): return camera_app
	camera_app=preload("res://scripts/campaign/phone_camera.gd").new(); camera_app.phone=self; c.add_child(camera_app)
	return camera_app
func warmup(loading,ticket: int,quiet: bool=false):
	if c==null: return # A replaced phone owner can finish loading asynchronously.
	# Load catalog, icons, glyphs and handset pipelines; quiet work stays offscreen.
	var voice=preload("res://scripts/dialogue/qwen_voice.gd")
	if not voice.catalog_loaded: voice.reload_catalog()
	var chapter=loading.game.campaign
	chapter.State.FiveDay.catalog()
	await preload("res://scripts/story_document_model.gd").prepare(loading,ticket)
	if ticket!=loading.generation: return
	prepare_inventory_preview()
	# A cache hit is not a frame of work. Keep warm re-entry cheap and
	# still yield for input between cold icon uploads on slower machines.
	var slice_start=Time.get_ticks_usec()
	for index in Catalog.STORY_ICONS.size():
		Catalog.icon(Catalog.STORY_ICONS[index])
		if Time.get_ticks_usec()-slice_start>=mini(loading.FRAME_BUDGET_US,8000):
			await loading.next_work_frame(ticket)
			if ticket!=loading.generation: return
			slice_start=Time.get_ticks_usec()
	# Ordinary supplies can arrive after the opening load. Prepare their same
	# textures too, before a first backpack refresh needs several at once.
	# A player may not exist yet, so this cannot depend on current ownership.
	var retained=Catalog.icon_cache.size()
	for key in Catalog.DEFINITIONS:
		Catalog.icon(key)
		if Time.get_ticks_usec()-slice_start>=mini(loading.FRAME_BUDGET_US,8000):
			await loading.next_work_frame(ticket)
			if ticket!=loading.generation: return
			slice_start=Time.get_ticks_usec()
			retained=Catalog.icon_cache.size()
	# Even a single newly inserted icon gets a cancellation boundary
	# before touching the handset UI. A wholly warm pass needs none.
	if retained!=Catalog.icon_cache.size():
		await loading.next_work_frame(ticket)
		if ticket!=loading.generation: return
		slice_start=Time.get_ticks_usec()
	# Imported 2D item art is separate from the existing billboard cache.
	# Warm the edited inventory thumbnails in the same bounded batches as story art.
	for index in Catalog.Icons.FIELD_IDS.size():
		Catalog.ui_icon(Catalog.Icons.FIELD_IDS[index])
		if Time.get_ticks_usec()-slice_start>=mini(loading.FRAME_BUDGET_US,8000):
			await loading.next_work_frame(ticket)
			if ticket!=loading.generation: return
			slice_start=Time.get_ticks_usec()
	# Facility inventory keeps its original alternate artwork. Retain those
	# textures in the existing chapter-cleared cache, using a separate prefix.
	for key in preload("res://scripts/inventory.gd").ORDER:
		var path="res://assets/ui/items/"+key+".png"
		var cache_key="facility:"+key
		if Catalog.survival_icon(key)==null and ResourceLoader.exists(path) and not Catalog.icon_cache.has(cache_key): Catalog.icon_cache[cache_key]=load(path)
		if Time.get_ticks_usec()-slice_start>=mini(loading.FRAME_BUDGET_US,8000):
			await loading.next_work_frame(ticket)
			if ticket!=loading.generation: return
			slice_start=Time.get_ticks_usec()
	# Install the shared theme before attaching the retained pack. Setting
	# it for the first time after that would invalidate every hidden slot.
	var glass=apps.Glass.create(c.game.hud.theme.default_font)
	if is_instance_valid(c.ui) and not is_instance_valid(inventory_view):
		if not c.panel.visible and c.panel.theme==null: c.panel.theme=glass
		await build_inventory_view(loading,ticket)
		if ticket!=loading.generation: return
	for key in ["look","back","close","settings","juxin"]: UI.icon(key)
	for key in ["back","close","settings","juxin"]:
		apps.Glass.glyph(key)
	if is_instance_valid(c.game.local_player):
		for key in c.campaign_inventory.contents():
			c.campaign_inventory.item_icon(key)
			if Time.get_ticks_usec()-slice_start>=mini(loading.FRAME_BUDGET_US,8000):
				await loading.next_work_frame(ticket)
				if ticket!=loading.generation: return
				slice_start=Time.get_ticks_usec()
	if app_icons.is_empty():
		for app in APPS: app_icons[app[0]]=apps.Glass.glyph(app[0],true)
	if DisplayServer.get_name()=="headless": return
	# Catalog holes and the current backpack are always checked above.
	# Only the unchanged handset's offscreen glyph draw is redundant.
	var profile=[device.get_instance_id() if is_instance_valid(device) else 0,glass.default_font,
		c.game.graphics_quality,c.game.graphics_detail.duplicate(),app_icons.duplicate()]
	if profile==handset_profile: return
	var surface: SubViewport
	if quiet:
		surface=SubViewport.new(); surface.size=Vector2i(900,180); surface.render_target_update_mode=SubViewport.UPDATE_ONCE; chapter.add_child(surface)
	var layer=CanvasLayer.new(); layer.layer=0
	if quiet: surface.add_child(layer)
	else: chapter.add_child(layer)
	var row=HBoxContainer.new(); row.position=Vector2(32,32); layer.add_child(row)
	for app in APPS:
		var icon=TextureRect.new(); icon.texture=app_icons[app[0]]; icon.custom_minimum_size=Vector2(44,44); row.add_child(icon)
	var glyphs=Button.new(); glyphs.theme=glass; glyphs.theme_type_variation=&"HandsetApp"
	glyphs.text="槐荫里 巨信 相机 视频 新闻 地图 邻里互助 记录与核验 家庭 商店 背包 通知中心 联机管理 成就 设置 聊天 联系人 角色 钱包 0123456789"
	row.add_child(glyphs)
	if is_instance_valid(device): device.show(); device.viewport.render_target_update_mode=SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	if is_instance_valid(device): device.hide(); device.viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
	layer.queue_free()
	if is_instance_valid(surface): surface.queue_free()
	if ticket!=loading.generation: return
	handset_profile=profile

# The first object on the left is a real, lit 3D model. Prime that one
# viewport once behind the load curtain, without opening the bag, writing
# its layout, selecting anything or touching a guest awaiting its roster.
func prepare_first_stack():
	var inv=c.campaign_inventory
	if not is_instance_valid(inventory_inspection) or not inventory_inspection.current.is_empty(): return
	if c.panel.visible or not inv.initialized or not inv.inventory_ready(): return
	if inv.bag_buttons.is_empty():
		inv.bag_buttons=inventory_bag_slots; inv.quick_buttons=inventory_quick_slots
		inv.refresh_slots()
	var held=inv.contents()
	for item in inv.order:
		if item not in held: continue
		inventory_inspection.examine(c,item,inv.item_icon(item))
		return

func closed(teardown: bool=false):
	if c.modal_key=="handbook" and c.handbook.page=="debug":
		# Drop the confirmation callbacks as well as the visible page.
		c.developer_tools.teleport.status=""
		c.clear_panel()
	if c.modal_key=="handbook" and c.handbook.page=="gate_monitor":
		c.five_day.evacuation.observation.close(teardown)
		c.clear_panel()
	kit_trail.clear()
	cancel_inventory_drag()
	if is_instance_valid(c.panel_body) and c.panel_body.has_node("PhoneVideo"): c.clear_panel()
	juxin.outbound.clear()
	c.aircraft.screen.leave()
	if is_instance_valid(dividers) and is_instance_valid(dividers.scroll):
		dividers.current=0
		dividers.scroll.scroll_vertical=0
	var restore=return_gear
	return_gear=""
	var p=c.game.local_player
	if not teardown and not restore.is_empty() and c.active and not c.failure and return_boot==c.boot_generation and not juxin.world_show and is_instance_valid(p) and p.peer_id==return_peer and p.inventory.available(restore,p):
		# Reliable requests preserve order even if the guest closes the app
		# before the handset equip snapshot arrives. The host checks both ends.
		c.request("equip_item",restore,"phone_return")
	apps.line_page.confirm=""; apps.line_page.result=""
	if c.five_day.enabled(): c.five_day.phone_intro.clear_overlay()
	pickup_page=""
	juxin.clear_chrome()
	lock.close()
	if teardown: juxin.world_show=false
	if not juxin.world_show: juxin.showing_code=false
	juxin.transfer_peer=0; juxin.last_contact=""
	juxin.book.reset()
	juxin.unavailable_code=""
	settings.clear_view()
	settings.section=""; settings.version_taps.reset(); c.panel.modulate=Color.WHITE
	# Showing a code cuts straight to the reverse of the held phone.
	camera_app.stop(); device.dismiss(not juxin.world_show)
	if is_instance_valid(backdrop): backdrop.hide()
	if not c.active and is_instance_valid(c.game.local_player):
		c.game.local_player.monitor=false; c.game.local_player.stationary_monitor=false
		# Session teardown can run after ENet has flushed its final disconnect.
		if not teardown: c.game.request_action("inventory_bag","close")
func select_phone():
	# Explicit phone selection (bag or belt) is not a temporary interruption.
	open("story")
	return_gear=""

func stow_for_item(key: String):
	if key=="phone": return
	return_gear=""
	pickup_page=""
	juxin.world_show=false; juxin.showing_code=false; juxin.transfer_peer=0
	if c.modal_key=="handbook" and c.panel.visible and c.handbook.page not in ["inventory","fridge"]: c.close_panel()
	c.social.local_pose=""; c.social.request("pose","")
func button(text: String,callback: Callable,width: float=0) -> Button:
	var b=Button.new(); b.text=text; b.custom_minimum_size=Vector2(width,40); b.size_flags_horizontal=Control.SIZE_EXPAND_FILL if width==0 else Control.SIZE_FILL; b.add_theme_font_size_override("font_size",17); b.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; b.pressed.connect(callback); UI.decorate(b,UI.infer(text),text)
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	if text.begins_with("确认") or text.begins_with("保存") or text in ["发送","支付","收款","开始录制"]: b.theme_type_variation="PhonePrimary"
	return b
func line(text: String,size: int=18):
	var l=c.label(text,size); l.add_theme_color_override("font_color",apps.INK); c.panel_body.add_child(l); return l
func reset_layout(reset_theme: bool=true):
	juxin.clear_chrome()
	c.panel.material=null
	c.panel.modulate=Color.WHITE
	if reset_theme or device.raised: device.dismiss(false)
	camera_app.stop(); c.panel.scale=Vector2.ONE; c.panel.rotation=0
	# Closed panels stay hidden; keep their immutable theme for the next open.
	# Other panel builders use the default and still restore HUD inheritance.
	if reset_theme: c.panel.theme=null
	c.panel.texture_filter=CanvasItem.TEXTURE_FILTER_PARENT_NODE
	if is_instance_valid(backdrop): backdrop.hide()
	c.panel.position=Vector2(245,158); c.panel.size=Vector2(950,595); c.panel.custom_minimum_size=Vector2.ZERO
	if reset_theme: c.panel.add_theme_stylebox_override("panel",c.game.hud.Adwit.box("panel"))

func can_open_unpowered(page: String) -> bool:
	if page=="map": return c.five_day.enabled() and c.public.five_day.items.get("paper_map",false)
	return page in ["home","inventory","fridge","pocket","debug"]

# The bag and paper copy share the handbook panel, not the phone's
# custody, lock, power draw or networked reading pose.
func needs_phone(page: String) -> bool:
	# F10 uses the same glass as the pinned app, but never takes the
	# handset off a charger or opens the player's other locked apps.
	if page in ["pocket","inventory","fridge","debug"]: return false
	if page=="map" and (not c.phone_power.carried() or c.phone_power.level()<=0):
		return not can_open_unpowered("map")
	return true

# Esc pops only a page the player actually entered from another kit page.
# Direct B still closes in one step. Redrawing a page must not push it twice.
func track_kit(page: String,digital: bool):
	var previous=c.handbook.page
	if digital or not c.panel.visible or c.modal_key!="handbook" or page=="pocket":
		kit_trail.clear()
	elif previous!=page:
		if page in kit_trail: kit_trail.resize(kit_trail.find(page))
		elif previous=="pocket" or (previous=="inventory" and page=="map"): kit_trail.append(previous)
		else: kit_trail.clear()

# Dismiss the detail before its owner. Keep direct task entry (e.g.
# network settings) a one-Esc exit; Tab always puts the whole kit away.
func back_in_page() -> bool:
	var page=c.handbook.page
	if page=="inventory" and (cancel_inventory_drag() or exit_inspection()): return true
	if page=="map":
		var chart=c.panel_body.get_node_or_null("NeighborhoodMap")
		if chart and chart.close_directory(): return true
	if page in ["inventory","map"] and not kit_trail.is_empty():
		open(kit_trail.back()); return true
	if page=="juxin":
		if juxin.close_tools(): return true
		if not c.active: return false
		if is_instance_valid(apps.composer) and apps.composer.close_drawer(): return true
		return juxin.unwind_detail()
	if page=="achievements":
		var album=c.panel_body.get_node_or_null("PhoneAchievements")
		return is_instance_valid(album) and album.shrink_print()
	if page=="shop" and is_instance_valid(apps.market_shelf) and apps.market_shelf.view=="photo": return apps.market_shelf.back()
	if page=="news" and news.selected>=0: news.back(); return true
	if page=="settings" and settings.section in ["about","pad"]: settings.back(); return true
	if c.active and juxin.linked(page):
		if page=="shop" and is_instance_valid(apps.market_shelf) and apps.market_shelf.back(): return true
		if page=="settings" and not settings.section.is_empty(): settings.back(); return true
		juxin.return_from_app()
		return true
	return false

func kit_destination(page: String) -> String:
	if page not in ["inventory","map"]: return ""
	if not kit_trail.is_empty(): return kit_trail.back()
	if c.phone_power.away_from_dock() or c.phone_power.dropped(): return "pocket"
	return ""

func open(page: String,sound: bool=true):
	response_profile={}; response_mark=Time.get_ticks_usec() if OS.get_environment("FLOOR_PROTOCOL_RESPONSE_PROBE")=="1" else 0
	var digital=needs_phone(page)
	if not digital: pickup_page=""
	if digital and c.phone_power.dropped():
		var quiet=c.campaign_inventory.quiet_hud
		if quiet and is_instance_valid(quiet.finder): quiet.finder.recall()
		elif sound: c.message("手机已放下。对准它按 E 捡起。")
		return
	if digital and c.phone_power.docked():
		if not c.phone_power.can_pickup():
			if sound: c.message("手机在充电座上，请靠近后按 E 或 TAB 拿起。")
			return
		if not pickup_page.is_empty(): return
		pickup_page=page; pickup_sound=sound; pickup_until=Time.get_ticks_msec()+3000
		c.phone_power.request("pickup")
		if c.phone_power.docked(): return # Guests wait for the authoritative pickup.
		pickup_page=""
	# A queued pickup or PIN challenge keeps the intent, not an old task.
	# Only a fresh raise resolves it; Home, notifications and redraws name a page.
	if digital: page=lock.gate(page)
	if page=="story":
		page=c.five_day.phone.entry_page(self) if c.active and c.five_day.enabled() and c.phone_power.level()>0 else "home"
	if page=="gate_monitor" and (not c.active or not c.five_day.enabled() or not c.five_day.evacuation.observation.available(c.public.five_day)): page="home"
	if page=="terminal" and c.phone_facility.active(): page="monitor"
	elif page=="monitor" and c.active and (c.public.get("cameras",{}).is_empty() or not c.public.flags.get("terminal_unlocked",false)): page="terminal"
	if page in ["messages","wallet","character","upgrades"]:
		juxin.clear_routes()
		juxin.borrowing=false; juxin.transfer_peer=0
		juxin.showing_code=false; juxin.world_show=false; juxin.unavailable_code=""
		if page!="wallet": juxin.book.reset()
		juxin.tab={"messages":"chat","wallet":"wallet","character":"role","upgrades":"role"}[page]
		if page in ["character","upgrades"]: juxin.section="training" if page=="upgrades" else "character"
		page="juxin"
	if page in ["evidence","dialogue"]: apps.records_tab="线索对照" if page=="evidence" else "对话与通话"; page="records"
	if page=="pets": apps.store_section="宠物寄养"; page="shop"
	if page not in ["juxin","scan"]:
		juxin.showing_code=false; juxin.world_show=false; juxin.unavailable_code=""
		if page not in ["lock","setup"] and not juxin.linked(page): juxin.book.reset()
	trace_response("access_gate")
	if page!="records" or apps.records_tab!=apps.line_page.TAB: apps.line_page.confirm=""
	if c.phone_power.level()<=0 and not can_open_unpowered(page): page="home"
	if c.active and c.actions.mandatory() and not c.failure: return
	if c.panel.visible and (is_instance_valid(c.wardrobe.cabinets.rig(c.modal_key)) or c.Layout.base_key(c.modal_key)=="fridge"): c.close_panel()
	# The rider rig owns both hands until dismount. Use the screen without
	# replacing the item to be restored when the player steps off.
	if digital and is_instance_valid(c.game.local_player) and c.game.local_player.inventory.equipped!="phone" and not c.rides.riders.has(c.game.local_player.peer_id):
		if c.active:
			var p=c.game.local_player
			var held=p.inventory.equipped
			if return_gear.is_empty() and c.five_day.enabled() and (held in c.item_intro.IMMEDIATE or held in Catalog.Physical.REQUIRED.values()) and p.inventory.available(held,p):
				return_gear=held; return_boot=c.boot_generation; return_peer=p.peer_id
			c.request("equip_item","phone")
		else: c.game.request_action("inventory_equip","phone")
	trace_response("equip")
	if page=="fridge": c.open_panel(c.handbook.fridge_station); return
	# Keep the top-right controls clear. Retire the preview, not the
	# unread message or voice. Later messages stay in the normal queue.
	if reserves_header(page): c.services.notifications.clear_toast()
	c.game.hud.rules_visible=false
	if is_instance_valid(c.game.reception): c.game.reception.finish(false)
	if c.handbook.page=="spiderbot" and page!="spiderbot": c.spiderbot.leave()
	var scroll=c.panel_body.get_parent() as ScrollContainer
	var previous_scroll=scroll.scroll_vertical if c.modal_key=="handbook" and c.handbook.page==page else 0
	var was_phone=device.raised
	var was_open=c.panel.visible
	var previous_page=c.handbook.page
	if previous_page=="gate_monitor": c.five_day.evacuation.observation.close()
	if not was_open or not juxin.linked(page): juxin.outbound.clear()
	if page=="notifications" and (not was_open or previous_page!="notifications"):
		c.services.notifications.inbox_filter="全部"
		c.services.notifications.expanded_notice=""
	if page=="settings" and not settings.section.is_empty(): previous_scroll=0
	if page=="records":
		if not was_open or previous_page!="records": apps.record_state.clear()
		previous_scroll=0
	elif page not in ["setup","lock"]: apps.record_target=""
	if page!="tasks" or not was_open or previous_page!="tasks": task_sheet.reset()
	if previous_page=="settings" and page!="settings": settings.section=""; settings.version_taps.reset(); settings.clear_view()
	var was_bag=was_open and c.modal_key=="handbook" and previous_page=="inventory"
	trace_response("open_guards")
	if not c.active and is_instance_valid(c.game.local_player):
		if page!="monitor": c.game.local_player.monitor=false; c.game.local_player.stationary_monitor=false
		c.game.request_action("inventory_bag","open" if page=="inventory" else "close")
	trace_response("bag_action")
	camera_app.stop()
	# Only configure the lens after the normal custody, power and unlock
	# gates. This is still the player's camera with the ordinary album.
	if page=="print_camera":
		page="camera"
		camera_app.thermal=true; camera_app.front=false
		camera_app.zoom=1.; camera_app.bearing=Vector2.ZERO
	juxin.clear_chrome()
	apps.entry=null; apps.chat_body=null; apps.composer=null; apps.shop_search=null; apps.market_shelf=null
	lock.field=null; lock.dots=null; lock.message=null; lock.pin_submit=Callable()
	track_kit(page,digital)
	c.actions.finish(); c.handbook.page=page; c.modal_key="handbook"; c.clear_panel(); c.panel.show(); c.game.ui_block=true; c.game.pointer.suspend()
	trace_response("release_previous_view")
	c.panel.material=null
	c.ui.show(); backdrop.present(c.active and page in ["monitor","gate_monitor","spiderbot","drone"],c.panel,c.game.campaign_loading,page=="inventory")
	trace_response("clear_and_show")
	var bag=page in ["inventory","fridge","pocket"]
	var paper_map=page=="map" and not digital
	var screen=c.panel.get_parent().size
	if screen.x<100: screen=Vector2(1440,900)
	var atlas=page=="tasks" and c.phone_facility.route_tasks_active()
	var wide=page in WIDE_APPS or atlas
	var desired=Vector2(1096,646 if page=="inventory" else 730) if bag else screen-Vector2(64,48) if wide else Vector2(540,820)
	if page=="pocket": desired=Vector2(480,362)
	if atlas: desired=desired.min(Vector2(1448,858))
	if page=="spiderbot": desired=screen-Vector2(32,32)
	if page=="network": desired=network.panel_size()
	desired=desired.min(screen-Vector2(32,32))
	c.panel.position=(screen-desired)*.5
	c.panel.size=desired; c.panel.custom_minimum_size=Vector2.ZERO
	c.panel.set_deferred("size",desired)
	status=null; wide_status=null; wide_clock=null
	trace_response("page_frame")
	if bag:
		device.dismiss(false); c.panel.scale=Vector2.ONE; c.panel.rotation=0
		if page=="inventory": InventorySkin.open_case(c.panel)
		else: InventorySkin.apply(c.panel)
	elif wide or page=="camera":
		device.dismiss(false); c.panel.scale=Vector2.ONE; c.panel.rotation=0; apps.skin()
	else:
		apps.skin(); device.present(not was_phone); c.panel.set_deferred("size",device.SCREEN.size)
	if page=="spiderbot":
		var deck=preload("res://scripts/campaign/drone_hud.gd")
		c.panel.add_theme_stylebox_override("panel",deck.box(deck.Night,17,Color(deck.Mint,.19)))
	trace_response("skin_only")
	c.panel.modulate=Color.WHITE
	if digital: settings.apply_screen()
	trace_response("brightness")
	if page=="drone" and c.active and c.map_kind=="home" and c.five_day.enabled():
		c.aircraft.screen.show(c.aircraft)
		if sound and previous_page!="drone": c.game.sound.ui("tab" if was_open else "open")
		response_mark=0
		return
	var handheld=not wide and not bag and page!="camera"
	if handheld and page!="juxin":
		var drag=juxin.Drag.new()
		c.panel_body.add_child(drag)
		drag.setup(scroll)
	var top=HBoxContainer.new(); top.name="PhoneAppHeader"; top.add_theme_constant_override("separation",10)
	if bag: InventorySkin.apply(top)
	c.panel_body.add_child(top)
	if page not in ["home","pocket"]:
		var back=button("",func():
			if page=="debug" and not c.phone_power.carried(): c.close_panel(); return
			if back_in_page(): return
			# The handset may have been dropped from this very bag.
			var parent=kit_destination(page)
			if not parent.is_empty(): open(parent); return
			if page=="arcline" and c.panel_body.get_node("ArcGallery").back(): return
			if page=="shop" and is_instance_valid(apps.market_shelf) and apps.market_shelf.back(): return
			if page=="settings" and not settings.section.is_empty(): settings.back(); return
			if juxin.linked(page): juxin.return_from_app(); return
			open("home"),42)
		var destination="返回巨信" if juxin.linked(page) else "主屏幕"
		match kit_destination(page):
			"pocket": destination="随身物品"
			"inventory": destination="随身背包"
		if page=="settings" and not settings.section.is_empty() or page=="news" and news.selected>=0: destination="返回"
		back.name="PhoneBack"; back.set_meta("ui_cue","cancel")
		UI.decorate(back,"back",destination,true); apps.Glass.circle(back,"back"); top.add_child(back)
	var caption=app_title(page)
	if page=="pocket": caption="随身物品"
	elif bag: caption="随身背包"
	elif page=="news": caption="槐荫日报   /   第 %d 天"%int(c.public.get("day",1))+("" if online() else "   ·   离线")
	elif page=="settings": caption=settings.TITLES.get(settings.section,"设置")
	elif page=="home": caption="槐荫里" if not c.phone_facility.active() else "SAFE-07"
	var title=c.label(caption,32 if bag else 24)
	title.add_theme_color_override("font_color",apps.INK)
	title.add_theme_font_override("font",apps.Glass.emphasis())
	title.autowrap_mode=TextServer.AUTOWRAP_OFF
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	title.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	top.add_child(title)
	if page=="spiderbot" and c.five_day.enabled():
		spider_header(top,title)
	if page=="home" and c.phone_power.level()>0:
		title.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
		var date=apps.text(top,"第 %d 天"%int(c.public.get("day",1)) if c.five_day.enabled() else "值守中",16)
		date.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		date.add_theme_color_override("font_shadow_color",Color.BLACK)
		date.add_theme_constant_override("shadow_offset_y",1)
	if page=="shop":
		title.name="MarketTitle"
		title.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
		var funds=apps.text(top,"零钱  "+c.social.formatted(),18,apps.Glass.APRICOT)
		funds.name="MarketWallet"; funds.autowrap_mode=TextServer.AUTOWRAP_OFF
		funds.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		funds.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		funds.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		funds.size_flags_stretch_ratio=2
		funds.tooltip_text="巨信零钱"
	if wide and not paper_map and app_icons.has(page):
		var mark=TextureRect.new()
		mark.texture=app_icons[page]; mark.custom_minimum_size=Vector2(36,36)
		mark.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		mark.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		mark.mouse_filter=Control.MOUSE_FILTER_IGNORE
		top.add_child(mark); top.move_child(mark,title.get_index())
	if page=="records" and c.phone_facility.route_tasks_active():
		title.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
		var back_actions=apps.action_detached("返回行动",open.bind("tasks")); back_actions.custom_minimum_size.x=132
		back_actions.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN; back_actions.autowrap_mode=TextServer.AUTOWRAP_OFF
		back_actions.name="FacilityBackToAction"; top.add_child(back_actions); top.add_spacer(false)
	if bag: title.add_theme_font_override("font",preload("res://scripts/registry_skin.gd").DISPLAY)
	if page=="inventory":
		pack_lid=preload("res://scripts/campaign/pack_lid.gd").new()
		pack_lid.mount(self,top)
	if wide and not paper_map:
		wide_clock=c.label(time_text(),16); wide_clock.autowrap_mode=TextServer.AUTOWRAP_OFF; wide_clock.custom_minimum_size.x=54; wide_clock.vertical_alignment=VERTICAL_ALIGNMENT_CENTER; wide_clock.add_theme_color_override("font_color",apps.INK); top.add_child(wide_clock)
		wide_status=preload("res://scripts/campaign/phone_status.gd").new(); wide_status.phone=self; wide_status.light=true; top.add_child(wide_status)
	var close_button=button("",c.close_panel,42); apps.Glass.circle(close_button,"close")
	close_button.tooltip_text="收起背包" if bag else "收起纸质地图" if paper_map else "收起手机"
	if page=="pocket": close_button.tooltip_text="收起随身物品"
	top.add_child(close_button)
	if page in ["lock","setup"]:
		# There is no page behind the passcode until the phone is unlocked.
		top.get_node("PhoneBack").hide()
		title.text=""
	if not handheld:
		var divider=HSeparator.new(); c.panel_body.add_child(divider)
	trace_response("layout_skin_header")
	match page:
		"network": network.page()
		"settings": settings.page()
		"achievements": preload("res://scripts/campaign/phone_achievements.gd").new().mount(apps,top)
		"home": home()
		"pocket": pocket()
		"setup","lock": lock.page()
		"juxin": juxin.page()
		"stocks": exchange.show(apps)
		"arcline": preload("res://scripts/campaign/arc_gallery.gd").new().handset(c)
		"drone": apps.text(c.panel_body,"载具与设备仅在住宅街区可用。",18)
		"records": apps.records()
		"call":
			if not c.five_day.enabled() or not c.five_day.phone.contact(self,true):
				open("home",false); return
		"camera": camera_app.page()
		"scan":
			if online(): camera_app.page(true)
			else: apps.offline()
		"gallery":
			var library=button("视频",open.bind("video"),94)
			library.icon=app_icons.video; library.expand_icon=true
			library.add_theme_constant_override("icon_max_width",25)
			top.add_child(library); top.move_child(library,wide_clock.get_index())
			camera_app.gallery()
		"video":
			var library=preload("res://scripts/campaign/phone_video.gd").new()
			c.panel_body.add_child(library)
			library.setup(self,previous_page=="gallery")
		"news": news.page()
		"character": c.character_panel.c=c; c.character_panel.page(self)
		"messages": messages()
		"tasks": tasks()
		"map": map_page()
		"notifications": c.services.notifications.page(self)
		"wallet": wallet()
		"upgrades": upgrades()
		"shop":
			shop()
			if was_open and previous_page=="drone" and is_instance_valid(apps.market_shelf):
				var search=c.aircraft.screen.store_search
				if not search.is_empty():
					apps.market_shelf.search.text=search
					apps.market_shelf.search_for(search)
		"pets": pets()
		"inventory": inventory()
		"terminal": apps.family()
		"gate_monitor": c.five_day.evacuation.observation.panel(self)
		"monitor":
			if not device_online(page): device_offline()
			elif not c.active: c.phone_facility.terminal(self)
			else:
				var robot_entry: Button
				if c.public.get("spiderbot",{}).get("paired",false): robot_entry=button("SpiderBot · 移动检修镜头",open.bind("spiderbot"))
				c.build_monitor(robot_entry)
		"spiderbot":
			if ending_controller_pending(c.public): apps.card(c.panel_body,"SpiderBot","连接中")
			elif device_online(page): c.spiderbot.page(self)
			else: device_offline()
		"debug": debug_page()
	trace_response("page_build_tail")
	revision=int(c.public.get("revision",0))
	network_seen=device_online(page)
	if c.five_day.enabled(): c.five_day.phone_intro.render(self)
	trace_response("story_shortcut")
	content_signature=signature(); scroll.set_deferred("scroll_vertical",previous_scroll)
	if page=="inventory" and not was_bag and sound: c.campaign_inventory.play("open")
	elif was_bag and page!="inventory" and sound: c.campaign_inventory.play("close")
	elif sound and (not was_open or previous_page!=page): c.game.sound.ui("tab" if was_open else "open")
	trace_response("signature_and_sound"); response_mark=0

func pocket():
	var choices=apps.row(c.panel_body)
	choices.alignment=BoxContainer.ALIGNMENT_CENTER
	choices.add_theme_constant_override("separation",28)
	var has_map=can_open_unpowered("map")
	var side=POCKET_PATCHES.get_height()
	var tints={"normal":Color("e1e6f0"),"hover":Color.WHITE,"pressed":Color("f4bd83"),"disabled":Color("ffffff50")}
	for index in 2:
		var key="inventory" if index==0 else "map"
		var patch=AtlasTexture.new()
		patch.atlas=POCKET_PATCHES
		patch.region=Rect2(side*index,0,side,side)
		patch.filter_clip=true
		var entry=Button.new()
		entry.name="Open_"+key
		entry.accessibility_name="背包" if index==0 else "纸质街区简图"
		entry.custom_minimum_size=Vector2(164,164)
		entry.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		entry.disabled=key=="map" and not has_map
		entry.mouse_default_cursor_shape=Control.CURSOR_ARROW if entry.disabled else Control.CURSOR_POINTING_HAND
		for state in tints:
			var face=StyleBoxTexture.new()
			face.texture=patch
			face.modulate_color=tints[state]
			entry.add_theme_stylebox_override(state,face)
		entry.pressed.connect(open.bind(key))
		choices.add_child(entry)
	var hint="手机在"+c.phone_power.dock_location()
	if c.phone_power.dropped(): hint="收起后按 "+Action.Pad.label("Tab")+" 找手机"
	if not has_map: hint+="，取回后可查看电子地图。"
	apps.text(c.panel_body,hint,17,apps.MUTED).horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER

func map_page():
	if c.active and c.public.stage in c.SafeGuide.STAGES:
		preload("res://scripts/campaign/safe07_plan.gd").new().page(apps)
		return
	if c.five_day.enabled() and needs_phone("map"): c.five_day.phone.actions(apps,c.panel_body,"phone_map")
	var map=load("res://scripts/campaign/phone_map.gd").new()
	map.chapter=c
	if c.Layout.active(c):
		var panel=preload("res://scripts/campaign/phone_map_panel.gd").new()
		c.panel_body.size_flags_vertical=Control.SIZE_EXPAND_FILL
		c.panel_body.add_child(panel)
		panel.mount(self,map)
		return
	var workspace=HBoxContainer.new(); workspace.add_theme_constant_override("separation",20); c.panel_body.add_child(workspace)
	var sidebar=VBoxContainer.new(); sidebar.custom_minimum_size.x=260; sidebar.add_theme_constant_override("separation",14); workspace.add_child(sidebar)
	var main=VBoxContainer.new(); main.size_flags_horizontal=Control.SIZE_EXPAND_FILL; workspace.add_child(main)
	map.custom_minimum_size=Vector2(0,maxf(420,c.panel.size.y-180))
	main.add_child(map)
	legacy_map_sidebar(sidebar)

func legacy_map_sidebar(sidebar: Control):
	apps.map_search(sidebar)
	var legend=HFlowContainer.new(); legend.add_theme_constant_override("h_separation",12); sidebar.add_child(legend)
	for mark in [["flag","目标",Color("#efb48e")],["locate","你",Color("#a7c5e7")],["dog","犬",Color("#d6acec")]]:
		var row=HBoxContainer.new(); legend.add_child(row)
		Signs.image(row,mark[0],17,mark[2])
		var key=Label.new(); key.text=mark[1]; key.add_theme_color_override("font_color",mark[2]); key.add_theme_font_size_override("font_size",15); row.add_child(key)
	if c.active and c.targets.has(c.handbook.destination()): apps.text(sidebar,"正在追踪 · "+str(c.targets[c.handbook.destination()].get_meta("title","任务目标")),16)
	apps.text(sidebar,"滚轮缩放 · 拖动平移\n左键标点 · 右键取消\n标点全队共享",15,apps.MUTED)

func map_handoff(code: String) -> Dictionary:
	if code.is_empty() or not needs_phone("map") or not c.five_day.enabled() or code.get_slice("/",0)!=c.public.five_day.event: return {}
	var task=c.State.FiveDay.find_task(c.public,code.get_slice("/",1))
	if task.is_empty() or not c.State.FiveDay.available(c.public,task): return {}
	var link=c.five_day.phone.app_action(apps,c.public.five_day,task)
	var key=preload("res://scripts/campaign/errand_tile.gd").destination(c.public.five_day.event,task)
	link.icon=apps.Glass.glyph(key,true)
	return link

func follow_map_handoff():
	# A teammate may already have answered, or the player may have
	# dropped a pin in the same frame. Don't follow an obsolete link.
	var target=c.panel_body.find_child("MapHandset",true,false)
	if not is_instance_valid(target) or not target.is_visible_in_tree(): return
	var code=c.handbook.navigation_destination().get("shortcut","")
	if code!=target.get_meta("task_code",""): return
	var link=map_handoff(code)
	if not link.is_empty(): link.go.call()

func spider_header(top: HBoxContainer,title: Label):
	var deck=preload("res://scripts/campaign/drone_hud.gd")
	title.add_theme_color_override("font_color",deck.White)
	title.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	var fleet=c.aircraft.screen
	for spec in [["Devices","fleet","载具与设备"],["Freight","cargo","货舱"]]:
		if spec[0]=="Freight" and c.public.spiderbot.get("destroyed",false): continue
		var link=button(spec[2],fleet.open_device.bind(c,"spiderbot",spec[0]=="Freight"),42)
		link.name="Spider"+spec[0]; link.tooltip_text=spec[2]; link.accessibility_name=spec[2]
		link.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
		link.icon=deck.Art.icon(spec[1]); link.expand_icon=true
		link.add_theme_font_size_override("font_size",17)
		link.add_theme_constant_override("icon_max_width",23)
		link.add_theme_constant_override("h_separation",7)
		link.custom_minimum_size=Vector2(140 if spec[0]=="Devices" else 91,43)
		for state in ["normal","hover","pressed"]:
			link.add_theme_stylebox_override(state,deck.box(deck.Glass if state=="normal" else Color("25414b"),13,Color(1,1,1,.24)))
		link.add_theme_color_override("icon_normal_color",deck.Mint)
		link.add_theme_color_override("font_color",deck.White)
		top.add_child(link)

func app_title(page: String) -> String:
	if page=="tasks" and c.phone_facility.route_tasks_active(): return "撤离行动"
	if page=="terminal" and c.phone_facility.active(): return "值守台"
	if c.active and c.public.stage in c.SafeGuide.STAGES:
		if page=="tasks": return "接待单"
		if page=="map": return "交接区平面图"
	if page=="map" and not needs_phone(page): return "纸质街区简图"
	if page=="home": return ""
	if page=="setup": return "欢迎"
	if page=="lock": return "锁定屏幕"
	if page=="gate_monitor": return "家庭 · 双闸监控"
	if page=="monitor": return "SAFE-07   /   值守台" if not c.active else "家庭 · 监控"
	if page=="spiderbot": return "机器狗  /  SpiderBot"
	if page=="call": return "电话"
	if page=="gallery": return "相册"
	if page=="debug": return "开发者调试"
	if page=="network": return "联机管理"
	for a in APPS:
		if a[0]==page: return a[1]
	return "居民服务"
func home():
	if c.phone_power.level()<=0:
		line("电量耗尽",32); line("连接电源以开机。实体背包仍可使用。",17)
		if can_open_unpowered("map"): c.panel_body.add_child(button("展开纸质街区简图",open.bind("map")))
		c.panel_body.add_child(button("打开实体背包",open.bind("inventory"))); return
	if c.five_day.enabled():
		c.five_day.phone_intro.shortcut(self,c.panel_body)
		preload("res://scripts/campaign/broadcast_link.gd").mount(self)
		if not c.five_day.phone.contact(self) and c.public.five_day.event=="D4-02":
			preload("res://scripts/campaign/supply_pass.gd").mount(self)
	trace_response("first_step")
	var body=c.panel_body
	body.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var grid=GridContainer.new()
	grid.name="HomeGrid"; grid.columns=3
	grid.add_theme_constant_override("h_separation",8)
	grid.add_theme_constant_override("v_separation",8)
	body.add_child(grid)
	for item in APPS:
		var key=item[0]
		if key not in DOCK and key not in QUICK: launcher_icon(grid,key).custom_minimum_size.y=82
	var quick=apps.row(body)
	quick.add_theme_constant_override("separation",8)
	var unread=c.services.notifications.unread()
	if c.game.debug_on_home:
		for key in QUICK: launcher_icon(quick,key,unread if key=="notifications" else 0)
		app_icons.debug=apps.Glass.glyph("debug",true)
		var debug=launcher_icon(quick,"debug")
		debug.name="DebugApp"
	else:
		var ledger=c.game.hud.achievements.ledger
		launcher_link(quick,"notifications","%d 条未读"%unread if unread else "全部已读",unread)
		launcher_link(quick,"achievements","%d / %d"%[ledger.unlocked.size(),ledger.ids.size()])
		launcher_link(quick,"settings",settings.network_text())
	if c.five_day.enabled(): apps.line_page.shortcut(apps)
	body.add_spacer(false)
	var tray=PanelContainer.new()
	tray.name="HomeDock"
	tray.add_theme_stylebox_override("panel",apps.Glass.plate(Color("293344c9"),26,6))
	body.add_child(tray)
	var dock=apps.row(tray)
	dock.add_theme_constant_override("separation",4)
	for key in DOCK:
		var icon=launcher_icon(dock,key,juxin.unread_total() if key=="juxin" else 0)
		icon.custom_minimum_size.x=72
	trace_response("app_grid")

func launcher_icon(parent: Control,key: String,unread: int=0) -> Button:
	var b=Button.new()
	b.name="Open_"+key
	b.theme_type_variation=&"HandsetApp"
	b.text=app_title(key); b.accessibility_name=b.text
	b.custom_minimum_size=Vector2(88,96)
	b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	b.icon=app_icons[key]
	b.expand_icon=true
	b.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_icon_alignment=VERTICAL_ALIGNMENT_TOP
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.pressed.connect(juxin.go.bind("chat") if key=="juxin" else open.bind(key))
	parent.add_child(b)
	if unread>0:
		var badge=apps.Glass.badge(b,unread)
		badge.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		badge.offset_left=-33; badge.offset_top=1
		badge.offset_right=-4; badge.offset_bottom=24
		b.accessibility_description="%d 条未读"%unread
	return b

func launcher_link(parent: Control,key: String,detail: String,unread: int=0):
	var b=button(app_title(key),open.bind(key))
	b.name="Open_"+key
	b.icon=null
	b.add_theme_font_override("font",apps.Glass.emphasis())
	b.add_theme_font_size_override("font_size",16)
	b.autowrap_mode=TextServer.AUTOWRAP_OFF
	b.alignment=HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size.y=72
	b.tooltip_text=b.text+" · "+detail
	b.accessibility_description=detail
	parent.add_child(b)
	var art=TextureRect.new()
	art.name="LauncherArt"
	art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	art.texture=app_icons[key]; art.mouse_filter=Control.MOUSE_FILTER_IGNORE
	b.add_child(art); art.position=Vector2(9,18); art.size=Vector2(36,36)
	b.add_theme_stylebox_override("normal",launcher_link_style("192434dc"))
	b.add_theme_stylebox_override("hover",launcher_link_style("3c4e60ed"))
	b.add_theme_stylebox_override("pressed",launcher_link_style("233f58ed"))
	var subtitle=apps.text(b,detail,14,Color("ffafb2") if unread else Color("c9d9e8"))
	subtitle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	subtitle.offset_left=53; subtitle.offset_right=-6; subtitle.offset_top=35
	subtitle.autowrap_mode=TextServer.AUTOWRAP_OFF
	subtitle.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS

func launcher_link_style(color: String) -> StyleBoxFlat:
	var skin=apps.Glass.plate(Color(color),19,10).duplicate()
	skin.content_margin_bottom=32; skin.content_margin_left=53; skin.content_margin_right=6
	return skin

func messages():
	apps.messages()

func tasks():
	if c.phone_facility.route_tasks_active(): c.phone_facility.tasks(self)
	elif c.active and c.public.stage in c.SafeGuide.STAGES: c.SafeGuide.task_page(apps)
	else: apps.tasks()

func task_card(key: String,title: String,hint: String,icon: String,done: bool,unavailable: bool=false):
	apps.task_card(key,title,hint,icon,done,unavailable)

func pets():
	apps.pets()

func reward_row(funds: int,item: String):
	var row=HBoxContainer.new(); row.add_theme_constant_override("separation",8); c.panel_body.add_child(row)
	for reward in [["wallet","¥"+str(funds)],[item,"×1"]]:
		var icon=TextureRect.new(); icon.texture=Catalog.ui_icon(reward[0]); icon.custom_minimum_size=Vector2(24,24); icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE; icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED; icon.tooltip_text="金钱" if reward[0]=="wallet" else Catalog.title(reward[0]); row.add_child(icon)
		var amount=c.label(reward[1],15); amount.autowrap_mode=TextServer.AUTOWRAP_OFF; amount.vertical_alignment=VERTICAL_ALIGNMENT_CENTER; row.add_child(amount)

func pet_location(at: Array) -> String:
	if c.Layout.active(c): return preload("res://scripts/campaign/phone_map.gd").location(Vector3(at[0],at[1],at[2]))
	var floor_label="地下车库" if at[1]< -7 else "%s 楼"%clampi(roundi((at[1]+6.4)/3.2)+1,1,4)
	if at[0]> -8 and at[0]<16 and at[2]> -8 and at[2]<18: return "主楼 · "+floor_label
	if at[0]> -32 and at[0]< -8 and at[2]> -28 and at[2]< -2: return "二栋 · "+floor_label
	if at[2]< -29: return "移动住宅区"
	if at[0]< -40 and at[2]<24: return "洗衣店一带"
	if at[0]< -30 and at[2]>32: return "餐厅一带"
	if at[0]>35 and at[2]<23: return "加油站一带"
	return "槐荫里路"
func upgrades():
	apps.upgrades()

func wallet():
	apps.wallet()

func shop():
	apps.shop()

func inventory():
	var inv=c.campaign_inventory; inv.reconcile(false)
	var held=inv.contents()
	trace_response("inventory_stock")
	if not is_instance_valid(inventory_view): build_inventory_view()
	c.panel_body.move_child(inventory_view,c.panel_body.get_child_count()-1)
	inventory_view.show()
	trace_response("inventory_attach")
	if selected_item.is_empty() or selected_item not in held:
		var first=inv.order.filter(func(item): return item in held)
		selected_item=str(first[0]) if not first.is_empty() else ("brass_seal" if held.has("brass_seal") else "")
	inv.bag_buttons=inventory_bag_slots; inv.quick_buttons=inventory_quick_slots
	notes_for=""
	errand.reset()
	dividers.reveal(inv)
	inv.refresh_slots(); trace_response("inventory_slots_refresh")
	refresh_inventory_detail()
	trace_response("inventory_reuse_refresh")
func cancel_inventory_drag() -> bool:
	if not is_instance_valid(inventory_view) or not inventory_view.is_visible_in_tree(): return false
	var viewport=inventory_view.get_viewport()
	if not viewport.gui_is_dragging(): return false
	viewport.gui_cancel_drag()
	return true

func retain_inventory_view():
	if not is_instance_valid(inventory_view) or inventory_view.get_parent()!=c.panel_body: return
	cancel_inventory_drag()
	exit_inspection()
	inventory_view.hide(); inventory_preview_box.hide()
	inventory_preview_viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
func build_inventory_view(loading=null,ticket: int=0):
	var inv=c.campaign_inventory
	inventory_bag_slots=[]; inventory_quick_slots=[]
	inventory_view=VBoxContainer.new(); inventory_view.name="PreparedInventory"; inventory_view.add_theme_constant_override("separation",12)
	inventory_view.size_flags_horizontal=Control.SIZE_EXPAND_FILL; inventory_view.hide(); c.panel_body.add_child(inventory_view)
	preload("res://scripts/campaign/inventory_skin.gd").apply(inventory_view)
	var registry=preload("res://scripts/registry_skin.gd")
	var row=HBoxContainer.new(); row.add_theme_constant_override("separation",30); inventory_view.add_child(row)
	var left=VBoxContainer.new(); left.custom_minimum_size.x=298; left.add_theme_constant_override("separation",8); row.add_child(left)
	inventory_heading=c.label("PERSONAL   /   EQUIPMENT",15); registry.type(inventory_heading,registry.INDEX,15,registry.RED); left.add_child(inventory_heading)
	backpack_preview(left)
	inventory_preview_box=left.get_node("BackpackPreview")
	inventory_preview_viewport=inventory_preview_box.get_child(0)
	inventory_preview_box.hide()
	inventory_inspection=preload("res://scripts/campaign/pack_inspector.gd").new()
	inventory_inspection.custom_minimum_size.y=INSPECTION_HEIGHT
	inventory_inspection.request_lens.connect(inspection_mode)
	left.add_child(inventory_inspection); inventory_inspection.hide()
	inventory_notes_panel=ScrollContainer.new(); inventory_notes_panel.name="InventoryNotesSpace"
	inventory_notes_panel.custom_minimum_size=Vector2(240,310)
	inventory_notes_panel.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(inventory_notes_panel)
	inventory_notes_panel.add_theme_stylebox_override("panel",InventorySkin.slot("leaf"))
	var leaf=VBoxContainer.new(); leaf.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	leaf.add_theme_constant_override("separation",11)
	inventory_notes_panel.add_child(leaf)
	var label_row=HBoxContainer.new(); label_row.add_theme_constant_override("separation",12); leaf.add_child(label_row)
	notes_icon=TextureRect.new(); notes_icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	notes_icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED; notes_icon.custom_minimum_size=Vector2(50,50)
	label_row.add_child(notes_icon)
	notes_caption=Label.new(); notes_caption.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	notes_caption.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	notes_caption.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	notes_caption.add_theme_color_override("font_color",Color("7a4024")); notes_caption.add_theme_font_size_override("font_size",17)
	label_row.add_child(notes_caption)
	var line=ColorRect.new(); line.color=Color("968e78"); line.custom_minimum_size.y=1; leaf.add_child(line)
	inventory_notes_text=Label.new(); inventory_notes_text.name="InventoryItemNotes"
	inventory_notes_text.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	inventory_notes_text.add_theme_color_override("font_color",Color("202c2b"))
	inventory_notes_text.add_theme_font_size_override("font_size",18)
	inventory_notes_text.add_theme_constant_override("line_spacing",4)
	leaf.add_child(inventory_notes_text)
	inventory_notes_panel.hide()
	inventory_preview_viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
	var right=VBoxContainer.new(); right.size_flags_horizontal=Control.SIZE_EXPAND_FILL; row.add_child(right)
	right.add_theme_constant_override("separation",7)
	var head=HBoxContainer.new(); right.add_child(head)
	dividers=preload("res://scripts/campaign/pack_dividers.gd").new()
	dividers.install(self,head)
	inventory_count=c.label("",17); inventory_count.autowrap_mode=TextServer.AUTOWRAP_OFF; registry.type(inventory_count,registry.INDEX,20,registry.MUTED); head.add_child(inventory_count)
	var storage_scroll=ScrollContainer.new(); storage_scroll.custom_minimum_size=Vector2(0,262); storage_scroll.size_flags_horizontal=Control.SIZE_EXPAND_FILL; storage_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED; right.add_child(storage_scroll)
	dividers.scroll=storage_scroll
	var grid=GridContainer.new(); grid.columns=6; grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL; grid.add_theme_constant_override("h_separation",6); grid.add_theme_constant_override("v_separation",6); storage_scroll.add_child(grid)
	# A shared key is inspectable even after installation. Its pocket
	# never takes a drag, a shortcut number or a personal slot index.
	inventory_seal=inv.make_slot("",0,-1,"shared",Vector2(74,82),true)
	inventory_seal.name="SharedBrassSeal"
	inventory_seal.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	grid.add_child(inventory_seal)
	inventory_seal.hide()
	inventory_seal.pressed.connect(func():
		if c.handbook.page!="inventory" or inventory_seal.item.is_empty(): return
		selected_item=inventory_seal.item
		refresh_inventory_detail())
	for i in range(60):
		var slot=inv.make_slot("",0,i,"bag",Vector2(74,82),true); slot.size_flags_horizontal=Control.SIZE_EXPAND_FILL; grid.add_child(slot)
		inventory_bag_slots.append(slot)
		slot.gui_input.connect(func(event):
			if is_instance_valid(pack_lid): pack_lid.press_slot(slot,event))
		slot.pressed.connect(func():
			if is_instance_valid(pack_lid): pack_lid.select_slot(slot))
		if loading!=null and i%6==5:
			await loading.next_work_frame(ticket)
			if ticket!=loading.generation:
				inventory_view.queue_free(); inventory_view=null; return
	inventory_rule=HSeparator.new(); left.add_child(inventory_rule)
	inventory_detail=c.label("",18); inventory_detail.name="InventorySelection"; left.add_child(inventory_detail)
	field_benefit=preload("res://scripts/campaign/field_benefit.gd").new()
	left.add_child(field_benefit)
	inventory_use=button("使用",func(): inv.use(selected_item)); inventory_use.name="InventoryUse"; inventory_use.icon=null; left.add_child(inventory_use)
	inventory_equip=button("拿在手里",func(): inv.take_in_hand(selected_item)); inventory_equip.name="InventoryEquip"; inventory_equip.icon=null; left.add_child(inventory_equip)
	inventory_equip.autowrap_mode=TextServer.AUTOWRAP_OFF
	inventory_notes_button=button("操作说明",toggle_inventory_notes); inventory_notes_button.name="InventoryNotesToggle"; inventory_notes_button.icon=null; left.add_child(inventory_notes_button)
	inventory_actions=HBoxContainer.new(); inventory_actions.name="InventorySupportingActions"
	inventory_actions.add_theme_constant_override("separation",8); left.add_child(inventory_actions); inventory_actions.hide()
	inventory_quiet_action=InventorySkin.slot("tool")
	inventory_give=button("交给附近同伴",func(): c.game.request_action("inventory_give",selected_item)); left.add_child(inventory_give)
	errand=preload("res://scripts/campaign/pack_errand.gd").new()
	left.add_child(errand)
	errand.install(self)
	right.add_child(HSeparator.new())
	var belt=HBoxContainer.new(); right.add_child(belt)
	var heading=c.label("快捷栏",20); heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL; belt.add_child(heading)
	dividers.wheel=c.label("滚轮换手　· ",16)
	dividers.wheel.autowrap_mode=TextServer.AUTOWRAP_OFF
	dividers.wheel.add_theme_color_override("font_color",Color("cec3ac"))
	belt.add_child(dividers.wheel)
	pocket_hint=InventorySkin.BeltLegend.new()
	pocket_hint.add_theme_font_size_override("font_size",16)
	pocket_hint.autowrap_mode=TextServer.AUTOWRAP_OFF
	pocket_hint.add_theme_color_override("font_color",Color("a3d5c7"))
	pocket_hint.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	belt.add_child(pocket_hint)
	var bar=HBoxContainer.new(); bar.add_theme_constant_override("separation",6); right.add_child(bar)
	for i in range(6):
		var slot=inv.make_slot("",0,i,"quick",Vector2(74,82),true); slot.size_flags_horizontal=Control.SIZE_EXPAND_FILL; bar.add_child(slot)
		inventory_quick_slots.append(slot)
		slot.pressed.connect(func():
			if not slot.take_click() or c.handbook.page!="inventory" or c.get_viewport().gui_is_dragging(): return
			if slot.item.is_empty():
				if slot.offered.is_empty() or slot.offered!=selected_item: return
				inv.assign("quick",slot.slot_index,{"item":selected_item})
			else:
				if not c.active: selected_item=slot.item
				inv.return_to_bag(slot.slot_index)
				if not c.active: dividers.reveal(inv)
			refresh_inventory_detail())
	var legend=HBoxContainer.new(); legend.name="InventoryShortcutIcons"
	inventory_shortcuts=legend
	legend.mouse_filter=Control.MOUSE_FILTER_PASS
	legend.add_theme_constant_override("separation",16)
	right.add_child(legend)
	quick_legend=shortcut(legend,"LMB","快捷格存取")
	pocket_hint.alternate=shortcut(legend,"Shift+LMB","快速转移")
	context_use=shortcut(legend,"RMB","使用")
	double_click_hint=apps.text(context_use,"双击 /",16,apps.MUTED)
	double_click_hint.autowrap_mode=TextServer.AUTOWRAP_OFF
	double_click_hint.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	double_click_hint.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	context_use.move_child(double_click_hint,0)
	var spacer=Control.new()
	spacer.size_flags_horizontal=Control.SIZE_EXPAND_FILL; spacer.mouse_filter=Control.MOUSE_FILTER_IGNORE
	legend.add_child(spacer)
	inventory_drop=Button.new(); inventory_drop.name="InventoryDrop"
	inventory_drop.custom_minimum_size=Vector2(132,38)
	inventory_drop.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	inventory_drop.accessibility_name="丢到地上"
	for state in ["normal","hover","pressed","focus"]:
		inventory_drop.add_theme_stylebox_override(state,InventorySkin.slot("tool" if state=="normal" else state))
	inventory_drop.pressed.connect(inv.drop_selected)
	legend.add_child(inventory_drop)
	var center=CenterContainer.new(); center.mouse_filter=Control.MOUSE_FILTER_IGNORE
	inventory_drop.add_child(center); center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var command=shortcut(center,"G","丢到地上")
	command.mouse_filter=Control.MOUSE_FILTER_IGNORE
	command.get_child(-1).mouse_filter=Control.MOUSE_FILTER_IGNORE
	command.get_child(-1).add_theme_color_override("font_color",Color("e7dfd2"))
	set_inventory_inspector_layout(true)
	for action in [&"use",&"equip",&"give",&"details"]: Action.glyph(action)

func shortcut(parent: Control,key: String,title: String) -> HBoxContainer:
	var row=apps.row(parent)
	row.add_theme_constant_override("separation",6)
	for token in key.split("+"): row.add_child(Action.keycap(token))
	var label=apps.text(row,title,16,apps.MUTED)
	label.autowrap_mode=TextServer.AUTOWRAP_OFF
	label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	return row

# Reuse the actual inspection world. The grid remains in place with its
# scroll, hotkeys and selection, and no second model or render loop.
func inspection_mode(large: bool):
	if inventory_inspection.enlarged==large: return
	var left=inventory_detail.get_parent()
	var pair=left.get_parent()
	if large:
		inventory_inspection.set_meta("home_index",inventory_inspection.get_index())
		inventory_inspection.custom_minimum_size.y=pair.size.y
		inventory_inspection.reparent(inventory_view,false)
		pair.hide()
	else:
		inventory_inspection.custom_minimum_size.y=INSPECTION_HEIGHT
		inventory_inspection.reparent(left,false)
		left.move_child(inventory_inspection,inventory_inspection.get_meta("home_index"))
		pair.show()
	if is_instance_valid(pack_lid): pack_lid.visible=not large
	inventory_inspection.focus_on(large,inventory_detail.text)

func exit_inspection() -> bool:
	if not is_instance_valid(inventory_inspection) or not inventory_inspection.enlarged: return false
	inspection_mode(false)
	return true

func refresh_inventory_detail():
	if not is_instance_valid(inventory_detail): return
	var inv=c.campaign_inventory; var held=inv.contents()
	var available=selected_item in held and c.handbook.page!="fridge"
	var shared=available and selected_item=="brass_seal"
	inventory_seal.mark(shared)
	inventory_shortcuts.visible=not shared
	var inspect: bool=c.handbook.page=="inventory"
	set_inventory_inspector_layout(inspect)
	if inspect:
		var occupied=0
		for key in inv.order:
			if not str(key).is_empty(): occupied+=1
		inventory_count.text="%02d  /  60"%occupied
		if is_instance_valid(pack_lid): pack_lid.reflect()
	for slots in [inventory_bag_slots,inventory_quick_slots]:
		for slot in slots: slot.mark(available and slot.item==selected_item)
	for slot in inventory_quick_slots:
		slot.offer(selected_item if inspect and available and not shared and slot.item.is_empty() else "")
	quick_legend.visible=available or inv.quick.any(func(item):return not item.is_empty())
	pocket_hint.stock(available and not shared,inv.quick.find(selected_item) if available else -1)
	if shared:
		inventory_detail.text=inv.Priority.seal_title(c.public.five_day)
		if inventory_inspection.enlarged: inventory_inspection.item_name.text=inventory_detail.text
	elif available and selected_item=="powerbank": inventory_detail.text="充电宝  ×"+str(held[selected_item])
	else: inventory_detail.text=inv.receipt_title(selected_item)+"  ×"+str(held[selected_item]) if available else "选择物品"
	inventory_use.visible=available and inv.has_inventory_use(selected_item,true)
	# Opening the bag can cancel the prop early, but not the host's
	# short handling interval after filling a bottle or eating.
	var waiting=0.
	if c.active and inventory_use.visible and selected_item not in ["phone","blueprint","paper_map","flashlight","powerbank"]:
		waiting=inv.handling_left()
	if inventory_use.disabled!=(waiting>0):
		inventory_use.disabled=waiting>0
		if inspect: inv.refresh_slots()
	context_use.visible=inventory_use.visible and not inventory_use.disabled
	double_click_hint.visible=not Action.Pad.active and selected_item not in inv.quick
	inventory_drop.visible=inspect and available and inv.can_drop(selected_item)
	var player=c.game.local_player
	var equipped: String=player.inventory.equipped if is_instance_valid(player) else ""
	var use_id: StringName=&"use"
	var use_label=""
	match selected_item:
		"phone": use_id=&"phone"
		"blueprint": use_id=&"read"; use_label="展开图纸"
		"paper_map": use_id=&"read"; use_label="展开纸质地图"
		"rattle" when c.active:
			use_id=&"stow" if equipped=="rattle" else &"equip"
			use_label="收起响瓶" if equipped=="rattle" else "拿出响瓶"
		"terminal" when not c.active: use_id=&"open"; use_label="打开值守台"
		"aid" when not c.active: use_label="包扎伤口" if player.health<player.max_health() else "稳定身份"
		"aid","bandage" when c.active: use_label="包扎伤口"
		"medicine" when c.active: use_label="服药"
		"battery" when c.active: use_label="补充备用电力"
		"battery" when not c.active: use_label="更换终端电池"
		"lure" when not c.active: use_label="放置录音机"
		"detector" when not c.active: use_label="扫描附近"
		"badge" when not c.active: use_label="出示工作证"
		"tool" when not c.active: use_label="驱散异常" if player.role==1 else "为终端补电"
		"fuse" when not c.active:
			use_id=&"stow" if equipped=="fuse" else &"equip"
			use_label="收起保险丝" if equipped=="fuse" else "拿出保险丝"
		"tapes" when not c.active: use_id=&"read"; use_label="选带回放"
		"flashlight":
			use_id=&"stow" if equipped=="flashlight" else &"equip"
			use_label="收起手电筒" if equipped=="flashlight" else "拿出手电筒"
		"powerbank":
			use_id=&"stow" if equipped=="powerbank" else &"equip"
			use_label="收起充电宝" if equipped=="powerbank" else ("拿到手中 · E 连接充电" if c.phone_power.state().get("source","")=="" and c.phone_power.level()<99.9 else "拿出充电宝")
	if inspect and available and Catalog.Food.DEFINITIONS.has(selected_item):
		use_id=Catalog.Food.verb(selected_item)
	if waiting>0: use_label="稍候  %.1f s"%maxf(.1,waiting)
	# Bind the key and the current verb together, including the accessible
	# name. When Use itself draws the prop there is only one action to label.
	var equip_label=Action.name_for(&"equip")
	var shared_draw=inventory_use.visible and inv.use_places_in_hand(selected_item) and equipped!=selected_item
	inventory_equip.visible=available and not shared and not shared_draw
	if inspect and available and not Action.Pad.active and not inventory_use.disabled:
		if shared_draw:
			use_label="E/T  "+equip_label
		elif inventory_use.visible:
			use_label="E  "+(use_label if not use_label.is_empty() else Action.name_for(use_id))
			equip_label="T  "+equip_label
		else:
			equip_label="E/T  "+equip_label
	Action.bind(inventory_use,use_id,use_label)
	Action.bind(inventory_equip,&"equip",equip_label)
	inventory_give.visible=false
	Action.bind(inventory_give,&"give")
	var notes=inv.inventory_notes(selected_item) if available else ""
	inventory_notes_button.visible=not notes.is_empty()
	if notes_for!=selected_item or notes.is_empty(): notes_for=""
	var opened=not notes_for.is_empty()
	var notes_label=""
	if shared:
		notes_label="查看模型" if opened else "查看说明"
		if not Action.Pad.active: notes_label="E  "+notes_label
	Action.bind(inventory_notes_button,&"hide_details" if opened else &"details",notes_label)
	# The inspection column has space for verbs. Do not make eating,
	# equipping and inspecting a guessing game with icon-only buttons.
	if inspect:
		for action in [inventory_use,inventory_equip,inventory_notes_button]:
			Action.show_title(action)
	inventory_notes_panel.visible=opened
	if opened:
		notes_icon.texture=inv.item_icon(selected_item)
		notes_caption.text=inv.notes_caption(selected_item)
		inventory_notes_text.text=notes
	trace_response("inventory_verbs")
	var looking=inspect and available and not opened
	field_benefit.display(c.game,selected_item if looking else "")
	errand.display(selected_item if looking else "")
	if not looking or inventory_inspection.current!=selected_item: exit_inspection()
	inventory_inspection.visible=looking
	if looking and inventory_inspection.current!=selected_item:
		var picture=inv.item_icon(selected_item)
		inventory_inspection.examine(c,selected_item,picture)
	elif looking and inventory_inspection.Docs.supports(selected_item): inventory_inspection.update_paper(c)
	elif looking and selected_item=="phone": inventory_inspection.update_phone(c)
	elif looking and selected_item=="powerbank": inventory_inspection.update_bank(c)
	elif looking and selected_item=="portable_power": inventory_inspection.update_power(c)
	if inspect:
		inventory_actions.visible=inventory_equip.visible or inventory_notes_button.visible
		var accent: StyleBox=inventory_quiet_action if inventory_use.visible else InventorySkin.slot("primary")
		if inventory_equip.get_theme_stylebox("normal")!=accent: inventory_equip.add_theme_stylebox_override("normal",accent)
	var show_shell=not opened and (not inspect or not available)
	if inventory_preview_box.visible!=show_shell:
		inventory_preview_box.visible=show_shell
		inventory_preview_viewport.render_target_update_mode=SubViewport.UPDATE_ONCE if show_shell else SubViewport.UPDATE_DISABLED

func set_inventory_inspector_layout(enabled: bool):
	var left=inventory_detail.get_parent()
	if enabled==(inventory_equip.get_parent()==inventory_actions): return
	inventory_heading.visible=not enabled
	inventory_rule.visible=not enabled
	inventory_notes_panel.custom_minimum_size.y=INSPECTION_HEIGHT if enabled else 310.0
	inventory_preview_box.custom_minimum_size.y=INSPECTION_HEIGHT if enabled else 310.0
	if enabled:
		left.move_child(inventory_detail,0)
		inventory_detail.add_theme_font_size_override("font_size",22)
		inventory_equip.reparent(inventory_actions,false)
		inventory_notes_button.reparent(inventory_actions,false)
		inventory_use.add_theme_stylebox_override("normal",InventorySkin.slot("primary"))
		inventory_notes_button.add_theme_stylebox_override("normal",inventory_quiet_action)
	else:
		left.move_child(inventory_detail,inventory_rule.get_index())
		inventory_detail.add_theme_font_size_override("font_size",18)
		inventory_equip.reparent(left,false); left.move_child(inventory_equip,inventory_use.get_index()+1)
		inventory_notes_button.reparent(left,false); left.move_child(inventory_notes_button,inventory_equip.get_index()+1)
		for action in [inventory_use,inventory_equip,inventory_notes_button]: action.remove_theme_stylebox_override("normal")
		inventory_actions.hide()

func toggle_inventory_notes():
	notes_for="" if notes_for==selected_item else selected_item
	inventory_notes_panel.scroll_vertical=0
	refresh_inventory_detail()
func backpack_preview(parent: Control):
	var box=SubViewportContainer.new(); box.name="BackpackPreview"; box.custom_minimum_size=Vector2(240,310); box.size_flags_vertical=Control.SIZE_SHRINK_CENTER; box.stretch=true; box.mouse_filter=Control.MOUSE_FILTER_IGNORE; parent.add_child(box)
	var view=SubViewport.new(); view.size=Vector2i(240,310); view.own_world_3d=true; view.transparent_bg=true; view.render_target_update_mode=SubViewport.UPDATE_ONCE; box.add_child(view)
	prepare_inventory_preview()
	var n=backpack_preview_scene.instantiate(); view.add_child(n)
	var bounds=backpack_preview_bounds; var distance=bounds.size.length()*1.3
	var cam=Camera3D.new(); view.add_child(cam); cam.projection=Camera3D.PROJECTION_ORTHOGONAL; cam.size=bounds.size.y*1.7; cam.position=bounds.get_center()+Vector3(distance*.55,distance*.2,distance); cam.look_at(bounds.get_center())
	var projected: AABB=cam.transform.affine_inverse()*bounds
	cam.size=maxf(projected.size.y,projected.size.x*310.0/240.0)*1.18
	var e=Environment.new(); e.background_mode=Environment.BG_COLOR; e.background_color=Color("141417"); e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color=Color("c9c4bc"); e.ambient_light_energy=.65; cam.environment=e
	var light=DirectionalLight3D.new(); light.rotation_degrees=Vector3(-35,-35,0); light.light_energy=1.5; view.add_child(light)

func debug_page():
	var tools=c.developer_tools
	debug_money=null
	if not tools.available():
		apps.card(c.panel_body,"等待房主开放","房主按 F10，点「允许队员调试」后，你就可以在这里添加钱和物品、传送或调整移动。")
		return
	if c.game.authority and not c.game.practice:
		var room=apps.row(c.panel_body)
		apps.text(room,"队员调试  ·  "+("已开放" if tools.shared else "未开放"),16,apps.MUTED).vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		var toggle=apps.action(room,"关闭队员调试" if tools.shared else "允许队员调试",tools.toggle_share)
		toggle.name="DebugShare"
	var tabs=apps.row(c.panel_body)
	var sections=["补给","传送","角色","任务"]
	if tools.section not in sections: tools.section="补给"
	for section in sections:
		var tab=apps.action(tabs,section,debug_section.bind(section))
		tab.name="DebugTab"+section
		if section==tools.section: tab.theme_type_variation="PhonePrimary"
	match tools.section:
		"补给": debug_supplies()
		"传送": debug_travel()
		"角色": debug_character()
		"任务": DebugStory.new().mount(self)

func debug_section(section: String):
	c.developer_tools.teleport.status=""
	c.developer_tools.section=section
	open("debug",false)

func debug_supplies():
	var tools=c.developer_tools
	var wallet=apps.card(c.panel_body)
	var header=apps.row(wallet)
	apps.text(header,"个人钱包",19)
	debug_money=apps.text(header,"",19,apps.ACCENT)
	debug_money.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	var money=apps.row(wallet)
	for amount in tools.CASH:
		var cash=apps.action(money,"+ ¥"+str(amount),tools.grant.bind("money",amount))
		cash.name="DebugCash"+str(amount)
		cash.add_theme_stylebox_override("normal",apps.Glass.style("field",8))
	var bag=apps.card(c.panel_body)
	var title=apps.row(bag)
	apps.text(title,"随身背包",19)
	debug_count=apps.text(title,"",17,apps.ACCENT)
	debug_count.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	var picker=OptionButton.new()
	picker.name="DebugItem"; picker.fit_to_longest_item=false; picker.custom_minimum_size.y=44
	picker.add_theme_stylebox_override("normal",apps.Glass.style("field",10))
	picker.get_popup().max_size.y=400
	var items=tools.items()
	if tools.item not in items: tools.item=items[0]
	for key in items:
		picker.add_item(Catalog.title(key) if c.active else c.game.local_player.inventory.NAMES[key])
		picker.set_item_metadata(picker.item_count-1,key)
		if key==tools.item: picker.select(picker.item_count-1)
	picker.item_selected.connect(func(index):
		tools.item=picker.get_item_metadata(index)
		tools.receipt=""
		debug_values())
	bag.add_child(picker)
	var amounts=apps.row(bag)
	for count in (tools.AMOUNTS if c.active else [1]):
		var add=apps.action(amounts,"添加 "+str(count),debug_add.bind(count))
		add.name="DebugAdd"+str(count)
		add.add_theme_stylebox_override("normal",apps.Glass.style("field",8))
	debug_receipt=apps.text(c.panel_body,"",16,apps.Glass.GREEN)
	debug_values()

func debug_add(count: int):
	c.developer_tools.grant(c.developer_tools.item,count)

func debug_values():
	if not is_instance_valid(debug_money): return
	var tools=c.developer_tools
	debug_money.text=c.social.formatted()
	debug_count.text="持有  × "+str(c.campaign_inventory.cached_contents.get(tools.item,0))
	debug_receipt.text=tools.receipt if tools.receipt!="" else "只添加到自己的钱包和背包，随游戏进度保存。"

func debug_travel():
	var travel=c.developer_tools.teleport
	apps.text(c.panel_body,travel.status if not travel.status.is_empty() else "选择地点后传送；自动寻找附近可站立的位置。",16)
	var destinations=travel.destinations(c); var picker=OptionButton.new(); picker.name="TeleportDestination"; picker.custom_minimum_size.y=42; picker.size_flags_horizontal=Control.SIZE_EXPAND_FILL; picker.fit_to_longest_item=false
	for row in destinations:
		picker.add_item(row.title); picker.set_item_metadata(picker.item_count-1,row.key)
		if row.key==travel.selected: picker.select(picker.item_count-1)
	if not destinations.is_empty(): travel.selected=picker.get_item_metadata(picker.selected)
	picker.item_selected.connect(func(index): travel.selected=picker.get_item_metadata(index))
	c.panel_body.add_child(picker)
	var go=button("传送到所选地点",func(): c.developer_tools.travel(travel.selected)); go.name="TeleportGo"; go.disabled=destinations.is_empty(); c.panel_body.add_child(go)
	for item in [["地图标点","pin",travel.pin_point(c).is_finite()],["返回上次位置","back",travel.can_return(c)]]:
		var b=button("传送 · "+item[0],c.developer_tools.travel.bind(item[1])); b.disabled=not item[2]; c.panel_body.add_child(b)
	apps.text(c.panel_body,"仅限当前场景，地图标点按地面落点处理。",16,apps.MUTED)

func debug_character():
	var p=c.game.local_player
	for item in [["飞行",p.dev_flying,"fly"],["穿墙",p.dev_noclip,"noclip"],["第三人称",p.dev_third_person,"third"]]:
		var toggle=apps.action(c.panel_body,item[0]+"  ·  "+("开" if item[1] else "关"),c.developer_tools.act.bind(item[2]))
		toggle.name="Debug_"+item[2]
		if item[1]: toggle.theme_type_variation="PhonePrimary"
	apps.action(c.panel_body,"移速  × "+str(int(p.dev_speed)),c.developer_tools.act.bind("speed")).name="Debug_speed"
	apps.text(c.panel_body,"飞行：WASD 移动，空格上升，Ctrl 下降。",16,apps.MUTED)
	apps.action(c.panel_body,"生成 / 移除 Jacob（仅自己可见）",c.developer_tools.act.bind("jacob"))
func wifi_online() -> bool:
	return c.phone_power.wifi_online()
func wifi_connected() -> bool:
	return c.phone_power.wifi_connected()

func cellular_online() -> bool: return c.phone_power.cellular_online()

func online() -> bool:
	return c.phone_power.online()
func reserves_header(page: String) -> bool:
	return page in WIDE_APPS or page in ["call","terminal","inventory","fridge","pocket"] or (page=="tasks" and c.phone_facility.route_tasks_active())
func device_online(page: String) -> bool:
	if page=="gate_monitor": return c.five_day.evacuation.observation.connected(c.public,c.game.multiplayer.get_unique_id())
	if page=="monitor" and c.phone_facility.active(): return true # Local receiver, not a home camera
	if page=="spiderbot": return c.spiderbot.local_link()
	if page in ["monitor","terminal"]: return c.phone_power.household_link() or online()
	return online()
static func ending_controller_pending(view: Dictionary) -> bool:
	var robot=view.get("spiderbot",{}); var story=view.get("five_day",{})
	if not robot.get("owned",false) or not robot.get("destroyed",false) or int(story.get("version",0))!=2: return false
	return view.get("stage","") in ["intake","safe_night"] or (story.get("event","")=="E-02" and story.get("world",{}).get("evacuation",{}).get("boarded",false))
func device_offline():
	HomeLink.disconnected(self)
func time_text() -> String:
	var dial=c.home_lighting.dial
	if dial.moving and not c.phone_facility.active(): return dial.format_time(dial.minute_now())
	return story_time()

func story_time() -> String:
	return preload("res://scripts/campaign/phone_clock.gd").text(c.public,c.phone_facility.active(),float(c.game.state.get("elapsed",0)))

func device_status_text() -> String:
	var battery=c.phone_power.shown_percent()
	return "%s  ·  %s  ·  电量 %s%%"%[time_text(),settings.network_text(),battery]

func tick():
	if not pickup_page.is_empty():
		if c.phone_power.carried():
			var page=pickup_page; var sound=pickup_sound; pickup_page=""; open(page,sound)
		elif not c.phone_power.can_pickup() or Time.get_ticks_msec()>pickup_until: pickup_page=""
	if c.five_day.enabled(): c.five_day.phone_intro.tick(self)
	news.sync()
	if is_instance_valid(wide_clock): wide_clock.text=time_text()
	if c.modal_key!="handbook" or not c.panel.visible: return
	if is_instance_valid(status): status.text=time_text()
	if c.handbook.page in ["setup","lock"]: lock.tick(); return
	if c.handbook.page=="juxin": juxin.tick(); return
	if c.handbook.page=="stocks": exchange.update(apps); return
	if c.handbook.page=="news" and news.edition!=int(c.public.get("day",1)): open("news",false); return
	if c.handbook.page in ["news","terminal","monitor","gate_monitor","spiderbot"] and network_seen!=device_online(c.handbook.page):
		if c.handbook.page=="spiderbot" and not device_online("spiderbot"): c.spiderbot.leave()
		open(c.handbook.page,false); return
	if c.handbook.page=="settings":
		if settings.section=="security": lock.tick()
		settings.update(); settings.apply_screen(); return
	if c.handbook.page=="network": network.tick(); return
	# Do not rebuild a focused text field (including an unfinished IME composition)
	# when a network log, clock, or inventory update arrives.
	if c.handbook.page=="shop" and is_instance_valid(apps.market_shelf):
		if content_signature!=signature(): open("shop",false)
		else: apps.market_shelf.sync()
		return
	if c.handbook.page=="shop" and is_instance_valid(apps.shop_search) and apps.shop_search.has_focus(): return
	if c.handbook.page=="debug":
		if c.developer_tools.section=="任务" and content_signature!=signature():
			open("debug",false)
			return
		debug_values()
		return
	if c.handbook.page=="inventory":
		if c.campaign_inventory.contents()!=c.campaign_inventory.cached_contents:
			c.campaign_inventory.reconcile()
			var back=c.panel_body.get_node_or_null("PhoneAppHeader/PhoneBack")
			if back and kit_destination("inventory")=="pocket": back.tooltip_text="随身物品"
		refresh_inventory_detail(); return
	if c.handbook.page=="tasks" and c.phone_facility.route_tasks_active():
		var plan=c.panel_body.get_node_or_null("EvacuationDesk")
		if plan:
			var version=c.game.guidance.presentation_signature()
			if content_signature!=version:
				plan.refresh()
				content_signature=version
			return
	if c.game.get_viewport().gui_is_dragging(): return
	if content_signature!=signature() and c.handbook.page in ["shop","inventory","fridge","tasks","records","call","terminal","notifications","home","map","pocket"]:
		if c.handbook.page=="records" and c.phone_power.level()>0:
			var desk=c.panel_body.get_node_or_null("RecordDesk")
			if desk and not desk.track.is_empty(): return
		open(c.handbook.page,false)
