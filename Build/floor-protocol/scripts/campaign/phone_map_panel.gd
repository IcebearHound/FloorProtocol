extends HBoxContainer
## The chart owns the camera and the live route. Only the directory scrolls;
## opening a search or the gesture key must never move a pin under the pointer.
const Signs=preload("res://scripts/campaign/wayfinding.gd")
const Glass=preload("res://scripts/campaign/phone_glass_theme.gd")
const KEYS=preload("res://assets/fieldwork/map_keys.png")
const FACES={
	"定位":Rect2(30,70,569,196), "路线":Rect2(602,70,569,196),
	"看地下":Rect2(29,277,570,196), "看地面":Rect2(601,277,570,196),
	"缩小":Rect2(29,482,570,189), "放大":Rect2(601,482,570,189),
	"全图":Rect2(27,678,572,190), "地图操作":Rect2(601,678,573,190),
	"找地点":Rect2(26,875,573,195), "打开任务":Rect2(601,875,574,195),
	"导航当前任务":Rect2(23,1078,1154,188)
}

# Keep the native Button's focus, spoken name and text lookup, but print the
# entire face (including lettering) from the same enamel sheet in every state.
func face(button: Button,caption: String):
	if button.text==caption: return
	button.text=caption
	button.accessibility_name=caption
	var art=AtlasTexture.new()
	art.atlas=KEYS
	art.region=FACES[caption]
	art.filter_clip=true
	for state in ["normal","hover","pressed","hover_pressed","disabled"]:
		var skin=StyleBoxTexture.new()
		skin.texture=art
		match state:
			"normal": skin.modulate_color=Color("d5e4f5")
			"pressed","hover_pressed": skin.modulate_color=Color("ffce8a")
			"disabled": skin.modulate_color=Color("91a1b8a6")
		button.add_theme_stylebox_override(state,skin)

func key(parent: Control,id: String,caption: String,action: Callable) -> Button:
	var button=Button.new()
	button.name=id
	button.custom_minimum_size=Vector2(124,44)
	button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	button.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	button.clip_text=true
	button.add_theme_constant_override("outline_size",0)
	for variant in ["font_color","font_hover_color","font_focus_color","font_pressed_color","font_hover_pressed_color","font_disabled_color"]:
		button.add_theme_color_override(variant,Color.TRANSPARENT)
	button.add_theme_stylebox_override("focus",Glass.style("focus",0))
	face(button,caption)
	if action.is_valid(): button.pressed.connect(action)
	parent.add_child(button)
	return button

func mount(phone,chart):
	name="NeighborhoodMap"
	size_flags_vertical=SIZE_EXPAND_FILL
	add_theme_constant_override("separation",18)
	var rail=VBoxContainer.new()
	rail.custom_minimum_size.x=288
	rail.add_theme_constant_override("separation",12)
	add_child(rail)
	var main=VBoxContainer.new()
	main.size_flags_horizontal=SIZE_EXPAND_FILL
	main.add_theme_constant_override("separation",10)
	add_child(main)
	chart.external_readback=true
	chart.size_flags_vertical=SIZE_EXPAND_FILL
	chart.custom_minimum_size.y=280
	main.add_child(chart)
	route_panel(phone,rail,chart)
	directory(phone.apps,rail,chart)
	toolbar(main,chart)

