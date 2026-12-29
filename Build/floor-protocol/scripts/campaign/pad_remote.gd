extends Control
## The ten buttons of the watch officer's spare remote. No game action lives
## here: the caller still sends the real press AND release to the current UI.
const Ink=preload("res://scripts/registry_skin.gd")
const FACE=preload("res://assets/dispatch_pad/field_remote.png")
const GLOW=Color("ffbf79")
const GREEN=Color("9ae0c7")
const PAPER=Color("ede1ce")
const DISPLAY=Rect2(57,73,654,86)
const BODY=Vector2(768,512)
const CENTRES=[103,248,389,529,668]
const HOT=[KEY_V,KEY_ENTER,KEY_SPACE,KEY_E,KEY_H,KEY_M,KEY_T,KEY_Z,KEY_J,KEY_BACKSPACE]
const NUM=[KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6,KEY_7,KEY_8,KEY_9,KEY_0]
const LABELS=["V","Enter","Space","E","H","M","T","Z","J","←"]
const TAGS=["核对","确认","动作","互动","辅助","放大","使用","切换","重议","撤回"]
const EXTRAS=[KEY_B,KEY_X,KEY_BRACKETLEFT,KEY_BRACKETRIGHT,KEY_P,KEY_K,KEY_L,KEY_U,KEY_O,KEY_Y]
const SYMBOLS=["B","X","[","]","P","K","L","U","O","Y"]
const BANKS=["辅助键","数字键","扩展键","手柄"]
const GUIDE=3
const MAIN=["RT","LT","X","Y","A","B","LB","RB","L3","R3"]
const VERBS=["操作","细看","次操作","手电","跳跃","蹲下","手机","背包","奔跑","回头"]
var opened=false
var page=0
var choice=0
var stick_gate=false
var mode=""
var news=false
var route=true
var below=false
var social=false
var journal=false
var remote_hint=0.

func _ready():
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=MOUSE_FILTER_IGNORE
	visible=false
	set_process(false)

func show_hint():
	if opened: return
	remote_hint=4.2; show(); set_process(true); queue_redraw()

func _process(delta):
	remote_hint-=delta
	if remote_hint<=0.: close()

func open(key: String,bulletin: bool,story: bool,facility=false,pranks=false,notebook=false):
	below=facility
	social=pranks
	journal=notebook
	mode=key; news=bulletin; route=story
	remote_hint=0.; set_process(false)
	page=0; choice=0; opened=true; stick_gate=true
	show(); queue_redraw()

func close():
	opened=false; hide(); set_process(false)

func flip(by: int):
	page=posmod(page+by,BANKS.size())
	choice=0; queue_redraw()

func select_by(by: Vector2i):
	var row=choice/5
	choice=posmod(choice%5+by.x,5)+(1-row if by.y else row)*5
	queue_redraw()

func aim(raw: Vector2):
	if raw.length()<.32:
		stick_gate=false; return
	if stick_gate or raw.length()<.61: return
	stick_gate=true
	select_by(Vector2i(int(signf(raw.x)),0) if absf(raw.x)>absf(raw.y) else Vector2i(0,int(signf(raw.y))))

func current() -> int:
	if page==GUIDE: return 0
	if page==2: return EXTRAS[choice]
	return NUM[choice] if page==1 else HOT[choice]

