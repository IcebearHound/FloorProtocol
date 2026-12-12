extends Control
## A portrait scanner inside its own handset; the camera sensor is shared.
const Glass=preload("res://scripts/campaign/phone_glass_theme.gd")
const DESIGN=Vector2(390,744)
const PREVIEW=Rect2(20,112,350,510)
const REGION=Rect2(50,130,250,250)
var phone
var surface: Control
var preview: TextureRect
var clock: Label
var scan_frame: Control
var navigation=[]
var sweep=0.0

func setup(owner_phone,texture: Texture2D):
	phone=owner_phone; name="JuxinScanner"; set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); mouse_filter=Control.MOUSE_FILTER_IGNORE
	var backdrop=ColorRect.new(); backdrop.color=Color(0.02,.025,.035,.9); backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); backdrop.mouse_filter=Control.MOUSE_FILTER_IGNORE; add_child(backdrop)
	surface=Control.new(); surface.name="PortraitScannerPhone"; surface.size=DESIGN; surface.mouse_filter=Control.MOUSE_FILTER_IGNORE; surface.theme=phone.c.panel.theme; add_child(surface)
	var shell=Panel.new(); shell.size=DESIGN; shell.mouse_filter=Control.MOUSE_FILTER_IGNORE; var style=StyleBoxFlat.new(); style.bg_color=Glass.BACKGROUND; style.set_corner_radius_all(32); style.border_color=Color("535d70"); style.set_border_width_all(2); shell.add_theme_stylebox_override("panel",style); surface.add_child(shell)
	clock=label(phone.time_text(),Vector2(30,20),Vector2(72,26),17)
	var island=Panel.new(); island.position=Vector2(132,18); island.size=Vector2(126,28); island.mouse_filter=Control.MOUSE_FILTER_IGNORE; var black=StyleBoxFlat.new(); black.bg_color=Color("07090d"); black.set_corner_radius_all(14); island.add_theme_stylebox_override("panel",black); surface.add_child(island)
	var status=preload("res://scripts/campaign/phone_status.gd").new(); status.phone=phone; status.position=Vector2(260,20); surface.add_child(status)
	var title=label("扫一扫",Vector2(72,66),Vector2(246,32),21); title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var back=phone.button("",phone.open.bind("juxin"),44); Glass.circle(back,"back"); back.position=Vector2(20,60); back.size=Vector2(44,44); back.tooltip_text="返回巨信 · Esc"; surface.add_child(back)
	var close=phone.button("",phone.c.close_panel,44); Glass.circle(close,"close"); close.position=Vector2(326,60); close.size=Vector2(44,44); close.tooltip_text="收起手机 · Tab"; surface.add_child(close)
	navigation=[back,close]
	var camera_area=Control.new(); camera_area.position=PREVIEW.position; camera_area.size=PREVIEW.size; camera_area.clip_contents=true; camera_area.mouse_filter=Control.MOUSE_FILTER_IGNORE; surface.add_child(camera_area)
	preview=TextureRect.new(); preview.name="PortraitScanViewfinder"; preview.expand_mode=TextureRect.EXPAND_IGNORE_SIZE; preview.stretch_mode=TextureRect.STRETCH_SCALE; preview.texture=texture; preview.size=PREVIEW.size; preview.mouse_filter=Control.MOUSE_FILTER_IGNORE; camera_area.add_child(preview)
	scan_frame=Control.new(); scan_frame.name="ScanFrame"; scan_frame.size=PREVIEW.size; scan_frame.mouse_filter=Control.MOUSE_FILTER_IGNORE; camera_area.add_child(scan_frame); scan_frame.draw.connect(draw_guide.bind(scan_frame))
	var hint=label("将完整二维码放入框内",Vector2(30,644),Vector2(330,28),18); hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var help=label("靠近队友 · 鼠标调整镜头\nWASD 移动 · F1 释放鼠标",Vector2(30,680),Vector2(330,42),13); help.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; help.add_theme_color_override("font_color",Glass.MUTED)
	resized.connect(layout); layout()

func label(value: String,at: Vector2,extent: Vector2,font_size: int) -> Label:
	var node=Label.new(); node.text=value; node.position=at; node.size=extent; node.add_theme_font_size_override("font_size",font_size); node.mouse_filter=Control.MOUSE_FILTER_IGNORE; surface.add_child(node); return node

func layout():
	if not is_instance_valid(surface): return
	var factor=maxf(.1,minf(1.0,minf((size.x-32)/DESIGN.x,(size.y-32)/DESIGN.y)))
	surface.scale=Vector2.ONE*factor; surface.position=(size-DESIGN*factor)*.5

func sensor_region() -> Rect2:
	return Rect2(REGION.position/PREVIEW.size,REGION.size/PREVIEW.size)

func ui_hit(at: Vector2) -> bool:
	for button in navigation:
		if button.get_global_rect().has_point(at): return true
	return false

func draw_guide(guide: Control):
	var tint=Color(0,0,0,.48)
	guide.draw_rect(Rect2(0,0,PREVIEW.size.x,REGION.position.y),tint)
	guide.draw_rect(Rect2(0,REGION.end.y,PREVIEW.size.x,PREVIEW.size.y-REGION.end.y),tint)
	guide.draw_rect(Rect2(0,REGION.position.y,REGION.position.x,REGION.size.y),tint)
	guide.draw_rect(Rect2(REGION.end.x,REGION.position.y,PREVIEW.size.x-REGION.end.x,REGION.size.y),tint)
	for corner in [Vector2(0,0),Vector2(1,0),Vector2(0,1),Vector2(1,1)]:
		var at=REGION.position+REGION.size*corner; var direction=Vector2(1 if corner.x==0 else -1,1 if corner.y==0 else -1)
		guide.draw_line(at,at+Vector2(direction.x*28,0),Glass.GREEN,4,true); guide.draw_line(at,at+Vector2(0,direction.y*28),Glass.GREEN,4,true)
	var line_y=REGION.position.y+REGION.size.y*(.5-.48*cos(sweep*TAU))
	guide.draw_line(Vector2(REGION.position.x+8,line_y),Vector2(REGION.end.x-8,line_y),Color(.20,.83,.42,.8),2,true)

func _process(delta):
	sweep=fmod(sweep+delta*.42,1.0)
	if is_instance_valid(clock): clock.text=phone.time_text()
	if is_instance_valid(scan_frame): scan_frame.queue_redraw()
