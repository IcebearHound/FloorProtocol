extends MarginContainer
const Pad=preload("res://scripts/pad_caps.gd")
const Bearing=preload("res://scripts/travel_bearing.gd")
## The neighborhood map and the shelter itinerary own navigation. This
## instrument only projects their next leg, relative to the player's gaze.
const CLOCK=preload("res://scripts/campaign/phone_clock.gd")
const Signs=preload("res://scripts/campaign/wayfinding.gd")
const TYPE=preload("res://assets/fonts/Oswald-Variable.ttf")
const FACE=preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
const INK=Color("0c1012")
const BONE=Color("f6eddc")
const WARM=Color("ffc185")
const BRASS=Color("bc9f79")
const COOL=Color("86ded2")
const RED=Color("ff8263")
const MID=Vector2(45,36)
const FieldInk=preload("res://scripts/campaign/field_ink.gd")
var clock_line: Label
var last_goal=""
var last_prompt=""
var field_line=""
var needle=Node2D.new()
var readout=Node2D.new()
var scale_bar=ProgressBar.new()
var stops=[]
const FrameGauge=preload("res://scripts/campaign/frame_gauge.gd")
var frames=PackedByteArray()
const Jobs=preload("res://scripts/campaign/job_gauge.gd")
var jobs=[]
var via=Label.new()
var mode="clock"
var compact=false:
	set(value):
		if compact==value: return
		compact=value
		queue_redraw()
var stage=""
var target=""
var minutes=0
var remaining=-1
var duration=45.
var meters=-1
var pin=false
var heading=0.
var turn=""
var mobile=false
var sealed=false
var level_only=false
var prompt=""
var active_key=""
var previous=[]
var place=""
var service=""
var progress=0

func _init():
	name="TaskPanel"
	custom_minimum_size.y=85
	add_theme_constant_override("margin_left",94)
	add_theme_constant_override("margin_top",6)
	add_theme_constant_override("margin_right",11)
	add_theme_constant_override("margin_bottom",7)
	add_child(needle)
	needle.position=MID+Vector2.UP*10
	needle.draw.connect(draw_needle)
	needle.hide()
	# Plate stays above the moving index, even when the route doubles back.
	add_child(readout)
	readout.draw.connect(draw_readout)
	via.name="RouteLeg"
	via.add_theme_font_override("font",FACE)
	via.add_theme_font_size_override("font_size",17)
	via.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	via.hide()
	scale_bar.custom_minimum_size.y=6
	scale_bar.show_percentage=false
	for style in ["background","fill"]: scale_bar.add_theme_stylebox_override(style,StyleBoxEmpty.new())
	scale_bar.draw.connect(draw_scale)

func context(chapter,residential: bool,retreat: bool,work: Dictionary,detour=false):
	if not is_instance_valid(clock_line):
		clock_line=chapter.title
		for line in [chapter.field_heading,chapter.field_reason,chapter.objective,via,chapter.task_progress,clock_line]:
			line.add_theme_constant_override("outline_size",3)
			line.add_theme_color_override("font_outline_color",Color("0a10138a"))
			line.add_theme_color_override("font_shadow_color",Color("05090bbf"))
			line.add_theme_constant_override("shadow_offset_y",1)
		chapter.objective.add_theme_font_size_override("font_size",21)
	if (remaining>=0)!=retreat:
		clock_line.add_theme_color_override("font_color",RED if retreat else BONE)
		clock_line.add_theme_font_size_override("font_size",19 if retreat else 17)
	var data=chapter.public
	var event=data.five_day.event if residential else str(data.stage)
	if event!=stage:
		stage=event
		# Oswald's 1 is narrow. Keep DAY and the objective still as the
		# adjacent minutes roll, even through 11:11.
		clock_line.custom_minimum_size.x=100. if residential else 0.
		clear_leg()
	if retreat and stage=="D4-04":
		var seal=data.five_day.world.get("lure",{})
		duration=float(seal.get("close_limit",30.))
		remaining=ceili(seal.get("close_remaining",duration))
	else:
		duration=45.
		remaining=ceili(data.five_day.gate_remaining) if retreat else -1
	sealed=stage=="D5-05" and chapter.State.FiveDay.platform_sealed(data.five_day)
	minutes=chapter.home_lighting.dial.minute_now() if residential and chapter.home_lighting.dial.moving else CLOCK.minutes(data)
	var intro_step=chapter.five_day.phone_intro.current(data) if residential and not detour else ""
	prompt=intro_step if not is_instance_valid(chapter.phone_power) or chapter.phone_power.needed_dock().is_empty() else ""
	service=""; progress=0
	if stage=="intake":
		var peer=chapter.game.multiplayer.get_unique_id() if chapter.game.is_inside_tree() else 1
		var activity=data.get("safe07",{}).get("activities",{}).get(str(peer),{})
		if not activity.is_empty():
			service=activity.action
			var elapsed=float(data.total_time)-float(activity.started)
			progress=clampi(roundi(100.*elapsed/chapter.safe07.DURATIONS[service]),0,100)
	var next_frames=FrameGauge.states(data) if stage=="D3-05" and not work.is_empty() else PackedByteArray()
	var next_jobs=work.get("jobs",[])
	if frames!=next_frames or jobs!=next_jobs:
		frames=next_frames
		jobs=next_jobs
		scale_bar.custom_minimum_size.y=68 if Jobs.two_rows(jobs) else 34 if has_diagram() else 6
		scale_bar.accessibility_name=FrameGauge.reading(frames) if jobs.is_empty() else Jobs.reading(jobs)
		scale_bar.queue_redraw()
	var bars=work.get("bars",[])
	if bars!=stops:
		stops=bars
		scale_bar.queue_redraw()
	refresh()

