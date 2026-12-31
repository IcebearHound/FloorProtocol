extends HBoxContainer
## Commands in the canvas lid: no hit boxes over the item grid or the live
## receipt. Sorting never equips, uses, drops, or rebinds an owned stack.
const Style=preload("res://scripts/campaign/inventory_skin.gd")
const Pad=preload("res://scripts/pad_caps.gd")
const Action=preload("res://scripts/action_ui.gd")
const Ink=preload("res://scripts/registry_skin.gd")
var phone
var transfer:Button
var fold:Button
var target:Label
var stamp:Label
var stroke:Tween
var gestures=Label.new()
var double_item=""

func mount(sheet,head:HBoxContainer):
	phone=sheet
	name="LidCommands"
	add_theme_constant_override("separation",11)
	size_flags_vertical=SIZE_SHRINK_CENTER
	head.add_child(self)
	Ink.type(gestures,Ink.BODY,16,Ink.WARM)
	gestures.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	gestures.mouse_filter=MOUSE_FILTER_IGNORE
	add_child(gestures)
	transfer=button("MoveStack","Q",162,move_stack)
	fold=button("GroupStacks","F",148,arrange)
	target=transfer.get_node("Centre/Legend/Verb")
	stamp=fold.get_node("Centre/Legend/Verb")
	Pad.watch(captions)

func button(id:String,key:String,span:int,action:Callable) -> Button:
	var b=Button.new()
	b.name=id
	b.custom_minimum_size=Vector2(span,40)
	b.mouse_default_cursor_shape=CURSOR_POINTING_HAND
	b.pressed.connect(action)
	for state in ["normal","pressed","hover","focus","disabled"]:
		b.add_theme_stylebox_override(state,Style.slot({"normal":"tool","hover":"rollover","pressed":"mark","disabled":"pocket"}.get(state,"focus")))
	add_child(b)
	var centre=CenterContainer.new()
	centre.name="Centre"
	centre.mouse_filter=MOUSE_FILTER_IGNORE
	b.add_child(centre)
	centre.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var legend=HBoxContainer.new()
	legend.name="Legend"
	legend.mouse_filter=MOUSE_FILTER_IGNORE
	legend.add_theme_constant_override("separation",9)
	centre.add_child(legend)
	legend.add_child(Action.keycap(key))
	var caption=Label.new()
	caption.name="Verb"
	Ink.type(caption,Ink.BODY,18,Ink.INK)
	caption.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	legend.add_child(caption)
	return b

func captions():
	if not is_instance_valid(fold): return
	gestures.visible=not Pad.active and not gestures.text.is_empty()
	transfer.accessibility_name=target.text+" · "+Pad.label("Q")
	fold.accessibility_name=stamp.text+" · "+Pad.label("F")

func show_gestures(selected:bool,has_use:bool,waiting:bool):
	var text=""
	if selected and not waiting:
		text="E / T 拿取"
		if has_use:
			text="E 使用　·　T 拿取" if phone.selected_item in phone.c.campaign_inventory.quick else "双击 / E 使用　·　T 拿取"
	gestures.text=text
	gestures.visible=not Pad.active and not text.is_empty()

func reflect():
	if not is_instance_valid(fold): return
	var inv=phone.c.campaign_inventory
	var selected=phone.selected_item
	var strapped=not selected.is_empty() and selected in inv.quick
	var full=not strapped and inv.quick.find("")<0
	var undo=inv.can_undo()
	var no_room=strapped and not inv.can_receive()
	target.text="背包已满" if no_room else "收回背包" if strapped else "快捷栏已满" if full else "放入快捷栏"
	transfer.disabled=full or no_room or selected.is_empty() or not inv.cached_contents.has(selected)
	fold.disabled=not undo and inv.organized()==inv.order
	stamp.text="撤销整理" if undo else "已整理" if fold.disabled else "分类整理"
	for b in [transfer,fold]:
		b.get_child(0).modulate=Color("a9b8b5d4") if b.disabled else Color("b6f0db") if b==fold and undo else Color.WHITE
	captions()

