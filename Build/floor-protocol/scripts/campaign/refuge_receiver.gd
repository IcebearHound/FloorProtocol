extends Control
## The rail shows the two physical catches and the shared speaker supply.
## Only the phone's live texture gets an observation reticle. Its sweep is
## local feedback; a complete arc requires confirmation from the host.
const Ink=preload("res://scripts/registry_skin.gd")
const MINT=Color("99efd1")
const AMBER=Color("f5bd7d")
const DARK=Color("111417")
var overlay: Control
var mode=""
var fraction=0.
var since=-1.
var lens=""
var rows=[]
var sounding=false
var charge=0

func install(feed: TextureRect):
	name="LatchMonitor"
	custom_minimum_size.y=176
	mouse_filter=MOUSE_FILTER_IGNORE
	overlay=Control.new(); overlay.name="LiveApproach"
	overlay.mouse_filter=MOUSE_FILTER_IGNORE
	feed.add_child(overlay); overlay.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	overlay.draw.connect(draw_lens)

func read(f: Dictionary,current: String,replay: bool,now: float,duration: float):
	var s=f.world.refuge_pressure
	var status=[]
	for key in ["front","garage"]:
		var door=s.doors[key]
		var hit=now-float(door.hit_at)
		var count=ceili(float(door.charge)/6.)
		var label="未落" if door.uses==0 else "脱开"
		if count>0: label="松动" if door.charge<=8. else "抵住"
		if count>0 and door.fraction<.98: label="下压"; count=0
		if door.breached: label="失守"; count=0
		var traffic=Ink.RED if door.breached or (door.uses>0 and count<=1) else AMBER if count<4 else MINT
		status.append([label,count,traffic,hit>=0. and hit<.32])
	var energy=ceili(f.world.preparation.alarm_energy)
	var ringing=f.world.well_aid.alarm_on
	if rows!=status or sounding!=ringing or charge!=energy:
		rows=status; sounding=ringing; charge=energy; queue_redraw()
	var next=""
	if not replay and not current.is_empty():
		if current in s.viewed: next="seen"
		elif not f.done.has("delay"):
			next="watch" if ("siege_0" if current=="entry" else "well_watcher") in s.repelled else "wait"
	if next!="watch": since=-1.
	elif mode!="watch" or lens!=current or now<since: since=now
	var value=1. if next=="seen" else clampf((now-since)/duration,0.,.96) if since>=0. else 0.
	if lens!=current or mode!=next or fraction!=value:
		mode=next; lens=current; fraction=value
		overlay.queue_redraw()

func _draw():
	if rows.size()!=2: return
	draw_rect(Rect2(Vector2.ZERO,size),DARK)
	var right=size.x-12.
	draw_circle(Vector2(19,19),4.,MINT)
	draw_string(Ink.BODY,Vector2(33,25),"门闩实况",HORIZONTAL_ALIGNMENT_LEFT,-1,16,Ink.MUTED)
	for i in 2:
		var row=rows[i]
		var y=54.+40*i
		var tint=Ink.RED if row[3] else row[2]
		draw_string(Ink.BODY,Vector2(13,y+6),["前门","卷帘"][i],HORIZONTAL_ALIGNMENT_LEFT,-1,18,Ink.INK)
		for j in 5:
			var bar=Rect2(72.+j*17,y-7.,13.,14.)
			draw_rect(bar,tint if j<row[1] else Ink.RULE)
		draw_string(Ink.BODY,Vector2(right-51,y+6),"撞击" if row[3] else row[0],HORIZONTAL_ALIGNMENT_RIGHT,51,17,tint)
	draw_line(Vector2(12,117),Vector2(right,117),Ink.RULE)
	var tint=MINT if sounding else Ink.MUTED
	var at=Vector2(25,146)
	draw_colored_polygon(PackedVector2Array([at+Vector2(-9,-4),at+Vector2(-4,-4),at+Vector2(2,-10),at+Vector2(2,10),at+Vector2(-4,4),at+Vector2(-9,4)]),tint)
	if sounding:
		for r in [7.,12.]: draw_arc(at,r,-.8,.8,10,tint,1.8,true)
	draw_string(Ink.BODY,Vector2(54,152),"外墙喇叭响着" if sounding else "外墙喇叭静音",HORIZONTAL_ALIGNMENT_LEFT,-1,17,tint)
	draw_string(Ink.INDEX,Vector2(right-67,153),"%d%%"%charge,HORIZONTAL_ALIGNMENT_RIGHT,67,18,AMBER if charge<=15 else tint)

func draw_lens():
	if mode.is_empty(): return
	var size_px=overlay.size
	var height=minf(size_px.y,size_px.x*9./16.)
	var width=height*16./9.
	var start=(size_px-Vector2(width,height))*.5+Vector2(16,16)
	var color=AMBER if mode=="wait" else MINT
	overlay.draw_rect(Rect2(start,Vector2(148,46)),Color("0d1415e6"))
	var center=start+Vector2(24,23)
	overlay.draw_arc(center,13,0,TAU,42,Ink.RULE,2.4,true)
	if fraction>0.: overlay.draw_arc(center,13,-PI*.5,TAU*fraction-PI*.5,42,color,2.4,true)
	if mode=="seen": overlay.draw_polyline([center+Vector2(-6,0),center+Vector2(-1,5),center+Vector2(7,-5)],color,2.,true)
	else: overlay.draw_circle(center,4.,color)
	var words="脚步远了" if mode=="seen" else "观察中" if mode=="watch" else "等待动静"
	overlay.draw_string(Ink.BODY,start+Vector2(49,30),words,HORIZONTAL_ALIGNMENT_LEFT,-1,19,color)
