extends RefCounted
const Visual=preload("res://scripts/registry_skin.gd")
const Archive=preload("res://scripts/shift_archive.gd")
const Wallet=preload("res://scripts/campaign/ticket_wallet.gd")
const LABELS={"new":"开始调查","network":"联机值守","identity":"身份与外观","modes":"特别值班","achievements":"夜班成就","settings":"游戏设置","exit":"退出游戏"}

const SurfaceButton=preload("res://scripts/menu_object_tag.gd")
const DESCRIPTIONS={
	"new":"从槐荫里入住的第一天开始。",
	"network":"创建房间，或加入同事的夜班。",
	"identity":"登记姓名、岗位和员工外观。",
	"modes":"选择难度，独自值守设施夜班。",
	"achievements":"查看已盖章的记录，翻找封存的线索。",
	"settings":"调整画面、声音和操作方式。",
	"exit":"签退后离开值班室。"
}

static func present(stage,hud):
	var content=Control.new(); content.name="BloodlinesMenu"
	content.mouse_filter=Control.MOUSE_FILTER_IGNORE; content.theme=hud.theme
	hud.menu_controls.add_child(content)
	var panel=preload("res://scripts/registry_navigation_rail.gd").new()
	panel.build(stage.SUBTITLE); content.add_child(panel)
	panel.seal.pressed.connect(func(): stage.choose("notice",hud))
	for key in stage.PRIMARY:
		var b=preload("res://scripts/registry_nav_button.gd").new()
		b.name="Menu_"+key; b.text=LABELS[key]; b.description=DESCRIPTIONS.get(key,"")
		panel.choices.add_child(b); stage.buttons[key]=b
		b.focus_entered.connect(func(): stage.pointer_mode=false; stage.navigation.focus_key=key; stage.select(key))
		b.pressed.connect(func(): stage.choose(key,hud))
		if key=="achievements":
			var ledger=hud.achievements.ledger
			var update=func(): b.text=LABELS[key]+"    /    %d / %d"%[ledger.unlocked.size(),ledger.ids.size()]
			ledger.changed.connect(update)
			b.tree_exiting.connect(ledger.changed.disconnect.bind(update))
			update.call()
	for key in stage.props.items:
		var b=SurfaceButton.new()
		b.setup(key,stage.props.items[key].title)
		b.pressed.connect(func(): stage.choose(key,hud))
		b.focus_entered.connect(func(): stage.pointer_mode=false; stage.select(key))
		content.add_child(b)
		if key in stage.PRIMARY: stage.room_buttons[key]=b; b.hide()
		else: stage.buttons[key]=b
	stage.clock_label=stage._label(content,"",Vector2(1128,836),17,Color("cdc8bc"))
	stage.clock_label.name="ShiftTime"; stage.clock_label.size=Vector2(232,34)
	stage.clock_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	stage.update_clock(stage.time)
	stage.hint=stage._label(content,"",Vector2(510,788),20,Color("f2e6ce"))
	stage.hint.name="ShiftMessage"; stage.hint.size=Vector2(840,34)
	stage.hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	stage.hint.add_theme_color_override("font_shadow_color",Color("000000f4"))
	stage.hint.add_theme_constant_override("shadow_outline_size",4)
	stage.atmosphere.build(stage)
	stage.atmosphere.drawer(stage.drawer_inspecting)
	stage.navigation.attach(stage,panel)
	if is_instance_valid(stage.game.campaign) or not stage.game.campaign_loading.desk_slot.is_empty(): sync_resume(stage)
	if stage.drawer_inspecting: stage.navigation.set_exploring(true)
	content.modulate.a=0
	stage.entry_tween=content.create_tween()
	stage.entry_tween.tween_property(content,"modulate:a",1.0,.42).set_trans(Tween.TRANS_SINE)

static func sync_resume(stage,files: Array=[]):
	var start=stage.buttons.get("new")
	if not is_instance_valid(start): return
	if files.is_empty(): files=Archive.scan(stage.game)
	var path=stage.game.campaign_loading.active_slot()
	var latest=Archive.latest(files,path)
	stage.game.campaign_loading.desk_target=latest.get("path","")
	stage.game.campaign_loading.desk_stage=latest.get("stage","home")
	var blue=files.any(func(r): return r.complete) or Wallet.won(Wallet.read(path))
	stage.desk.recheck(blue)
	start.prefer(true)
	start.text=LABELS.new
	start.description=DESCRIPTIONS.new
	if not latest.is_empty():
		start.text+="    /    "+("备份" if latest.backup else latest.chapter)
		start.description="最近 · %s　　选择存档，读取进度或开始新调查。"%latest.beat
	elif files.any(func(r): return r.used):
		start.description="存档无法读取。请选择一卷开始新调查。"
	if blue:
		start.description="取蓝卷复查，或翻看车票。" if latest.is_empty() or latest.complete else "最近 · %s　　蓝卷还在桌上。"%latest.beat
	var keys=stage.PRIMARY
	for i in keys.size():
		var b=stage.buttons[keys[i]]
		b.focus_neighbor_top=b.get_path_to(stage.buttons[keys[posmod(i-1,keys.size())]])
		b.focus_neighbor_bottom=b.get_path_to(stage.buttons[keys[(i+1)%keys.size()]])
		b.focus_previous=b.focus_neighbor_top; b.focus_next=b.focus_neighbor_bottom
