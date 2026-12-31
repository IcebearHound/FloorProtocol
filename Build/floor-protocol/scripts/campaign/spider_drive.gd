extends Container
## A passive pilot display beside the existing clickable commands. The pilot
## arrow is the local command sent BEFORE crew mixing, route assist and braking.
const Ink=preload("res://scripts/registry_skin.gd")
const Pad=preload("res://scripts/pad_caps.gd")
const Keycap=preload("res://scripts/field_key.gd")
const Desk=preload("res://scripts/campaign/camera_desk.gd")
const Glass=Desk.Glass
const Marks=preload("res://scripts/campaign/wayfinding.gd")
const Art=preload("res://scripts/campaign/drone_art.gd")
const Deck=preload("res://scripts/campaign/drone_hud.gd")
const ICE=Deck.Mint
const AMBER=Deck.Amber
const DARK=Deck.Night
const GAP=8
const PITCH=58
var feed: TextureRect
var reserve=[]

# Keep the same gestures as the drone. The low-mounted lens can tilt locally;
# panning must turn the actual chassis through its normal shared steering input.
class Lens extends TextureRect:
	const TURN=.72 # fraction of full steering lock
	const TILT=.85 # radians per second
	const LAG=.16 # maximum outstanding motor travel in seconds
	var pitch=0.
	var pending=Vector2.ZERO
	var stick=Vector2.ZERO
	var origin=Vector2.ZERO
	var button=MOUSE_BUTTON_NONE

	func set_look_enabled(enabled: bool):
		var filter=MOUSE_FILTER_STOP if enabled else MOUSE_FILTER_IGNORE
		if mouse_filter==filter: return
		mouse_filter=filter
		mouse_default_cursor_shape=CURSOR_DRAG if enabled else CURSOR_ARROW
		if not enabled:
			release_drag()
			pitch=0.

	func release_drag(coast:=false):
		if button==MOUSE_BUTTON_RIGHT: queue_redraw()
		button=MOUSE_BUTTON_NONE
		stick=Vector2.ZERO
		if not coast: pending=Vector2.ZERO

	func _gui_input(event: InputEvent):
		if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
			if event.pressed and not event.canceled:
				release_drag()
				button=event.button_index
				origin=event.position
				if button==MOUSE_BUTTON_RIGHT: queue_redraw()
			elif button==event.button_index:
				release_drag(not event.canceled)
			accept_event()
		elif event is InputEventMouseMotion and button!=MOUSE_BUTTON_NONE:
			if button==MOUSE_BUTTON_LEFT and event.button_mask&MOUSE_BUTTON_MASK_LEFT:
				# Integrate pointer distance, not the number of motion events.
				pending=(pending-event.relative*.0023).limit_length(LAG)
			elif button==MOUSE_BUTTON_RIGHT and event.button_mask&MOUSE_BUTTON_MASK_RIGHT:
				var offset=event.position-origin
				stick=offset.normalized()*clampf((offset.length()-5.)/72.,0.,1.)
				queue_redraw()
			else: release_drag()
			accept_event()

	func advance(motion: Vector3,dt: float) -> Vector3:
		if dt<=0. or mouse_filter==MOUSE_FILTER_IGNORE: return motion
		# A short servo lag softens stops, but a fling never queues a whole
		# turn. The arrow keys always take over without fighting leftover yaw.
		pending-=stick*dt
		if motion.z!=0.: pending.x=0.
		var step=(pending*(1.-exp(-dt*16.))).limit_length(dt)
		pending=(pending-step).limit_length(LAG)
		if pending.length_squared()<.00000025: pending=Vector2.ZERO
		if motion.z==0.: motion.z=step.x*TURN/dt
		var target=pitch+step.y*TILT
		pitch=clampf(target,-.50,.45)
		if pitch!=target: pending.y=0.
		return motion

	func _draw():
		if button!=MOUSE_BUTTON_RIGHT: return
		draw_circle(origin,43,Color(Deck.Night,.46),true,-1,true)
		draw_arc(origin,43,0,TAU,48,Color(Deck.White,.55),1.5,true)
		draw_circle(origin+stick*38,10,ICE,true,-1,true)

