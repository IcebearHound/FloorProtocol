extends Control
## Reads the authoritative load and three shoe switches. Local key intent
## alone never turns a pad green, even while the network is catching up.
const Ink=preload("res://scripts/registry_skin.gd")
const YELLOW=Color("ffc367")
const MINT=Color("8ae0c5")
const DARK=Color("121315")
var load_percent=0
var stop=false
var count=0
var need=1
var pads=0
var title=""
var state=""
var pad_caption=""
var pad_accent=YELLOW
var accent=YELLOW
var lesson=false
var previous=[]
var patient=""
var struggle=0.

func _init():
	name="HatchMeter"
	mouse_filter=MOUSE_FILTER_IGNORE
	custom_minimum_size.y=76

func show_load(c):
	var f=c.public.five_day
	var s=f.world.get("hatch_struggle",{})
	var h=c.five_day.hatch_struggle
	var pending=h.waiting.size() if c.game.authority else int(c.public.get("hatch_waiting",0))
	stop=s.get("stop",false)
	var can_unload=stop and not f.done.has("pin") and f.pressure>=12.
	var peer=int(f.injury.get("actor",0))
	var caught=s.get("grabbed",false) and peer!=c.game.local_player.peer_id
	var actor=c.game.players.get(peer)
	var who=str(actor.name_tag) if is_instance_valid(actor) else "同伴"
	var escape=s.get("escape",{})
	var effort=int(escape.get("phase",0))+float(escape.get("progress",0))/1.5
	var reading=[ceili(f.pressure),ceili(f.grace),int(s.get("pressed_pads",0)),h.required(),
		pending,stop,can_unload,f.done.has("pin"),c.public.evidence.has("line_brake"),who if caught else "",roundi(effort*100) if caught else 0]
	if previous==reading: return
	if reading[9]!=patient:
		patient=reading[9]
		custom_minimum_size.y=76 if patient.is_empty() else 118
	struggle=reading[10]*.01
	previous=reading
	load_percent=reading[0]; pads=reading[2]; need=reading[3]
	count=0
	for i in 3:
		if pads & (1<<i): count+=1
	var covered=count+int(stop)>=need
	title="盖板压力"
	state="正在升高"
	accent=Ink.RED if load_percent>=70 else YELLOW
	if pending>0:
		title="等 %d 人进屋"%pending
		state="踩下可先开始"; accent=Ink.WARM
	elif f.grace>0:
		title="夏禾在撑着" if c.public.evidence.has("line_brake") else "盖板缓冲"
		state="还剩 %d 秒"%reading[1]; accent=Ink.WARM
	elif covered and stop and count==0:
		if f.done.has("pin"):
			state="横杆承力"; accent=MINT
		else: state="止挡在滑"
	elif covered:
		state="正在卸力" if load_percent>0 else "已压稳"; accent=MINT
	elif load_percent>=70:
		state="即将顶开"
	pad_accent=Ink.RULE if covered else YELLOW
	pad_caption="踏片  %d / %d"%[count,maxi(1,need-int(stop))]
	if stop and count==0 and need==1:
		pad_caption="可回踩卸力" if can_unload else "止挡已卡住" if f.done.has("pin") else "已松脚"
		if can_unload: pad_accent=YELLOW
	accessibility_name="%s，压力 %d%%，%s，%s"%[title,load_percent,state,pad_caption]
	if caught: accessibility_name+="，%s 被抓住，挣脱 %d%%"%[patient,roundi(struggle*100./3.)]
	queue_redraw()

func show_lesson(c):
	lesson=true
	name="HatchRetryRoles"; custom_minimum_size=Vector2(466,62)
	var crew=c.game.players.size()
	var required=preload("res://scripts/campaign/five_day_rules.gd").required_pressers(crew,c.public.five_day.branches.get("extra_bar",false))
	title="踩到止挡卡住" if crew==1 else "%d 人踩住不松"%required
	state="松脚去拔红杆" if crew==1 else "同伴装上横杆"
	accessibility_name=title+"，"+state
	queue_redraw()