func action_line(goal: String) -> String:
	if last_goal==goal and last_prompt==prompt: return field_line
	last_goal=goal
	last_prompt=prompt
	field_line=wrap_action(goal,prompt)
	queue_redraw()
	return field_line

# Match the 253 px column at 21 px, not a count of Unicode codepoints.
# Retain the source line for the journal, action reconciliation and speech.
static func wrap_action(goal: String,phone_step="") -> String:
	# Tab is a key on the receiver, never part of the sentence.
	if phone_step=="wifi_check": return "打开手机设置，检查网络"
	if phone_step=="data_pack": return "在手机商店买蜂窝时长包"
	if phone_step=="repair_sms": return "在巨信里给周师傅报修"
	if " · 维修材料 ×" in goal: return goal.replace(" · 维修材料 ×","\n需要维修材料 ×")
	return balance(goal.trim_prefix("Tab　"))

static func balance(line: String,limit: float=253.,font_size: int=21) -> String:
	if line.length()<=11 or "\n" in line: return line
	var width=FACE.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x
	if width<=limit or width>limit*2.: return line
	# Prefer a clause or verb boundary; keep floor numbers, names and keys intact.
	var best=INF; var split=-1
	for i in range(3,line.length()-2):
		if line[i] in "，。；：、？！）】” %°" or line[i-1] in "（【“": continue
		if line.unicode_at(i)<128 and line.unicode_at(i-1)<128: continue
		var left=FACE.get_string_size(line.left(i),HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x
		var right=width-left
		if maxf(left,right)>limit: continue
		var cost=absf(left-right)
		if line[i-1] in "，。；：": cost-=210.
		elif line[i] in "把拿装向看问转在等走给从去到拉用找推听先回按跟换" or line[i-1] in "旁里侧后上边": cost-=75.
		if line[i-1] in "把向在拿用第给对到去从" or line[i] in "的了上里边号层": cost+=130.
		if cost<best: best=cost; split=i
	return line.insert(split,"\n") if split>0 else line

func clear_leg(on_phone=false):
	mobile=on_phone
	level_only=false
	target=""; meters=-1; pin=false; active_key=""; place=""
	refresh()

func lead(player,key: String,next: Vector3,range_m: float,caption: String,custom=false,at_device=false):
	mobile=false
	level_only=not next.is_finite() and not caption.is_empty()
	target=key
	pin=custom
	active_key=key if at_device else ""
	place=caption if not at_device else ""
	meters=-1
	if next.is_finite() and not at_device:
		var delta=next-player.global_position
		if Vector2(delta.x,delta.z).length_squared()>.0225:
			heading=Bearing.turn(Bearing.planar(delta,player.yaw))
			needle.rotation=heading
			meters=maxi(1,roundi(range_m))
	refresh()

func refresh():
	mode="sealed" if sealed else "service" if not service.is_empty() else "aim" if not active_key.is_empty() else "walk" if meters>=0 else "level" if level_only else "phone" if (mobile or not prompt.is_empty()) and target.is_empty() else "clock"
	turn=Bearing.instruction(heading) if mode=="walk" else ""
	needle.visible=mode=="walk" and turn!="直行"
	readout.visible=mode=="walk"
	var state=[stage,mode,target,pin,meters,remaining,minutes,place,prompt,service,progress,turn,Pad.active]
	if state==previous: return
	previous=state
	via.visible=not sealed and mode!="service" and not place.is_empty()
	via.text=place
	via.tooltip_text=place
	via.add_theme_color_override("font_color",COOL if pin else WARM)
	accessibility_name=Pad.label("Tab")+" 打开手机" if mode=="phone" else ("%s，沿路 %d 米"%[turn,meters] if mode=="walk" else "瞄准目标" if mode=="aim" else "时钟")
	if mode=="sealed": accessibility_name="栅栏已封闭"
	if mode=="level": accessibility_name=place
	if mode=="service": accessibility_name="办理进度 %d%%"%progress
	needle.queue_redraw()
	readout.queue_redraw()
	queue_redraw()

func has_diagram() -> bool:
	return not frames.is_empty() or not jobs.is_empty()

func draw_scale():
	if not jobs.is_empty():
		Jobs.draw(scale_bar,FACE,jobs)
		return
	if not frames.is_empty():
		FrameGauge.draw(scale_bar,FACE,frames)
		return
	var total=0
	for pair in stops: total+=pair[1]
	if total<=0: return
	var width=(scale_bar.size.x-9*(stops.size()-1))/total
	var x=0.
	for group in stops.size():
		var pair=stops[group]
		for i in pair[1]:
			var color=(COOL if group else WARM) if i<pair[0] else Color("454848")
			scale_bar.draw_rect(Rect2(roundf(x),0,roundf(width)-3,5),color)
			x+=width
		x+=9

func draw_needle():
	var color=RED if remaining>=0 else COOL if pin else WARM
	var tip=Vector2(0,-12)
	needle.draw_colored_polygon(PackedVector2Array([tip,Vector2(9,9),Vector2(0,5),Vector2(-9,9)]),color)
	needle.draw_colored_polygon(PackedVector2Array([tip,Vector2(9,9),Vector2(0,5)]),color.lightened(.36))

func draw_readout():
	var text="%d m"%meters
	var tint=RED if remaining>=0 else COOL if pin else WARM
	# A vertical pointer is ambiguous in first person. Show a lane in
	# perspective and the actual instruction when W takes the next leg.
	if turn=="直行":
		for side in [-1,1]:
			readout.draw_line(MID+Vector2(7*side,-17),MID+Vector2(15*side,-6),tint,2.,true)
		readout.draw_line(MID+Vector2(0,-16),MID+Vector2(0,-12),tint,1.6,true)
		readout.draw_line(MID+Vector2(0,-10),MID+Vector2(0,-5),tint,1.8,true)
	# The needle carries the exact angle. Name the turn as well so a
	# shallow correction can't be mistaken for a right angle or U-turn.
	readout.draw_string(FACE,MID+Vector2(-28,18),turn,HORIZONTAL_ALIGNMENT_CENTER,56,16,tint)
	var x=maxf(30,TYPE.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x*.5+16)
	FieldInk.shade(readout,Rect2(MID.x-x+3,68,x*2-6,13))
	Signs.stamp(readout,Vector2(MID.x-x+11,75),"pin" if pin else Signs.symbol(target),18,tint)
	readout.draw_string(TYPE,Vector2(MID.x-x+20,82),text,HORIZONTAL_ALIGNMENT_CENTER,x*2-21,18,tint)

func draw_caption_shadow():
	# The time now occupies the right edge, even for a short objective.
	if not is_instance_valid(clock_line): return
	var origin=get_parent().position+position
	var right=origin.x+size.x-7.
	var end_y=origin.y+size.y
	FieldInk.corner(self,Rect2(-origin,Vector2(right+115.,end_y+(55. if compact else 94.))))

func _draw():
	var tint=RED if remaining>=0 or sealed else COOL if pin or mode in ["aim","service"] else WARM
	draw_caption_shadow()
	var full=mode in ["clock","service","aim","level","sealed"]
	draw_circle(MID+Vector2.DOWN*1.5,35.,Color("05080a80"),true,-1,true)
	draw_circle(MID,34.,Color("10191ce0"),true,-1,true)
	draw_arc(MID,34.,PI*.95,PI*1.79,36,Color("fff0d338"),1.25,true)
	var gap=0. if full else .82
	draw_arc(MID,32,PI*.5+gap,2.5*PI-gap,66,Color(tint,.7),1.4,true)
	var ticks=60 if mode=="clock" else 16
	var step=5 if mode=="clock" else 4
	for i in ticks:
		var n=Vector2.UP.rotated(i*TAU/ticks)
		if not full and n.y>.67: continue
		var major=i%step==0
		draw_line(MID+n*29,MID+n*(24 if major else 27),Color("d2b994") if major else Color("758181"),1.6 if major else 1.,true)
	if mode=="service":
		draw_arc(MID,32,-PI*.5,-PI*.5+TAU*progress*.01,84,COOL,4.,true)
		preload("res://scripts/campaign/shelter_pass.gd").stamp(self,MID,service,COOL)
	elif remaining>=0:
		draw_arc(MID,35,-PI*.5,-PI*.5+TAU*clampf(remaining/duration,0.,1.),72,RED,3.,true)
	if mode=="phone":
		var body=StyleBoxFlat.new()
		body.bg_color=Color("141e24")
		body.set_corner_radius_all(5)
		body.set_border_width_all(2); body.border_color=BONE
		draw_style_box(body,Rect2(MID.x-13,16,26,39))
		draw_line(MID+Vector2(-4,-15),MID+Vector2(4,-15),BRASS,2.)
		if prompt=="data_pack":
			for i in 4: draw_rect(Rect2(MID.x-7+i*4,MID.y+5-i*3,2.3,3+i*3),tint)
		elif prompt=="wifi_check":
			for r in [7,12]: draw_arc(MID+Vector2(0,5),r,-2.38,-.76,16,tint,2.2,true)
			draw_circle(MID+Vector2(0,4),2,tint,true,-1,true)
		else:
			draw_rect(Rect2(MID-Vector2(8,8),Vector2(16,12)),tint,false,1.6,true)
			draw_polyline(PackedVector2Array([MID-Vector2(8,8),MID-Vector2(0,1),MID+Vector2(8,-8)]),tint,1.6,true)
		body.bg_color=tint; body.border_color=INK
		draw_style_box(body,Rect2(MID.x-20,58,40,26))
		draw_string(TYPE,Vector2(MID.x-18,77),Pad.label("Tab"),HORIZONTAL_ALIGNMENT_CENTER,36,16,INK)
	elif mode=="sealed":
		# The crossbar sits where the pointer and phone key used to be.
		for i in [-2,-1,0,1,2]:
			var x=MID.x+7*i
			draw_line(Vector2(x,22),Vector2(x,51),Color(tint,.77),2.,true)
			draw_line(Vector2(x,49),Vector2(x,53),tint,2.,true)
		for y in [22,44]:
			draw_rect(Rect2(MID.x-17,y-1,34,3),tint)
		draw_rect(Rect2(MID.x-6,30,12,10),INK)
		draw_rect(Rect2(MID.x-6,30,12,10),BONE,false,2.)
		draw_circle(MID-Vector2(0,1),1.6,tint,true,-1,true)
	elif mode=="level":
		Signs.stamp(self,MID,Signs.symbol(target),32,tint)
	elif mode=="aim":
		draw_arc(MID,15,0,TAU,32,COOL,1.6,true)
		for side in 4:
			var n=Vector2.UP.rotated(side*PI*.5)
			draw_line(MID+n*15,MID+n*21,COOL,2,true)
		Signs.stamp(self,MID,Signs.symbol(target),20,COOL)
	elif mode=="clock":
		var hour=Vector2.UP.rotated(minutes*TAU/720.)
		var minute=Vector2.UP.rotated(minutes*TAU/60.)
		draw_line(MID-hour*4,MID+hour*16,BONE,3.2,true)
		draw_line(MID-minute*5,MID+minute*25,tint,2.,true)
		draw_circle(MID,3.1,tint,true,-1,true)