# Use the same field bindings, focus and callbacks as the other devices.
# Only the presentation belongs to the remote. A lit lamp / siren is feedback
# from the robot, never an optimistic toggle on the local button.
class Command extends Keycap:
	var action_id: String
	var active=false:
		set(value):
			if active==value: return
			active=value
			queue_redraw()

	func symbol() -> Texture2D:
		match action_id:
			"connect": return Art.icon("manual")
			"jump": return Art.icon("launch")
			"alarm": return Marks.icon("alarm")
			"release": return Art.icon("camera")
			"handoff": return Marks.icon("cctv")
			"inspect":
				match caption:
					"升起卷帘","降下卷帘": return Marks.icon("garage")
					"开门","关门": return Marks.icon("door")
					"装载电池": return Art.icon("cell")
					"手动接管": return Art.icon("manual")
					"沿线行驶": return Marks.icon("route")
					"自动回充","直接回充": return Art.icon("dock")
		return Marks.icon("tools")

	func _draw():
		var primary=action_id in ["connect","inspect","handoff"]
		var accent=AMBER if action_id in ["handoff","alarm"] else ICE
		var bg=accent if primary else Deck.Glass
		if active: bg=Color("603c20") if action_id=="alarm" else Color("17463f")
		if is_pressed(): bg=bg.darkened(.18)
		elif is_hovered() or has_focus(): bg=bg.lightened(.13)
		var box=Rect2(0,3,size.x,size.y-6)
		draw_style_box(Deck.box(bg,13,Color(1,1,1,.21) if not primary and not active else Color(accent,.58)),box)
		if has_focus(): draw_style_box(Glass.style("focus"),box.grow(2))
		var fg=DARK if primary else accent if active else Deck.White
		var at=Vector2(19,size.y*.5)
		if action_id=="lamp":
			lamp(self,at,fg,active)
		else:
			draw_texture_rect(symbol(),Rect2(at-Vector2(11,11),Vector2(22,22)),false,fg)
		draw_string(Ink.BODY,Vector2(36,at.y+7),caption,HORIZONTAL_ALIGNMENT_LEFT,-1,18,fg)
		var k=Rect2(size.x-key_width()-2,at.y-14,key_width()-6,28)
		draw_style_box(Deck.box(Color(DARK,.16 if primary else .60),6,Color(1,1,1,.16)),k)
		if Pad.active and Pad.cursor:
			if is_hovered() or has_focus(): Pad.glyph(self,k,"A",fg)
			else: draw_circle(k.get_center(),3,fg)
		elif not Pad.draw(self,k,legend,fg):
			Pad.mark(self,k.get_center(),22,legend,fg)

	static func lamp(canvas: CanvasItem,at: Vector2,tint: Color,on: bool):
		canvas.draw_arc(at+Vector2(1,0),8,-PI*.5,PI*.5,18,tint,2,true)
		canvas.draw_line(at+Vector2(1,-8),at+Vector2(1,8),tint,2,true)
		for i in [-5,0,5]:
			canvas.draw_line(at+Vector2(-10,i+(0 if on else 3)),at+Vector2(-3,i),tint,1.8,true)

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
		accessibility_name="左摇杆移动，右摇杆左右转向" if pad else "W A S D 移动，左右方向键转向。画面上左键拖动调整视角，右键拖动持续转向"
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
		var color=ICE if direction==0 else Desk.COLD
		var rect=Rect2(at-Vector2(12,11),Vector2(24,22)) if not direction else Rect2(at-Vector2(14,14),Vector2(28,28))
		draw_style_box(Deck.box(color if down else Color("1a333d"),6,Color(color,.40 if down else .25)),rect)
		var ink=DARK if down else Glass.INK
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
		draw_circle(knob,15,Glass.LIFTED,true,-1.,true)
		Pad.glyph(self,Rect2(knob-Vector2.ONE*16,Vector2.ONE*32),tag,color if live else Ink.INK,live)

	func _draw():
		var y=roundf(size.y*.5)
		var stride=Vector2(motion.x,motion.y)
		if pad:
			stick(Vector2(45,y),stride,"LS",ICE)
			stick(Vector2(188,y),Vector2(-motion.z,0),"RS",Desk.COLD)
		else:
			cap(Vector2(45,y-13),"W",motion.y<0)
			cap(Vector2(18,y+12),"A",motion.x<0)
			cap(Vector2(45,y+12),"S",motion.y>0)
			cap(Vector2(72,y+12),"D",motion.x>0)
			cap(Vector2(171,y-11),"",motion.z>0,-1)
			cap(Vector2(205,y-11),"",motion.z<0,1)
			draw_string(Ink.BODY,Vector2(150,y+20),"鼠标拖动画面",HORIZONTAL_ALIGNMENT_CENTER,124,16,Deck.Pale)
		draw_line(Vector2(143,y-18),Vector2(143,y+18),Glass.RULE,1.)
		for item in [[94,travel,ICE,stride.length(),y],[228,yaw,Desk.COLD,absf(motion.z),y if pad else y-11]]:
			var ink=item[2] if item[3]>0 else Glass.INK
			draw_string(Ink.BODY,Vector2(item[0],item[4]+5),item[1],HORIZONTAL_ALIGNMENT_CENTER,40,18,ink)
			for i in 5:
				var tone=Color(ink,1. if i<item[3]*5 else .23)
				draw_rect(Rect2(item[0]+1+i*8,item[4]+13,6,2),tone)

func _init():
	name="PilotRail"
	mouse_filter=MOUSE_FILTER_IGNORE; focus_mode=FOCUS_NONE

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
			item.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
			item.add_theme_font_override("font",Ink.BODY)
			item.add_theme_font_size_override("font_size",16)
			item.add_theme_color_override("font_color",Glass.MUTED)
			reserve.append(item.get_combined_minimum_size().x)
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
		# Keep movement on the left and the spectator switch / camera
		# preference on the right. Only wrap tightly when space runs out.
		var driving=lines.size()==1 and controls[0] is Steering
		var x=12. if driving else roundf((size.x-row[1])*.5)
		var space=(size.x-24.-row[1]) if driving else 0.
		var gutter=minf(25.,space*.5)
		while i<row[0]:
			if driving and i==1: x+=gutter
			if driving and controls[i] is Command and controls[i].action_id=="release": x+=space-gutter
			fit_child_in_rect(controls[i],Rect2(x,y,widths[i],54))
			x+=widths[i]+GAP; i+=1
		y+=PITCH
	queue_redraw()

func _draw():
	draw_rect(Rect2(Vector2.ZERO,size),Deck.Night)
	draw_line(Vector2(0,0),Vector2(size.x,0),Color(Deck.White,.17),1.)
