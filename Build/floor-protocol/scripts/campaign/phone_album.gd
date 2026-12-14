extends HBoxContainer
## Local contact sheet. Decode the selected photograph at full resolution;
## the rest enter the strip at most one thumbnail per frame.
const Glass=preload("res://scripts/campaign/phone_glass_theme.gd")
const Registry=preload("res://scripts/registry_skin.gd")
var camera
var items=[]
var rows=[]
var previews=[]
var pending=0
var selected=-1
var picture: TextureRect
var unavailable: Label
var info: Label
var strip: ScrollContainer
var remove: Button
var cancel: Button

func setup(sensor):
	camera=sensor
	items=camera.photos.duplicate()
	name="ContactSheet"
	add_theme_constant_override("separation",24)
	custom_minimum_size.y=maxf(360,camera.phone.c.panel.size.y-160)
	var stage=VBoxContainer.new()
	stage.size_flags_horizontal=SIZE_EXPAND_FILL
	stage.add_theme_constant_override("separation",14)
	add_child(stage)
	var mat=PanelContainer.new()
	mat.add_theme_stylebox_override("panel",Glass.style("field",0))
	mat.size_flags_vertical=SIZE_EXPAND_FILL
	stage.add_child(mat)
	picture=TextureRect.new(); picture.name="SelectedPhoto"
	picture.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mat.add_child(picture)
	unavailable=Label.new()
	unavailable.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	Registry.type(unavailable,Registry.BODY,19,Glass.MUTED)
	mat.add_child(unavailable)
	var bar=camera.phone.apps.row(stage)
	info=camera.phone.apps.text(bar,"",18)
	info.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	cancel=action(bar,"取消",disarm,98)
	remove=action(bar,"删除照片",erase,148)
	remove.name="RemovePhoto"; disarm()
	var rail=VBoxContainer.new()
	rail.custom_minimum_size.x=328
	rail.add_theme_constant_override("separation",14)
	add_child(rail)
	var title=camera.phone.apps.row(rail)
	var count=camera.phone.apps.text(title,"%02d  /  60"%items.size(),22,Glass.BLUE)
	Registry.type(count,Registry.INDEX,22,Glass.BLUE)
	count.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	var back=action(title,"继续拍摄",camera.phone.open.bind("camera"),158)
	back.name="ResumeCamera"; back.icon=Glass.glyph("camera"); back.expand_icon=true
	back.add_theme_constant_override("icon_max_width",28)
	if items.is_empty():
		set_process(false)
		remove.hide(); picture.hide()
		unavailable.text="还没有照片"
		info.text="此处只显示本次调查在这台设备上保存的照片。"
		return
	strip=ScrollContainer.new(); strip.size_flags_vertical=SIZE_EXPAND_FILL
	strip.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	rail.add_child(strip)
	var list=VBoxContainer.new(); list.size_flags_horizontal=SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation",8); strip.add_child(list)
	var initial=0
	for i in items.size():
		add_row(list,i)
		if camera.selected==items[i].file: initial=i
	select(initial)
	strip.ensure_control_visible.call_deferred(rows[initial])

func action(parent: Control,title: String,callback: Callable,width: int) -> Button:
	var button=camera.phone.button(title,callback,width)
	button.icon=null; parent.add_child(button)
	return button

func add_row(list: Control,i: int):
	var item=items[i]
	var button=Button.new()
	button.name="Photo"+str(i)
	button.custom_minimum_size.y=110
	button.mouse_default_cursor_shape=CURSOR_POINTING_HAND
	button.pressed.connect(select.bind(i))
	rows.append(button); list.add_child(button)
	var row=HBoxContainer.new()
	row.set_anchors_and_offsets_preset(PRESET_FULL_RECT,PRESET_MODE_MINSIZE,10)
	row.add_theme_constant_override("separation",14)
	button.add_child(row)
	var thumb=TextureRect.new(); thumb.custom_minimum_size=Vector2(136,86)
	thumb.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	thumb.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	previews.append(thumb); row.add_child(thumb)
	var meta=VBoxContainer.new(); meta.alignment=BoxContainer.ALIGNMENT_CENTER
	meta.size_flags_horizontal=SIZE_EXPAND_FILL
	row.add_child(meta)
	var stamp="D%02d   %s"%[item.day,item.time]
	var head=camera.phone.apps.text(meta,stamp,20)
	Registry.type(head,Registry.INDEX,20,Glass.INK)
	var caption="热成像" if item.thermal else "照片"
	if item.lens=="未登记镜头" or item.lens in preload("res://scripts/campaign/repair_exposure.gd").LABELS.values(): caption=item.lens
	button.accessibility_name=stamp+"  "+caption
	camera.phone.apps.text(meta,caption,16,Glass.BLUE if caption!="照片" else Glass.MUTED)
	row.mouse_filter=MOUSE_FILTER_IGNORE
	for child in row.find_children("*","Control",true,false): child.mouse_filter=MOUSE_FILTER_IGNORE

func read(i: int) -> Image:
	var path=camera.album.path_join(str(items[i].file))
	return Image.load_from_file(path) if FileAccess.file_exists(path) else null

func preview(i: int,image: Image):
	if not image or image.is_empty(): return
	image.resize(272,maxi(1,roundi(272.*image.get_height()/image.get_width())),Image.INTERPOLATE_BILINEAR)
	previews[i].texture=ImageTexture.create_from_image(image)

func _process(_delta):
	if not is_visible_in_tree(): return
	while pending<previews.size():
		var i=pending; pending+=1
		if previews[i].texture: continue
		preview(i,read(i))
		return
	set_process(false)

func select(i: int):
	disarm()
	if selected==i: return
	if selected>=0: rows[selected].remove_theme_stylebox_override("normal")
	selected=i
	rows[i].add_theme_stylebox_override("normal",Glass.style("selected",8))
	var item=items[i]
	camera.selected=item.file
	var image=read(i)
	unavailable.visible=not image or image.is_empty()
	unavailable.text="找不到这张照片"
	picture.texture=null
	if not unavailable.visible:
		picture.texture=ImageTexture.create_from_image(image)
		if not previews[i].texture: preview(i,image)
	info.text="第 %d 天    %s      /      %s    %s    %.0f×"%[item.day,item.time,item.lens,"热成像" if item.thermal else "照片",item.zoom]

func disarm():
	cancel.hide(); remove.text="删除照片"
	remove.remove_theme_color_override("font_color")

func erase():
	if selected<0: return
	if not cancel.visible:
		cancel.show(); remove.text="确认删除"
		remove.add_theme_color_override("font_color",Registry.RED)
		return
	disarm()
	if not camera.delete_photo(items[selected].file):
		info.text="删除失败，照片仍保留在相册中。"
		return
	camera.phone.open("gallery",false)
