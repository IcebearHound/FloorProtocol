extends Control
## Runtime 4:3 education-film artwork; synthesized narration and exported master
## share these twelve shots. Live identifiers and subtitles remain readable.
const Broadcast=preload("res://scripts/campaign/five_day_broadcast.gd")
const PAPER=Color("dfdccb")
const INK=Color("292e2b")
const RED=Color("803c34")
const GREEN=Color("536d62")
var codes={}
var seconds=0.0
var show_subtitles=true
var reduce_motion=false
var font: Font=preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
var subtitle: RichTextLabel
var frame_data={}

func _ready():
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	subtitle=RichTextLabel.new(); subtitle.mouse_filter=Control.MOUSE_FILTER_IGNORE
	subtitle.bbcode_enabled=false; subtitle.scroll_active=false
	subtitle.add_theme_font_override("normal_font",font)
	subtitle.add_theme_color_override("default_color",PAPER)
	subtitle.add_theme_constant_override("line_separation",5)
	add_child(subtitle)
	resized.connect(refresh)
	refresh()

func present(at: float,session_codes: Dictionary,subtitles_enabled: bool=true):
	seconds=clampf(at,0,191); codes=session_codes; show_subtitles=subtitles_enabled
	refresh()

func refresh():
	frame_data=Broadcast.frame(seconds,codes)
	if is_instance_valid(subtitle):
		var scale_factor=size.x/1024.0
		subtitle.position=Vector2(48,568)*scale_factor
		subtitle.size=Vector2(928,188)*scale_factor
		subtitle.add_theme_font_size_override("normal_font",maxi(12,roundi(28*scale_factor)))
		subtitle.text=str(frame_data.get("subtitle","")) if show_subtitles else ""
	queue_redraw()

func label(text: String,at: Vector2,font_size: int=28,color: Color=INK,center: bool=true):
	var heading_font=preload("res://scripts/horror_typography.gd").FONT
	var x=at.x-heading_font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x*.5 if center else at.x
	draw_string(heading_font,Vector2(x,at.y),text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,color)

func person(at: Vector2,color: Color=INK,pose: int=0):
	draw_arc(at+Vector2(0,-78),18,0,TAU,24,color,4,true)
	draw_line(at+Vector2(0,-59),at+Vector2(0,-8),color,5,true)
	draw_line(at+Vector2(0,-8),at+Vector2(-23,32),color,5,true)
	draw_line(at+Vector2(0,-8),at+Vector2(23,32),color,5,true)
	draw_line(at+Vector2(0,-44),at+Vector2(-30,-18),color,5,true)
	draw_line(at+Vector2(0,-44),at+Vector2(33,-64 if pose else -18),color,5,true)

func box(rect: Rect2,text: String,color: Color=GREEN):
	draw_rect(rect,color,false,3)
	label(text,rect.get_center()+Vector2(0,10),28,color)

func arrow(a: Vector2,b: Vector2,color: Color=GREEN):
	draw_line(a,b,color,4,true)
	var d=(a-b).normalized()
	draw_line(b,b+d.rotated(.6)*17,color,4,true); draw_line(b,b+d.rotated(-.6)*17,color,4,true)

func door(x: float):
	draw_rect(Rect2(x,220,108,260),INK,false,5)
	draw_circle(Vector2(x+85,355),5,INK)

func _draw():
	if frame_data.is_empty(): return
	draw_set_transform(Vector2.ZERO,0,Vector2(size.x/1024.0,size.y/768.0))
	draw_rect(Rect2(0,0,1024,768),PAPER)
	# Texture only on artwork; typography and subtitle panel are drawn afterward.
	for y in range(6,550,5): draw_line(Vector2(0,y),Vector2(1024,y),Color(0,0,0,.028),1)
	draw_rect(Rect2(32,24,960,515),GREEN,false,2)
	label("国家应急广播",Vector2(64,70),28,INK,false)
	label("槐荫片区",Vector2(940,70),24,GREEN)
	draw_line(Vector2(64,89),Vector2(960,89),GREEN,2)
	label(frame_data.title,Vector2(512,150),40,RED)
	var shot=int(frame_data.id)
	var step=0 if reduce_motion else mini(3,int(float(frame_data.progress)*4))
	match shot:
		1:
			for i in 3: draw_rect(Rect2(352+i*110,255+i*18,90-i*13,90-i*13),GREEN)
			label("异常拟态生物防范通告",Vector2(512,430),34)
		2:
			for i in 5:
				draw_rect(Rect2(160+i*145,300-(i%2)*30,115,150+(i%2)*30),GREEN,false,3)
			person(Vector2(470,405),Color(RED,.35)); person(Vector2(480+step*2,408))
		3:
			door(470); person(Vector2(350,420),GREEN); person(Vector2(680,420),INK,1)
			label(["先问是谁","再问来意","查明预约","暂缓开门"][step],Vector2(512,510),28,RED)
		4:
			person(Vector2(230,360),GREEN,1)
			box(Rect2(350,220,250,80),"原存通讯录")
			box(Rect2(680,220,250,80),"社区 / 所在单位")
			arrow(Vector2(600,260),Vector2(680,260))
			box(Rect2(350,370,580,70),"不接转接电话，不拨临时号码",RED)
		5:
			box(Rect2(100,225,350,100),"订单：摄像头")
			box(Rect2(575,225,350,100),"实物：食品",RED)
			person(Vector2(345,465)); person(Vector2(465,465)); person(Vector2(585,465))
			draw_rect(Rect2(280,340,380,175),RED,false,2)
			label("同行互证仍须另行查问",Vector2(755,410),23,RED)
		6:
			person(Vector2(265,390),INK); person(Vector2(465,390),INK,1)
			arrow(Vector2(535,355),Vector2(685,355))
			box(Rect2(700,270,220,150),"医护观察区")
			label("受伤、惊慌、迟缓 ≠ 身份证据",Vector2(512,505),30,RED)
		7:
			for i in 4:
				box(Rect2(85+i*238,240,195,150),["前后门","窗户","车库","检修口"][i])
			arrow(Vector2(140,470),Vector2(890,470))
			label("保持屋内退路畅通",Vector2(512,440),30)
		8:
			for i in 5:
				box(Rect2(77+i*180,245,155,100),["水","即食食品","手电","医疗用品","收音机"][i])
			box(Rect2(180,400,665,80),"监控：确认实时标识与帧时间")
		9:
			person(Vector2(235,380),INK); box(Rect2(355,260,260,160),"伤情记录")
			arrow(Vector2(615,340),Vector2(735,340)); person(Vector2(820,380),GREEN)
			label("记下时间　保持联络　勿遗弃伤员",Vector2(512,490),30)
		10:
			label("明日凌晨 00:30",Vector2(512,260),52,RED)
			label("是否启动，以正式更新为准",Vector2(512,325),30)
			box(Rect2(130,400,320,85),"槐荫地铁站")
			arrow(Vector2(450,442),Vector2(580,442)); box(Rect2(580,400,320,85),"SAFE-07")
		11:
			for i in 3:
				box(Rect2(70+i*327,245,270,150),["核对最新批次","到指定核验区","确认列车和终点"][i])
				if i<2: arrow(Vector2(340+i*327,320),Vector2(394+i*327,320))
			label("未检查人员，不得直接进入站台",Vector2(512,490),30,RED)
		12:
			var lines=str(frame_data.card).split("\n")
			for i in lines.size(): label(lines[i],Vector2(512,210+i*43),26,RED if i==1 else INK)
	draw_rect(Rect2(0,550,1024,218),INK)
	draw_set_transform(Vector2.ZERO)
