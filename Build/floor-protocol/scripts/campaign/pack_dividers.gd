extends HBoxContainer
## The tabs change which physical pockets are visible. A filtered index
## never becomes a slot number, even during Shift-click or a drag.
const Food=preload("res://scripts/campaign/food_catalog.gd")
const Ink=preload("res://scripts/registry_skin.gd")
const Pad=preload("res://scripts/pad_caps.gd")
const NAMES=["全部","补给","医疗","工具","随身件"]
const ALL=0
const MEDICAL=["aid","bandage","medicine","defibrillator","medical_kit","care_kit","care_dressing","care_water","clinic_crate","dirty_canvas"]
const PAPERS=["sealed_file","blueprint","paper_map","plate_rubbing","medical_record","medical_card","laundry_ticket","parcel","contaminated_parcel","cloth","dirty_laundry","clean_laundry","dirty_sheet","returned_coat","case","tapes","badge"]
var current=ALL
var tabs=[]
var scroll: ScrollContainer
var wheel: Label
var phone
var selected=StyleBoxFlat.new()
var normal=StyleBoxFlat.new()
var over=StyleBoxFlat.new()

static func section(item: String) -> int:
	if item.is_empty(): return ALL
	if item in Food.DEFINITIONS: return 1
	if item in MEDICAL: return 2
	if item.ends_with("_key") or item in PAPERS: return 4
	return 3

func install(sheet,holder: HBoxContainer):
	phone=sheet
	name="PackDividers"; holder.add_child(self)
	Pad.watch(refresh_device)
	size_flags_horizontal=SIZE_EXPAND_FILL
	add_theme_constant_override("separation",4)
	for box in [normal,selected,over]:
		box.set_content_margin_all(4.)
		box.set_corner_radius_all(2)
		box.content_margin_left=8; box.content_margin_right=8
	normal.bg_color=Color("0a1514a0")
	selected.bg_color=Color("edc38e"); selected.border_width_bottom=2; selected.border_color=Color("9d744a")
	over.bg_color=Color("435e52")
	var focus=StyleBoxFlat.new()
	focus.bg_color=Color.TRANSPARENT
	focus.set_border_width_all(2); focus.border_color=Ink.INK
	for index in NAMES.size():
		var b=Button.new()
		b.name="Section"+str(index); b.text=NAMES[index]
		b.custom_minimum_size=Vector2(62 if index!=4 else 75,34)
		b.focus_mode=FOCUS_ALL; b.mouse_default_cursor_shape=CURSOR_POINTING_HAND
		b.add_theme_font_override("font",Ink.BODY)
		b.add_theme_font_size_override("font_size",16)
		b.add_theme_stylebox_override("focus",focus)
		b.add_theme_stylebox_override("disabled",normal)
		b.add_theme_stylebox_override("pressed",selected)
		b.add_theme_color_override("font_pressed_color",Ink.BASE)
		b.add_theme_color_override("font_disabled_color",Color("919b94"))
		b.pressed.connect(choose.bind(index))
		tabs.append(b); add_child(b)

func refresh_device():
	if not is_instance_valid(wheel): return
	var c=phone.c
	var night=not c.active and c.game.guidance.campaign_facility()
	wheel.visible=night or (not Pad.active and c.active and c.public.get("stage","")=="home")
	wheel.text="十字↓ 换手　· " if night and Pad.active else "滚轮换手　· "

func choose(index: int):
	if not is_visible_in_tree() or index==current or tabs[index].disabled or get_viewport().gui_is_dragging(): return
	current=index
	scroll.scroll_vertical=0
	phone.c.game.sound.ui("tab",&"inventory")
	apply(phone.c.campaign_inventory,true)
	phone.refresh_inventory_detail()

# Only a deliberate opening (for example, from the notebook) should move
# the grid. A drag, a periodic stock refresh or the wheel must never do so.
func reveal(inv):
	var item=phone.selected_item
	var index=inv.order.find(item)
	var cell=phone.inventory_seal
	if item!="brass_seal":
		if item.is_empty() or index<0 or index>=phone.inventory_bag_slots.size(): return
		cell=phone.inventory_bag_slots[index]
	if current!=ALL and section(item)!=current: current=ALL
	var filter=current
	await get_tree().process_frame
	if not is_inside_tree(): return
	await get_tree().process_frame
	if is_visible_in_tree() and phone.selected_item==item and current==filter and cell.is_visible_in_tree() and not get_viewport().gui_is_dragging():
		scroll.ensure_control_visible(cell)

func apply(inv,select_first=false):
	if not is_instance_valid(phone.inventory_view) or not phone.inventory_view.visible: return
	refresh_device()
	var counts=[0,0,0,0,0]
	var seal=phone.inventory_seal
	var issued=inv.cached_contents.has("brass_seal")
	inv.set_slot(seal,"brass_seal" if issued else "",1 if issued else 0,-1,"shared")
	if issued:
		counts[ALL]+=1
		counts[section(seal.item)]+=1
	for key in inv.order:
		if key.is_empty(): continue
		counts[ALL]+=1; counts[section(key)]+=1
	if counts[current]==0: current=ALL
	for index in tabs.size():
		var b=tabs[index]
		var active=current==index
		b.disabled=counts[index]==0 and index!=ALL
		b.accessibility_name="%s · %d 格%s"%[NAMES[index],counts[index]," · 已选" if active else ""]
		b.add_theme_stylebox_override("normal",selected if active else normal)
		b.add_theme_stylebox_override("hover",selected if active else over)
		b.add_theme_color_override("font_color",Ink.BASE if active else Ink.INK)
		b.add_theme_color_override("font_hover_color",Ink.BASE if active else Color.WHITE)
	seal.visible=issued and (current==ALL or current==section(seal.item))
	var first=seal.item if seal.visible else ""
	var pinned=1 if seal.visible else 0
	var pages=maxi(18,ceili((inv.order.size()+pinned)/6.)*6)-pinned
	for cell in phone.inventory_bag_slots:
		cell.visible=cell.slot_index<pages if current==ALL else section(cell.item)==current
		if first.is_empty() and cell.visible and not cell.item.is_empty(): first=cell.item
	if phone.selected_item=="brass_seal":
		if not seal.visible: phone.selected_item=first
	elif select_first and (phone.selected_item not in inv.order or (current!=ALL and section(phone.selected_item)!=current)):
		phone.selected_item=first
