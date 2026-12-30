extends PanelContainer
## One local heads-up card. It owns the layout and motion, never the call
## state, read receipts or the destination behind a locked screen.
const Glass=preload("res://scripts/campaign/phone_glass_theme.gd")
const Avatar=preload("res://scripts/campaign/phone_avatar.gd")
const Receiver=preload("res://scripts/campaign/handset_call.gd")
const Caps=preload("res://scripts/pad_caps.gd")
const SIDE=46
const SOURCES={"juxin":"巨信","records":"记录与核验","terminal":"家庭","shop":"槐荫配送","news":"新闻","notifications":"通知中心"}
var title: Label
var preview: Label
var hint: Label
var skip: Button
var emblem: Control
var incoming=false
var vibration=0.

func build(phone,app: String,person: String,identity: String,call: bool):
	name="PhoneNotificationBanner"
	incoming=call
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	var skin=StyleBoxFlat.new()
	skin.bg_color=Color("142925f2") if call else Color("171e29f2")
	skin.set_corner_radius_all(22)
	skin.set_border_width_all(1); skin.border_color=Color("ffffff26")
	skin.shadow_color=Color("05091155"); skin.shadow_size=10; skin.shadow_offset=Vector2(0,4)
	skin.content_margin_left=15; skin.content_margin_right=13
	skin.content_margin_top=10; skin.content_margin_bottom=13
	add_theme_stylebox_override("panel",skin)
	var row=HBoxContainer.new(); row.add_theme_constant_override("separation",7); add_child(row)
	# One fixed aperture, including the badge and both vibration extremes.
	# A live 2x portrait can report a larger minimum on its first frame.
	var aperture=Control.new(); aperture.name="SourceAperture"; aperture.clip_contents=true
	aperture.custom_minimum_size=Vector2.ONE*(SIDE+12)
	aperture.size_flags_vertical=Control.SIZE_SHRINK_CENTER; row.add_child(aperture)
	emblem=Control.new(); emblem.name="SourceIcon"; aperture.add_child(emblem)
	emblem.position=Vector2.ONE*6; emblem.size=Vector2.ONE*SIDE; emblem.pivot_offset=emblem.size*.5
	source_icon(phone,app,person,identity)
	var copy=VBoxContainer.new(); copy.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	copy.add_theme_constant_override("separation",1); row.add_child(copy)
	var header=HBoxContainer.new(); header.add_theme_constant_override("separation",8); copy.add_child(header)
	var source="电话" if app=="phone" else str(SOURCES.get(app,"通知中心"))
	if identity=="team": source+=" · 队伍群聊"
	var origin=phone.apps.text(header,source+"  ·  刚刚",14,Glass.GREEN if call else Glass.MUTED)
	origin.name="NotificationSource"; single_line(origin)
	hint=phone.apps.text(header,"",14,Color("10251e") if call else Color("c8d9ec"))
	hint.name="OpenPhoneNotificationHint"; hint.autowrap_mode=TextServer.AUTOWRAP_OFF
	hint.size_flags_horizontal=Control.SIZE_SHRINK_END; hint.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	var pill=Glass.plate(Glass.GREEN if call else Color("ffffff12"),12).duplicate()
	pill.content_margin_left=10; pill.content_margin_right=10
	hint.add_theme_stylebox_override("normal",pill)
	skip=Button.new(); skip.name="SkipPhoneNotification"; skip.focus_mode=Control.FOCUS_NONE
	skip.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	Glass.circle(skip,"close"); skip.custom_minimum_size=Vector2(26,26)
	skip.add_theme_constant_override("icon_max_width",17)
	skip.add_theme_color_override("icon_normal_color",Color("d7e1eb"))
	header.add_child(skip)
	title=phone.apps.text(copy,"",18,Glass.INK); single_line(title)
	title.add_theme_font_override("font",Glass.emphasis())
	preview=phone.apps.text(copy,"",16,Color("dce4ee"))
	preview.max_lines_visible=3; preview.clip_text=true
	preview.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	preview.custom_minimum_size.y=20; preview.resized.connect(fit_preview)
	for child in find_children("*","Control",true,false): child.mouse_filter=Control.MOUSE_FILTER_IGNORE
	skip.mouse_filter=Control.MOUSE_FILTER_STOP
	Caps.watch(keys); keys()

func single_line(label: Label):
	label.autowrap_mode=TextServer.AUTOWRAP_OFF
	label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER; label.clip_text=true
	label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS

func keys():
	hint.text=Caps.label("Tab")+("  查看来电" if incoming else "  打开")
	skip.accessibility_name="静音并收起来电" if incoming else "收起通知"
	skip.tooltip_text=("" if Caps.active else "退格 · ")+skip.accessibility_name

func source_icon(phone,app: String,person: String,identity: String):
	var contact=identity.begins_with("npc:") or identity.begins_with("peer:") or identity=="team"
	if incoming: contact=not Receiver.CONTACTS[identity][2].is_empty()
	if contact:
		var frame=Control.new(); frame.size=emblem.size; frame.clip_contents=true
		emblem.add_child(frame)
		var avatar=Avatar.add(frame,phone.c,identity,person,SIDE)
		avatar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# A small app badge identifies a conversation without replacing its face.
	var extent=22 if contact else SIDE
	var tile=PanelContainer.new(); tile.name="NotificationSourceLogo"
	var receiver=app=="phone"
	var padding=roundi(extent*.24) if receiver else 2 if contact else 0
	tile.add_theme_stylebox_override("panel",Glass.plate(Glass.GREEN if receiver else Color("171e29"),extent if receiver else 7,padding))
	emblem.add_child(tile)
	tile.size=Vector2.ONE*extent
	if contact: tile.position=Vector2.ONE*(SIDE-extent+2)
	var picture=TextureRect.new(); picture.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.texture=Receiver.receiver_mark() if receiver else Glass.glyph(app,true)
	tile.add_child(picture)

func fit_preview():
	var lines=clampi(preview.get_line_count(),1,3)
	# Include the interline advance or Godot clips the last visible line.
	var height=lines*preview.get_line_height()+(lines-1)*preview.get_theme_constant("line_spacing")+2
	if not is_equal_approx(preview.custom_minimum_size.y,height):
		preview.custom_minimum_size.y=height; reset_size()

func pulse():
	var motion=create_tween().set_ignore_time_scale(true)
	motion.tween_method(shake,0.,1.,.72)

func shake(t: float):
	# Two short pulses. Keep the text, hit targets and camera stationary.
	var envelope=sin(PI*fmod(t*2.,1.))
	vibration=sin(t*TAU*10.)*envelope
	emblem.rotation=.18*vibration
	emblem.scale=Vector2.ONE*(1.+.08*envelope)
