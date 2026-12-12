extends Control

# A view from the bathroom doorway: two fasteners beside the toilet, the old
# seat opposite. Draw only their original layout; inspection supplies condition.
const HATCH_VIEW_SIZE=Vector2(190,132)
const HATCH_VIEW_MARKS='<path d="M55 13H175V111H55Z M82 123h66"/><rect x="12" y="19" width="27" height="13" rx="3"/><path d="M15 32v12c0 24 21 24 21 0V32"/><rect x="49" y="26" width="18" height="11" rx="2"/><rect x="49" y="88" width="18" height="11" rx="2"/><rect x="162" y="58" width="22" height="12" rx="2"/>'
var hatch_view: Texture2D
var selected=0
var note: Label
var tabs=[]
const SECTIONS=["去地铁","检修井","工具箱","闭锁","活地板"]
const NOTES=[
	"从卫生间下到干道，向东走到交汇口，北转过地铁闸。沿排水井旁的步道去维护通道，再到核验区。图上距离仅供辨路。",
	"低压旁路在车库西墙外，沿花池旁的窄路找到检修井。梯笼只载一人：合上密闭门，按住控制下行。松开即停，可中途折返。",
	"导索从窄路北端通到井口。在屋内机械指示处或井底观察端放行、回收工具箱。遇阻会停，清障后继续。独自出门可先放行。",
	"核对本图模块与井下维护段铭牌。装好模块，等拨杆回位，再摇紧末段。恢复低压旁路、机械闭锁后才可开地铁闸。市政侧仍须单独隔离。",
	"固定点有三处。旧锁座要亲眼看。\n社区最后留言：「你们那房子底下有条检修道，能通地铁。图纸应该还在一楼柜子里，蓝色文件夹，下层找找。」"
]

func legend(c):
	var controls=HBoxContainer.new(); c.panel_body.add_child(controls)
	for i in SECTIONS.size():
		c.field_panel.verb(c,SECTIONS[i],"legend",select.bind(i),controls)
		var tab=controls.get_child(-1)
		tab.toggle_mode=true
		tabs.append(tab)
	note=c.label("",19)
	note.custom_minimum_size.y=88; c.panel_body.add_child(note)
	select(0)

func select(index: int):
	selected=index
	for i in tabs.size(): tabs[i].set_pressed_no_signal(index==i)
	note.text=NOTES[index]; queue_redraw()

func _ready():
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	var labels=[["服务侧检修井 · 车库西墙外",Vector2(25,20)],["卫生间活地板",Vector2(69,110)],["干式检修支路",Vector2(265,110)],["交汇口",Vector2(472,110)],["地铁分隔闸 → 维护通道 → 核验区",Vector2(420,20)],["市政隔离栅 → 排水检修步道",Vector2(420,235)],["卫生间盖板 · 从门口俯看",Vector2(25,169)],["靠马桶一侧有两处固定点",Vector2(160,211)],["对边的旧锁座须现场检查",Vector2(160,243)]]
	for row in labels:
		var text=Label.new(); text.text=row[0]; text.position=row[1]; text.size=Vector2(375,40); text.add_theme_font_override("font",load("res://assets/fonts/NotoSansCJKsc-Regular.otf")); text.add_theme_font_size_override("font_size",17); text.modulate=Color("#ede7de"); add_child(text)
	var page=Image.new()
	var svg='<svg xmlns="http://www.w3.org/2000/svg" width="190" height="132" viewBox="0 0 190 132"><g fill="none" stroke="#bfceda" stroke-width="3.5" stroke-linecap="round" stroke-linejoin="round">'+HATCH_VIEW_MARKS+'</g></svg>'
	if page.load_svg_from_string(svg)==OK: hatch_view=ImageTexture.create_from_image(page)
	queue_redraw()

func _draw():
	draw_rect(Rect2(Vector2.ZERO,size),Color("#232a32"))
	var line=Color("#bfceda")
	for pair in [[Vector2(50,155),Vector2(455,155)],[Vector2(50,70),Vector2(50,155)],[Vector2(455,155),Vector2(455,70)],[Vector2(455,155),Vector2(455,225)],[Vector2(455,70),Vector2(765,70)]]: draw_line(pair[0],pair[1],line,4,true)
	var route=[
		[Vector2(95,155),Vector2(455,155),Vector2(455,70),Vector2(765,70)],
		[Vector2(50,70),Vector2(50,155),Vector2(95,155)],
		[Vector2(220,70),Vector2(50,70)],
		[Vector2(455,225),Vector2(455,70),Vector2(521,70)],
		[Vector2(95,155),Vector2(95,163)]
	][selected]
	draw_polyline(PackedVector2Array(route),Color("ffbd75"),5,true)
	draw_circle(route[-1],10,Color("ffbd75"),false,2,true)
	draw_rect(Rect2(515,55,12,30),Color("e5bd71")); draw_rect(Rect2(440,192,30,12),Color("82b2d0"))
	draw_circle(Vector2(95,155),12,line); draw_circle(Vector2(455,155),7,line)
	draw_rect(Rect2(40,60,20,20),Color("e5bd71"))
	if hatch_view:
		var detail_size=HATCH_VIEW_SIZE*.67
		draw_texture_rect(hatch_view,Rect2(Vector2(24,205),detail_size),false)
