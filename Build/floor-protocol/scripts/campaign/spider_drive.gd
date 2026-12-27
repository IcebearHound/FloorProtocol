extends Container
## A passive pilot display beside the existing clickable commands. The pilot
## arrow is the local command sent BEFORE crew mixing, route assist and braking.
const Ink=preload("res://scripts/registry_skin.gd")
const Pad=preload("res://scripts/pad_caps.gd")
const Keycap=preload("res://scripts/field_key.gd")
const ICE=Color("a7e1d7")
const AMBER=Color("ffc185")
const DARK=Color("101a1e")
const GAP=6
const PITCH=58
var feed: TextureRect
var reserve=[]
var socket=StyleBoxFlat.new()

class Steering extends Control:
	var motion=Vector3.ZERO
	var pad=false
	var travel="移动"
	var yaw="转向"

	func _init():
		name="PilotAxes"
		custom_minimum_size=Vector2(278,54)
		mouse_filter=MOUSE_FILTER_IGNORE; focus_mode=FOCUS_NONE
		visibility_changed.connect(clear_hidden)
		Pad.watch(bindings)
		bindings()

	func clear_hidden():
		if not is_visible_in_tree(): sample(Vector3.ZERO)

	func bindings():
		pad=Pad.active
		accessibility_name="左摇杆移动，右摇杆左右转向" if pad else "W A S D 移动，左右方向键转向"
		sample(Vector3.ZERO)
		queue_redraw()

	func sample(value: Vector3):
		if value==motion: return
		motion=value
		var x=signf(value.x)
		var y=signf(value.y)
		# Keep the cap analogue. Ignore slight cross-axis deflection only
		# when naming a diagonal, not when showing the actual stick throw.
		if absf(value.x)<absf(value.y)*.34: x=0
		if absf(value.y)<absf(value.x)*.34: y=0
		if x==0: travel="前进" if y<0 else "后退" if y>0 else "移动"
		elif y==0: travel="左移" if x<0 else "右移"
		else: travel=("左" if x<0 else "右")+("前" if y<0 else "后")
		yaw="左转" if value.z>0 else "右转" if value.z<0 else "转向"
		queue_redraw()

	func cap(at: Vector2,key: String,down: bool,direction=0):
		var color=ICE if direction==0 else AMBER
		var rect=Rect2(at-Vector2(12,11),Vector2(24,22)) if not direction else Rect2(at-Vector2(14,14),Vector2(28,28))
		if not down:
			draw_rect(Rect2(rect.position+Vector2.DOWN*2,rect.size),Color("060b0e"))
			draw_rect(rect,Color("233338"))
			draw_rect(rect,Color("6c807e"),false,1.)
		else:
			rect.position.y+=1; at.y+=1
			draw_rect(rect,color)
		var ink=DARK if down else Ink.INK
		if direction:
			var tip=at+Vector2(7*direction,0)
			draw_line(at-Vector2(7*direction,0),tip,ink,2,true)
			for side in [-1,1]: draw_line(tip,tip+Vector2(-6*direction,side*6),ink,2,true)
		else:
			Pad.mark(self,at,21,key,ink)

	func stick(centre: Vector2,value: Vector2,tag: String,color: Color):
		var live=value!=Vector2.ZERO
		draw_circle(centre,25,DARK,true,-1.,true)
		draw_circle(centre,24,Color(color,.43 if live else .24),false,1.5,true)
		for i in 12:
			if tag=="RS" and i%6 in [2,3,4]: continue
			var radial=Vector2.from_angle(i*TAU/12.)
			draw_line(centre+radial*20,centre+radial*24,Color(color,.72 if i%3==0 else .27),1.6,true)
		var knob=centre+value.limit_length()*9.
		draw_circle(knob,15,Color("213536"),true,-1.,true)
		Pad.glyph(self,Rect2(knob-Vector2.ONE*16,Vector2.ONE*32),tag,color if live else Ink.INK,live)

	func _draw():
		var y=roundf(size.y*.5)
		var stride=Vector2(motion.x,motion.y)
		if pad:
			stick(Vector2(45,y),stride,"LS",ICE)
			stick(Vector2(188,y),Vector2(-motion.z,0),"RS",AMBER)
		else:
			cap(Vector2(45,y-13),"W",motion.y<0)
			cap(Vector2(18,y+12),"A",motion.x<0)
			cap(Vector2(45,y+12),"S",motion.y>0)
			cap(Vector2(72,y+12),"D",motion.x>0)
			cap(Vector2(171,y),"",motion.z>0,-1)
			cap(Vector2(205,y),"",motion.z<0,1)
		draw_line(Vector2(143,y-18),Vector2(143,y+18),Color(ICE,.21),1.)
		for item in [[94,travel,ICE,stride.length()],[228,yaw,AMBER,absf(motion.z)]]:
			var ink=item[2] if item[3]>0 else Ink.INK
			draw_string(Ink.BODY,Vector2(item[0],y+5),item[1],HORIZONTAL_ALIGNMENT_CENTER,40,18,ink)
			for i in 5:
				var tone=Color(ink,1. if i<item[3]*5 else .23)
				draw_rect(Rect2(item[0]+1+i*8,y+13,6,2),tone)

