extends RefCounted
## One selection and one confirmation per open page. Never carry an armed
## jump across a tab change, new mission or reconnect.
const Story=preload("res://scripts/campaign/developer_story.gd")
const Rules=preload("res://scripts/campaign/five_day_rules.gd")
var c
var apps
var source: String
var epoch: int
var days={}
var missions: OptionButton
var jump: Button
var skip: Button
var selection: VBoxContainer
var confirmation: VBoxContainer
var target=""
var warning: Label

func mount(phone):
	c=phone.c
	apps=phone.apps
	var body=c.panel_body
	var data=c.public
	source=data.five_day.event
	epoch=c.session_clock_epoch
	var current=Rules.current(data)
	var now=apps.card(body)
	apps.text(now,"当前任务   /   第 %d 天   ·   %s"%[int(data.day),source],15,apps.ACCENT)
	apps.text(now,current.title,21)
	if not c.game.authority:
		apps.text(now,"只有房主可以跳过或切换全队任务。",16,apps.MUTED)
		return
	skip=apps.action(now,"跳过当前任务",ask.bind(current.next))
	skip.name="DebugSkip"
	skip.add_theme_stylebox_override("normal",apps.Glass.style("field",8))
	selection=apps.card(body)
	apps.text(selection,"跳转到指定任务",18)
	var dates=picker("DebugDay")
	selection.add_child(dates)
	for entry in Rules.catalog().values():
		var day=Rules.event_day(entry,data.five_day.codes)
		if not days.has(day):
			days[day]=[]
			dates.add_item("第 %d 天"%day,day)
		days[day].append(entry.id)
		if entry.id==source: dates.select(dates.get_item_index(day))
	missions=picker("DebugMission")
	selection.add_child(missions)
	jump=apps.action(selection,"跳转到此任务",func(): ask(missions.get_selected_metadata()))
	jump.name="DebugJump"
	jump.theme_type_variation="PhonePrimary"
	dates.item_selected.connect(func(index): choose_day(dates.get_item_id(index)))
	missions.item_selected.connect(func(_index): update_action())
	choose_day(dates.get_selected_id())
	confirmation=apps.card(body)
	confirmation.get_parent().hide()
	warning=apps.text(confirmation,"",18)
	apps.text(confirmation,"将按安全路线重置主线选择和任务道具，移动全队并自动保存。跳转前的进度会另存备份。",16,apps.MUTED)
	var actions=apps.row(confirmation)
	apps.action(actions,"取消",cancel).name="DebugCancel"
	apps.action(actions,"确认跳转",confirm).name="DebugConfirm"

func picker(key: String) -> OptionButton:
	var field=OptionButton.new()
	field.name=key
	field.fit_to_longest_item=false
	field.custom_minimum_size.y=44
	field.add_theme_stylebox_override("normal",apps.Glass.style("field",10))
	field.add_theme_font_size_override("font_size",17)
	field.get_popup().max_size.y=380
	return field

func choose_day(day: int):
	missions.clear()
	for key in days[day]:
		missions.add_item(key+"   "+Rules.catalog()[key].title)
		missions.set_item_metadata(missions.item_count-1,key)
		if key==source: missions.select(missions.item_count-1)
	update_action()

func update_action():
	jump.text="重新开始当前任务" if missions.get_selected_metadata()==source else "跳转到此任务"

func ask(key: String):
	target=key
	var label="SAFE-07 · 登记接待" if key=="intake" else "第 %d 天 · %s"%[Rules.event_day(Rules.catalog()[key],c.public.five_day.codes),Rules.catalog()[key].title]
	warning.text=("重新开始 " if target==source else "跳转到 ")+label+"？"
	skip.hide()
	selection.get_parent().hide()
	confirmation.get_parent().show()

func cancel():
	target=""
	confirmation.get_parent().hide()
	selection.get_parent().show()
	skip.show()

func confirm():
	if target.is_empty(): return
	var error=Story.jump(c,source,target,epoch)
	if not error.is_empty(): warning.text=error
