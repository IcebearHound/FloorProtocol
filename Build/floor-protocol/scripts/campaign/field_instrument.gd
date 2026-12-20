extends MarginContainer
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
const MID=Vector2(45,46)
var needle=Node2D.new()
var readout=Node2D.new()
var scale_bar=ProgressBar.new()
var stops=[]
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
var meters=-1
var pin=false
var heading=0.
var mobile=false
var prompt=""
var active_key=""
var previous=[]
var place=""
var service=""
var progress=0

func _init():
	name="TaskPanel"
	custom_minimum_size.y=94
	add_theme_constant_override("margin_left",94)
	add_theme_constant_override("margin_top",11)
	add_theme_constant_override("margin_right",11)
	add_theme_constant_override("margin_bottom",12)
	add_child(needle)
	needle.position=MID
	needle.draw.connect(draw_needle)
	needle.hide()
	# Plate stays above the moving index, even when the route doubles back.
	add_child(readout)
	readout.draw.connect(draw_readout)
	via.name="RouteLeg"
	via.add_theme_font_override("font",FACE)
	via.add_theme_font_size_override("font_size",16)
	via.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	via.hide()
	scale_bar.custom_minimum_size.y=6
	scale_bar.show_percentage=false
	for style in ["background","fill"]: scale_bar.add_theme_stylebox_override(style,StyleBoxEmpty.new())
	scale_bar.draw.connect(draw_scale)

func context(chapter,residential: bool,retreat: bool,work: Dictionary):
	var data=chapter.public
	var event=data.five_day.event if residential else str(data.stage)
	if event!=stage:
		stage=event
		clear_leg()
	remaining=ceili(data.five_day.gate_remaining) if retreat else -1
	minutes=CLOCK.minutes(data)
	var intro_step=chapter.five_day.phone_intro.current(data) if residential else ""
	prompt=intro_step if not is_instance_valid(chapter.phone_power) or chapter.phone_power.needed_dock().is_empty() else ""
	service=""; progress=0
	if stage=="intake":
		var peer=chapter.game.multiplayer.get_unique_id() if chapter.game.is_inside_tree() else 1
		var activity=data.get("safe07",{}).get("activities",{}).get(str(peer),{})
		if not activity.is_empty():
			service=activity.action
			var elapsed=float(data.total_time)-float(activity.started)
			progress=clampi(roundi(100.*elapsed/chapter.safe07.DURATIONS[service]),0,100)
	var bars=work.get("bars",[])
	if bars!=stops:
		stops=bars
		scale_bar.queue_redraw()
	refresh()

func action_line(goal: String) -> String:
	# Tab is a key on the receiver, never part of the sentence.
	if prompt=="wifi_check": return "检查住处的网络"
	if prompt=="data_pack": return "开通临时流量，联系周师傅"
	if goal.begins_with("Tab　"): return goal.trim_prefix("Tab　")
	if not "\n" in goal and goal.length()>12:
		# Keep the two parts of a longer instruction together.
		for cut in ["，","。","；"]:
			var split=goal.find(cut)
			if split>=3 and split<12 and goal.length()-split<=13:
				return goal.insert(split+1,"\n")
	return goal

func clear_leg(on_phone=false):
	mobile=on_phone
	target=""; meters=-1; pin=false; active_key=""; place=""
	refresh()

func lead(player,key: String,next: Vector3,range_m: float,caption: String,custom=false,at_device=false):
	mobile=false
	target=key
	pin=custom
	active_key=key if at_device else ""
	place=caption if not at_device else ""
	meters=-1
	if next.is_finite() and not at_device:
		var delta=next-player.global_position
		if Vector2(delta.x,delta.z).length_squared()>.0225:
			heading=wrapf(player.yaw-atan2(-delta.x,-delta.z),-PI,PI)
			needle.rotation=heading
			meters=maxi(1,roundi(range_m))
	refresh()

func refresh():
	mode="service" if not service.is_empty() else "aim" if not active_key.is_empty() else "walk" if meters>=0 else "phone" if (mobile or not prompt.is_empty()) and target.is_empty() else "clock"
	needle.visible=mode=="walk"
	readout.visible=needle.visible
	var state=[mode,target,pin,meters,remaining,minutes,place,prompt,service,progress]
	if state==previous: return
	previous=state
	via.visible=mode!="service" and not place.is_empty()
	via.text=place
	via.tooltip_text=place
	via.add_theme_color_override("font_color",COOL if pin else WARM)
	accessibility_name="Tab 打开手机" if mode=="phone" else ("沿路 %d 米"%meters if mode=="walk" else "瞄准目标" if mode=="aim" else "时钟")
	if mode=="service": accessibility_name="办理进度 %d%%"%progress
	needle.queue_redraw()
	readout.queue_redraw()
	queue_redraw()

