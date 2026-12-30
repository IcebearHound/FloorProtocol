extends Control
## Live versus projected range for the selected stack, capped at the real limit.
## This is a preview only; the same action still runs on the host.
const Care=preload("res://scripts/campaign/facility_care.gd")
const INK=Color("eee8db")
const GOOD=Color("8edccb")
const Caps=preload("res://scripts/pad_caps.gd")
const RISK=Color("ee8b69")
var rows=[]
var rescue=false
var boost_note=""
var font: Font

func _ready():
	Caps.watch(queue_redraw)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	hide()

func display(game,item: String):
	var next=[]
	var note=""
	var p=game.local_player
	var c=game.campaign
	if c.active and c.public.get("stage","")=="home" and is_instance_valid(p):
		var inv=c.campaign_inventory
		var def=inv.Catalog.DEFINITIONS.get(item,{})
		if inv.Catalog.Food.DEFINITIONS.has(item):
			var n=c.public.get("nutrition",{}).get(str(p.peer_id),{})
			var remaining=c.Nutrition.energy_seconds(c.public,p.peer_id) if def.has("boost") else 0
			if item=="energy_bar" and n.get("hunger",100.)>=100.: note="饱食已满，留到饿了再吃"
			elif item=="energy_bar" and remaining>0: note="只补饱食，回体加速还剩 %d 秒"%remaining
			elif remaining>0: note="回体加速中，%d 秒后可再喝"%remaining
			elif def.has("boost"): note="体力恢复速度 +%d%%   ·   持续 %d 秒"%[inv.Catalog.Food.RECOVERY_BONUS,def.boost]
			for spec in [["hunger","饱食",Color("e8b36f")],["hydration","水分",Color("95bfdb")]]:
				var key=spec[0]
				if (remaining==0 or item=="energy_bar") and n.has(key) and def[key]>0:
					next.append([spec[1],n[key],100.,minf(100.-n[key],def[key]),spec[2]])
		elif def.has("heal"):
			next.append(["生命",p.health,p.max_health(),minf(p.max_health()-p.health,def.heal),INK])
		elif item=="battery":
			var power=float(c.public.power)
			next.append(["备用电",power,inv.POWER_LIMIT,minf(inv.POWER_LIMIT-power,inv.POWER_PER_CELL),Color("eabc75")])
	elif item=="aid" and is_instance_valid(p):
		next.append(["生命",p.health,p.max_health(),minf(p.max_health()-p.health,Care.PACK),INK])
		var reduction=minf(p.exposure,Care.PACK) if Care.needed(p) else 0.
		next.append(["暴露",p.exposure,100.,-reduction,RISK])
	elif item=="battery" and is_instance_valid(p):
		var extra=minf(100.-p.battery,45.) if p.battery<=85 else 0.
		next.append(["终端",p.battery,100.,extra,INK])
	# Compare displayed readings, not the tiny per-frame nutrition drain.
	for row in next:
		var before=roundi(row[1])
		var difference=roundi(row[1]+row[3])-before
		row.append(row[3]>0 and difference==0)
		row[3]=difference
		row[1]=before
	if rows==next and rescue==(item=="defibrillator") and note==boost_note: return
	boost_note=note
	rescue=item=="defibrillator"
	rows=next
	font=game.hud.font
	visible=rescue or not rows.is_empty() or not boost_note.is_empty()
	custom_minimum_size.y=37 if rescue else (rows.size()+int(not boost_note.is_empty()))*37
	queue_redraw()

func _draw():
	if rescue:
		# This is the rescue binding out in the hall, not the backpack click.
		if Caps.active: Caps.glyph(self,Rect2(0,4,27,27),"RT",GOOD,true)
		else:
			draw_rect(Rect2(0,4,27,27),GOOD)
			draw_string(font,Vector2(0,24),"E",HORIZONTAL_ALIGNMENT_CENTER,27,17,Color("13201f"))
		draw_string(font,Vector2(37,24),"按住 %d 秒"%preload("res://scripts/campaign/vitals.gd").REVIVE_TIME,HORIZONTAL_ALIGNMENT_LEFT,-1,16,INK)
		draw_string(font,Vector2(size.x-142,24),"同伴生命",HORIZONTAL_ALIGNMENT_LEFT,-1,16,INK)
		draw_rect(Rect2(size.x-65,13,64,9),Color("485150"))
		draw_rect(Rect2(size.x-65,13,32,9),GOOD)
		return
	if not boost_note.is_empty():
		draw_string(font,Vector2(0,rows.size()*37+23),boost_note,HORIZONTAL_ALIGNMENT_LEFT,size.x,16,GOOD)
	for i in rows.size():
		var row=rows[i]
		var y=i*37.+17.
		var length=size.x-146.
		var value=length*clampf(row[1]/row[2],0.,1.)
		var target=length*clampf((row[1]+row[3])/row[2],0.,1.)
		draw_string(font,Vector2(0,y+6),row[0],HORIZONTAL_ALIGNMENT_LEFT,54,16,INK)
		draw_rect(Rect2(56,y-4,length,8),Color("485150"))
		if value>0: draw_rect(Rect2(56,y-4,value,8),row[4])
		if value!=target:
			draw_rect(Rect2(56+minf(value,target),y-4,absf(value-target),8),GOOD)
			draw_rect(Rect2(55+target,y-7,2,14),GOOD)
		var result="%d → %d"%[row[1],row[1]+row[3]] if row[3]!=0 else str(row[1])
		if row[5]: result="可补 <1"
		draw_string(font,Vector2(size.x-89,y+6),result,HORIZONTAL_ALIGNMENT_RIGHT,89,16,GOOD if row[3]!=0 or row[5] else INK)