func line(at: Vector2,message: String,px: int,ink: Color,font: Font=Ink.BODY):
	var width=font.get_string_size(message,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	draw_string(font,at-Vector2(roundf(width*.5),0),message,HORIZONTAL_ALIGNMENT_LEFT,-1,px,ink)

func name_at(i: int) -> String:
	if journal and HOT[i]==KEY_J: return "值夜簿"
	if social and HOT[i]==KEY_Z: return "扇巴掌"
	if i==0 and news: return "快报"
	if i==4 and mode=="pin": return "换模式"
	if (not route or below) and i==4: return "急救"
	if (not route or below) and i==7: return "扫描"
	if mode=="desk" and i==6: return "切换"
	if mode=="field" and route and not below and i==6: return "拿取"
	return TAGS[i]

func extras(i: int) -> String:
	if i==0: return "背包"
	if i==1: return "拒绝" if route else "诱饵"
	if i in [2,3]: return "上一项" if i==2 else "下一项"
	if i==4: return "拍摄"
	if i==5 and mode=="field" and route and not below: return "骑肩"
	return ""

func command(i: int) -> String:
	if mode=="desk":
		return ["点击","右键","Q","F","点击","返回","Tab","背包","—","—"][i]
	if mode=="camera":
		return ["快门","变焦","热成像","变焦","快门","返回","收起","背包","—","—"][i]
	if mode=="bot":
		return ["操作","—","Q","F","空格","返回","收起","背包","—","—"][i]
	if mode=="pin" and i==3: return "换模式"
	if below and i==9: return "推开"
	if (not route or below) and i==1: return "使用"
	if not route and i==6: return "监控"
	return VERBS[i]

func _draw():
	if not opened:
		if remote_hint<=0.: return
		draw_set_transform(Vector2(size.x-219,34))
		draw_rect(Rect2(-8,-8,192,44),Color("141719ed"))
		draw_rect(Rect2(0,1,19,13),PAPER,false,1.7,true)
		draw_rect(Rect2(6,7,19,13),Color("141719"))
		draw_rect(Rect2(6,7,19,13),PAPER,false,1.7,true)
		line(Vector2(54,18),"VIEW",18,GLOW,Ink.INDEX)
		line(Vector2(129,18),"随身遥控",18,PAPER)
		return
	draw_rect(Rect2(Vector2.ZERO,size),Color(.012,.017,.024,.55))
	var zoom=minf(1.,minf((size.x-32)/BODY.x,(size.y-28)/BODY.y))
	var p=((size-BODY*zoom)*.5).round()
	draw_set_transform(p,0.,Vector2.ONE*zoom)
	draw_texture_rect(FACE,Rect2(Vector2(0,10),BODY),false,Color(0,0,0,.5))
	draw_texture_rect(FACE,Rect2(Vector2.ZERO,BODY),false)
	var accent=GLOW if page!=1 else GREEN
	for y in range(80,155,3): draw_line(Vector2(64,y),Vector2(703,y),Color(accent,.046))
	var title=BANKS[page]
	line(Vector2(133,127),"LB   ‹",28,PAPER,Ink.INDEX)
	line(Vector2(637,127),"›   RB",28,PAPER,Ink.INDEX)
	line(Vector2(384,117),title,27,accent)
	for i in BANKS.size(): draw_rect(Rect2(334+i*27,133,20,4),accent if i==page else Color(accent,.22))
	for i in 10:
		var lit=page!=GUIDE and choice==i
		var at=Vector2(CENTRES[i%5],235 if i<5 else 334)
		if lit:
			var key=Rect2(at-Vector2(57,34),Vector2(114,68))
			draw_rect(key,Color(GLOW,.13))
			draw_rect(key,GLOW,false,2.)
			draw_line(key.position+Vector2(35,0),key.position+Vector2(79,0),GLOW,4.)
		if page==1:
			line(at+Vector2(0,13),str((i+1)%10),39,GLOW if lit else PAPER,Ink.INDEX)
		elif page==2:
			var extra=extras(i)
			line(at+Vector2(0,13 if extra.is_empty() else -5),SYMBOLS[i],36 if extra.is_empty() else 23,GLOW if lit else GREEN,Ink.INDEX)
			if not extra.is_empty(): line(at+Vector2(0,22),extra,18,GLOW if lit else PAPER)
		else:
			var label=LABELS[i] if page==0 else MAIN[i]
			line(at+Vector2(0,-5),label,23,GLOW if lit else GREEN,Ink.BODY if label=="←" else Ink.INDEX)
			line(at+Vector2(0,22),name_at(i) if page==0 else command(i),18,GLOW if lit else PAPER)
	if page==GUIDE:
		line(Vector2(384,434),"左摇杆  指针    ·    右摇杆  滚动    ·    Y  输入" if mode=="desk" else "↑   R     ·     ↓   N     ·     ←   C     ·     →   G",20,PAPER)
	else:
		line(Vector2(170,434),"摇杆   选键",18,PAPER)
		line(Vector2(384,434),"A   点按 / 按住",18,GLOW)
		line(Vector2(599,434),"B   收起",18,PAPER)