func _init():
	name="PilotRail"
	mouse_filter=MOUSE_FILTER_IGNORE; focus_mode=FOCUS_NONE
	socket.bg_color=Color("1b272a")
	socket.border_color=Color("364446")
	socket.set_border_width_all(1)
	socket.set_corner_radius_all(5)

# Plan for the widest real command at each position, not just the idle
# caption. In particular, a 3 s siren or a new E action cannot shift video.
func prepare(video: TextureRect,keys: Dictionary,axes: Steering):
	feed=video
	reserve=[axes.custom_minimum_size.x]
	for action in ["jump","lamp","alarm","handoff" if keys.has("handoff") else "inspect","release"]:
		if not keys.has(action): continue
		var button=keys[action]
		var text={"alarm":"停止鸣笛","inspect":"装载电池"}.get(action,button.caption)
		reserve.append(ceilf(Ink.BODY.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x)+button.key_width()+40)
	for item in get_children():
		if item is CheckBox:
			reserve.append(item.get_combined_minimum_size().x)
			item.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
	queue_sort()

# Each entry is the exclusive end index and occupied width of a line.
func pack(widths: Array) -> Array:
	var limit=size.x-24.
	var lines=[]
	var used=0.
	for i in widths.size():
		if used>0 and used+GAP+widths[i]>limit:
			lines.append([i,used]); used=0.
		used+=widths[i]+(GAP if used>0 else 0)
	if used>0: lines.append([widths.size(),used])
	# Keep a lone final button from looking detached on a narrow phone.
	if lines.size()==2:
		while lines[0][0]>1:
			var shift=GAP+widths[lines[0][0]-1]
			if lines[0][1]-lines[1][1]<=shift: break
			lines[0][0]-=1; lines[0][1]-=shift; lines[1][1]+=shift
	return lines

func _notification(what: int):
	if what!=NOTIFICATION_SORT_CHILDREN or not feed or size.x<1: return
	var controls=[]
	var widths=[]
	for item in get_children():
		if not item.visible: continue
		controls.append(item)
		widths.append(item.get_combined_minimum_size().x)
	var lines=pack(widths)
	var height=10+PITCH*maxi(pack(reserve).size(),lines.size())
	if offset_top!=-height:
		offset_top=-height; feed.offset_bottom=-height
	var y=roundf((height-PITCH*lines.size())*.5)+2
	var i=0
	for row in lines:
		var x=roundf((size.x-row[1])*.5)
		while i<row[0]:
			fit_child_in_rect(controls[i],Rect2(x,y,widths[i],54))
			x+=widths[i]+GAP; i+=1
		y+=PITCH
	queue_redraw()

func _draw():
	draw_rect(Rect2(Vector2.ZERO,size),Color("101a1c"))
	draw_line(Vector2(0,1),Vector2(size.x,1),Color("53645e"),1.)
	draw_line(Vector2(0,size.y-2),Vector2(size.x,size.y-2),Color("060b0d"),2.)
	for item in get_children():
		if not item.visible or not item is Keycap: continue
		var r=item.get_rect().grow_individual(0,-2,0,-2)
		draw_style_box(socket,r)
		draw_rect(Rect2(r.get_center().x-10,r.position.y,20,2),Color(item.ink,.71))
