extends Control
## A sectional elevation printed as a two-ink night plate. Static art redraws
## only on resize; the native bar below is driven by the actual loading job.
const Lookout=preload("res://scripts/registry_lookout.gd")
const Visual=preload("res://scripts/registry_skin.gd")
var caption: Label
var progress: ProgressBar
var amount: Label
var cancel_label="":
	set(value):
		if cancel_label==value: return
		cancel_label=value
		queue_redraw()
func _ready():
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter=MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var glass=Lookout.new()
	glass.name="NightWindows"; add_child(glass)
	var body=VBoxContainer.new(); body.anchor_left=.066; body.anchor_top=.788
	body.anchor_right=.43; body.anchor_bottom=.788; body.add_theme_constant_override("separation",12); add_child(body)
	var row=HBoxContainer.new(); body.add_child(row)
	caption=Label.new(); caption.size_flags_horizontal=SIZE_EXPAND_FILL; Visual.type(caption,Visual.BODY,16,Visual.INK); row.add_child(caption)
	amount=Label.new(); Visual.type(amount,Visual.INDEX,18,Visual.MUTED); row.add_child(amount)
	progress=ProgressBar.new(); progress.show_percentage=false; progress.custom_minimum_size.y=4; body.add_child(progress)
	progress.value_changed.connect(func(v): amount.text="%02d%%"%roundi(v))
	amount.text="00%"
func face(corners: Array,ink: Color):
	draw_colored_polygon(PackedVector2Array(corners),ink)
func _draw():
	draw_set_transform(Vector2.ZERO,0,size/Vector2(1440,900))
	draw_rect(Rect2(0,0,1440,900),Visual.BASE)
	draw_rect(Rect2(743,82,596,736),Color("#d6cec0"))
	draw_rect(Rect2(773,111,536,678),Color("#c4604c"))
	# Front and return walls share a single projected floor datum.
	var corner=Lookout.CORNER
	var u=Lookout.FRONT; var v=Lookout.SIDE; var h=Vector2(0,392)
	var front=Color("#373638"); var side=Color("#252529"); var lit=Color("#d7c4aa")
	face([corner+u,corner,corner+h,corner+u+h],front)
	face([corner,corner+v,corner+v+h,corner+h],side)
	face([corner+u,corner+u+v,corner+v,corner],Color("#a79885"))
	# Offset rooftop stair enclosure.
	var p=corner+u*.50+v*.20
	var a=u*.28; var b=v*.36; var up=Vector2(0,-37)
	face([p+a,p,p+up,p+a+up],front); face([p,p+b,p+b+up,p+up],side)
	face([p+up+a,p+up,p+up+b,p+up+a+b],lit)
	var aerial=p+up+a*.7+b*.7
	draw_line(aerial,aerial-Vector2(0,24),side,1.5,true)
	draw_line(aerial-Vector2(10,14),aerial+Vector2(7,-20),side,1,true)
	for floor_index in 11:
		var floor_at=corner+Vector2(0,12+floor_index*34)
		draw_line(floor_at+u,floor_at,Color("#8a8177"),2,true)
		draw_line(floor_at,floor_at+v,Color("#615a54"),1.2,true)
		for col in 8:
			var q=floor_at+u*((col+.22)/8.0)+Vector2(0,6); var w=u*.078
			var window=Color("#f08b65") if floor_index==4 and col==3 else lit if (col*13+floor_index*17)%11 in [0,3,5] else Color("#171719")
			face([q,q+w,q+w+Vector2(0,19),q+Vector2(0,19)],window)
			draw_line(q+w*.56,q+w*.56+Vector2(0,19),front,1,true)
		for col in 4:
			var q=floor_at+v*((col+.20)/4.0)+Vector2(0,6); var w=v*.15
			face([q,q+w,q+w+Vector2(0,19),q+Vector2(0,19)],Color("#857a6e") if (col+floor_index*3)%7==0 else Color("#151517"))
	draw_string(Visual.INDEX,Vector2(795,156),"PL.  01",HORIZONTAL_ALIGNMENT_LEFT,-1,20,Color("#362a28"))
	draw_line(Vector2(795,746),Vector2(1286,746),Color("#523a35"),1)
	draw_string(Visual.BODY,Vector2(795,773),"槐荫里   /   住宅立面",HORIZONTAL_ALIGNMENT_LEFT,-1,15,Color("#251e1d"))
	draw_string(Visual.INDEX,Vector2(1185,773),"FIG.  01—A",HORIZONTAL_ALIGNMENT_LEFT,-1,17,Color("#352421"))
	draw_rect(Rect2(96,82,10,24),Visual.RED)
	draw_string(Visual.INDEX,Vector2(122,103),"NIGHT REGISTRY    /    07",HORIZONTAL_ALIGNMENT_LEFT,-1,21,Visual.INK)
	draw_texture_rect(Visual.WORDMARK,Rect2(95,127,448,168),false)
	draw_line(Vector2(96,815),Vector2(617,815),Visual.RULE,1)
	if cancel_label.is_empty():
		draw_string(Visual.BODY,Vector2(96,846),"先核验，再相信。",HORIZONTAL_ALIGNMENT_LEFT,-1,17,Visual.MUTED)
	else:
		draw_rect(Rect2(96,826,47,26),Visual.RED)
		draw_string(Visual.INDEX,Vector2(96,846),"ESC",HORIZONTAL_ALIGNMENT_CENTER,47,18,Visual.INK)
		draw_string(Visual.BODY,Vector2(153,846),cancel_label,HORIZONTAL_ALIGNMENT_LEFT,-1,17,Visual.INK)
