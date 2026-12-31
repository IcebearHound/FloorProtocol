extends HBoxContainer
signal photo_deleted
## Full-size pixels stay with the two shots on the light table. The roll
## keeps one small preview per frame, in the camera's original order.
const Glass=preload("res://scripts/campaign/phone_glass_theme.gd")
const Registry=preload("res://scripts/registry_skin.gd")
const GOLD=Color("ffcd73")
const Loupe=preload("res://scripts/campaign/album_loupe.gd")
var camera
var items=[]
var rows=[]
var previews=[]
var _loaded=PackedByteArray()
var selected=-1
var partner=-1
var loupe: Loupe
var picture: TextureRect
var wipe
var unavailable: Label
var info: Label
var strip: ScrollContainer
var remove: Button
var cancel: Button
var compare: Button
var enlarge: Button
var hint: Label
var _full={}
var _armed=""
var _album=""
const HEIGHT=128
const GAP=10

class Frame extends Button:
	var stamp=""
	var lens=""
	var thermal=false
	var marked=false
	var paired=false

	func _draw():
		var accent=GOLD if marked else Glass.GREEN if paired else Glass.MUTED
		var tone=Glass.BLUE if thermal else accent
		draw_string(Registry.INDEX,Vector2(8,size.y-10),stamp,HORIZONTAL_ALIGNMENT_LEFT,-1,16,Glass.INK)
		var x=14.+Registry.INDEX.get_string_size(stamp,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x
		draw_string(Registry.BODY,Vector2(x,size.y-10),lens,HORIZONTAL_ALIGNMENT_RIGHT,size.x-x-8,14,tone)
		if marked: draw_style_box(Glass.style("focus",0),Rect2(Vector2.ZERO,size))
		elif paired: draw_rect(Rect2(10,size.y-3,size.x-20,2),Glass.GREEN)

func setup(sensor):
	camera=sensor
	_album=camera.album
	items=camera.photos.duplicate()
	name="ContactSheet"
	add_theme_constant_override("separation",20)
	custom_minimum_size.y=maxf(360,camera.phone.c.panel.size.y-160)
	var stage=VBoxContainer.new()
	stage.size_flags_horizontal=SIZE_EXPAND_FILL
	stage.add_theme_constant_override("separation",12)
	add_child(stage)
	var mat=PanelContainer.new()
	mat.add_theme_stylebox_override("panel",Glass.style("field",0))
	mat.size_flags_vertical=SIZE_EXPAND_FILL
	stage.add_child(mat)
	loupe=Loupe.new(); picture=loupe.picture; wipe=loupe.wipe
	mat.add_child(loupe)
	loupe.magnified.connect(_zoom_label)
	loupe.touched.connect(_keep)
	unavailable=Label.new()
	unavailable.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	unavailable.mouse_filter=MOUSE_FILTER_IGNORE
	Registry.type(unavailable,Registry.BODY,19,Glass.MUTED)
	mat.add_child(unavailable)
	var bar=camera.phone.apps.row(stage)
	info=camera.phone.apps.text(bar,"",17)
	info.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	info.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	info.max_lines_visible=1
	enlarge=action(bar,"放大",loupe.toggle,116)
	enlarge.name="EnlargePhoto"
	compare=action(bar,"滑动对照",toggle_compare,134)
	compare.name="ComparePhoto"; compare.theme_type_variation="PhonePrimary"
	var rail=VBoxContainer.new()
	rail.custom_minimum_size.x=320
	rail.add_theme_constant_override("separation",12)
	add_child(rail)
	var title=camera.phone.apps.row(rail)
	var count=camera.phone.apps.text(title,"%02d  /  60"%items.size(),22,Glass.BLUE)
	Registry.type(count,Registry.INDEX,22,GOLD if items.size()>=60 else Glass.BLUE)
	count.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	strip=ScrollContainer.new()
	strip.size_flags_vertical=SIZE_EXPAND_FILL
	strip.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	strip.follow_focus=true
	rail.add_child(strip)
	var list=GridContainer.new(); list.columns=2
	list.size_flags_horizontal=SIZE_EXPAND_FILL
	list.add_theme_constant_override("h_separation",10)
	list.add_theme_constant_override("v_separation",GAP)
	strip.add_child(list)
	var actions=Control.new()
	actions.custom_minimum_size.y=42
	rail.add_child(actions)
	hint=camera.phone.apps.text(actions,"按住照片细看",15,Glass.MUTED)
	hint.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	hint.offset_right=-120; hint.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	cancel=action(actions,"取消",disarm,112)
	remove=action(actions,"删除照片",erase,112)
	remove.name="RemovePhoto"
	for b in [cancel,remove]:
		b.set_anchors_and_offsets_preset(PRESET_RIGHT_WIDE)
		b.offset_left=-112
	remove.hide(); cancel.hide()
	var empty=items.is_empty()
	var dock=title
	if empty:
		dock=MarginContainer.new()
		dock.add_theme_constant_override("margin_top",194)
		mat.add_child(dock)
	var back=action(dock,"打开相机" if empty else "继续拍摄",camera.phone.open.bind("camera"),180 if empty else 146)
	back.name="ResumeCamera"; back.icon=Glass.glyph("camera"); back.expand_icon=true
	back.add_theme_constant_override("icon_max_width",27)
	if empty:
		set_process(false)
		bar.hide(); rail.hide(); loupe.hide(); unavailable.hide()
		back.theme_type_variation="PhonePrimary"
		back.size_flags_horizontal=SIZE_SHRINK_CENTER
		back.size_flags_vertical=SIZE_SHRINK_CENTER
		back.custom_minimum_size.y=50
		var glow=GradientTexture2D.new()
		glow.gradient=Gradient.new()
		glow.gradient.colors=PackedColorArray([Color("273039"),Color("101114")])
		glow.width=256; glow.height=128
		glow.fill=GradientTexture2D.FILL_RADIAL
		glow.fill_from=Vector2(.5,.42); glow.fill_to=Vector2(.5,1.)
		mat.draw.connect(_finder.bind(mat,glow))
		return
	var initial=0
	for i in items.size():
		add_row(list,i)
		if camera.selected==items[i].file: initial=i
	_loaded.resize(items.size())
	select(initial)
	reveal_selected.call_deferred()
	get_window().focus_exited.connect(cancel_deletion)
	visibility_changed.connect(cancel_deletion)

func reveal_selected():
	if is_visible_in_tree(): strip.ensure_control_visible(rows[selected])

func cancel_deletion():
	if cancel.visible: disarm()

# An empty viewfinder uses the same four brackets and gold focus mark as
# the live camera. Opening it is a real handset action, not a fake shot.
func _finder(surface: Control,glow: Texture2D):
	surface.draw_texture_rect(glow,Rect2(Vector2(6,6),surface.size-Vector2(12,12)),false)
	var center=(surface.size*.5).round()
	var extent=(surface.size*.5-Vector2(42,36)).max(Vector2(4,4))
	for side in [-1,1]:
		var x=center.x+side*extent.x/3.
		var y=center.y+side*extent.y/3.
		surface.draw_line(Vector2(x,36),Vector2(x,surface.size.y-36),Color("b2bcc41c"))
		for half in [-1,1]:
			surface.draw_line(Vector2(center.x+half*extent.x,y),Vector2(center.x+half*extent.x/3.,y),Color("b2bcc41c"))
	for d in [Vector2(-1,-1),Vector2(1,-1),Vector2(-1,1),Vector2(1,1)]:
		var a=center+extent*d
		surface.draw_polyline(PackedVector2Array([a-Vector2(0,d.y*30),a,a-Vector2(d.x*30,0)]),Color("c7c9c9a8"),2.)
	var at=center-Vector2(0,77)
	surface.draw_circle(at,47.,Color("1d222b"),true,-1.,true)
	surface.draw_circle(at,45.,Color("474c56"),false,1.5,true)
	for i in 6:
		var d=Vector2.UP.rotated(i*TAU/6.)
		surface.draw_arc(at,34.,d.angle(),d.angle()+.88,16,GOLD,2.,true)
		surface.draw_line(at+d*34,at+d.rotated(.84)*15,GOLD,2.,true)
	surface.draw_circle(at,4.,GOLD,true,-1.,true)
	surface.draw_string(Registry.BODY,Vector2(0,center.y+10),"还没有照片",HORIZONTAL_ALIGNMENT_CENTER,surface.size.x,25,Glass.INK)
	surface.draw_string(Registry.BODY,Vector2(0,center.y+44),"这里只显示本次调查保存在本机的照片。",HORIZONTAL_ALIGNMENT_CENTER,surface.size.x,16,Glass.MUTED)
	surface.draw_string(Registry.INDEX,Vector2(63,69),"00  /  60",HORIZONTAL_ALIGNMENT_LEFT,-1,19,Glass.MUTED)

func action(parent: Control,title: String,callback: Callable,width: int) -> Button:
	var button=camera.phone.button(title,callback,width)
	button.autowrap_mode=TextServer.AUTOWRAP_OFF
	button.icon=null; button.tooltip_text=""
	parent.add_child(button)
	return button

func add_row(list: Control,i: int):
	var item=items[i]
	var button=Frame.new()
	button.name="Photo"+str(i)
	button.custom_minimum_size=Vector2(136,HEIGHT)
	button.size_flags_horizontal=SIZE_EXPAND_FILL
	button.mouse_default_cursor_shape=CURSOR_POINTING_HAND
	button.pressed.connect(select.bind(i))
	button.stamp="D%d  %s"%[item.get("day",1),item.get("time","--:--")]
	button.thermal=item.get("thermal",false)
	button.lens=item.get("lens","照片")
	if button.thermal and button.lens in ["前置","后置","照片"]: button.lens="热成像"
	button.accessibility_name=button.stamp+"  "+button.lens
	button.add_theme_stylebox_override("normal",Glass.style("field",0))
	rows.append(button); list.add_child(button)
	var thumb=TextureRect.new()
	thumb.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	thumb.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	thumb.mouse_filter=MOUSE_FILTER_IGNORE
	previews.append(thumb); button.add_child(thumb)
	thumb.set_anchors_and_offsets_preset(PRESET_FULL_RECT,PRESET_MODE_MINSIZE,6)
	thumb.offset_bottom=-33

func read(i: int) -> Image:
	var file=str(items[i].file)
	if not file.is_valid_filename(): return null
	var path=_album.path_join(file)
	return Image.load_from_file(path) if FileAccess.file_exists(path) else null

func preview(i: int,image: Image):
	if not image or image.is_empty(): return
	var factor=minf(1.,minf(300./image.get_width(),182./image.get_height()))
	if factor<1.:
		image.resize(maxi(1,roundi(factor*image.get_width())),maxi(1,roundi(factor*image.get_height())),Image.INTERPOLATE_BILINEAR)
	previews[i].texture=ImageTexture.create_from_image(image)

func full(i: int) -> Texture2D:
	if _full.has(i): return _full[i]
	var image=read(i)
	if not image or image.is_empty(): return null
	if _full.size()>=2:
		for j in _full.keys():
			if j!=selected and j!=partner:
				_full.erase(j)
				break
	_full[i]=ImageTexture.create_from_image(image)
	if not previews[i].texture: preview(i,image)
	return _full[i]

func _process(_delta):
	if not is_visible_in_tree(): return
	# Start at the current row, including when reopening near frame 60.
	var first=2*(strip.scroll_vertical/(HEIGHT+GAP))
	for offset in previews.size():
		var i=(first+offset)%previews.size()
		if _loaded[i]: continue
		_loaded[i]=1
		if previews[i].texture: continue
		if i==partner: full(i)
		else: preview(i,read(i))
		return
	set_process(false)

func _frame(i: int,marked: bool,paired: bool):
	if i<0: return
	rows[i].marked=marked; rows[i].paired=paired
	rows[i].queue_redraw()

func select(i: int):
	if selected==i:
		disarm()
		return
	_frame(selected,false,false)
	_frame(partner,false,false)
	selected=i
	camera.selected=items[i].file
	partner=find_partner(i)
	var image=full(i)
	loupe.show_photo(image)
	unavailable.visible=not image
	unavailable.text="找不到这张照片"
	if not image: partner=-1
	_frame(selected,true,false)
	_frame(partner,false,true)
	disarm()

# Old album entries and received frames have no optical pose. Never guess
# a match from a timestamp, the filename or the player's position.
static func matches(a: Dictionary,b: Dictionary) -> bool:
	for shot in [a,b]:
		if not shot.has_all(["thermal","zoom","day"]) or shot.get("lens","")!="后置" or not shot.get("frame") is Array or shot.frame.size()!=9: return false
		for value in shot.frame:
			if typeof(value) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(value): return false
		if typeof(shot.get("taken")) not in [TYPE_INT,TYPE_FLOAT]: return false
	if a.thermal==b.thermal or a.zoom!=b.zoom or a.day!=b.day or a.get("scene")!=b.get("scene"): return false
	if absf(a.taken-b.taken)>120.: return false
	for i in [0,3,6]:
		var offset=Vector3(a.frame[i]-b.frame[i],a.frame[i+1]-b.frame[i+1],a.frame[i+2]-b.frame[i+2])
		if offset.length()>(.025 if i==0 else .005): return false
	return true

func find_partner(i: int) -> int:
	for distance in range(1,items.size()):
		for j in [i-distance,i+distance]:
			if j>=0 and j<items.size() and matches(items[i],items[j]): return j
	return -1

func toggle_compare():
	if wipe.visible:
		disarm()
		return
	if partner<0 or cancel.visible: return
	var other=full(partner)
	if not other or other.get_size()!=loupe.original.get_size():
		_frame(partner,false,false)
		partner=-1; compare.hide()
		info.text="无法对照，请重新拍摄另一张照片"
		return
	loupe.show_pair(other,items[selected].thermal)
	remove.hide()
	var light=items[partner] if items[selected].thermal else items[selected]
	var heat=items[selected] if items[selected].thermal else items[partner]
	info.text="第 %d 天    照片 %s   /   热成像 %s    ·    后置 %.0f×"%[light.day,light.get("time","--:--"),heat.get("time","--:--"),light.zoom]
	compare.text="返回单张"
	_zoom_label()

func _keep():
	if cancel.visible: disarm()

func _zoom_label():
	enlarge.visible=loupe.original!=null
	enlarge.text="放大" if loupe.zoom==1 else "%d×   还原"%loupe.zoom
	if wipe.visible: hint.text="拖动分界线" if loupe.zoom==1 else "拖动画面或分界线"
	elif loupe.original: hint.text="按住照片细看" if loupe.zoom==1 else "拖动查看细节"
	else: hint.text=""

func disarm():
	loupe.close_pair()
	compare.visible=partner>=0
	compare.text="滑动对照"
	_armed=""
	cancel.hide(); remove.text="删除照片"
	remove.set_anchors_and_offsets_preset(PRESET_RIGHT_WIDE)
	remove.offset_left=-112
	remove.visible=not items.is_empty()
	remove.remove_theme_color_override("font_color")
	hint.show()
	_zoom_label()
	if selected<0: return
	var item=items[selected]
	var sensor=item.get("lens","照片")
	if item.get("thermal",false): sensor+=" · 热成像"
	info.text="第 %d 天    %s     /     %s    %.0f×"%[item.get("day",1),item.get("time","--:--"),sensor,item.get("zoom",1.)]

func erase():
	if selected<0 or wipe.visible or not is_visible_in_tree(): return
	if camera.album!=_album: cancel_deletion(); return
	if not cancel.visible:
		_armed=items[selected].file
		compare.hide(); enlarge.hide(); hint.hide()
		# A second click at the same point means keep. Move the real button
		# now, not on the container's next layout pass.
		remove.set_anchors_and_offsets_preset(PRESET_LEFT_WIDE)
		remove.offset_right=112
		remove.text="确认删除"
		remove.add_theme_color_override("font_color",Registry.RED)
		cancel.show(); cancel.grab_focus()
		return
	var confirmed=_armed
	disarm()
	if confirmed!=items[selected].file or confirmed!=camera.selected: return
	if not camera.delete_photo(confirmed):
		info.text="删除失败，照片仍保留在相册中。"
		return
	if photo_deleted.has_connections(): photo_deleted.emit()
	else: camera.phone.open("gallery",false)
