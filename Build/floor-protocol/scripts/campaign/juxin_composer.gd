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
var reply: HBoxContainer
var citation: Label
var available=false
var peer=0
var gift_state=[]
var thread=""
var boot=0

func mount(apps,parent: Control):
	a=apps
	thread=a.contact
	boot=a.c.boot_generation
	if thread!="team": peer=int(thread.trim_prefix("peer:"))
	name="JuxinInputArea"
	add_theme_constant_override("separation",7)
	parent.add_child(self)
	status=a.text(self,"",15,Glass.APRICOT)
	status.hide()
	reply=a.row(self); reply.name="QuotedMessage"
	reply.add_theme_constant_override("separation",5)
	citation=a.text(reply,"",16,Glass.GREEN)
	citation.autowrap_mode=TextServer.AUTOWRAP_OFF
	citation.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	citation.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	var cancel=a.action(reply,"",clear_quote)
	cancel.name="CancelQuote"; cancel.tooltip_text="取消引用"; cancel.accessibility_name="取消引用"
	Glass.circle(cancel,"close")
	cancel.custom_minimum_size=Vector2(36,36)
	cancel.size_flags_horizontal=Control.SIZE_SHRINK_END
	reply.hide()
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
	entry.text=a.drafts.get(thread,"")
	entry.caret_column=entry.text.length()
	entry.keep_editing_on_text_submit=true
	entry.tooltip_text="回车发送，最多 160 个字"
	bar.add_child(entry)
	entry.text_changed.connect(edited)
	entry.tree_exiting.connect(remember)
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

func quote(item: Dictionary):
	var speaker=str(item.speaker).get_slice(" · ",0).left(12)
	if speaker=="你": speaker=str(a.c.game.local_player.name_tag).left(12)
	var words=str(item.text).replace("\n"," ")
	var short_text=words.left(32)+("…" if words.length()>32 else "")
	a.quotes[a.contact]="「%s：%s」 "%[speaker,short_text]
	extras.hide(); gift.hide()
	face.theme_type_variation=&"Button"
	sync()
	entry.grab_focus()
	entry.caret_column=entry.text.length()

func clear_quote():
	a.quotes.erase(a.contact)
	sync()
	entry.grab_focus()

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

func close_drawer() -> bool:
	if not extras.visible and not gift.visible: return false
	extras.hide(); gift.hide()
	face.theme_type_variation=&"Button"
	entry.grab_focus()
	return true

func remember():
	# LineEdit can defer text_changed after a deletion. A same-frame Back
	# has already switched a.contact by the time this editor leaves the tree.
	if boot!=a.c.boot_generation or entry.text==a.drafts.get(thread,""): return
	if entry.text.is_empty(): a.drafts.erase(thread)
	else: a.drafts[thread]=entry.text
	if a.pending_drafts.has(thread): a.pending_drafts[thread].edited=true

func edited(_value: String):
	if not is_inside_tree() or a.composer!=self: return
	remember()
	sync()

func sync():
	var online=a.phone.online()
	available=online and (peer==0 or a.c.game.players.has(peer))
	entry.placeholder_text="输入消息…" if available else "可保存草稿"
	giver.disabled=not available
	if gift.visible:
		var changes=[available,a.c.social.cents(),a.c.game.players.size(),a.c.social.local_pair(peer)]
		if gift_state!=changes:
			gift_state=changes
			gift.get_meta("refresh").call()
	face.disabled=not available
	var prefix=str(a.quotes.get(thread,""))
	# Once edited, even restoring the exact same text or quote makes a new
	# draft. The old receipt no longer owns it.
	var sent=a.pending_drafts.get(thread,{})
	if not sent.is_empty() and sent.quote!=prefix:
		sent["edited"]=true
	if citation.text!=prefix:
		var near_tail=a.at_tail()
		citation.text=prefix; reply.visible=not prefix.is_empty()
		if near_tail: a.scroll_chat.call_deferred(a.chat_scroll)
	var used=prefix.length()+entry.text.length()
	send.disabled=not available or entry.text.strip_edges().is_empty() or used>160
	var hint=a.c.services.error if a.error_contact==a.contact else ""
	if not available:
		hint="网络不可用，恢复连接后再发送。" if not online else "对方已离线，暂时无法发送。"
	elif used>160: hint="含引用已超出 %d 个字，请精简或取消引用。"%(used-160)
	elif hint.is_empty() and used>=140: hint="%d / 160"%used
	status.visible=not hint.is_empty()
	status.text=hint

func submit(value: String):
	if not is_visible_in_tree() or a.composer!=self or value!=entry.text: return
	if not available or value.strip_edges().is_empty() or send.disabled or is_instance_valid(a.phone.juxin.tools): return
	remember()
	a.send_message(value,"",true)

func shortcut(value: String,emoji: String):
	if not available: return
	a.send_message(value,emoji)