func route_panel(phone,rail: VBoxContainer,chart):
	var apps=phone.apps
	var c=phone.c
	if not chart.stop_points.is_empty():
		chart.errand=preload("res://scripts/campaign/survey_sheet.gd").Homeward.new()
		rail.add_child(chart.errand)
		chart.errand.stamp(c.public.five_day.world.get("map_places",[]))
		chart.errand.pressed.connect(func():
			chart.frame_route()
			c.game.sound.ui("tab"))
	var card=apps.card(rail)
	card.add_theme_constant_override("separation",9)
	var start=apps.row(card)
	start.add_theme_constant_override("separation",8)
	Signs.image(start,"locate",19,Glass.BLUE)
	var origin=apps.text(start,"",16,Glass.MUTED)
	origin.name="MapOrigin"
	card.add_child(HSeparator.new())
	var target=apps.row(card)
	target.add_theme_constant_override("separation",10)
	var marker=Signs.image(target,"flag",24,Glass.APRICOT)
	var title=apps.text(target,"",21)
	title.name="MapCurrentTarget"
	var note=apps.text(card,"",17,Glass.BLUE)
	note.name="MapRouteStatus"
	var length_row=apps.row(card)
	length_row.add_theme_constant_override("separation",8)
	var steps=Signs.image(length_row,"steps",19,Glass.APRICOT)
	var distance=apps.text(length_row,"",24,Glass.APRICOT)
	distance.name="MapRouteDistance"
	var actions=apps.row(rail)
	actions.alignment=BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation",10)
	var primary=key(actions,"MapCurrentTask","导航当前任务",apps.navigate_current_task)
	primary.size_flags_vertical=SIZE_SHRINK_CENTER
	var jump=apps.action(actions,"",phone.follow_map_handoff)
	jump.name="MapHandset"
	jump.theme_type_variation="PhonePrimary"
	jump.custom_minimum_size.y=46
	jump.add_theme_constant_override("icon_max_width",25)
	var update=func(row: Dictionary):
		var stamping=row.stamping
		var mobile=chart.live_route.get("mobile",false)
		var link=phone.map_handoff(row.shortcut)
		card.get_parent().visible=not stamping
		actions.visible=not stamping and (not mobile or phone.needs_phone("map"))
		origin.text="我的位置  ·  "+row.origin
		face(primary,"打开任务" if mobile else "导航当前任务")
		primary.custom_minimum_size=Vector2(136,46) if mobile else Vector2(0,48)
		primary.size_flags_horizontal=SIZE_SHRINK_CENTER if mobile and link.is_empty() else SIZE_EXPAND_FILL
		jump.visible=not link.is_empty()
		jump.set_meta("task_code",row.shortcut)
		if jump.visible:
			jump.icon=link.icon
			jump.text=link.title
			jump.accessibility_name=row.title+"，"+link.title
		marker.texture=Signs.icon(row.symbol)
		marker.modulate=Glass.BLUE if mobile else Glass.APRICOT
		title.text=row.title
		note.text=row.note
		note.visible=not row.note.is_empty()
		note.add_theme_color_override("font_color",Glass.APRICOT if chart.live_route.get("status")=="unreachable" else Glass.BLUE)
		# Only a continuous walk earns the large figure. For staged routes
		# the actionable leg comes first; the straight-line total is secondary.
		var staged=chart.live_route.get("staged",false)
		length_row.visible=not row.distance.is_empty()
		steps.visible=not staged
		distance.text=row.distance if staged or row.distance.is_empty() else "步行 "+row.distance
		distance.add_theme_font_size_override("font_size",16 if staged else 24)
		distance.add_theme_color_override("font_color",Glass.MUTED if staged else Glass.APRICOT)
	chart.readback_changed.connect(update)
	update.call(chart.route_readback())

func close_directory() -> bool:
	for id in ["MapFindPlace","MapControlsHelp"]:
		var tab=find_child(id,true,false) as Button
		if tab and tab.button_pressed:
			tab.button_pressed=false
			tab.grab_focus()
			return true
	return false

