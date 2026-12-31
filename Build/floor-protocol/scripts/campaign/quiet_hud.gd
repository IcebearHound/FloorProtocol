extends RefCounted
const Action=preload("res://scripts/action_ui.gd")
const Rain=preload("res://scripts/campaign/rain_rules.gd")
## Campaign exploration footer. Backpack and facility keep their full cells.

const InventorySkin = preload("res://scripts/campaign/inventory_skin.gd")
const RevealMillis = 1350
const SlotSide = 56
const Gap = 8
const RailWidth = 6 * SlotSide + 5 * Gap

var toast_pin: PanelContainer
var finder: Control
var reveal_until := 0
var occupied := InventorySkin.slot("normal").duplicate() as StyleBoxFlat
var equipped := InventorySkin.slot("normal").duplicate() as StyleBoxFlat
var clear_cell := InventorySkin.slot("normal").duplicate() as StyleBoxFlat
var revealed_cell := InventorySkin.slot("normal").duplicate() as StyleBoxFlat
var selected_empty := InventorySkin.slot("normal").duplicate() as StyleBoxFlat
var quiet_key := StyleBoxFlat.new()
var selected_key := StyleBoxFlat.new()

func _init():
	for cell in [occupied,equipped,revealed_cell,selected_empty]:
		cell.set_corner_radius_all(5)
		cell.shadow_color=Color("05070973")
		cell.shadow_size=5
	occupied.bg_color = Color("09111392")
	occupied.border_color = Color("e0d5c88a")
	equipped.bg_color = Color("37291af2")
	equipped.border_color = Color("ffc185")
	equipped.border_width_bottom=3
	clear_cell.bg_color = Color.TRANSPARENT
	clear_cell.set_border_width_all(0)
	revealed_cell.bg_color = Color("10141585")
	revealed_cell.border_color = Color("b5ada66b")
	revealed_cell.set_border_width_all(1)
	selected_empty.bg_color = Color("1c1b1ddb")
	selected_empty.border_color = Color("ffc185")
	selected_empty.set_border_width_all(1)
	selected_empty.border_width_bottom = 2
	for face in [quiet_key,selected_key]: face.set_corner_radius_all(3)
	quiet_key.bg_color = Color("091013f0")
	quiet_key.content_margin_left = 4
	quiet_key.content_margin_right = 4
	selected_key.bg_color = Color("ffc185")
	selected_key.content_margin_left = 4
	selected_key.content_margin_right = 4

func install(rail: HBoxContainer, buttons: Array, footer: Label):
	rail.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	rail.alignment=BoxContainer.ALIGNMENT_END
	rail.offset_left = -52 - RailWidth
	rail.offset_right = -52
	rail.offset_top = -65 - SlotSide
	rail.offset_bottom = -65
	rail.add_theme_constant_override("separation", Gap)
	rail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for b in buttons:
		b.custom_minimum_size = Vector2(SlotSide, SlotSide)
		b.size = b.custom_minimum_size
		b.key_number.position = Vector2(-2,-2)
		b.key_number.add_theme_font_size_override("font_size",15)
		b.key_number.custom_minimum_size.x=17
		b.key_number.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		b.item_image.offset_left = 6
		b.item_image.offset_right = -6
		b.item_image.offset_top = 6
		b.item_image.offset_bottom = -6
		b.quantity.offset_right = -4
		b.quantity.offset_bottom = -1
	layout_footer(footer)
	finder=preload("res://scripts/campaign/power_finder.gd").new()
	footer.add_child(finder)

func uninstall(rail: HBoxContainer, buttons: Array, footer: Label):
	reveal_until = 0
	if is_instance_valid(finder): finder.queue_free(); finder=null
	if is_instance_valid(toast_pin): toast_pin.queue_free(); toast_pin=null
	rail.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	rail.alignment=BoxContainer.ALIGNMENT_BEGIN
	rail.position = Vector2(908, 782)
	rail.add_theme_constant_override("separation", 6)
	for b in buttons:
		b.custom_minimum_size = Vector2(72, 72)
		b.size = b.custom_minimum_size
		b.item_image.offset_left = 8
		b.item_image.offset_right = -8
		b.item_image.offset_top = 7
		b.item_image.offset_bottom = -10
		b.quantity.offset_right = -8
		b.quantity.offset_bottom = -5
		b.show()
		b.quantity.visible=not b.quantity.text.is_empty()
		b.key_number.position = Vector2(5, 1)
		b.key_number.add_theme_font_size_override("font_size",13)
		b.key_number.custom_minimum_size.x=0
		b.key_number.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
		b.accessibility_name=""
		if is_instance_valid(b.task_marker):
			b.task_marker.offset_left=-27; b.task_marker.offset_right=-7
			b.task_marker.offset_top=7; b.task_marker.offset_bottom=27
		plain_keycap(b.key_number)
		b.remove_meta("quiet_hud_state")
		b.remove_meta("selected")
	footer.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)

