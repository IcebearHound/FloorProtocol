extends Control
## Optical rim and physical shortcuts for the real door camera. Selection,
## disabled entries and submission stay with the same dialogue choices.
const GOLD=Color("ffcf91")
const Pad=preload("res://scripts/pad_caps.gd")
const Point=preload("res://scripts/campaign/inspection_point.gd")
const TALK_KEY=preload("res://assets/fieldwork/door_reply.png")
# The speech lamp, display glass, bezel and screws are a single finished key.
# Only the current binding and the resident's changing line go on its display.
const FACE=Rect2(16,202,2140,314)
const INSPECT=-5
const WHITE=Color("f1ecdf")
const QUIET=Color("b8b6ac")
var camera: Camera3D
var choices
var phone=false
var holds={}
var pinned=false
var zoom: bool:
	get: return not holds.is_empty() or pinned
var paper: Node3D
var pin=Vector2.INF
var print_hit=Rect2()
var ticket: Node3D
var counterfoil=""
var caller: Node3D
var still=0.
var primary=-1
var register: Label3D:
	set(value):
		if register!=value: queue_redraw()
		register=value
var waybill=false
var normal: Quaternion
var frame: ColorRect
var hitboxes=[]
var entry=-1.
var resting_fov=105.
var close_fov=64.
var hovered=-1
signal phone_requested

func _ready():
	name="DoorLens"
	get_window().focus_exited.connect(release_zoom)
	Pad.watch(queue_redraw)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	frame=ColorRect.new()
	frame.mouse_filter=Control.MOUSE_FILTER_IGNORE
	frame.material=ShaderMaterial.new()
	frame.material.shader=preload("res://scripts/campaign/door_lens.gdshader")
	frame.show_behind_parent=true
	add_child(frame); frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()

func enter(view: Camera3D,picker,medical: bool):
	camera=view; choices=picker; choices.optic=self
	resting_fov=76. if medical else camera.fov
	close_fov=49. if medical else 69.
	normal=camera.quaternion
	camera.fov=resting_fov
	holds.clear(); pinned=false; phone=false; entry=0.; hovered=-1; primary=-1
	choices.scroll.hide()
	show(); queue_redraw()

func leave():
	if is_instance_valid(choices):
		choices.optic=null; choices.scroll.show()
	camera=null; choices=null; ticket=null; counterfoil=""; register=null; waybill=false; primary=-1
	caller=null; still=0.
	paper=null; pin=Vector2.INF; print_hit=Rect2()
	holds.clear(); pinned=false; phone=false; hitboxes.clear(); hide()

func release_zoom():
	# Key and mouse releases can arrive while dialogue input is suspended.
	# A paper pinned by a deliberate click is not a held control.
	if holds.is_empty(): return
	holds.clear()
	queue_redraw()

func hold_zoom(source: int,pressed: bool):
	if pressed: holds[source]=true
	else: holds.erase(source)
	queue_redraw()

func hint_callback(available: bool):
	if available!=phone:
		phone=available; queue_redraw()

func service_visit(face: Node3D,story: Dictionary):
	var slip=preload("res://scripts/campaign/repair_ticket.gd").retained(story) if is_instance_valid(face) else ""
	var next=-1
	var done=story.get("done",{})
	if done.has("ask") and choices.rows.size()<=1:
		if not done.has("slip"):
			if is_instance_valid(face) and face.is_visible_in_tree() and not slip.is_empty(): next=-3
		elif phone and not done.has("callback"): next=-4
		elif done.has("callback") and not done.has("admit"): next=-2
	if ticket!=face or counterfoil!=slip or next!=primary: queue_redraw()
	ticket=face; counterfoil=slip; primary=next

func parcel(face: Label3D):
	waybill=true
	ticket=face

func pin_text() -> String:
	if pinned: return "收起"
	if paper==register: return "看登记表"
	if waybill: return "看面单"
	return "看工单" if paper is Marker3D else "看箱签"

func follow_paper():
	var face=register if is_instance_valid(register) else ticket
	if not is_instance_valid(face): face=null
	var next=Vector2.INF
	if face and entry>=1.:
		var distance=camera.global_position.distance_to(face.global_position)
		if distance<(3.6 if waybill or face==register else 2.5):
			next=Point.project(self,camera,face)
			# The physical peephole masks the corners and the subtitle band.
			if next.is_finite() and (next.distance_to(size*Vector2(.5,.445))>size.y*.432 or next.y>size.y*.64):
				next=Vector2.INF
	if paper==face and pin==next: return
	if paper!=face or not next.is_finite():
		pinned=false
		if hovered==INSPECT: hovered=-1
	paper=face; pin=next
	if pin.is_finite():
		var center=get_global_transform_with_canvas().affine_inverse()*camera.unproject_position(face.global_position)
		print_hit=Rect2(center-Vector2(104,44),Vector2(208,182)).expand(pin) if waybill else Rect2(center-Vector2(55,40),Vector2(110,94)).expand(pin)
	queue_redraw()

