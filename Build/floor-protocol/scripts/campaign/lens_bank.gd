extends VBoxContainer
## A passive selector: the latch follows the handset, the tally lamp follows
## the supply, and only a confirmed observation earns the check.
const Ink=preload("res://scripts/registry_skin.gd")
const PLATE=preload("res://assets/fieldwork/brushed_call.png")
const ENAMEL=preload("res://assets/fieldwork/enamel.png")
const MINT=Color("97efcc")
const AMBER=Color("ffaf72")
const SOCKET=Color("0b1215")

func _init():
	size_flags_horizontal=SIZE_EXPAND_FILL
	add_theme_constant_override("separation",0)

func fit(scroll: ScrollContainer):
	# Eleven switches plus the battery meter can share the same handset.
	# Scale the fittings but keep the labels and a 44 px touch target.
	var minimum=44. if get_child_count()>7 else 56.
	var pitch=clampf(floorf(scroll.size.y/maxi(1,get_child_count())),minimum,78.)
	for key in get_children(): key.custom_minimum_size.y=pitch

func _draw():
	var face=Rect2(Vector2.ZERO,size)
	draw_texture_rect_region(ENAMEL,face,Rect2(Vector2.ZERO,(size*1.4).min(ENAMEL.get_size())),Color("b9c5c6"))
	draw_rect(face.grow(-1.),Color("101718"),false,2.)
	draw_rect(face.grow(-2.5),Color("75817b"),false,1.)
	for x in [10.,size.x-10.]:
		for y in [10.,size.y-10.]:
			var at=Vector2(x,y)
			draw_circle(at,4.8,SOCKET,true,-1,true)
			draw_circle(at,3.6,Color("89877c"),true,-1,true)
			var slot=Vector2(2.8,-1.4 if x>11. else 1.4)
			draw_line(at-slot,at+slot,SOCKET,1.6,true)

class Switch extends Button:
	var number: int
	var latched=false
	var online=false
	var seen=false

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

	func indicate(selected: bool,signal_on: bool,confirmed: bool):
		if not accessibility_description.is_empty() and latched==selected and online==signal_on and seen==confirmed: return
		latched=selected; online=signal_on; seen=confirmed
		var lines=PackedStringArray(["%02d"%number,"在线" if online else "失联"])
		if latched: lines.append("已选")
		if seen: lines.append("已查看")
		accessibility_description="，".join(lines)
		queue_redraw()

	func legend() -> String:
		var title=accessibility_name
		if Ink.BODY.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x>size.x-108.:
			return title.replace(" · ","·").replace(" 栋","栋")
		return title

	func _draw():
		var accent=MINT if online else AMBER
		var hot=is_hovered() or has_focus()
		var body=Rect2(5,4,size.x-10,size.y-8)
		var mid=size.y*.5
		if get_index()>0:
			draw_line(Vector2(10,0),Vector2(size.x-10,0),SOCKET)
			draw_line(Vector2(10,1),Vector2(size.x-10,1),Color("55605d"))
		if hot: draw_rect(body,Color(Color.WHITE,.08))
		if has_focus(): draw_rect(body,Ink.INK,false,2.)
		var height=minf(38.,size.y-12.)
		var slot=Rect2(59,mid-height*.5,size.x-74,height)
		draw_rect(Rect2(slot.position+Vector2.DOWN,slot.size).grow(2),Color("606c69"))
		draw_rect(slot.grow(2),SOCKET)
		draw_rect(slot,accent if latched else Color("192121") if hot else Color("141a1b"))
		draw_rect(Rect2(slot.position,Vector2(slot.size.x,14)),Color(Color.WHITE,.055))
		var ink=SOCKET if latched else Ink.INK if online else AMBER
		var title=legend()
		var width=size.x-108.
		var px=19 if Ink.BODY.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x<=width else 17
		draw_string(Ink.BODY,Vector2(67,mid+7),title,HORIZONTAL_ALIGNMENT_LEFT,width,px,ink)
		# Broken circuit is a crossed contact, not a change of hue alone.
		var lamp=Vector2(size.x-29,mid)
		draw_circle(lamp,10,SOCKET,true,-1,true)
		if online:
			draw_circle(lamp,7,Color(MINT,.27),true,-1,true)
			draw_circle(lamp,4.5,MINT,true,-1,true)
			draw_circle(lamp-Vector2(1,1),2,Ink.INK)
		else:
			draw_circle(lamp,7,AMBER,false,2,true)
			draw_line(lamp+Vector2(-6,6),lamp+Vector2(6,-6),AMBER,2.7,true)
		cap(Vector2(31,mid),accent)

	func cap(at: Vector2,accent: Color):
		var down=latched or button_pressed
		var scale_factor=minf(1.,(size.y-6.)/48.)
		draw_circle(at+Vector2(0,2),24*scale_factor,Color("61706c"),true,-1,true)
		draw_circle(at,24*scale_factor,SOCKET,true,-1,true)
		if down: draw_circle(at,21*scale_factor,accent,false,3,true)
		# Reuse the two machined buttons, excluding the plate around them.
		var center=Vector2(350 if number%2 else 672,594)
		var points=PackedVector2Array()
		var uv=PackedVector2Array()
		var key=at+Vector2.DOWN*(1 if down else -1)
		for i in 36:
			var v=Vector2.from_angle(TAU*i/36.)
			points.append(key+v*(18.5 if down else 22.)*scale_factor)
			uv.append((center+v*104.)/Vector2(1024,1536))
		draw_polygon(points,[Color.WHITE],uv,PLATE)
		draw_circle(key,14,Color("ffeace66"),true,-1,true)
		draw_string(Ink.INDEX,key+Vector2(-14,7),"%02d"%number,HORIZONTAL_ALIGNMENT_CENTER,28,18,SOCKET)
		if seen:
			var tick=at+Vector2(16,15*scale_factor)
			draw_circle(tick,10,SOCKET,true,-1,true)
			draw_polyline([tick+Vector2(-6,0),tick+Vector2(-2,4),tick+Vector2(6,-5)],MINT,2.5,true)

class Supply extends Label:
	var bars=0

	func _init():
		custom_minimum_size.y=42
		vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		Ink.type(self,Ink.BODY,17,Ink.INK)
		var glass=StyleBoxFlat.new()
		glass.bg_color=SOCKET
		glass.set_border_width_all(2); glass.border_color=Color("495453")
		glass.content_margin_left=14
		add_theme_stylebox_override("normal",glass)

	func read(seconds: float,rate: float):
		# The charge module holds 1200 units. Runtime, unlike charge, falls
		# when more lenses or a charging handset draw from the pack.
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
		var badge=Rect2(frame.position+Vector2(16,16),Vector2(176,46))
		if not frozen: badge.position=frame.get_center()-badge.size*.5
		draw_rect(badge,Color("1c1510fa"))
		draw_rect(Rect2(badge.position,Vector2(4,badge.size.y)),AMBER)
		var at=badge.position+Vector2(26,23)
		if frozen:
			for x in [-6,2]: draw_rect(Rect2(at+Vector2(x,-8),Vector2(5,16)),AMBER)
		else:
			draw_circle(at,10,AMBER,false,2,true)
			draw_line(at+Vector2(-7,7),at+Vector2(7,-7),AMBER,2.7,true)
		draw_string(Ink.BODY,at+Vector2(21,7),accessibility_name,HORIZONTAL_ALIGNMENT_LEFT,-1,19,AMBER)