func directory(apps,rail: VBoxContainer,chart):
	var tabs=apps.row(rail)
	tabs.add_theme_constant_override("separation",10)
	var find=key(tabs,"MapFindPlace","找地点",Callable())
	var help=key(tabs,"MapControlsHelp","地图操作",Callable())
	for tab in [find,help]:
		tab.toggle_mode=true
		tab.size_flags_horizontal=SIZE_EXPAND_FILL

	var body=VBoxContainer.new()
	body.size_flags_vertical=SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",9)
	rail.add_child(body)
	var search=LineEdit.new()
	search.name="MapPlaceQuery"
	search.placeholder_text="搜索地名或别称"
	Glass.search(search)
	body.add_child(search)
	search.hide()
	var head=apps.row(body)
	var count=apps.text(head,"",15,Glass.MUTED)
	apps.text(head,"直线距离",15,Glass.MUTED).horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	var list=ScrollContainer.new()
	list.name="MapPlaceList"
	list.size_flags_vertical=SIZE_EXPAND_FILL
	list.custom_minimum_size.y=72
	list.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	list.follow_focus=true
	body.add_child(list)
	var rows=VBoxContainer.new()
	rows.add_theme_constant_override("separation",3)
	rows.size_flags_horizontal=SIZE_EXPAND_FILL
	list.add_child(rows)
	var entries=[]
	for place in apps.map_locations():
		var id=place[1]
		var button=apps.action(rows,place[0],apps.track_place.bind(id))
		button.theme_type_variation="PhoneQuiet"
		button.alignment=HORIZONTAL_ALIGNMENT_LEFT
		button.add_theme_color_override("icon_normal_color",Glass.BLUE)
		button.custom_minimum_size.y=43
		Signs.decorate(button,"apartment" if id=="lift_call_0" else Signs.symbol(id),21)
		var meters=apps.text(button,"",16,Glass.MUTED)
		meters.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		meters.offset_right=-12
		meters.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		meters.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		entries.append({"button":button,"keywords":place[0]+" "+place[2],"meters":meters,"target":apps.c.targets[id]})
	var empty=apps.text(body,"没有匹配地点，试试地名或别称。",16,Glass.MUTED)
	empty.name="MapNoResults"
	var filter=func(value: String):
		var term=value.strip_edges()
		var matches=0
		for entry in entries:
			entry.button.visible=term.is_empty() or entry.keywords.containsn(term)
			if entry.button.visible: matches+=1
		count.text=("街区地点" if term.is_empty() else "搜索结果")+"  ·  %d"%matches
		head.visible=matches>0
		empty.visible=matches==0
		list.visible=matches>0
		list.scroll_vertical=0
	search.text_changed.connect(filter)
	filter.call("")
	var measure=func(_row: Dictionary):
		var here=apps.c.map.to_global(chart.origin_position)
		for entry in entries:
			if not is_instance_valid(entry.target): continue
			entry.meters.text="%d m"%roundi(here.distance_to(entry.target.global_position))
			entry.button.accessibility_description="直线距离 "+entry.meters.text
	chart.readback_changed.connect(measure)
	measure.call({})

	var guide=gesture_guide(apps,rail)
	find.toggled.connect(func(open: bool):
		if open: help.button_pressed=false
		search.visible=open
		filter.call(search.text if open else "")
		if open: search.grab_focus())
	help.toggled.connect(func(open: bool):
		if open: find.button_pressed=false
		body.visible=not open
		guide.visible=open)

func gesture_guide(apps,rail: VBoxContainer) -> ScrollContainer:
	var scroll=ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical=SIZE_EXPAND_FILL
	rail.add_child(scroll)
	var hints=VBoxContainer.new()
	hints.size_flags_horizontal=SIZE_EXPAND_FILL
	hints.add_theme_constant_override("separation",16)
	scroll.add_child(hints)
	for gesture in [["LMB","点按","全队标点"],["RMB","点按","撤回我的标点"],["LMB","拖动","平移"],["滚轮","","缩放"]]:
		var hint=apps.row(hints)
		hint.add_child(preload("res://scripts/action_ui.gd").keycap(gesture[0]))
		if gesture[1]: apps.text(hint,gesture[1],16,Glass.MUTED)
		apps.text(hint,gesture[2],16).horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	scroll.hide()
	return scroll

func toolbar(main: VBoxContainer,chart):
	var tools=GridContainer.new()
	tools.name="MapTools"
	tools.size_flags_horizontal=SIZE_SHRINK_CENTER
	tools.add_theme_constant_override("h_separation",8)
	tools.add_theme_constant_override("v_separation",6)
	tools.columns=3
	main.add_child(tools)
	key(tools,"MapLocate","定位",chart.locate).tooltip_text="回到我的位置和所在图层"
	key(tools,"MapFitRoute","路线",chart.frame_route).tooltip_text="查看整条路线"
	var layer=key(tools,"MapSwitchLayer","看地面" if chart.below() else "看地下",chart.toggle_layer)
	chart.readback_changed.connect(func(_row): face(layer,"看地面" if chart.below() else "看地下"))
	var smaller=key(tools,"MapZoomOut","缩小",func(): chart.zoom_at(.8,chart.chart_center()))
	var larger=key(tools,"MapZoomIn","放大",func(): chart.zoom_at(1.25,chart.chart_center()))
	key(tools,"MapOverview","全图",chart.reset_view)
	var limits=func(value: float):
		smaller.disabled=value<=1.
		larger.disabled=value>=8.
	chart.zoom_changed.connect(limits)
	limits.call(chart.zoom)
	main.resized.connect(func():
		tools.columns=6 if main.size.x>=676 else 3
		var width=clampi(floori((main.size.x+8)/tools.columns)-8,106,128)
		for item in tools.get_children(): item.custom_minimum_size.x=width)