func on_paper(at: Vector2) -> bool:
	if not pin.is_finite() or not holds.is_empty(): return false
	return pin.distance_squared_to(at)<34.*34. or Point.tag(pin,pin_text()).grow(7).has_point(at) or print_hit.has_point(at)

func _process(delta):
	if not visible or not is_instance_valid(camera): return
	var look=normal
	var target=close_fov if zoom else resting_fov
	if zoom and is_instance_valid(register) and register.is_visible_in_tree():
		var sight=register.get_parent().global_position-camera.global_position
		target=57.
		look=Basis.looking_at(sight-Vector3.UP*.025,Vector3.UP).get_rotation_quaternion()
	elif is_instance_valid(ticket) and ticket.is_visible_in_tree():
		var sight=ticket.global_position-camera.global_position
		var distance=sight.length()
		if waybill and distance<3.6:
			var ground=sight.y<-.8
			target=(16. if ground else 52.) if zoom else (74. if ground else 91.)
			# Leave room for the speaker's face above and the subtitle below.
			var offset=-distance*(.024 if ground else .055) if zoom else .31 if ground else .14
			look=Basis.looking_at(sight+Vector3.UP*offset,Vector3.UP).get_rotation_quaternion()
		elif zoom and not waybill and distance<2.5:
			# Centre a real 148 mm screen inside the clear part of the glass.
			target=clampf(rad_to_deg(2.*atan(.19/maxf(distance,.01))),20.,50.)
			look=Basis.looking_at(sight-Vector3.UP*.032,Vector3.UP).get_rotation_quaternion()
	var studying=false
	if zoom and is_instance_valid(caller) and caller.is_visible_in_tree():
		# Keep both cheeks and both lapels within the real lens. No
		# tracking if she turns, leaves the doorstep or starts to run.
		var sight=caller.global_position+Vector3.UP*1.495-camera.global_position
		var distance=sight.length()
		if distance>.41 and distance<2.8 and caller.global_basis.z.dot(-sight.normalized())>.71 and (normal*Vector3.FORWARD).dot(sight.normalized())>.84:
			target=clampf(rad_to_deg(2.*atan(.357/distance)),20.,62.)
			look=Basis.looking_at(sight,Vector3.UP).get_rotation_quaternion()
			studying=true
	var before=still
	still=minf(1.1,still+minf(.1,delta)) if studying else 0.
	if before!=still: queue_redraw()
	camera.fov=move_toward(camera.fov,target,delta*(212. if waybill else 168.))
	camera.quaternion=camera.quaternion.slerp(look,1.-exp(-delta*17.))
	if entry<1.:
		entry=minf(1.,entry+delta*6.)
		frame.material.set_shader_parameter("aperture",entry)
	follow_paper()

func response_cap(index: int) -> String:
	if not Pad.active: return str(index+1)
	if choices.rows[index].get("disabled",false): return "—"
	if choices.selected==index or choices.rows.size()==2: return "RT"
	return "十字←" if index<choices.selected else "十字→"

