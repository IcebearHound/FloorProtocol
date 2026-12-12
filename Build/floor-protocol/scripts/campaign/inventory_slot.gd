extends Button
var inventory
var item=""
var slot_index=0
var kind="bag"
var was_dragged=false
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
	quantity.add_theme_color_override("font_color",Color("f4f0e5")); quantity.add_theme_color_override("font_outline_color",Color("101614"))
	quantity.add_theme_constant_override("outline_size",4)
func keycap(index: int):
	key_number=Label.new(); key_number.mouse_filter=Control.MOUSE_FILTER_IGNORE; key_number.position=Vector2(5,1)
	preload("res://scripts/registry_skin.gd").type(key_number,preload("res://assets/fonts/Oswald-Variable.ttf"),13,Color("#e5d7c5"))
	key_number.add_theme_constant_override("outline_size",3); key_number.text=str(index+1); add_child(key_number)
func show_item(texture: Texture2D,count: int):
	text=""; icon=null
	item_image.texture=texture; item_image.visible=texture!=null
	quantity.text=str(count) if texture!=null and count>0 else ""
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
	if item.is_empty() or kind=="storage": return null
	was_dragged=true
	inventory.c.game.sound.ui("move")
	var preview=TextureRect.new(); preview.texture=inventory.item_icon(item); preview.custom_minimum_size=Vector2(60,60); preview.expand_mode=TextureRect.EXPAND_IGNORE_SIZE; preview.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED; preview.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR; set_drag_preview(preview)
	return {"item":item,"kind":kind,"index":slot_index}
func _gui_input(event: InputEvent):
	if not event is InputEventMouseButton or not event.pressed or item.is_empty() or kind not in ["bag","quick"]: return
	if event.button_index==MOUSE_BUTTON_RIGHT:
		was_dragged=true; inventory.use(item); accept_event()
	elif event.button_index==MOUSE_BUTTON_LEFT:
		was_dragged=false
		if event.shift_pressed:
			was_dragged=true; inventory.quick_transfer(kind,slot_index); accept_event()
func _can_drop_data(_at: Vector2,data) -> bool:
	return data is Dictionary and data.get("item","") in inventory.contents() and kind in ["bag","quick"]
func _drop_data(_at: Vector2,data): inventory.assign(kind,slot_index,data)