func draw_scale():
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
	var color=COOL if pin else WARM
	needle.draw_colored_polygon(PackedVector2Array([Vector2(0,-24),Vector2(10,10),Vector2(0,5),Vector2(-10,10)]),color)
	needle.draw_colored_polygon(PackedVector2Array([Vector2(0,-20),Vector2(8,8),Vector2(0,4)]),color.darkened(.32))
	needle.draw_arc(Vector2.ZERO,35.,-1.86,-1.28,12,color,3.,true)

func draw_readout():
	var text="%d m"%meters
	var tint=RED if remaining>=0 else COOL if pin else WARM
	var x=maxf(30,TYPE.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x*.5+16)
	readout.draw_rect(Rect2(MID.x-x,70,x*2,23),INK)
	Signs.stamp(readout,Vector2(MID.x-x+13,81),"pin" if pin else Signs.symbol(target),17,tint)
	readout.draw_string(TYPE,Vector2(MID.x-x+21,88),text,HORIZONTAL_ALIGNMENT_CENTER,x*2-24,16,tint)

func _draw():
	var tint=RED if remaining>=0 else COOL if pin or mode in ["aim","service"] else WARM
	# Smoked glass leaves the apartment visible along its right edge.
	# Fold the backing down to the date strip while the reticle owns
	# the action. Keep the clock at the same position in both states.
	var y0=MID.y-22 if compact else 3.
	var y1=MID.y+22 if compact else size.y-2.
	var vertices=PackedVector2Array([Vector2(41,y0),Vector2(size.x,y0),Vector2(size.x,y1),Vector2(41,y1)])
	var a=Color("0b1013ec"); var b=Color("0b1013ae")
	draw_polygon(vertices,PackedColorArray([a,b,b,a]))
	draw_line(Vector2(55,y0),vertices[1],Color(tint,.32))
	draw_line(Vector2(55,y1),vertices[2],Color("a5987b54"))
	draw_circle(MID+Vector2(1,2),44,Color("07090baa"),true,-1,true)
	draw_circle(MID,43,Color("191e20"),true,-1,true)
	draw_arc(MID,42,0,TAU,68,Color("90836c"),1.4,true)
	draw_circle(MID,37.5,INK,true,-1,true)
	var ticks=60 if mode=="clock" else 32
	var step=5 if mode=="clock" else 4
	for i in ticks:
		var n=Vector2.UP.rotated(i*TAU/ticks)
		var major=i%step==0
		draw_line(MID+n*35,MID+n*(28 if i%(ticks/4)==0 else 31 if major else 33),BRASS if major else Color("525959"),1.6 if major else 1.,true)
	if mode=="service":
		draw_arc(MID,40,-PI*.5,-PI*.5+TAU*progress*.01,84,COOL,4.,true)
		preload("res://scripts/campaign/shelter_pass.gd").stamp(self,MID,service,COOL)
	elif remaining>=0:
		draw_arc(MID,40,-PI*.5,-PI*.5+TAU*clampf(remaining/45.,0.,1.),72,RED,4.,true)
	else:
		draw_arc(MID,40,-2.75,-1.75,18,Color("daccaa85"),1.6,true)
	if mode=="phone":
		var body=StyleBoxFlat.new()
		body.bg_color=Color("141e24")
		body.set_corner_radius_all(5)
		body.set_border_width_all(2); body.border_color=BONE
		draw_style_box(body,Rect2(MID.x-14,21,28,43))
		draw_line(MID+Vector2(-4,-20),MID+Vector2(4,-20),BRASS,2.)
		if prompt in ["wifi_check","data_pack"]:
			for r in [7,12]: draw_arc(MID+Vector2(0,5),r,-2.38,-.76,16,tint,2.2,true)
			draw_circle(MID+Vector2(0,4),2,tint,true,-1,true)
		else:
			draw_rect(Rect2(MID-Vector2(8,8),Vector2(16,12)),tint,false,1.6,true)
			draw_polyline(PackedVector2Array([MID-Vector2(8,8),MID-Vector2(0,1),MID+Vector2(8,-8)]),tint,1.6,true)
		draw_rect(Rect2(MID.x-19,66,38,24),INK)
		draw_rect(Rect2(MID.x-18,67,36,22),WARM)
		draw_string(TYPE,Vector2(MID.x-18,84),"Tab",HORIZONTAL_ALIGNMENT_CENTER,36,16,INK)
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