func reply_key(area: Rect2,index: int):
	var row=choices.rows[index]
	var disabled=row.get("disabled",false)
	var active=not disabled and index==choices.selected and hovered>=-1
	hitboxes.append([area,index])
	var lit=Color.WHITE if active else Color(.78,.81,.88) if not disabled else Color(.52,.54,.6)
	draw_texture_rect_region(TALK_KEY,area,FACE,lit)
	var font=get_theme_default_font()
	var cap=response_cap(index)
	var width=64. if Pad.active and choices.rows.size()>2 else 34.
	var x=area.position.x+area.size.x*.18
	var y=area.get_center().y
	var ink=Color("a5a5ab") if disabled else GOLD if active else WHITE
	draw_string(font,Vector2(x,y+6.),cap,HORIZONTAL_ALIGNMENT_CENTER,width,17,ink)
	x+=width+6.
	var room=area.end.x-area.size.x*.065-x
	var fs=23
	while fs>18 and font.get_string_size(row.text,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x>room: fs-=1
	draw_string(font,Vector2(x,y+fs*.35),row.text,HORIZONTAL_ALIGNMENT_LEFT,room,fs,ink)
	if active:
		draw_line(Vector2(x,y+19.),Vector2(x+room,y+19.),GOLD,1.5)

func action(x: float,y: float,cap: String,words: String,index: int,active: bool):
	var font=get_theme_default_font()
	var fs=19
	var keyw=maxf(34.,font.get_string_size(cap,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+17.)
	var width=keyw+13.+font.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x
	var hit=Rect2(x-14,y-29,width+28.,58.)
	hitboxes.append([hit,index])
	var tint=GOLD if active else QUIET
	var key=Rect2(x,y-16,keyw,32)
	draw_rect(key,Color("181c1ce0") if not active else tint)
	draw_rect(key,tint,false,1.15)
	draw_string(font,Vector2(x,y+6.),cap,HORIZONTAL_ALIGNMENT_CENTER,keyw,17,Color("211a12") if active else tint)
	draw_string(font,Vector2(x+keyw+13.,y+fs*.35),words,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,tint)
	if active: draw_line(Vector2(x,y+24),Vector2(x+width,y+24),GOLD,1.5)

func _draw():
	if not is_instance_valid(choices): return
	var font=get_theme_default_font()
	hitboxes.clear()
	var y=size.y-63.
	if pin.is_finite() and holds.is_empty(): Point.paint(self,pin,pin_text(),hovered==INSPECT,pinned)
	var comparing=is_instance_valid(ticket) and ticket.is_visible_in_tree() and not counterfoil.is_empty() and not waybill
	if comparing and zoom:
		preload("res://scripts/campaign/repair_ticket.gd").remembered(self,counterfoil,Vector2(50,size.y*.41))
	if still>.72:
		var alpha=smoothstep(.72,1.1,still)
		var at=Vector2(54.,size.y*.42)
		draw_line(at-Vector2(0,27),at+Vector2(128,-27),Color(GOLD,alpha*.67),1.)
		draw_string(font,at,"取件那会儿",HORIZONTAL_ALIGNMENT_LEFT,-1,19,Color(GOLD,alpha))
		draw_string(font,at+Vector2(0,37),"白花别在她右边。",HORIZONTAL_ALIGNMENT_LEFT,-1,22,Color(WHITE,alpha))
	var line=Color("c9bda53b")
	var count=choices.rows.size()-1
	draw_line(Vector2(211 if phone and count>0 else 48,y-47),Vector2(size.x-48,y-47),line,1.)
	var lit=hovered if hovered!=-1 else primary if not zoom else -1
	action(55,y,"B" if Pad.active else "Esc","回到门前" if primary==-2 else "玄关座机 · 07" if primary==-4 else "离开",-2,lit==-2)
	action(size.x-207,y,"LT" if Pad.active else "Shift","看登记表" if is_instance_valid(register) else "对尾号" if comparing else "贴近看",-3,zoom or lit==-3)
	if count<=0:
		if phone: action(size.x*.5-85.,y,"LB" if Pad.active else "Tab","查物业号码" if primary==-4 else "拿出手机",-4,lit==-4)
		return
	if phone: action(55,y-68.,"LB" if Pad.active else "Tab","拿出手机",-4,lit==-4)
	var gap=24.
	var width=minf(448.,(size.x-444.-gap*(count-1))/count)
	var x=(size.x-width*count-gap*(count-1))*.5
	for i in count:
		reply_key(Rect2(x,y-33,width,66),i)
		x+=width+gap

func activate(index: int):
	if index>=0 and index<choices.rows.size()-1 and not choices.rows[index].get("disabled",false):
		choices.select(index); choices.accept()
	elif index==-2: choices.confirmed.emit("__end")
	elif index==-4 and phone: phone_requested.emit()

func input(event: InputEvent) -> bool:
	if event is InputEventKey:
		var key=event.physical_keycode if event.physical_keycode else event.keycode
		if key==KEY_SHIFT:
			if not event.echo: hold_zoom(KEY_SHIFT,event.pressed)
			return true
		if not event.pressed or event.echo: return false
		hovered=-1
		if key==KEY_ESCAPE: activate(-2); return true
		if key==KEY_TAB and phone: activate(-4); return true
		if key in [KEY_LEFT,KEY_RIGHT]:
			choices.move_selection(-1 if key==KEY_LEFT else 1); return true
		if key in [KEY_ENTER,KEY_KP_ENTER] and choices.rows.size()>1:
			var index=0 if choices.rows.size()==2 else choices.selected
			if index>=0 and index<choices.rows.size() and str(choices.rows[index].id)!="__end": activate(index)
			return true
	if event is InputEventMouseMotion or event is InputEventMouseButton:
		var at=get_global_transform_with_canvas().affine_inverse()*event.position
		var index=-1
		for hit in hitboxes:
			if hit[0].has_point(at): index=hit[1]; break
		if event is InputEventMouseButton and event.pressed: follow_paper()
		if index==-1 and on_paper(at): index=INSPECT
		if index!=hovered:
			hovered=index; queue_redraw()
			if index>=0: choices.select(index)
		if event is InputEventMouseButton:
			if event.button_index==MOUSE_BUTTON_LEFT and index==INSPECT and event.pressed:
				pinned=not pinned; queue_redraw()
			elif event.button_index==MOUSE_BUTTON_RIGHT or (event.button_index==MOUSE_BUTTON_LEFT and (index==-3 or not event.pressed)):
				hold_zoom(event.button_index,event.pressed)
			elif event.button_index==MOUSE_BUTTON_LEFT and event.pressed: activate(index)
		return true
	return false
