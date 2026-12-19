extends "res://scripts/campaign/field_face.gd"
## Both speakers draw on one battery. The readout stays live while looking.
var charge=-1
var sounding=false
var spare=0
var swap
var toggle
var next_sample=0.

func open(chapter):
	mount(chapter,274)
	toggle=action(KEY_1,"开外放",operate.bind("five_refuge","alarm",""))
	swap=action(KEY_2,"换电池",operate.bind("five_well_aid","battery",""),"更换备用电池")
	sample()

func sample():
	var f=c.public.five_day
	var prep=f.world.get("preparation",{})
	charge=ceili(clampf(float(prep.get("alarm_energy",0)),0,100))
	sounding=f.world.get("well_aid",{}).get("alarm_on",false)
	spare=c.five_day.preparation.cells()
	toggle.rename_verb("关外放" if sounding else "开外放")
	toggle.disabled=charge==0 and not sounding
	swap.visible=c.five_day.preparation.low_alarm(prep) and spare>0
	queue_redraw()

func _process(delta: float):
	if not is_visible_in_tree(): return
	next_sample-=delta
	if next_sample>0.: return
	next_sample=.2
	sample()

func _draw():
	plate("固定警报   /   服务侧","PA     02")
	for j in 9:
		for i in 13:
			var x=Vector2(i-6,j-4)
			if x.length_squared()<19:
				var pos=Vector2(138,161)+x*15.
				draw_circle(pos+Vector2.DOWN,5,Color("4f5b53"))
				draw_circle(pos,5,Color("141a19"))
	draw_circle(Vector2(138,161),82,Color("141a19"),false,4,true)
	draw_circle(Vector2(138,161),85,STEEL,false,1,true)
	rule(253,86,size.x-294,Color("121a19"),116)
	var col=Ink.RED if charge<=20 else AMBER if charge<=50 else MINT
	draw_circle(Vector2(281,124),7,Ink.RED if sounding else STEEL)
	word(300,133,"外放中" if sounding else "没电了" if charge==0 else "待机",22,PAPER)
	word(0,136,"%s%%"%charge,30,col,size.x-64,HORIZONTAL_ALIGNMENT_RIGHT,Ink.INDEX)
	meter(275,162,size.x-338,charge/100.,col)
	var note="与屋内警报共用电池"
	if charge<=50:
		if spare>0: note="备用电池  ×  %s"%spare
		elif c.five_day.preparation.box_cells()>0: note="从储备箱取一节电池"
		else: note="身上没有备用电池"
	word(254,236,note,18,PAPER)
