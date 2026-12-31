extends Button
const Registry=preload("res://scripts/registry_skin.gd")
const Pocket=preload("res://scripts/campaign/inventory_skin.gd")
# Short, physically distinguishable labels; the inspector keeps the full title.
const TAGS={"powerbank":"充电宝","food":"蔬菜汤","medicine":"恢复药","defibrillator":"起搏器","spiderbot":"机器狗","camera":"摄像头","water_cargo":"饮水箱","clinic_crate":"医疗箱","well_bypass":"电源模块","contaminated_parcel":"污染包裹","laundry_ticket":"取衣票","medical_record":"伤情记录","medical_card":"医疗卡","repair_stock":"固定配件","alley_module":"线路模块","repair_pliers":"电线钳","dirty_sheet":"待洗外套","returned_coat":"04外套","clean_laundry":"净衣物","dirty_laundry":"待洗衣物","muffin":"麦芬","pizza":"披萨","sandwich":"三明治","bread":"面包","blueprint":"检修图纸","window_boards":"应急板束","medical_kit":"医疗包","terminal":"值守终端","detector":"感应仪","lure":"录音机","hatch_brace":"备用横杆","hatch_bar":"横杆","battery":"电池","flashlight":"手电筒","fixed_alarm":"警报器","parcel":"包裹"}
var pocket=false
var highlighted=false
var tag=""
var inventory
var item=""
var slot_index=0
var kind="bag"
var was_dragged=false
var press_stack=[]
var key_number: Label
var item_image: TextureRect
var quantity: Label
var task_marker: Label
var task_hint=""
func _init():
	# Independent layers keep the icon centred as stack numbers change width.
	item_image=TextureRect.new(); item_image.name="ItemIcon"; add_child(item_image)
	item_image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	item_image.offset_left=8; item_image.offset_right=-8; item_image.offset_top=7; item_image.offset_bottom=-10
	item_image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE; item_image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	item_image.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR; item_image.mouse_filter=Control.MOUSE_FILTER_IGNORE
	quantity=Label.new(); quantity.name="Quantity"; add_child(quantity)
	quantity.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	quantity.offset_left=6; quantity.offset_right=-8; quantity.offset_top=4; quantity.offset_bottom=-5
	quantity.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT; quantity.vertical_alignment=VERTICAL_ALIGNMENT_BOTTOM
	quantity.mouse_filter=Control.MOUSE_FILTER_IGNORE
	quantity.add_theme_color_override("font_color",Color("f4f0e5")); quantity.add_theme_color_override("font_outline_color",Color("0e1420"))
	quantity.add_theme_constant_override("outline_size",4)
func keycap(index: int):
	key_number=Label.new(); key_number.mouse_filter=Control.MOUSE_FILTER_IGNORE; key_number.position=Vector2(5,1)
	preload("res://scripts/registry_skin.gd").type(key_number,preload("res://assets/fonts/Oswald-Variable.ttf"),13,Color("#e5d7c5"))
	key_number.add_theme_constant_override("outline_size",3); key_number.text=str(index+1); add_child(key_number)
# Pocket chrome is only installed on the backpack controls. The HUD,
# refrigerator and storage containers also use this slot script.
func line_pocket():
	pocket=true
	button_down.connect(func(): press_stack=[item,offered])
	mouse_default_cursor_shape=CURSOR_POINTING_HAND
	item_image.offset_top=6; item_image.offset_bottom=-25
	item_image.offset_left=12; item_image.offset_right=-12
	quantity.vertical_alignment=VERTICAL_ALIGNMENT_TOP
	quantity.offset_top=1; quantity.offset_right=-6
	quantity.add_theme_font_override("font",Registry.INDEX)
	if is_instance_valid(key_number):
		Registry.type(key_number,Registry.INDEX,16,Color("16222a"))
		key_number.add_theme_constant_override("outline_size",0)
		key_number.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		key_number.position=Vector2(1,0); key_number.size=Vector2(21,24)
	add_theme_stylebox_override("hover",Pocket.slot("rollover"))
	add_theme_stylebox_override("pressed",Pocket.slot("mark"))
	add_theme_stylebox_override("normal",Pocket.slot("belt" if kind=="quick" else "pocket"))

func mark(selected: bool):
	if selected==highlighted: return
	highlighted=selected
	add_theme_stylebox_override("normal",Pocket.slot("mark" if selected else "belt" if kind=="quick" else "pocket"))
	queue_redraw()

# Preview the selected object without painting its real icon/count into a
# second slot. A click still goes through Inventory.assign() at release.
var offered=""
var preview_icon: Texture2D
func offer(key: String):
	if offered==key: return
	offered=key
	preview_icon=inventory.item_icon(key) if not key.is_empty() else null
	if item.is_empty():
		accessibility_name="空快捷格 "+str(slot_index+1)
		if preview_icon: accessibility_name+="  ·  放入"+inventory.item_title(key)
	queue_redraw()

func previewing() -> bool:
	return item.is_empty() and preview_icon!=null and is_hovered() and not get_viewport().gui_is_dragging()

