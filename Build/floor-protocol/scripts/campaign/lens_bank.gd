extends VBoxContainer
## Camera directory. Small previews share the sampled viewport textures;
## "已查看" is still the host's observation, never a side effect of drawing.
const Ink=preload("res://scripts/registry_skin.gd")
const Desk=preload("res://scripts/campaign/camera_desk.gd")
const Glass=Desk.Glass
const MINT=Desk.LIVE
const AMBER=Desk.HISTORY
const SOCKET=Desk.WELL

func _init():
	size_flags_horizontal=SIZE_EXPAND_FILL
	add_theme_constant_override("separation",0)

var compact=false

func fit(scroll: ScrollContainer):
	var minimum=(44. if compact else 54.) if get_child_count()>7 else 56.
	var pitch=clampf(floorf(scroll.size.y/maxi(1,get_child_count())),minimum,86.)
	for key in get_children(): key.custom_minimum_size.y=pitch

class Switch extends Button:
	var number: int
	var latched=false
	var online=false
	var seen=false
	var preview=Desk.Preview.new()
	var sample_age=""

	func _init(title: String,index: int):
		number=index
		accessibility_name=title
		if index<=11:
			var shortcut="0" if index==10 else "-" if index==11 else str(index)
			tooltip_text="按 "+shortcut+" 切到"+title
		custom_minimum_size.y=68
		mouse_default_cursor_shape=CURSOR_POINTING_HAND
		flat=true
		var blank=StyleBoxEmpty.new()
		for state in ["normal","focus","hover","pressed","hover_pressed"]:
			add_theme_stylebox_override(state,blank)
		add_child(preview)
		resized.connect(layout_thumb)
		for event in [mouse_entered,mouse_exited,focus_entered,focus_exited,button_down,button_up]:
			event.connect(queue_redraw)

	func layout_thumb():
		var h=clampf(size.y-10.,24.,45.)
		preview.position=Vector2(8,roundf((size.y-h)*.5))
		preview.size=Vector2(80,h)

	func indicate(selected: bool,signal_on: bool,confirmed: bool,pixels: Texture2D=null,age: String=""):
		preview.display(pixels,signal_on)
		if not accessibility_description.is_empty() and latched==selected and online==signal_on and seen==confirmed and age==sample_age: return
		latched=selected; online=signal_on; seen=confirmed; sample_age=age
		var lines=PackedStringArray(["%02d"%number,"在线" if online else "失联"])
		if latched: lines.append("已选")
		if seen: lines.append("已查看")
		accessibility_description="，".join(lines)
		queue_redraw()

	func legend() -> String:
		var title=accessibility_name
		if Ink.BODY.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x>size.x-108.:
			return title.replace(" · ","·").replace(" 栋","栋")
		return title

	func _draw():
		var hot=is_hovered() or has_focus()
		var area=Rect2(0,1,size.x,size.y-2)
		var bg=Color("194044") if latched else Color("263744") if hot else Color("17212c")
		if button_pressed: bg=bg.lightened(.08)
		draw_style_box(Glass.plate(bg,11),area)
		if has_focus(): draw_style_box(Glass.style("focus",0),area)
		var mid=roundf(size.y*.5)
		var ink=MINT if latched else Glass.INK if online else Desk.LOSS
		if latched: draw_line(Vector2(2,mid-13),Vector2(2,mid+13),ink,3,true)
		var label=legend()
		var width=size.x-108.
		var px=18 if Ink.BODY.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x<=width else 17
		draw_string(Ink.BODY,Vector2(98,mid-2),label,HORIZONTAL_ALIGNMENT_LEFT,width,px,ink)
		draw_string(Ink.INDEX,Vector2(98,mid+17),"CH %02d"%number,HORIZONTAL_ALIGNMENT_LEFT,46,14,Desk.FAINT)
		var state="失联" if not online else "已查看" if seen else sample_age
		var tint=Desk.LOSS if not online else MINT if seen else Desk.FAINT
		if seen and online:
			draw_texture_rect(Desk.Symbols.glyph("check"),Rect2(152,mid+4,16,16),false,tint)
		else:
			draw_circle(Vector2(160,mid+11),3.,MINT if online else Desk.LOSS,true,-1.,true)
		draw_string(Ink.BODY,Vector2(172,mid+16),state,HORIZONTAL_ALIGNMENT_LEFT,size.x-178,14,tint)

