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
var titles={}
var missions: OptionButton
var jump: Button
var quick: HBoxContainer
var selection: VBoxContainer
var confirmation: VBoxContainer
var target=""
var warning: Label

func mount(phone):
	c=phone.c
	apps=phone.apps
	var body=c.panel_body
	var data=c.public
	source=Story.current(c)
	epoch=c.session_clock_epoch
	var now=apps.card(body)
	apps.text(now,"当前任务   /   "+Story.chapter_label(data,source),15,apps.ACCENT)
	apps.text(now,Story.title(source),21)
	var travel=c.developer_tools.teleport
	quick=apps.row(now)
	var go=apps.action(quick,"传送到当前任务点",c.developer_tools.travel.bind("task"))
	go.name="DebugTaskPoint"
	go.disabled=not travel.task_point(c).is_finite()
	go.tooltip_text="当前步骤没有场景坐标。" if go.disabled else "只移动自己，不改变任务进度。"
	if not travel.status.is_empty():
		apps.text(now,travel.status,16,apps.MUTED)
	if not c.game.authority:
		apps.text(now,"只有房主可以跳过或切换全队任务。",16,apps.MUTED)
		return
	var following=Story.following(c,source)
	var skip=apps.action(quick,"跳过当前任务" if following!="" else "请亲自确认发车",ask.bind(following))
	skip.name="DebugSkip"
	skip.disabled=following.is_empty()
	skip.add_theme_stylebox_override("normal",apps.Glass.style("field",8))
	selection=apps.card(body)
	apps.text(selection,"跳转到指定任务",18)
	var dates=picker("DebugDay")
	selection.add_child(dates)
	for entry in Rules.catalog().values():
		var day=Rules.event_day(entry,data.five_day.codes)
		if not days.has(day): days[day]=[]
		days[day].append(entry.id)
		titles[entry.id]=entry.id+"   "+entry.title
	for id in Story.Safe.SECTIONS:
		days[id]=Story.Safe.SECTIONS[id].keys()
		titles.merge(Story.Safe.SECTIONS[id])
	for id in days:
		dates.add_item(Story.Safe.GROUPS.get(id,"第 %d 天"%id),id)
		if source in days[id]: dates.select(dates.get_item_index(id))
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
	apps.text(confirmation,"全队将从所选任务开始，按默认路线重建前置进度和任务道具。先备份当前进度，再自动保存。",16,apps.MUTED)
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
		missions.add_item(titles[key])
		missions.set_item_metadata(missions.item_count-1,key)
		if key==source: missions.select(missions.item_count-1)
	update_action()

func update_action():
	jump.text="重新开始当前任务" if missions.get_selected_metadata()==source else "跳转到此任务"

func ask(key: String):
	target=key
	var label=Story.chapter_label(c.public,key)+" · "+Story.title(key)
	warning.text=("重新开始 " if target==source else "跳转到 ")+label+"？"
	quick.hide()
	selection.get_parent().hide()
	confirmation.get_parent().show()

func cancel():
	target=""
	confirmation.get_parent().hide()
	selection.get_parent().show()
	quick.show()

func confirm():
	if target.is_empty(): return
	var error=Story.jump(c,source,target,epoch)
	if not error.is_empty(): warning.text=error