# Sorting and quick transfers repaint the same Button under a held mouse
# or pad cursor. An empty belt loop also has an identity: its offered stack.
func same_stack() -> bool:
	return press_stack.is_empty() or press_stack==[item,offered]

func take_click() -> bool:
	var valid=not was_dragged and same_stack()
	press_stack.clear()
	return valid

func _draw():
	if not pocket: return
	var brass=Color("efbd78")
	var mint=Color("b4d7bd")
	var strap=kind=="quick"
	if item.is_empty():
		if previewing():
			var box=preview_icon.get_size()
			box*=minf((size.y-26.)/box.y,(size.x-28.)/box.x)
			draw_texture_rect(preview_icon,Rect2(((size-box-Vector2(0,14))*.5).round(),box),false,Color(1.,1.,1.,.58))
			draw_string(Registry.BODY,Vector2(2,size.y-7),"放入",HORIZONTAL_ALIGNMENT_CENTER,size.x-4,15,mint)
		else:
			# A stitched mouth, not another control labelled "+".
			var seam=Vector2(7,size.y-10)
			draw_dashed_line(seam,Vector2(size.x-7,seam.y),Color("c2c3a944" if strap else "b8c2af26"),1.,3.)
	else:
		var ink=Color("f2ecdb")
		draw_rect(Rect2(1,size.y-24,size.x-2,23),brass if highlighted else Color("0e1514a1"))
		if highlighted: ink=Color("201e1b")
		draw_string(Registry.BODY,Vector2(2,size.y-6),tag,HORIZONTAL_ALIGNMENT_CENTER,size.x-4,16,ink)
	if strap:
		draw_rect(Rect2(1,1,21,23),brass if highlighted else mint if not item.is_empty() or previewing() else Color("a2ae9d"))
	if get_meta("in_hand",false):
		draw_rect(Rect2(size.x*.5-10,0,20,3),mint)

func show_item(texture: Texture2D,count: int):
	if pocket:
		var title=inventory.item_title(item) if not item.is_empty() else ""
		tag=TAGS.get(item,title)
		if tag.length()>5: tag=tag.left(4)+"…"
		queue_redraw()
	text=""; icon=null
	item_image.texture=texture; item_image.visible=texture!=null
	quantity.text=str(count) if texture!=null and count>(1 if pocket else 0) else ""
	quantity.visible=not quantity.text.is_empty()
	quantity.add_theme_font_size_override("font_size",16 if quantity.text.length()<=3 else 13 if quantity.text.length()<=5 else 11)
func show_task_reminder(hint: String):
	task_hint=hint
	if hint.is_empty():
		if is_instance_valid(task_marker): task_marker.hide()
		return
	if not is_instance_valid(task_marker):
		task_marker=Label.new(); task_marker.name="PhoneTaskReminder"; add_child(task_marker)
		task_marker.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		task_marker.offset_left=-27; task_marker.offset_right=-7; task_marker.offset_top=7; task_marker.offset_bottom=27
		task_marker.text="!"; task_marker.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; task_marker.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		task_marker.mouse_filter=Control.MOUSE_FILTER_IGNORE
		task_marker.add_theme_font_size_override("font_size",16)
		task_marker.add_theme_color_override("font_color",Color("20190d"))
		task_marker.add_theme_constant_override("outline_size",0)
		var badge=StyleBoxFlat.new(); badge.bg_color=Color("ffd277"); badge.border_color=Color("503e20")
		badge.set_border_width_all(1); badge.set_corner_radius_all(10)
		task_marker.add_theme_stylebox_override("normal",badge)
	task_marker.show()
func _get_drag_data(_at: Vector2):
	if item.is_empty() or kind in ["storage","shared"]: return null
	if pocket and (was_dragged or not same_stack()): return null
	was_dragged=true
	inventory.c.game.sound.ui("move")
	var preview=TextureRect.new(); preview.texture=inventory.item_icon(item); preview.custom_minimum_size=Vector2(60,60); preview.expand_mode=TextureRect.EXPAND_IGNORE_SIZE; preview.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED; preview.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR; set_drag_preview(preview)
	return {"item":item,"kind":kind,"index":slot_index}
func _gui_input(event: InputEvent):
	if pocket and event.is_action_pressed(&"ui_accept"): was_dragged=false
	if not event is InputEventMouseButton or not event.pressed or kind not in ["bag","quick"]: return
	if item.is_empty():
		if event.button_index==MOUSE_BUTTON_LEFT: was_dragged=event.shift_pressed
		return
	if event.button_index==MOUSE_BUTTON_RIGHT:
		was_dragged=true
		if not pocket or inventory.has_inventory_use(item): inventory.use(item)
		accept_event()
	elif event.button_index==MOUSE_BUTTON_LEFT:
		was_dragged=false
		if event.shift_pressed:
			was_dragged=true; inventory.quick_transfer(kind,slot_index); accept_event()
func _can_drop_data(_at: Vector2,data) -> bool:
	return data is Dictionary and data.get("item","") in inventory.contents() and kind in ["bag","quick"]
func _drop_data(_at: Vector2,data): inventory.assign(kind,slot_index,data)
