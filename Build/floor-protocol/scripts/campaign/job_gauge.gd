extends RefCounted
## One glance: which storey, which lock, which camera? Read the same
## public counts as the phone. No route choices or room clues live here.
const Frame=preload("res://scripts/campaign/frame_gauge.gd")
const ROOMS=preload("res://scripts/campaign/camera_watch_posts.gd").NAMES
const BACK=Color("0f161ae0")
const REST=Color("b3bab7")
const DIM=Color("56605f")
const PAPER=Color("ffefdd")

static func reading(groups: Array) -> String:
	var words=[]
	for item in groups:
		var lens=item[0]=="lens"
		var title=ROOMS.get(item[1],item[1])
		if lens: words.append(title+("已安装" if item[2] else "已标记" if item[4] else "待安装"))
		else: words.append("%s %d / %d"%[title,item[2],item[3]])
	return "，".join(words)

static func glyph(c: Control,kind: String,at: Vector2,tone: Color):
	match kind:
		"lens":
			c.draw_circle(at,6.6,tone,false,1.6,true)
			c.draw_circle(at,3.4,tone,true,-1.,true)
			c.draw_circle(at-Vector2(1,1),1.,BACK)
		"window":
			c.draw_rect(Rect2(at-Vector2(6,7),Vector2(12,14)),tone,false,1.6)
			c.draw_line(at-Vector2(0,7),at+Vector2(0,7),tone,1.4)
			c.draw_line(at-Vector2(5,2),at+Vector2(5,-2),tone,1.4)
		"lock":
			c.draw_arc(at-Vector2(0,2),4.,PI,TAU,16,tone,1.8,true)
			c.draw_rect(Rect2(at-Vector2(6,2),Vector2(12,9)),tone)
			c.draw_circle(at+Vector2(0,2),1.5,BACK)
		"search":
			c.draw_arc(at-Vector2(2,2),5.7,0.,TAU,24,tone,1.8,true)
			c.draw_line(at+Vector2(2,2),at+Vector2(8,8),tone,2.6,true)
		"repair":
			c.draw_polyline(PackedVector2Array([at+Vector2(1,-6),at+Vector2(-1,-1),at+Vector2(1,1),at+Vector2(6,-1)]),tone,2.,true)
			c.draw_polyline(PackedVector2Array([at+Vector2(1,-6),at+Vector2(2,-3),at+Vector2(4,-1),at+Vector2(6,-1)]),tone,1.4,true)
			c.draw_line(at,at+Vector2(-6,6),tone,3.,true)
			c.draw_circle(at+Vector2(-6,6),2.4,tone)

static func two_rows(groups: Array) -> bool:
	return groups.size()>6 and groups[0][0]=="lens"

static func draw(c: Control,face: Font,groups: Array):
	if two_rows(groups):
		# Three bedroom doors, garage and yard above; street sites below.
		# Nine switches squeezed into one row would truncate their names.
		draw_row(c,face,groups.slice(0,5))
		c.draw_set_transform(Vector2(0,34))
		draw_row(c,face,groups.slice(5))
		c.draw_set_transform(Vector2.ZERO)
	else: draw_row(c,face,groups)

static func draw_row(c: Control,face: Font,groups: Array):
	var span=c.size.x/groups.size()
	for i in groups.size():
		var item=groups[i]
		var x=roundf(span*i)
		var w=roundf(span*(i+1))-x-3.
		var lens=item[0]=="lens"
		var marked=lens and item[4]
		var total=item[3]
		var complete=item[2]==total
		var tone=Frame.FINISH if complete else Frame.LIVE if marked or not lens else REST
		var center=x+roundf(w*.5)
		c.draw_rect(Rect2(x,1,w,30),BACK)
		if not lens:
			var pos=Vector2(center-(38 if w>=100 else 31),16)
			glyph(c,item[0],pos,tone)
			c.draw_string(face,pos+Vector2(10,5),item[1],HORIZONTAL_ALIGNMENT_LEFT,-1,16,PAPER)
			c.draw_string(face,Vector2(x,21),"%d/%d"%[item[2],total],HORIZONTAL_ALIGNMENT_RIGHT,w-4,15,tone)
		else:
			var title=ROOMS[item[1]]
			if title.length()>2 and w<80.: title={"market":"小店","booth":"岗亭"}.get(item[1],title)
			if w>=58.:
				var left=center-title.length()*8
				glyph(c,"lens",Vector2(left-2,16),tone)
				c.draw_string(face,Vector2(left+9,21),title,HORIZONTAL_ALIGNMENT_LEFT,-1,16,tone)
			elif w>=46.:
				c.draw_circle(Vector2(center-17,16),3.,tone,complete or marked,-1. if complete or marked else 1.6,true)
				c.draw_string(face,Vector2(center-11,21),title,HORIZONTAL_ALIGNMENT_LEFT,-1,16,tone)
			else: c.draw_string(face,Vector2(x,21),title,HORIZONTAL_ALIGNMENT_CENTER,w,16,tone)
		var pip=(w-3.*(total-1))/total
		for n in total:
			var left=x+roundf(n*(pip+3.))
			var color=tone if n<item[2] or marked else DIM
			c.draw_rect(Rect2(left,30,roundf(pip),3),color)
		if marked:
			c.draw_colored_polygon(PackedVector2Array([Vector2(center-4,30),Vector2(center+4,30),Vector2(center,25)]),tone)
