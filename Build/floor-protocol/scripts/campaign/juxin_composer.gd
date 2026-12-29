extends VBoxContainer
## Edits belong to a conversation, not to the currently visible keyboard.
## Only a matching delivery acknowledgement can discard a draft.
const Glass=preload("res://scripts/campaign/phone_glass_theme.gd")
var a
var entry: LineEdit
var send: Button
var status: Label
var extras: Control
var gift: Control
var giver: Button
var face: Button
var available=false
var peer=0

func mount(apps,parent: Control):
	a=apps
	if a.contact!="team": peer=int(a.contact.trim_prefix("peer:"))
	name="JuxinInputArea"
	add_theme_constant_override("separation",7)
	parent.add_child(self)
	status=a.text(self,"",15,Glass.APRICOT)
	status.hide()
	var bar=a.row(self)
	bar.name="JuxinComposer"
	bar.add_theme_constant_override("separation",7)
	extras=VBoxContainer.new()
	extras.name="JuxinQuickReplies"
	add_child(extras); extras.hide()
	face=a.action(bar,"",toggle)
	face.name="JuxinEmojiToggle"; face.tooltip_text="快捷语与表情"
	face.accessibility_name=face.tooltip_text
	face.custom_minimum_size=Vector2(44,46)
	face.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	face.icon=Glass.glyph("smile"); face.expand_icon=true
	face.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
	face.add_theme_constant_override("icon_max_width",28)
	entry=LineEdit.new()
	entry.name="PhoneMessageInput"
	entry.max_length=160
	entry.custom_minimum_size.y=46
	entry.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	entry.text=a.drafts.get(a.contact,"")
	entry.caret_column=entry.text.length()
	entry.keep_editing_on_text_submit=true
	entry.tooltip_text="回车发送，最多 160 个字"
	bar.add_child(entry)
	entry.text_changed.connect(edited)
	entry.text_submitted.connect(submit)
	gift=a.phone.juxin.Finance.composer(a,self,bar)
	giver=bar.get_node("GivePacket")
	gift.visibility_changed.connect(gift_changed)
	send=a.action(bar,"发送",func(): submit(entry.text))
	send.name="JuxinSend"
	send.autowrap_mode=TextServer.AUTOWRAP_OFF
	send.size_flags_horizontal=Control.SIZE_SHRINK_END
	send.custom_minimum_size.x=66
	send.theme_type_variation=&"PhoneMint"
	var quick=GridContainer.new()
	quick.columns=2
	quick.add_theme_constant_override("v_separation",5)
	quick.add_theme_constant_override("h_separation",6)
	extras.add_child(quick)
	for value in a.c.services.QUICK:
		var b=a.action(quick,value,shortcut.bind(value,""))
		b.add_theme_font_size_override("font_size",16)
	var icons=a.row(extras)
	icons.add_theme_constant_override("separation",6)
	for key in a.c.services.EMOJI:
		var b=a.action(icons,"",shortcut.bind("",key))
		b.icon=load("res://assets/ui/phone_emoji/"+key+".svg")
		b.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
		b.expand_icon=true; b.add_theme_constant_override("icon_max_width",32)
		b.custom_minimum_size.y=48
		b.tooltip_text=a.c.services.EMOJI[key][0]
		b.accessibility_name="发送表情："+b.tooltip_text
	sync()

func toggle():
	if a.at_tail(): a.scroll_chat.call_deferred(a.chat_scroll)
	gift.hide()
	extras.visible=not extras.visible
	face.theme_type_variation=&"PhoneMint" if extras.visible else &"Button"

func gift_changed():
	if not is_inside_tree() or not gift.visible: return
	if a.at_tail(): a.scroll_chat.call_deferred(a.chat_scroll)
	extras.hide()
	face.theme_type_variation=&"Button"

func edited(value: String):
	if value.is_empty(): a.drafts.erase(a.contact)
	else: a.drafts[a.contact]=value
	sync()

func sync():
	var online=a.phone.online()
	available=online and (peer==0 or a.c.game.players.has(peer))
	entry.placeholder_text="输入消息…" if available else "可保存草稿"
	giver.disabled=not available
	face.disabled=not available
	send.disabled=not available or entry.text.strip_edges().is_empty()
	var hint=a.c.services.error if a.error_contact==a.contact else ""
	if not available:
		hint="网络不可用，恢复连接后再发送。" if not online else "对方已离线，暂时无法发送。"
	elif hint.is_empty() and entry.text.length()>=140: hint="%d / 160"%entry.text.length()
	status.visible=not hint.is_empty()
	status.text=hint

func submit(value: String):
	if not available or value.strip_edges().is_empty(): return
	a.send_message(value,"",true)

func shortcut(value: String,emoji: String):
	if not available: return
	a.send_message(value,emoji)
