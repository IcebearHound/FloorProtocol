extends RefCounted
## Semantic action glyphs, separate from item illustration and gameplay signals.
## Presentations call bind with explicit IDs; never infer function from localized text.
const Registry=preload("res://scripts/registry_skin.gd")
const Pad=preload("res://scripts/pad_caps.gd")
const Paths=preload("res://scripts/action_glyph_paths.gd")
const KEY_COLOR=Color("#eee8de")
const GLYPH_TINT=Color("#e8e3db")
const DEFAULT_SIZE=Vector2(44,44)
const SYMBOLS={
	&"back":"MediumArrow-Left", &"continue":"MediumArrow-Right", &"close":"Cross", &"confirm":"Tick",
	&"settings":"Gear", &"help":"Question", &"info":"Info", &"warning":"Exclamation", &"exit":"Exit",
	&"home":"Home", &"shop":"Cart", &"lock":"Locker-Locked", &"unlock":"Locker-Unlocked",
	&"pause":"Pause", &"play":"Play", &"replay":"Repeat-Right", &"talk":"TalkBubble",
	&"sound_on":"Sound-Three", &"sound_off":"Sound-None", &"share":"ShareLink",
}
const LABELS={
	&"look_back":"按住回望",
	&"equip":"拿在手里", &"held":"手中", &"stow":"收起", &"later":"稍后", &"back":"返回", &"close":"关闭",
	&"cancel":"取消", &"drop":"放下", &"delete":"删除", &"continue":"继续", &"confirm":"确认",
	&"details":"操作说明", &"hide_details":"收起说明", &"bag":"背包", &"phone":"打开手机",
	&"phone_notifications":"查看通知", &"controller":"接入操控", &"exit_control":"退出操控",
	&"light_on":"开灯", &"light_off":"关灯", &"light_toggle":"开关手电筒", &"jump":"跳跃", &"alarm_on":"打开警报", &"alarm_off":"关闭警报",
	&"level_view":"减弱翻滚", &"repair":"检修", &"retrieve":"取回", &"move":"移动", &"steer":"转向",
	&"deploy":"部署", &"charge":"连接充电", &"read":"查看原件", &"use":"使用", &"eat":"食用",
	&"drink":"饮用", &"soup":"喝汤", &"give":"交给附近同伴", &"transfer":"移到另一栏",
	&"mouse_left":"鼠标左键", &"mouse_right":"鼠标右键", &"empty_hand":"空手", &"empty_slot":"空快捷格",
	&"track":"追踪", &"open":"打开", &"expand":"展开", &"collapse":"收起", &"undo":"撤销",
	&"inspect":"查看", &"record":"录制", &"pin":"标记", &"mute_mic":"关闭麦克风", &"mic":"打开麦克风",
	&"signal":"已连接", &"signal_off":"连接断开", &"battery":"电量",
	&"settings":"设置", &"help":"帮助", &"info":"详情", &"warning":"警报", &"exit":"退出",
	&"home":"主页", &"shop":"商店", &"lock":"锁定", &"unlock":"解锁", &"pause":"暂停", &"play":"播放",
	&"replay":"重播", &"talk":"通话", &"sound_on":"开启声音", &"sound_off":"关闭声音", &"share":"分享",
}
const CANCEL_CUES=[&"stow",&"later",&"back",&"cancel",&"close",&"hide_details",&"collapse",&"exit",&"exit_control"]
static var glyphs: Dictionary={}

static func name_for(id: StringName) -> String:
	return str(LABELS.get(id,""))

static func glyph(id: StringName) -> Texture2D:
	if glyphs.has(id): return glyphs[id]
	if SYMBOLS.has(id):
		glyphs[id]=load("res://assets/ui/library_icons/"+SYMBOLS[id]+".svg")
	elif Paths.PATHS.has(str(id)):
		var svg='<svg xmlns="http://www.w3.org/2000/svg" width="72" height="72" viewBox="0 0 24 24"><g fill="none" stroke="#fff" stroke-width="1.65" stroke-linecap="round" stroke-linejoin="round">'+Paths.PATHS[str(id)]+'</g></svg>'
		var image=Image.new()
		if image.load_svg_from_string(svg)!=OK: return null
		glyphs[id]=ImageTexture.create_from_image(image)
	return glyphs.get(id) as Texture2D