class Supply extends Label:
	var bars=0

	func _init():
		custom_minimum_size.y=42
		vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		Ink.type(self,Ink.BODY,17,Ink.INK)
		var glass=Glass.plate(Color("19242e"),11,6).duplicate()
		glass.content_margin_left=10
		add_theme_stylebox_override("normal",glass)

	func read(seconds: float,rate: float):
		# The charge module holds 1200 units. Runtime, unlike charge, falls
		# sample_age more lenses or a charging handset draw from the pack.
		var remaining=int(seconds/rate) if rate>0 else 0
		text="备用电源    %02d : %02d"%[remaining/60,remaining%60] if rate>0 else "备用电源    待机"
		var level=clampi(ceili(seconds/240.),0,5)
		if bars!=level: bars=level; queue_redraw()

	func _draw():
		var at=Vector2(size.x-68,size.y*.5)
		var tint=MINT if bars>1 else AMBER
		draw_rect(Rect2(at+Vector2(0,-10),Vector2(49,20)),tint,false,1.5)
		draw_rect(Rect2(at+Vector2(50,-4),Vector2(3,8)),tint)
		for i in bars: draw_rect(Rect2(at+Vector2(4+9*i,-6),Vector2(6,12)),tint)

# Only the projected visitor is clickable. Keep the silhouette itself clear
# and draw on the handset, never into the lens or its recorded frames.
class VisitorBox extends Button:
	var channel=""
	var top=0.

	func _init():
		name="VisitorBox"
		focus_mode=FOCUS_NONE
		action_mode=BaseButton.ACTION_MODE_BUTTON_PRESS
		var blank=StyleBoxEmpty.new()
		for state in ["normal","hover","pressed","hover_pressed","disabled","focus"]:
			add_theme_stylebox_override(state,blank)
		mouse_default_cursor_shape=CURSOR_POINTING_HAND
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)

	func track(key: String,bounds: Rect2,known: bool):
		var area=get_parent_control().size
		var frame=Vector2(16,9)*minf(area.x/16.,area.y/9.)
		if frame.x<90 or frame.y<46: hide(); return
		var span=(bounds.size*frame).max(Vector2(90,46)).min(frame)
		var at=(bounds.get_center()*frame-span*.5).clamp(Vector2.ZERO,frame-span)
		top=25. if at.y>=25. else 0.
		position=((area-frame)*.5+at-Vector2(0,top)).round()
		size=(span+Vector2(0,top)).round()
		if channel!=key or disabled!=known:
			channel=key; disabled=known
			mouse_filter=MOUSE_FILTER_IGNORE if known else MOUSE_FILTER_STOP
			accessibility_name="已识别门外人影" if known else "单击识别门外人影"
			queue_redraw()
		show()

	func _draw():
		var tint=MINT if disabled else Color.WHITE if is_hovered() else AMBER
		var rect=Rect2(2,top+2,size.x-4,size.y-top-4)
		draw_rect(rect,Color(tint,.42),false,1.)
		for corner in [Vector2.ZERO,Vector2.RIGHT,Vector2.DOWN,Vector2.ONE]:
			var point=rect.position+corner*rect.size
			var direction=Vector2.ONE-2.*corner
			var bracket=PackedVector2Array([point+Vector2(14*direction.x,0),point,point+Vector2(0,14*direction.y)])
			draw_polyline(bracket,SOCKET,5.)
			draw_polyline(bracket,tint,2.5)
		draw_rect(Rect2(0,0,90,25),SOCKET)
		if disabled: draw_texture_rect(Desk.Symbols.glyph("check"),Rect2(7,4,17,17),false,tint)
		draw_string(Ink.BODY,Vector2(28 if disabled else 12,18),"已识别" if disabled else "单击识别",HORIZONTAL_ALIGNMENT_LEFT,-1,16,tint)

# A disconnected SubViewport retains its last pixels. Mark the TextureRect
# only, never the source being recorded. Replay has its own archive marker.
class Dropout extends Control:
	var reason=""
	var frozen=false

	func _init():
		name="SignalLoss"
		mouse_filter=MOUSE_FILTER_IGNORE
		hide()

	func indicate(loss: String,sampled: bool):
		if reason==loss and frozen==sampled: return
		reason=loss; frozen=sampled
		visible=not reason.is_empty()
		accessibility_name=reason+(" · 定格" if frozen else " · 无画面") if visible else ""
		queue_redraw()

	func _draw():
		var h=minf(size.y,size.x*9./16.)
		var frame=Rect2((size-Vector2(h*16./9.,h))*.5,Vector2(h*16./9.,h))
		if not frozen: draw_rect(frame,SOCKET)
		else: draw_style_box(Glass.plate(Color("0a111739"),2),frame)
		var badge=Rect2(frame.position+Vector2(16,16),Vector2(176,46))
		if not frozen: badge.position=frame.get_center()-badge.size*.5
		draw_style_box(Glass.plate(Color("231c19ed"),23),badge)
		var at=badge.position+Vector2(26,23)
		if frozen:
			for x in [-6,2]: draw_rect(Rect2(at+Vector2(x,-8),Vector2(5,16)),AMBER)
		else:
			draw_texture_rect(Desk.Symbols.glyph("lost"),Rect2(at-Vector2(14,14),Vector2(28,28)),false,AMBER)
		draw_string(Ink.BODY,at+Vector2(21,7),accessibility_name,HORIZONTAL_ALIGNMENT_LEFT,-1,19,AMBER)