func available() -> bool:
	return is_visible_in_tree() and phone.c.panel.visible and not get_viewport().gui_is_dragging() and phone.c.modal_key=="handbook" and phone.c.handbook.page=="inventory" and not phone.inventory_inspection.enlarged

func move_stack():
	if not available() or transfer.disabled: return
	var inv=phone.c.campaign_inventory
	var selected=phone.selected_item
	if selected.is_empty() or selected not in inv.contents(): return
	var from_quick=selected in inv.quick
	inv.quick_transfer("quick" if from_quick else "bag",inv.quick.find(selected) if from_quick else inv.order.find(selected))
	phone.refresh_inventory_detail()
	if from_quick: phone.dividers.reveal(inv)

func arrange():
	if not available() or fold.disabled: return
	var inv=phone.c.campaign_inventory
	var before=inv.order.duplicate()
	if not inv.arrange(): return
	phone.dividers.current=0
	phone.dividers.apply(inv)
	phone.dividers.scroll.scroll_vertical=0
	phone.refresh_inventory_detail()
	phone.dividers.reveal(inv)
	# Tuck each changed icon into the canvas. Keep drag and focus rectangles
	# stationary, even on a second press before the first tuck settles.
	if stroke: stroke.kill()
	stroke=null
	var wait=0.
	for cell in phone.inventory_bag_slots:
		var icon=cell.item_image
		icon.scale=Vector2.ONE
		if cell.item.is_empty() or (cell.slot_index<before.size() and before[cell.slot_index]==cell.item): continue
		icon.pivot_offset=icon.size*.5
		icon.scale=Vector2(.78,.78)
		if not stroke: stroke=create_tween().set_parallel()
		stroke.tween_property(icon,"scale",Vector2.ONE,.15).set_delay(wait).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		wait=minf(.09,wait+.012)

# Only the native second press can request use. Wait for the button's
# release so dragging a stack never uses it, even after a quick first click.
func press_slot(slot:Button,event:InputEvent):
	if not (event is InputEventMouseButton or event is InputEventKey) or not event.is_pressed(): return
	double_item=""
	if not event is InputEventMouseButton or event.button_index!=MOUSE_BUTTON_LEFT or not event.double_click: return
	if Pad.active or event.ctrl_pressed or event.shift_pressed or event.alt_pressed or event.meta_pressed: return
	if slot.item==phone.selected_item: double_item=slot.item

func select_slot(slot:Button):
	var use_item=not double_item.is_empty() and double_item==slot.item
	double_item=""
	if slot.was_dragged or not available(): return
	phone.selected_item=slot.item
	phone.refresh_inventory_detail()
	if use_item and phone.inventory_use.visible and not phone.inventory_use.disabled:
		phone.inventory_use.pressed.emit()

func activate(hold_only:bool):
	if not available() or phone.inventory_inspection.turning or not phone.c.game.pointer.focused: return
	var inv=phone.c.campaign_inventory
	var item=phone.selected_item
	if item.is_empty() or item not in inv.contents(): return
	# Refresh against live health, power and handling time, not the previous
	# frame's caption. A cooling-down Use is never an implicit equip.
	phone.refresh_inventory_detail()
	var use=phone.inventory_use
	if use.visible and use.disabled: return
	if use.visible and not hold_only: use.pressed.emit()
	else: inv.take_in_hand(item)

func key_input(event:InputEvent) -> bool:
	if not event is InputEventKey or not event.pressed or event.alt_pressed or event.ctrl_pressed or event.meta_pressed or event.shift_pressed: return false
	var code=event.physical_keycode if event.physical_keycode else event.keycode
	if code not in [KEY_E,KEY_T,KEY_F,KEY_Q]: return false
	if event.echo or not available(): return true
	match code:
		KEY_E,KEY_T: activate(code==KEY_T)
		KEY_F: arrange()
		KEY_Q: move_stack()
	return true

func _exit_tree():
	# The inventory grid survives the app header when the phone is put away.
	if stroke and stroke.is_running():
		stroke.kill()
		for cell in phone.inventory_bag_slots:
			if is_instance_valid(cell): cell.item_image.scale=Vector2.ONE