static func bind(button: Button,id: StringName,label: String="",caption: Label=null,minimum: Vector2=DEFAULT_SIZE,glyph_px: int=24,key: String="") -> bool:
	var texture=glyph(id)
	var title=label if not label.is_empty() else name_for(id)
	# A typo cannot erase an existing readable control.
	if texture==null or title.is_empty(): return false
	var old_caption=_caption_for(button)
	if old_caption!=caption and button.has_focus(): _focus_lost(button)
	button.set_meta("action_id",id)
	button.set_meta("action_focus_caption",weakref(caption) if is_instance_valid(caption) else null)
	if not button.has_meta("ui_cue") or button.get_meta("action_owns_cue",false):
		button.set_meta("ui_cue","cancel" if id in CANCEL_CUES else "confirm")
		button.set_meta("action_owns_cue",true)

	button.text=key # Only an explicit key, never the action name.
	button.icon=texture
	button.expand_icon=true
	button.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER if key.is_empty() else HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_constant_override("icon_max_width",glyph_px)
	button.custom_minimum_size=button.custom_minimum_size.max(minimum)
	describe(button,title)
	return true

static func show_title(button: Button):
	button.text=button.accessibility_name
	button.tooltip_text=""
	if button.has_focus(): _focus_lost(button)
	button.icon_alignment=HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_constant_override("icon_max_width",20)
	button.add_theme_font_size_override("font_size",17)

static func describe(button: Button,title: String):
	# A slot can adopt the same focus/accessibility strategy without changing
	# its item illustration or making a tooltip an activation.
	button.tooltip_text=title
	button.accessibility_name=title
	if not button.has_meta("action_focus_bound"):
		button.set_meta("action_focus_bound",true)
		button.focus_entered.connect(_focus_entered.bind(button),CONNECT_DEFERRED)
		button.focus_exited.connect(_focus_lost.bind(button))
		button.visibility_changed.connect(_visibility_changed.bind(button))
		button.tree_exiting.connect(_focus_lost.bind(button))
		button.mouse_entered.connect(_pointer_entered.bind(button))
		button.mouse_exited.connect(_focus_entered.bind(button),CONNECT_DEFERRED)
	if button.disabled: _focus_lost(button)
	elif button.has_focus(): _focus_entered(button)

static func _pointer_entered(button: Button):
	if not is_instance_valid(_caption_for(button)): _focus_lost(button)

static func _caption_for(button: Button) -> Label:
	var ref=button.get_meta("action_focus_caption",false)
	return ref.get_ref() as Label if ref is WeakRef else null

static func _focus_entered(button: Button):
	if not button.is_inside_tree() or not button.is_visible_in_tree() or not button.has_focus() or button.disabled or button.accessibility_name.is_empty(): return
	var caption=_caption_for(button)
	if is_instance_valid(caption):
		caption.set_meta("action_focus_owner",button.get_instance_id())
		caption.text=button.accessibility_name
		return
	# Pointing controls already get the original native pointer tooltip.
	if button.is_hovered() or button.text==button.accessibility_name: return
	var bubble=_focus_bubble(button.get_viewport())
	var line=bubble.get_node("ActionName") as Label
	line.text=button.accessibility_name
	var width=line.get_theme_font("font").get_multiline_string_size(line.text).x
	line.custom_minimum_size.x=clampf(width+4,56,350)
	bubble.set_meta("action_focus_owner",button.get_instance_id())
	bubble.show()
	bubble.reset_size()
	var rect=button.get_viewport_rect()
	var at=button.get_global_transform_with_canvas()*Vector2(button.size.x*.5,0)
	var below=button.get_global_transform_with_canvas()*Vector2(button.size.x*.5,button.size.y)
	var ext=bubble.get_combined_minimum_size()
	var high=at.y-ext.y-7
	var target=Vector2(at.x-ext.x*.5,high if high>rect.position.y+8 else below.y+7)
	bubble.position=target.clamp(rect.position+Vector2(8,8),(rect.end-ext-Vector2(8,8)).max(rect.position+Vector2(8,8)))