func layout_footer(footer: Label):
	footer.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	footer.offset_left = -760
	footer.offset_right = -52
	footer.offset_top = -58
	footer.offset_bottom = -33
	footer.mouse_filter = Control.MOUSE_FILTER_IGNORE

func reveal(at: int):
	reveal_until = at + RevealMillis

# Anchor the one optional action to the paper cup. If the player turns
# to look at a friend, return the action to the footer until it is in shot.
func toast_at_table(c,footer: Label,diner: int) -> bool:
	var location=int(c.public.five_day.world.pizza.seats[str(diner)])
	var cups=c.five_day.pizza.drinks.cups
	if location<0 or location>=cups.size() or not is_instance_valid(cups[location]): return false
	var cup=cups[location]
	if not cup.is_visible_in_tree(): return false
	var camera=c.game.local_player.camera
	var target=cup.to_global(Vector3.UP*.223)
	if not camera.is_position_in_frustum(target): return false
	var point=camera.unproject_position(target)
	var view=footer.get_viewport_rect()
	if point.y>view.end.y*.77 or point.y<65. or point.x<72. or point.x>view.end.x-72.:return false
	if not is_instance_valid(toast_pin):
		toast_pin=PanelContainer.new(); toast_pin.name="RaiseCup"
		toast_pin.mouse_filter=Control.MOUSE_FILTER_IGNORE
		var frame=StyleBoxFlat.new()
		frame.bg_color=Color("171411eb")
		frame.set_corner_radius_all(4); frame.content_margin_left=9; frame.content_margin_right=11
		frame.content_margin_top=5; frame.content_margin_bottom=5
		toast_pin.add_theme_stylebox_override("panel",frame)
		var row=Action.hint(&"toast","F","举杯",23)
		var title=Label.new(); title.text="举杯"; title.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		title.mouse_filter=Control.MOUSE_FILTER_IGNORE
		Action.Registry.type(title,Action.Registry.BODY,17,Color("ffe2ba"))
		row.add_child(title)
		toast_pin.add_child(row)
		footer.add_child(toast_pin)
		toast_pin.draw.connect(_toast_stem)
	toast_pin.visible=true
	toast_pin.reset_size()
	toast_pin.position=(footer.get_global_transform_with_canvas().affine_inverse()*point-Vector2(toast_pin.size.x*.5,toast_pin.size.y+13)).round()
	return true

func _toast_stem():
	var tip=Vector2(toast_pin.size.x*.5,toast_pin.size.y)
	toast_pin.draw_colored_polygon(PackedVector2Array([tip+Vector2.LEFT*5,tip+Vector2.RIGHT*5,tip+Vector2.DOWN*5]),Color("ffc38e"))

