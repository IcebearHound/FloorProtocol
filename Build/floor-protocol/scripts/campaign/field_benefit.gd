extends Control
## Live versus projected range for the item selected in the facility bag.
## This is a preview only; the same action still runs on the host.
const Care=preload("res://scripts/campaign/facility_care.gd")
const INK=Color("eee8db")
const GOOD=Color("8edccb")
const RISK=Color("ee8b69")
var rows=[]
var font: Font

func _ready():
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	hide()

func display(game,item: String):
	var next=[]
	var p=game.local_player
	if item=="aid" and is_instance_valid(p):
		next.append(["生命",p.health,p.max_health(),minf(p.max_health()-p.health,Care.PACK),INK])
		var reduction=minf(p.exposure,Care.PACK) if Care.needed(p) else 0.
		next.append(["暴露",p.exposure,100.,-reduction,RISK])
	elif item=="battery" and is_instance_valid(p):
		var extra=minf(100.-p.battery,45.) if p.battery<=85 else 0.
		next.append(["终端",p.battery,100.,extra,INK])
	if rows==next: return
	rows=next
	font=game.hud.font
	visible=not rows.is_empty()
	custom_minimum_size.y=rows.size()*28
	queue_redraw()

func _draw():
	for i in rows.size():
		var row=rows[i]
		var y=i*28.+11.
		var length=size.x-104.
		var value=length*clampf(row[1]/row[2],0.,1.)
		var target=length*clampf((row[1]+row[3])/row[2],0.,1.)
		draw_string(font,Vector2(0,y+6),row[0],HORIZONTAL_ALIGNMENT_LEFT,44,16,INK)
		draw_rect(Rect2(48,y-3,length,6),Color("535451"))
		if value>0: draw_rect(Rect2(48,y-3,value,6),row[4])
		if value!=target:
			draw_rect(Rect2(48+minf(value,target),y-3,absf(value-target),6),GOOD)
			draw_rect(Rect2(47+target,y-6,2,12),GOOD)
		var result="%+d"%roundi(row[3]) if row[3]!=0. else str(roundi(row[1]))
		draw_string(font,Vector2(size.x-52,y+6),result,HORIZONTAL_ALIGNMENT_RIGHT,52,17,GOOD if row[3]!=0. else INK)