static func _focus_lost(button: Button):
	var caption=_caption_for(button)
	if is_instance_valid(caption) and caption.get_meta("action_focus_owner",0)==button.get_instance_id():
		caption.text=""
		caption.remove_meta("action_focus_owner")
	if not button.is_inside_tree(): return
	var layer=button.get_viewport().get_node_or_null("ActionFocusLayer")
	if is_instance_valid(layer):
		var bubble=layer.get_node("ActionFocusCaption") as Control
		if bubble.get_meta("action_focus_owner",0)==button.get_instance_id(): bubble.hide()

static func _visibility_changed(button: Button):
	if not button.is_visible_in_tree(): _focus_lost(button)

static func _focus_bubble(viewport: Viewport) -> PanelContainer:
	var layer=viewport.get_node_or_null("ActionFocusLayer")
	if is_instance_valid(layer): return layer.get_node("ActionFocusCaption")
	layer=CanvasLayer.new()
	layer.name="ActionFocusLayer"
	layer.layer=125
	viewport.add_child(layer)
	var bubble=PanelContainer.new()
	bubble.name="ActionFocusCaption"
	bubble.mouse_filter=Control.MOUSE_FILTER_IGNORE
	bubble.add_theme_stylebox_override("panel",_key_surface(10,4))
	layer.add_child(bubble)
	var label=Label.new()
	label.name="ActionName"
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	label.custom_minimum_size.x=56
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	Registry.type(label,Registry.BODY,14,KEY_COLOR)
	bubble.add_child(label)
	return bubble

static func _key_surface(horizontal: int=4,vertical: int=1) -> StyleBoxFlat:
	var face=StyleBoxFlat.new()
	face.bg_color=Color("#171a1de8")
	face.border_color=Color("#585758")
	face.set_border_width_all(1)
	face.set_corner_radius_all(4)
	face.content_margin_left=horizontal; face.content_margin_right=horizontal
	face.content_margin_top=vertical; face.content_margin_bottom=vertical
	return face

# Cached footers, the cup and the map's gesture legend can remain on screen
# across a device change. Only these controls change; the cue records do not.
class HintRow extends HBoxContainer:
	# The rain-walk cue has two desktop shortcuts for one shoulder look.
	# Keep both in the source and restore the pair on a device change.
	var desktop_alias: Array[Control]=[]
	var title: String
	var binding: String
	func refresh():
		var printed=Pad.label(binding)
		accessibility_name=printed+title.substr(binding.length()) if not binding.is_empty() and title.begins_with(binding+" ") else title
		var field_pad=Pad.active and not Pad.cursor
		for control in desktop_alias: control.visible=not field_pad
		if field_pad:
			if not desktop_alias.is_empty():
				accessibility_name=title.replace("中键或 Alt"," R3") if "中键或 Alt" in title else "按住 R3 "+title.trim_prefix("按住")
			elif binding=="中键" and get_meta("action_id")==&"look_back": accessibility_name="按住 R3 回望"
			elif binding=="Ctrl": accessibility_name=Pad.instruction(accessibility_name)
		tooltip_text=accessibility_name

class LiveCap extends MarginContainer:
	var binding: String
	var source: String
	var keyboard: Control
	func _ready():
		Pad.watch(refresh)
		refresh()
	func refresh():
		keyboard.visible=Pad.token(binding).is_empty()
		custom_minimum_size=Vector2.ZERO if keyboard.visible else Vector2(28,25)
		accessibility_name=source if keyboard.visible else Pad.label(binding)
		queue_redraw()
	func _draw():
		Pad.draw(self,Rect2(Vector2.ZERO,size),binding,KEY_COLOR)

static func hint(id: StringName,key: String="",label: String="",glyph_px: int=20) -> HBoxContainer:
	var row=HintRow.new()
	row.mouse_filter=Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation",5)
	row.set_meta("action_id",id)
	row.title=label if not label.is_empty() else name_for(id)
	row.binding=key
	if not key.is_empty(): Pad.watch(row.refresh)
	if not key.is_empty():
		var joiner="+" if key.contains("+") else "|" if key.contains("|") else ""
		var keys=key.split(joiner,false) if not joiner.is_empty() else PackedStringArray([key])
		for index in keys.size():
			if index>0:
				var separator=Label.new()
				separator.text="+" if joiner=="+" else "/"
				separator.mouse_filter=Control.MOUSE_FILTER_IGNORE
				separator.size_flags_vertical=Control.SIZE_SHRINK_CENTER
				Registry.type(separator,Registry.BODY,11,GLYPH_TINT)
				row.add_child(separator)
			var cap=keycap(keys[index])
			# This one action really accepts either MMB or Alt. Do not
			# globally reinterpret MMB (e.g. a map gesture) as R3.
			if id==&"look_back" and keys[index]=="中键": cap.binding="Alt"
			row.add_child(cap)
		if id==&"look_back" and key=="中键|Alt":
			row.desktop_alias.assign([row.get_child(1),row.get_child(2)])
	row.refresh()
	var texture=glyph(id)
	if texture!=null:
		var image=TextureRect.new()
		image.texture=texture
		image.custom_minimum_size=Vector2(glyph_px,glyph_px)
		image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		image.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		image.mouse_filter=Control.MOUSE_FILTER_IGNORE
		image.modulate=GLYPH_TINT
		row.add_child(image)
	return row

