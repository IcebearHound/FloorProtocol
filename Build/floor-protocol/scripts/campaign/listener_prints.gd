extends Button
## Two pictures, one shutter position. Nothing changes until the recipient
## chooses to look. Reading or switching pictures never submits a task.
const Ink=preload("res://scripts/registry_skin.gd")
const KEY="D5-02/other_flat"
var c
var pictures: Array[Texture2D]
var page=0
var stamp=StyleBoxFlat.new()
var answered=false

func attach(column: Control,chapter):
	c=chapter
	name="UpstairsPrints"
	pictures=[load("res://assets/fieldwork/upstairs_01.webp"),load("res://assets/fieldwork/upstairs_02.webp")]
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	size_flags_horizontal=Control.SIZE_EXPAND_FILL
	custom_minimum_size=Vector2(196.,125.)
	stamp.bg_color=Color(.023,.03,.032,.85)
	stamp.set_corner_radius_all(12)
	for style in ["normal","hover","focus","pressed","disabled"]:
		add_theme_stylebox_override(style,StyleBoxEmpty.new())
	for event in [mouse_entered,mouse_exited,focus_entered,focus_exited]:
		event.connect(queue_redraw)
	resized.connect(fit)
	pressed.connect(turn)
	announce()
	column.add_child(self)

func fit():
	custom_minimum_size.y=roundf(size.x*.625)
	queue_redraw()

func announce():
	accessibility_name="周师傅转来的客厅照片，第 %d 张，共两张。按下切换。"%(page+1)
	queue_redraw()

func turn():
	page=1-page
	announce()
	if page==1 and not answered and c.public.get("five_day",{}).get("event","")=="D5-02":
		answered=true
		var door=c.targets.get("home_door")
		if is_instance_valid(door): c.game.sound.spatial("rain_tap",door.global_position,-8.)

func _draw():
	var paper=Rect2(Vector2.ZERO,size)
	draw_texture_rect(pictures[page],paper,false)
	var lit=is_hovered() or has_focus()
	var tint=Color("ffd099") if lit else Color("ebe7db")
	var at=Vector2(size.x-110,size.y-35)
	draw_style_box(stamp,Rect2(at,Vector2(102,27)))
	draw_string(Ink.BODY,at+Vector2(0,19),"1 / 2   下一张" if page==0 else "2 / 2   上一张",HORIZONTAL_ALIGNMENT_CENTER,102,14,tint)
	if lit: draw_rect(paper.grow(-1.),Color(tint,.72),false,2.)
