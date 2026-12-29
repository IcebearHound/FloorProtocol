extends RefCounted
## Magnified view of the working glass on the wall. Leave the central
## sightline and the chase bearing clear. There is no modal or second clock.
const INK=Color("101817")
const JADE=Color("324946")
const PAPER=Color("efdfb9")
const TRIM=Color("a39a7f")
const SKY=Color("85dcc1")
const AMBER=Color("ffbf72")
const RED=Color("ff7145")
const NUM=preload("res://assets/fonts/Oswald-Variable.ttf")
const EDGE=Color("58655f")
const Pair=preload("res://scripts/campaign/double_entry.gd")
const Pad=preload("res://scripts/pad_caps.gd")
const WIND_HINT="View → RB　选数字按 A，移片对齐红线"

static func word(h,x,y,text,pt,ink,width=-1,numeric=false):
	h.canvas.draw_string(NUM if numeric else h.font,Vector2(x,y),text,HORIZONTAL_ALIGNMENT_CENTER if width>0 else HORIZONTAL_ALIGNMENT_LEFT,width,pt,ink)

static func wheel(h,x: float,i: int,shift: float,locked: bool,focus: bool):
	var bg=SKY if locked else AMBER if focus else TRIM
	h.rect(Rect2(x-45,564,90,6),bg)
	h.rect(Rect2(x-44,581,88,45),Color("090d0d"),EDGE)
	for j in 3:
		var y=583+14*j+fposmod(shift*56.,14.)
		if y<619: h.rect(Rect2(x-40,y,80,3),EDGE)
	h.rect(Rect2(x-17,586,34,34),bg,INK)
	word(h,x-17,611,str(i+1),22,INK,34,true)
	if focus:
		for side in [-1,1]:
			h.line(Vector2(x+side*24,599),Vector2(x+side*30,605),bg,2)
			h.line(Vector2(x+side*30,605),Vector2(x+side*36,599),bg,2)

static func draw(h,job: Dictionary):
	var g=h.game; var s=g.state; var rig=g.field_devices.seal
	var picked=rig.strip(g.local_player)
	var busy=job.next>s.elapsed
	var aligned=job.code==job.values
	var tint=RED if job.done else SKY if aligned else AMBER
	var c=h.canvas
	h.rect(Rect2(919,159,428,557),Color("050909ab"))
	h.rect(Rect2(912,151,428,557),JADE,TRIM)
	h.rect(Rect2(920,159,412,541),INK,EDGE)
	for x in [934,1318]:
		for y in [173,686]:
			c.draw_circle(Vector2(x,y),5.,TRIM)
			h.line(Vector2(x-3,y+2),Vector2(x+3,y-2),INK,1.5)
	h.rect(Rect2(963,170,57,37),PAPER)
	word(h,963,198,"06",24,INK,57,true)
	word(h,1035,197,"档 案 冲 印",20,PAPER)
	word(h,1185,197,s.double_entry.stamp,21,TRIM,100,true)
	c.draw_circle(Vector2(1294,190),7.,tint)
	var window=Rect2(964,222,324,324)
	h.rect(window.grow(5),Color("050909"),EDGE)
	c.draw_texture_rect(rig.projection.get_texture(),window,false)
	for side in [-1,1]:
		var x=1126+side*184
		for tick in 33:
			var at=Vector2(x,224+tick*10)
			h.line(at,at-Vector2(side*(12 if tick%4==0 else 6),0),TRIM,1.)
		var pin=Vector2(x-side*17,222+324*.465)
		c.draw_colored_polygon(PackedVector2Array([pin,pin+Vector2(side*18,9),pin+Vector2(side*18,-9)]),RED)
	if job.done:
		h.line(Vector2(976,573),Vector2(1276,573),RED,2.)
		word(h,955,619,"登 记 留 样",22,PAPER,342)
		var missing=Pair.Depth.unaccounted(s)
		word(h,955,670,"档案夹已松开" if missing.is_empty() else missing,18,SKY if missing.is_empty() else AMBER,342)
		return
	var offset=rig.projection.film.get_shader_parameter("advance")
	for i in 3:
		wheel(h,1018+108*i,i,offset[i] if offset!=null else 0.,job.values[i]==job.code[i],picked==i)
	if busy:
		var time=clampf(1.-(job.next-s.elapsed)/Pair.WIND,0.,1.)
		h.rect(Rect2(964,634,324*time,2),tint)
	if aligned:
		var tone=EDGE if busy else SKY
		if not Pad.draw(c,Rect2(1047,650,34,32),"E",tone,true):
			h.rect(Rect2(1047,650,34,32),tone)
			word(h,1047,675,"E",20,INK,34)
		word(h,1095,674,"冲印留样",20,SKY)
	elif Pad.active:
		word(h,955,673,WIND_HINT,18,AMBER,342)
	else:
		word(h,960,673,"对齐红线",20,PAPER,142)
		h.line(Vector2(1115,650),Vector2(1115,677),EDGE,1.4)
		word(h,1129,673,"滚轮微调" if picked>=0 else "数字键移片",18,AMBER,158)