static func keycap(key: String) -> Control:
	var cap=LiveCap.new()
	cap.mouse_filter=Control.MOUSE_FILTER_IGNORE
	cap.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	cap.binding=key
	cap.source=key
	cap.keyboard=_keyboard_cap(key)
	cap.add_child(cap.keyboard)
	return cap

static func _keyboard_cap(key: String) -> Control:
	if key in ["LMB","RMB"]:
		var icon=TextureRect.new()
		icon.texture=glyph(&"mouse_left" if key=="LMB" else &"mouse_right")
		icon.custom_minimum_size=Vector2(20,20)
		icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		icon.mouse_filter=Control.MOUSE_FILTER_IGNORE
		return icon
	var cap=Label.new()
	cap.text=key
	cap.custom_minimum_size=Vector2(20,20)
	cap.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	cap.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	cap.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	cap.mouse_filter=Control.MOUSE_FILTER_IGNORE
	Registry.type(cap,Registry.BODY,12,KEY_COLOR)
	cap.add_theme_stylebox_override("normal",_key_surface())
	return cap

static func cue(id: StringName,key: String="",label: String="",value: String="") -> Dictionary:
	return {"id":id,"key":key,"label":label if not label.is_empty() else name_for(id),"value":value}

# Keys and glyphs share a single short scrim over pale walls and the torch.
# The anchor spans almost half the screen; draw only behind occupied width.
static func _footer_backing(row: HBoxContainer):
	var width=row.get_combined_minimum_size().x
	if width<=0: return
	preload("res://scripts/campaign/field_ink.gd").shade(row,Rect2(row.size.x-width,3,width,row.size.y-6))

static func draw_footer(footer: Label,cues: Array):
	# Keep the existing Label and readback text interface for callers, but only
	# the icon/keys/value row is drawn. Child row never participates in gameplay input.
	if footer.get_meta("action_footer_cues",[])==cues: return
	footer.set_meta("action_footer_cues",cues.duplicate(true))
	var row=footer.get_node_or_null("ActionHints") as HBoxContainer
	if row==null:
		row=HBoxContainer.new()
		row.name="ActionHints"
		row.draw.connect(_footer_backing.bind(row))
		row.alignment=BoxContainer.ALIGNMENT_END
		row.add_theme_constant_override("separation",14)
		row.mouse_filter=Control.MOUSE_FILTER_IGNORE
		footer.add_child(row)
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var ink=footer.self_modulate; ink.a=0.0; footer.self_modulate=ink
	for node in row.get_children():
		row.remove_child(node); node.queue_free()
	for data in cues:
		var part=hint(data.id,data.get("key",""),data.label,22)
		for control in part.get_children():
			if control is LiveCap:
				if control.keyboard is Label:
					control.keyboard.add_theme_font_size_override("font_size",14)
					control.keyboard.custom_minimum_size.x=22
				elif data.has("tint"): control.keyboard.modulate=data.tint
			elif control is TextureRect and data.has("tint"):
				control.modulate=data.tint
		var value=str(data.get("value",""))
		if not value.is_empty():
			var label=Label.new(); label.text=value
			label.mouse_filter=Control.MOUSE_FILTER_IGNORE
			label.size_flags_vertical=Control.SIZE_SHRINK_CENTER
			Registry.type(label,Registry.BODY,16,data.get("tint",KEY_COLOR))
			part.add_child(label)
		row.add_child(part)
	row.queue_redraw()
