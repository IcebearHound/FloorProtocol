extends RefCounted
const Catalog=preload("res://scripts/campaign/item_catalog.gd")
const SYMBOLS={"character":"Player","upgrades":"Podium","settings":"Gear","sound":"Sound-Three","mute":"Sound-None","back":"MediumArrow-Left","close":"Cross","save":"Tick","home":"Home","help":"Question","danger":"Exclamation","talk":"TalkBubble","open":"Locker-Unlocked","lock":"Locker-Locked","play":"Play","pause":"Pause","look":"Player","shadow":"Levels","fx":"Star","track":"SolidArrow-Right","exit":"Exit"}
static var textures={}
static func icon(key: String) -> Texture2D:
	if not SYMBOLS.has(key): return Catalog.ui_icon(key)
	if not textures.has(key): textures[key]=load("res://assets/ui/library_icons/"+SYMBOLS[key]+".svg")
	return textures[key]
static func infer(text: String) -> String:
	if "手机充电" in text or "拿回手机" in text: return "phone"
	for pair in [["关闭","close"],["打开","open"],["开关","open"],["加固","lock"],["水","water"],["急救","aid"],["药","medicine"],["电池","battery"],["食物","food"],["背包","inventory"],["机器狗","spiderbot"],["检修","parts"],["配对","spiderbot"],["报告","evidence"],["手电","flashlight"],["交谈","talk"],["核对","evidence"],["追踪","track"],["地图","map"],["摄像","terminal"],["收音","radio"],["存","save"],["返回","back"],["离开","exit"],["躲藏","lock"],["休息","pause"]]:
		if text.contains(pair[0]): return pair[1]
	return "look"
static func decorate(button: Button,key: String,hint: String="",compact: bool=false):
	button.icon=icon(key); button.expand_icon=true; button.add_theme_constant_override("icon_max_width",28)
	button.tooltip_text=hint if not hint.is_empty() else button.text
	if compact: button.text=""; button.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
static func image(parent: Control,key: String,size: float=32) -> TextureRect:
	var node=TextureRect.new(); node.texture=icon(key); node.custom_minimum_size=Vector2(size,size)
	node.expand_mode=TextureRect.EXPAND_IGNORE_SIZE; node.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED; node.mouse_filter=Control.MOUSE_FILTER_IGNORE; parent.add_child(node); return node
static func meter(parent: Control,key: String,value: float,maximum: float,hint: String):
	var row=HBoxContainer.new(); row.tooltip_text=hint; parent.add_child(row); image(row,key,24)
	var bar=ProgressBar.new(); bar.max_value=maximum; bar.value=value; bar.show_percentage=false; bar.custom_minimum_size=Vector2(100,10); bar.size_flags_horizontal=Control.SIZE_EXPAND_FILL; bar.size_flags_vertical=Control.SIZE_SHRINK_CENTER; row.add_child(bar)
	var count=Label.new(); count.text="%s / %s"%[roundi(value),roundi(maximum)]; row.add_child(count)
static func keycap(parent: Control,key: String,icon_key: String,hint: String):
	var button=Button.new(); button.text=key; button.tooltip_text=hint; button.custom_minimum_size=Vector2(70,44); decorate(button,icon_key,hint); parent.add_child(button); return button
