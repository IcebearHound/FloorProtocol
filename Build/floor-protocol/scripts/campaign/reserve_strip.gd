extends Control
## The same foam insert on the case and HUD. A tick means the host accepted
## the transfer. The ring tracks only what the player's hands are doing now.
const Catalog=preload("res://scripts/campaign/item_catalog.gd")
const Pad=preload("res://scripts/pad_caps.gd")
const POCKET=preload("res://assets/fieldwork/foam_tray.png")
const LABEL=preload("res://assets/fieldwork/shelter_tag.png")
const CREAM=Color("f2e9cf")
const AMBER=Color("ffbf72")
const ACCEPTED=Color("8de9bd")
const INK=Color("0a101a")
const COLS=6
var data: Dictionary

func sync(value: Dictionary):
	data=value
	queue_redraw()

static func badge(surface: CanvasItem,area: Rect2):
	var stamp=Rect2(.009,.282,.32,.36)
	var px=Vector2(LABEL.get_size())
	surface.draw_texture_rect_region(LABEL,area,Rect2(stamp.position*px,stamp.size*px))

func text(at: Vector2,width: float,words: String,px: int,color: Color,right=false):
	draw_string(get_theme_default_font(),at,words,HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT,width,px,color)

func _draw():
	if data.is_empty(): return
	var active=data.status=="active"
	var rows=data.tray.size()
	var count=ceili(rows/float(COLS))
	var panel=Rect2(0,0,340,64+52*count)
	draw_rect(panel.grow(2),Color("090d16b3"))
	draw_rect(panel,Color("171e2cf1"))
	draw_rect(Rect2(0,0,3,panel.size.y),AMBER if active else CREAM)
	var center=Vector2(35,30)
	draw_circle(center,21,INK,true,-1,true)
	draw_arc(center,22,-PI*.5,1.5*PI,64,Color("4d5869"),3,true)
	if data.fraction>0: draw_arc(center,22,-PI*.5,TAU*data.fraction-PI*.5,64,AMBER,3.5,true)
	if not Pad.draw(self,Rect2(center-Vector2(15,13),Vector2(30,26)),"E",AMBER):
		draw_string(get_theme_default_font(),center+Vector2(-19,8),"E",HORIZONTAL_ALIGNMENT_CENTER,38,22,AMBER)
	var entry=data.tray[data.index]
	var what=entry.info if entry.key=="radio" else entry.title+" ×"+str(entry.amount)
	text(Vector2(69,27),213,what,20,CREAM)
	text(Vector2(69,48),198,"松手即停" if active else "按住装箱",15,Color("b9c5d7") if active else AMBER)
	text(Vector2(253,45),69,str(data.index+1)+" / "+str(rows),18,AMBER,true)
	for i in rows:
		var row=data.tray[i]
		var tex=Catalog.ui_icon("radio" if row.key=="radio" else row.item)
		var at=Vector2(13+(i%COLS)*53,60+floori(i/float(COLS))*52)
		var area=Rect2(at,Vector2(50,48))
		draw_texture_rect(POCKET,area,false)
		if tex:
			var extent=Vector2(tex.get_size())
			extent*=44./maxf(extent.x,extent.y)
			var spot=Rect2(area.get_center()-extent*.5,extent)
			draw_texture_rect(tex,spot,false,Color.WHITE if i==data.index else Color(1.,1.,1.,.55))
		if i==data.index: draw_rect(area,AMBER,false,2.)
		elif i<data.index:
			var pin=area.end-Vector2(11,11)
			draw_circle(pin,9,ACCEPTED,true,-1,true)
			draw_polyline(PackedVector2Array([pin+Vector2(-5,0),pin+Vector2(-1,4),pin+Vector2(6,-4)]),INK,2.6,true)
