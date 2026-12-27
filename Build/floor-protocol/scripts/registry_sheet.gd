extends Control
## The second level is an actual desk form. All fields and actions still
## use native Controls, including focus, keyboard submission and the IME.
const Visual=preload("res://scripts/registry_skin.gd")
const PAPER=preload("res://assets/ui/registry/rain/docket.png")
const NOTICE=preload("res://scripts/registry_desk.gd").NOTICE
const TITLES={"identity":"住户身份档案","modes":"特别值班安排","exit":"离岗签退","cabinet":"往日值班档案"}
const INK=Color("32241d")
const PENCIL=Color("624b39")
const RED=Color("792219")
var game
var portrait: TextureRect

func build(owner,key: String):
	game=owner
	name="DeskForm"
	size=Vector2(900,534) if key=="notice" else Vector2(756,504)
	if key=="modes": size=Vector2(960,640)
	_fit()
	get_viewport().size_changed.connect(_fit)
	if key=="notice": _notice()
	else:
		_picture(PAPER,Rect2(Vector2.ZERO,size)).modulate=Color("e2dfdb")
		_label("槐荫里管理处      /      七楼值班室",Vector2(53,38),17,PENCIL)
		_label(TITLES[key],Vector2(51,67),40,INK,true)
		_rule(52,132,652)
		match key:
			"identity": _identity()
			"modes": _modes()
			"exit": _leave()
			"cabinet": _archive()
	var back_rect=Rect2(52,403,652,54)
	if key=="modes": back_rect=Rect2(365,573,230,46)
	if key=="notice": back_rect=Rect2(471,459,385,52)
	if key=="exit": back_rect=Rect2(52,382,262,56)
	var back_text="返回抽屉" if game.menu_stage.drawer_inspecting else "返回主菜单"
	var back=_action("Return",back_text,back_rect,game.hud.show_menu,key=="notice")
	# Enter must never sign a player out just because they opened this form.
	if not game.menu_stage.pointer_mode: back.grab_focus()
	var arrival=create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	arrival.tween_property(self,"position:y",position.y,.26).from(position.y+24.)
	arrival.tween_property(self,"modulate:a",1.,.20).from(0.)

func _fit():
	scale.x=minf(1.42,1.6/get_viewport().get_visible_rect().size.aspect())
	position=(Vector2(1440,900)-size*scale)*.5

func _identity():
	var mat=_block(Rect2(77,158,153,146),Color("f8ebcd"))
	mat.rotation=-.044
	portrait=_picture(null,Rect2(85,166,137,130))
	portrait.rotation=mat.rotation
	_refresh_photo()
	visibility_changed.connect(_refresh_photo)
	_action("Appearance","选择员工外观",Rect2(52,321,210,47),func(): game.hud.open_modal("cast"))
	_label("登记姓名",Vector2(310,152),19,PENCIL)
	var field=game.hud.field(self,Rect2(310,186,394,55),"夜班员工",game.display_name)
	field.name="EmployeeName"; field.max_length=16
	_field_style(field)
	field.add_theme_color_override("caret_color",RED)
	field.add_theme_color_override("font_placeholder_color",PENCIL)
	field.text_changed.connect(func(value): game.display_name=value if value!="" else "夜班员工")
	_label("值班岗位",Vector2(310,270),19,PENCIL)
	var roles=_choice("Post",Rect2(310,307,394,55),game.ROLES,game.selected_role)
	roles.item_selected.connect(func(i):
		game.select_post(i)
		_refresh_photo())

func _refresh_photo():
	if not is_visible_in_tree(): return
	var entries=game.cast.employees()
	var i=entries.find_custom(func(entry): return entry.key==game.selected_skin)
	if i<0: i=game.selected_role
	var photo=AtlasTexture.new()
	photo.atlas=load(preload("res://scripts/employee_grid.gd").ATLAS)
	# Frame a staff photo instead of showing the full bind pose.
	photo.region=Rect2((i%9)*108+25,int(i/9)*108+6,58,55)
	portrait.texture=photo
	portrait.modulate=Color("dfd1bd")

func _modes():
	var photo=preload("res://scripts/shift_posts.gd")
	for i in range(2):
		var button=photo.new()
		var title=photo.TITLE[i]+" · "+photo.CAPTION[i]
		button.install(self,"Solo" if i==0 else "Metro",Rect2(52+442*i,154,414,287),title,i)
		button.pressed.connect(game.start_solo if i==0 else game.start_metro_demo)
	_label("设施难度",Vector2(52,457),17,PENCIL)
	_rule(144,472,322)
	var bank=ButtonGroup.new()
	for i in range(3):
		var stamp=photo.new()
		var title="%s · %d 分钟 · 检修 %s"%[photo.GRADES[i],photo.TIME[i],photo.JOBS[i]]
		stamp.install(self,"Difficulty"+str(i),Rect2(52+i*141,490,132,70),title,i,bank)
		stamp.button_pressed=i==game.selected_difficulty
		stamp.pressed.connect(func(): game.selected_difficulty=i)
	_label("乘车须知",Vector2(494,457),17,PENCIL)
	_rule(586,472,322)
	# A five-minute transfer, unaffected by the facility grade selection.
	_block(Rect2(494,490,414,70),Color("76532b21"))
	_label("核对班次，查验同行者",Vector2(510,509),19,INK)
	_block(Rect2(747,498,1,54),Color("80512f96"))
	_label("限时",Vector2(761,512),16,PENCIL)
	var time=_label("05:00",Vector2(807,498),32,RED)
	time.add_theme_font_override("font",Visual.INDEX)