func shoe(at: Vector2,tint: Color,down: bool):
	var inset=3. if down else 0.
	var part=Rect2(at+Vector2(0,inset),Vector2(27,22-inset))
	draw_rect(part,Color(tint,.15))
	draw_rect(part,tint,false,1.5,true)
	for i in 3:
		var p=part.position+Vector2(9+i*6,4)
		draw_line(p,p+Vector2(-5,14-inset),tint,3.,true)
	if down: draw_line(at+Vector2(0,26),at+Vector2(27,26),tint,3.)

func _draw():
	if lesson:
		draw_rect(Rect2(0,0,466,62),Color(DARK,.78))
		shoe(Vector2(18,16),YELLOW,true)
		draw_string(Ink.BODY,Vector2(62,39),title,HORIZONTAL_ALIGNMENT_LEFT,-1,21,Ink.INK)
		draw_polyline(PackedVector2Array([Vector2(217,22),Vector2(226,31),Vector2(217,40)]),Ink.WARM,2.5,true)
		draw_line(Vector2(255,43),Vector2(279,19),Ink.WARM,6,true)
		draw_line(Vector2(268,30),Vector2(280,18),Ink.RED,9,true)
		draw_string(Ink.BODY,Vector2(301,39),state,HORIZONTAL_ALIGNMENT_LEFT,-1,21,Ink.INK)
		return
	if previous.is_empty(): return
	draw_rect(Rect2(Vector2.ZERO,size),Color(DARK,.87))
	if not patient.is_empty(): draw_grasp()
	draw_line(Vector2(0,1),Vector2(size.x,1),Color(Ink.INK,.17))
	var mid=Vector2(36,44)
	var start=PI*.78
	var span=PI*1.44
	var angle=start+span*load_percent*.01
	draw_arc(mid,31,start,start+span,64,Ink.RULE,4,true)
	draw_arc(mid,31,start+span*.7,start+span,24,Color(Ink.RED,.54),4,true)
	if load_percent>0: draw_arc(mid,31,start,angle,64,accent,4,true)
	for i in 11:
		var direction=Vector2.from_angle(start+span*i*.1)
		draw_line(mid+direction*23,mid+direction*26,Ink.MUTED,1.,true)
	draw_circle(mid+Vector2.from_angle(angle)*31,4,Ink.INK,true,-1,true)
	draw_string(Ink.INDEX,Vector2(2,53),str(load_percent)+"%",HORIZONTAL_ALIGNMENT_CENTER,68,21,Ink.INK)
	draw_string(Ink.BODY,Vector2(85,33),title,HORIZONTAL_ALIGNMENT_LEFT,-1,17,Ink.INK)
	draw_string(Ink.BODY,Vector2(85,60),state,HORIZONTAL_ALIGNMENT_LEFT,-1,17,accent)
	var x=size.x-105.
	draw_line(Vector2(x-17,14),Vector2(x-17,67),Color(Ink.INK,.17))
	for i in 3:
		var down=(pads & (1<<i))!=0
		shoe(Vector2(x+36*i,14),MINT if down else pad_accent,down)
	var tint=MINT if count>0 and count+int(stop)>=need else Ink.INK
	draw_string(Ink.BODY,Vector2(x-3,66),pad_caption,HORIZONTAL_ALIGNMENT_CENTER,105,16,tint)

func draw_grasp():
	# A claw over the victim's name, then one notch for each pull. Do not
	# give the observer a second set of directional key prompts.
	draw_rect(Rect2(0,82,size.x,35),Color(Ink.RED,.11))
	for i in 3:
		var base=Vector2(8+i*6,105-i*2)
		draw_polyline(PackedVector2Array([base+Vector2(2,5),base,base+Vector2(6,-11)]),Ink.RED,2.6,true)
	var width=size.x-234.
	var label=patient
	while label.length()>1 and Ink.BODY.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x>width:
		label=label.left(-1)
	if label!=patient: label+="…"
	draw_string(Ink.BODY,Vector2(38,105),label,HORIZONTAL_ALIGNMENT_LEFT,-1,16,Ink.INK)
	draw_string(Ink.BODY,Vector2(size.x-174,105),"被抓住",HORIZONTAL_ALIGNMENT_LEFT,-1,16,Ink.RED)
	for i in 3:
		var bar=Rect2(size.x-105+i*33,96,29,7)
		draw_rect(bar,Color(Ink.INK,.2))
		bar.size.x*=clampf(struggle-i,0.,1.)
		draw_rect(bar,MINT if struggle>=i+1 else Ink.WARM)