func update(inv, held: String, held_slot: int, at: int, has_banner: bool, base_context: Dictionary):
	var diner=inv.c.game.local_player.peer_id
	var sitting=inv.c.active and inv.c.five_day.pizza.seated(diner)
	if not sitting and is_instance_valid(toast_pin): toast_pin.hide()
	var on_watch=inv.c.active and not inv.c.five_day.camp.operating(diner).is_empty()
	if sitting or on_watch: finder.hide()
	if on_watch:
		for button in inv.buttons: button.hide()
		inv.c.handbook.quickbar.text=""
		Action.draw_footer(inv.c.handbook.quickbar,[])
		return
	if sitting:
		for button in inv.buttons: button.hide()
		var leave=Action.cue(&"stand_up","Esc","Esc 起身","起身")
		var table=[leave]
		var anchored=false
		if inv.c.five_day.pizza.can_raise(diner):
			table.push_front(Action.cue(&"toast","F","F 举杯","举杯"))
			anchored=toast_at_table(inv.c,inv.c.handbook.quickbar,diner)
		if not anchored and is_instance_valid(toast_pin): toast_pin.hide()
		inv.c.handbook.quickbar.text="   ·   ".join(table.map(func(row): return row.label))
		Action.draw_footer(inv.c.handbook.quickbar,[leave] if anchored else table)
		return
	var consuming=inv.c.active and inv.c.nutrition_view.effects.has(diner)
	var expanded=at<reveal_until and not consuming
	for b in inv.buttons:
		# Collapse the *view*, never the slot array. Number keys retain
		# their saved positions; touching any one reveals the entire rail.
		b.visible = expanded or not b.item.is_empty()
		b.quantity.visible = not b.quantity.text.is_empty() and not (b.quantity.text=="1" and b.item in ["phone","flashlight"])
		var active: bool = b.slot_index == held_slot
		var empty_selected: bool = b.item.is_empty() and held == "none" and b.slot_index == inv.selected
		var state := ("empty-selected" if empty_selected else "empty-revealed" if expanded else "empty") if b.item.is_empty() else ("active" if active else "occupied")
		var announcement=b.tooltip_text if not b.item.is_empty() else "空快捷格 "+str(b.slot_index+1)
		if active: announcement+=" · 手中"
		if b.accessibility_name!=announcement: b.accessibility_name=announcement
		if is_instance_valid(b.task_marker) and b.task_marker.offset_top!=-2:
			b.task_marker.offset_left=-17; b.task_marker.offset_right=3
			b.task_marker.offset_top=-2; b.task_marker.offset_bottom=18
		if b.get_meta("quiet_hud_state", "") == state: continue
		b.set_meta("quiet_hud_state", state)
		b.add_theme_stylebox_override("normal", cell_style(state))
		var keycap: Label = b.key_number
		var chosen=active or empty_selected
		keycap.add_theme_stylebox_override("normal", selected_key if chosen else quiet_key)
		keycap.add_theme_color_override("font_color", Color("201713") if chosen else Color("e5d7c5"))
		keycap.add_theme_constant_override("outline_size", 0)
		keycap.reset_size()
	var context := base_context
	var player=inv.c.game.local_player
	var power=inv.c.phone_power
	var free_hint=inv.c.prompt.text.is_empty() and not inv.c.game.ui_block
	if held=="flashlight":
		if not inv.c.active and inv.c.game.hud.pursuit_key=="F":
			context=Action.cue(&"")
		elif free_hint:
			var switch_text="关手电" if player.flashlight else "开手电"
			context=Action.cue(&"light_toggle","F","F "+switch_text,switch_text)
		else: context=Action.cue(&"held","","手电筒","手电筒")
	elif held=="phone":
		context=Action.cue(&"") # Tab already describes the phone below.
	elif held_slot < 0 and held != "none" and inv.cached_contents.get(held,0) > 0:
		pass # The actual item in hand retains precedence over selected slot help.
	elif inv.quick[inv.selected] == "phone":
		context = Action.cue(&"phone","T","T 手机主页","主页") if has_banner and expanded and power.carried() else Action.cue(&"")
	elif inv.quick[inv.selected].is_empty():
		context = Action.cue(&"empty_hand","","空手","空手") if held == "none" and expanded else Action.cue(&"")
	if held=="none" and not expanded and free_hint and context.label.is_empty() and inv.cached_contents.get("flashlight",0)>0 and player.free_for_torch():
		context=Action.cue(&"light_toggle","F","F 取出并打开手电","取手电")
	if held=="phone" and not expanded and not has_banner and player.pocket_for_torch():
		context=Action.cue(&"light_toggle","F","F 取出并打开手电","取手电")
	var ordinary=not has_banner and power.carried()
	var phone := "Tab 查看通知" if has_banner else "Tab 打开手机"
	var phone_hint=Action.cue(&"phone_notifications" if has_banner else &"phone","Tab",phone,"通知" if has_banner else "手机")
	if held=="phone" and not has_banner and inv.c.handbook.phone.juxin.world_show:
		ordinary=false
		var share=inv.c.handbook.phone.juxin
		var withdraw="收回"+share.CODES[share.code_kind][0]
		phone="Tab "+withdraw
		phone_hint=Action.cue(&"phone","Tab",phone,withdraw)
	if power.dropped():
		phone="Tab 找手机"; phone_hint=Action.cue(&"phone","Tab",phone,"找手机")
	elif power.docked():
		if power.can_pickup():
			phone="Tab 取回手机"
			phone_hint=Action.cue(&"phone","Tab",phone,"取回手机")
		else:
			var location=power.dock_location()
			phone="Tab 随身物品 · 手机在"+location
			phone_hint=Action.cue(&"phone","Tab",phone,"随身物品 · "+location)
	var pushing=inv.c.active and is_instance_valid(player) and is_instance_valid(player.equipment) and player.equipment.push.active
	var walk=inv.c.public.get("five_day",{}).get("world",{}).get("rain",{}) if inv.c.active and not expanded and free_hint else {}
	var warning=Rain.hint(walk,diner)
	if held=="parcel" and inv.c.active and not consuming and inv.c.five_day.can_set_down_parcel():
		var world=inv.c.five_day
		context=Action.cue(&"") if world.counter_pickup.lifting(world) else Action.cue(&"drop","G","G 放下包裹","放下包裹")
	elif consuming or pushing: context=Action.cue(&"")
	elif not warning.is_empty():
		if walk.mode in ["listen","call"]:
			context=Action.cue(&"move","Ctrl",warning,"它还在听，停步或蹲行" if walk.mode=="listen" else "铃响就停，或蹲行")
		elif walk.mode=="rush" or walk.mode=="snatch" and walk.event==Rain.ASH:
			context=Action.cue(&"move","A|D",warning,"向侧面闪开")
		else:
			context=Action.cue(&"look_back","Alt",warning,"按住回望红伞")
		context.tint=Color("ffb781")
	elif inv.c.active and not expanded and is_instance_valid(player) and player.shoulder.applied and player.shoulder.can_turn(player):
		context=Action.cue(&"look_back","LMB","左键 转向身后","转身")
	elif inv.c.active and free_hint and not expanded and is_instance_valid(player) and player.shoulder.cue(player):
		context=Action.cue(&"look_back","Alt","按住 Alt 回望","按住回望")
	if not inv.c.active and held=="detector":
		context=Action.cue(&"")
		if player.emf_until<=0 and player.battery>=5 and not player.inventory.busy(player):
			context=Action.cue(&"use","Z","Z 扫描 · 消耗 5% 终端电量","扫描 −5%")
	var caption=str(context.label)
	var footer: Label=inv.c.handbook.quickbar
	footer.text=(caption+"   ·   " if not caption.is_empty() else "")+phone+"   ·   B 背包"
	var cues=[context] if not caption.is_empty() else []
	# Keep readback and the key bindings intact. Don't print Tab twice
	# when the instrument is already teaching it beside the actual goal.
	var on_dial=ordinary and inv.c.active and inv.c.instrument.mode=="phone" and inv.c.instrument.is_visible_in_tree() and inv.c.instrument.modulate.a>.9
	var busy=held=="powerbank" or consuming or pushing or has_banner or inv.c.paused or inv.c.failure
	var finding=finder.offer(power,player,expanded,busy)
	if inv.c.active and not power.dropped() and not finding and held!="powerbank" and (expanded or power.level()<=20. or power.docked()):
		var percent=power.shown_percent()
		phone_hint.value+=" %d%%"%percent
		phone_hint.label+="，电量 %d%%"%percent
		if power.level()<=20.:
			var charging=power.state().source=="bank" or (power.docked() and power.chargers_powered(inv.c.public))
			phone_hint.tint=Color("8ad7cf") if charging else Color("ff9075")
		cues.append(phone_hint)
	elif expanded or not on_dial:
		if ordinary and not expanded: phone_hint.value=""
		cues.append(phone_hint)
	cues.append(Action.cue(&"bag","B","B 背包","背包" if expanded else ""))
	if held not in ["","none"] and player.inventory.available(held,player) and context.get("id","")!=&"drop" and not consuming and not pushing and held!="parcel" and inv.can_drop(held):
		cues.push_front(Action.cue(&"drop","G","G 放下一件","放下" if expanded else ""))
		footer.text="G 放下   ·   "+footer.text
	Action.draw_footer(footer,cues)

func plain_keycap(keycap: Label):
	keycap.remove_theme_stylebox_override("normal")
	keycap.add_theme_color_override("font_color", Color("e5d7c5"))
	keycap.add_theme_constant_override("outline_size", 3)
	keycap.reset_size()

func cell_style(state: String) -> StyleBoxFlat:
	match state:
		"empty-selected": return selected_empty
		"empty-revealed": return revealed_cell
		"empty": return clear_cell
		"active": return equipped
	return occupied