func _leave():
	var hour=preload("res://scripts/menu_clock.gd").display_at(game.menu_stage.time)
	_label("值班时间     "+hour,Vector2(52,151),17,PENCIL)
	_label("离岗人",Vector2(52,220),19,PENCIL)
	_label("接班人",Vector2(52,272),19,PENCIL)
	_rule(140,255,564); _rule(140,307,564)
	_label(game.display_name,Vector2(159,208),28,INK,true)
	var relief=_label(game.display_name,Vector2(159,260),28,RED,true)
	relief.name="NextShift"
	relief.visible_ratio=0.
	var writing=relief.create_tween()
	writing.tween_interval(.56)
	writing.tween_property(relief,"visible_ratio",1.,.84)
	_label("要结束今晚的值守吗？",Vector2(52,328),21,INK)
	_action("EndShift","关门离开 · 退出游戏",Rect2(330,382,374,56),game.request_quit,true)

func _archive():
	_label("旧档案按照日期整齐码放。\n最近的那一份，还夹着你的书签。",Vector2(52,184),23,INK,true)
	var resume=_action("Resume","取出档案 · 继续调查",Rect2(52,325,652,58),game.hud.request_resume_campaign,true)
	resume.disabled=not preload("res://scripts/shift_archive.gd").scan(game).any(func(r):return r.ready)

func _notice():
	var note=_picture(NOTICE,Rect2(3,12,389,518))
	note.rotation=-.028; note.modulate=Color("e2dccf")
	_label("交班备忘",Vector2(469,12),40,Visual.INK,true)
	var reminders=[
		["先登记，再进入。","翻开桌上的值班簿，开始调查。"],
		["先核验，再相信。","留意屋里的东西，记住它们原来的样子。"],
		["别一个人值守。","拿起电话，叫上同事一起过夜班。"]]
	for i in reminders.size():
		var y=104.+i*111.
		var number=_label("0"+str(i+1),Vector2(471,y),22,Visual.RED)
		number.add_theme_font_override("font",Visual.INDEX)
		_label(reminders[i][0],Vector2(518,y),24,Visual.INK,true)
		_label(reminders[i][1],Vector2(518,y+42),18,Color("d3cbbb"))

func _action(id: String,title: String,rect: Rect2,callback: Callable,red: bool=false) -> Button:
	var button=game.hud.button(self,rect,title,callback)
	button.name=id
	_field_style(button)
	if red:
		for state in ["normal","hover","pressed","hover_pressed"]:
			var fill=RED if state=="normal" else Color("9a2b1b")
			button.add_theme_stylebox_override(state,_box(fill,fill))
		for state in ["font_color","font_hover_color","font_pressed_color","font_hover_pressed_color","font_focus_color"]:
			button.add_theme_color_override(state,Color("ffefd2"))
		button.add_theme_stylebox_override("focus",_box(Color.TRANSPARENT,Visual.INK))
	return button

func _choice(id: String,rect: Rect2,choices: Array,index: int) -> OptionButton:
	var choice=OptionButton.new(); choice.name=id
	choice.position=rect.position; choice.size=rect.size
	for item in choices: choice.add_item(item)
	choice.select(index); choice.mouse_default_cursor_shape=CURSOR_POINTING_HAND
	choice.add_theme_constant_override("modulate_arrow",1)
	choice.add_theme_constant_override("arrow_margin",16)
	_field_style(choice)
	add_child(choice)
	return choice

func _field_style(field: Control):
	field.add_theme_font_size_override("font_size",20)
	for state in ["font_color","font_hover_color","font_pressed_color","font_hover_pressed_color","font_focus_color"]:
		field.add_theme_color_override(state,INK)
	field.add_theme_stylebox_override("normal",_box(Color("fcf3db38"),Color("7c583fa2")))
	for state in ["hover","pressed","hover_pressed"]:
		field.add_theme_stylebox_override(state,_box(Color("ffefd789"),RED))
	field.add_theme_stylebox_override("focus",_box(Color.TRANSPARENT,RED))

func _box(fill: Color,border: Color) -> StyleBoxFlat:
	var style=StyleBoxFlat.new()
	style.bg_color=fill; style.border_color=border
	style.set_border_width_all(2 if fill==Color.TRANSPARENT else 1)
	style.content_margin_left=16; style.content_margin_right=16
	return style

func _picture(texture: Texture2D,rect: Rect2) -> TextureRect:
	var graphic=TextureRect.new(); graphic.texture=texture
	graphic.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	graphic.mouse_filter=MOUSE_FILTER_IGNORE
	graphic.position=rect.position; graphic.size=rect.size
	add_child(graphic); return graphic

func _rule(x: float,y: float,width: float):
	_block(Rect2(x,y,width,1),Color("6a423791"))

func _block(rect: Rect2,tint: Color) -> ColorRect:
	var block=ColorRect.new(); block.color=tint
	block.position=rect.position; block.size=rect.size; block.mouse_filter=MOUSE_FILTER_IGNORE
	add_child(block); return block

func _label(words: String,at: Vector2,px: int,color: Color,display: bool=false) -> Label:
	var label=Label.new(); label.text=words; label.position=at
	Visual.type(label,Visual.DISPLAY if display else Visual.BODY,px,color)
	label.mouse_filter=MOUSE_FILTER_IGNORE
	add_child(label); return label
