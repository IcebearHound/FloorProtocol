extends RefCounted
## A departure detail on the existing two-column result, not another
## ending. Only the two punched seconds travel in the finished receipt.
const FACE=preload("res://assets/fonts/Oswald-Variable.ttf")
const FONT=preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
const PEN=preload("res://assets/fonts/horror_font.tres")
const INK=Color("253831")
const RED=Color("a43726")
const DAMAGED=Color("9c7b54")
const FAINT=Color("536d658f")

static func punch(seconds: int) -> String:
	return "%02d:%02d"%[seconds/60,seconds%60]

static func readout(entry: Dictionary) -> String:
	return "替班存根。上工 "+punch(entry.on)+("。签退 "+punch(entry.off)+"。签退的人，按的是我的手印。" if entry.has("off") else "。未签退。车已经开了，我还在楼里当班。")

static func draw(c: CanvasItem,entry: Dictionary):
	var origin=Vector2(376,608)
	c.draw_set_transform(origin,-.041)
	var stub=Rect2(0,0,331,218)
	var stock=Color("e7d8b7")
	c.draw_rect(Rect2(6,9,334,220),Color("00000070"))
	c.draw_rect(stub,stock)
	c.draw_rect(stub.grow(-11),Color(DAMAGED,.62),false,1.)
	for x in [0,331]:
		for j in 14:
			c.draw_circle(Vector2(x,10+j*15),3.7,Color("171812"),true,-1.,true)
	c.draw_string(FACE,Vector2(26,62),"09",HORIZONTAL_ALIGNMENT_LEFT,-1,45,RED)
	c.draw_string(FONT,Vector2(96,54),"夜班签到  /  留存联",HORIZONTAL_ALIGNMENT_LEFT,-1,21,INK)
	c.draw_line(Vector2(23,75),Vector2(307,75),INK,2.,true)
	c.draw_line(Vector2(165,86),Vector2(165,139),FAINT,1.,true)
	for i in 2:
		var left=34+154*i
		c.draw_string(FONT,Vector2(left,101),"上工" if i==0 else "签退",HORIZONTAL_ALIGNMENT_LEFT,-1,16,INK)
		if i==1 and not entry.has("off"):
			c.draw_rect(Rect2(left-6,110,86,30),RED,false,1.6)
			c.draw_string(FONT,Vector2(left,133),"仍 在 岗",HORIZONTAL_ALIGNMENT_LEFT,-1,20,RED)
			continue
		c.draw_string(FACE,Vector2(left,137),punch(entry.on if i==0 else entry.off),HORIZONTAL_ALIGNMENT_LEFT,-1,29,INK)
	for x in range(17,312,9):
		c.draw_line(Vector2(x,155),Vector2(x+5,155),DAMAGED,1.5)
	var note="签退的人，按的是我的手印。" if entry.has("off") else "车开了，我还在楼里当班。"
	c.draw_string(PEN,Vector2(12,192),note,HORIZONTAL_ALIGNMENT_CENTER,307,20,INK)
	c.draw_set_transform(Vector2.ZERO)
