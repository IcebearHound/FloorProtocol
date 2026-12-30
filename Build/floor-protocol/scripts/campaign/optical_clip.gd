extends VBoxContainer
## One optical player for the two household recordings. The encounter owns
## access, evidence submission and acknowledgement, not the playback controls.
const Registry=preload("res://scripts/registry_skin.gd")
const Keycap=preload("res://scripts/field_key.gd")
const Evidence=preload("res://scripts/campaign/optical_evidence.gd")
const Bank=preload("res://scripts/campaign/lens_bank.gd")
const TAPE=Color("ffba82")
const ICE=Color("9ad7cb")
const BLACK=Color("090e10")
const WHITE=Registry.INK
const FONT=Registry.BODY
const NUMBER=Registry.INDEX

signal matched(pair: String)
signal identified(frame: int,subject: int)
var recognized={}
var recognized_before_credit=false
var filed=false
var feed: TextureRect
var glass: Control
var caption: Label
var track: Control
var footer: HBoxContainer
var bindings={}
var group=false
var returns_to_live=false
var rows=[]
var received=0
var images=[]
var source_indices=[]
var index=0
var period=1.3
var elapsed=0.0
var watched=0.0
var playing=true
var dragging=false
var pointer=Vector2(-1,-1)
var keyboard=false
var marks=[]
var comparing=false
var credited=false
var ready_to_mark=false
var can_pair=false
var pending_age=0.0
var message=""
var sound

func build(c,compact: bool):
	var box=StyleBoxFlat.new()
	box.bg_color=BLACK; box.shadow_size=24; box.shadow_color=Color("000000aa")
	box.set_content_margin_all(12.)
	c.panel.theme=Registry.THEME; c.panel.add_theme_stylebox_override("panel",box)
	# The compact visor leaves a full subtitle lane below the recording.
	c.panel.size=Vector2(864,578) if compact else Vector2(1056,736)
	var extent=c.panel.get_parent().size
	c.panel.position=Vector2((extent.x-c.panel.size.x)*.5,22 if compact else (extent.y-c.panel.size.y)*.5)
	c.panel_body.size_flags_vertical=SIZE_EXPAND_FILL
	mount(c,c.panel_body,compact)

# Playback inside the monitor uses the exact same frame stamps, mark
# validation and watched duration as the archive, without replacing the phone.
func mount(c,parent: Control,compact: bool):
	group=compact; period=1.3 if group else 1.5
	sound=c.game.get("sound")
	parent.add_child(self)
	size_flags_vertical=SIZE_EXPAND_FILL; add_theme_constant_override("separation",6)
	feed=TextureRect.new(); feed.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	feed.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED; feed.size_flags_vertical=SIZE_EXPAND_FILL
	feed.mouse_filter=MOUSE_FILTER_IGNORE; add_child(feed)
	glass=Control.new(); feed.add_child(glass); glass.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	glass.mouse_default_cursor_shape=CURSOR_CROSS
	glass.draw.connect(draw_glass); glass.gui_input.connect(point_input)
	glass.mouse_exited.connect(func():
		if not keyboard: pointer=Vector2(-1,-1); glass.queue_redraw())
	track=Control.new(); track.name="ContactSheet"; track.custom_minimum_size.y=64 if group else 77
	add_child(track); track.mouse_default_cursor_shape=CURSOR_POINTING_HAND
	track.draw.connect(draw_track); track.gui_input.connect(track_input)
	footer=HBoxContainer.new(); add_child(footer); footer.add_theme_constant_override("separation",6)
	caption=c.label("",18); caption.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	caption.size_flags_horizontal=SIZE_EXPAND_FILL; footer.add_child(caption)
	action(KEY_SPACE,"Space","暂停",toggle)
	action(KEY_R,"R","重看",restart)

func action(code: Key,key: String,label: String,activate: Callable):
	var b=Keycap.new(); b.configure(key,label,activate,TAPE)
	footer.add_child(b); bindings[code]=b
	return b

func append_frames(source: Array,textures: Array) -> bool:
	if received>=source.size(): return false
	for i in range(received,source.size()):
		var frame=Image.new()
		if frame.load_jpg_from_buffer(Marshalls.base64_to_raw(source[i].jpeg))==OK:
			source_indices.append(i)
			textures.append(ImageTexture.create_from_image(frame))
	received=source.size()
	watched=0
	set_frames(source,textures)
	return true

# Only the large selected image counts, not the other thumbnails. A failed
# JPEG must never transfer its phase to the next successfully decoded one.
func source_index() -> int:
	if index>=source_indices.size() or feed.texture!=images[index]: return -1
	return source_indices[index]

func set_frames(source: Array,textures: Array):
	rows=source; images=textures
	can_pair=rows.size()==images.size() and Evidence.possible(rows,group)
	if not images.is_empty(): feed.texture=images[index]
	refresh()

func sync(allowed: bool,done: bool,pair: Array):
	ready_to_mark=allowed
	if pair.size()==2: filed=true
	if done and not credited:
		credited=true
		if pair.size()==2 and images.size()==rows.size() and not Evidence.validate(rows,Evidence.encode(pair),group).is_empty():
			marks=pair; comparing=true; playing=false
		message=""; refresh()
	elif not credited: describe()

func restart():
	index=0; elapsed=0; watched=0; playing=true; comparing=false; message=""
	if not images.is_empty(): feed.texture=images[0]
	refresh()

func toggle():
	if images.is_empty(): return
	if comparing or (not playing and index==images.size()-1 and elapsed>=period):
		restart(); return
	playing=not playing; message=""; refresh()

func select(i: int):
	if images.is_empty(): return
	var next=clampi(i,0,images.size()-1)
	if next!=index:
		# Seeking does not earn time for the intervening images. The night
		# recorder can still identify the actual selected frame.
		watched=0
		if is_instance_valid(sound): sound.effect("click",-27)
	index=next; playing=false; elapsed=0; comparing=false; message=""
	feed.texture=images[index]; refresh()

func advance(delta: float):
	if comparing and not credited and message.is_empty():
		pending_age+=delta
		if pending_age>=3:
			message="未收到回执。重新打开录像再试。"
			describe()
	if not playing or images.is_empty(): return
	elapsed+=delta; watched+=delta
	if elapsed>=period:
		if not group and index==images.size()-1 and (credited or watched>=maxf(6,period*images.size())):
			elapsed=period; playing=false
		else:
			elapsed-=period; index=(index+1)%images.size()
			feed.texture=images[index]
		refresh()
	track.queue_redraw()

func mark(at: Vector2):
	if comparing or images.is_empty(): return
	playing=false; message=""
	var pixel=at.round().clamp(Vector2.ZERO,Evidence.SIZE-Vector2.ONE)
	var frame=source_index()
	if frame<0: refresh(); return
	var subject=Evidence.hit_box(Evidence.still_boxes(rows[frame],group),at)
	if subject>=0:
		recognized[Vector2i(frame,subject)]=true
		var p=rows[frame].subjects[subject]
		pixel=Vector2(p[0],p[1])
		message="已识别人影"
		if group and rows[frame].subjects.size()!=3: message="已识别　·　找三人同框的画面"
		elif not group and not credited and rows[frame].get("phase","")!="garage": message="已识别　·　再看跨进车库的那一帧"
		if not credited and ready_to_mark and Evidence.usable(rows[frame],group): recognized_before_credit=true
		identified.emit(frame,subject)
		if not Evidence.matches(rows[frame],pixel,group): refresh(); return
	if not can_pair or (not ready_to_mark and not credited):
		refresh(); return
	var hit=[index,int(pixel.x),int(pixel.y)]
	if not rows[index].has("subjects"):
		message="旧底片　·　换一帧标记"
	elif not Evidence.matches(rows[index],pixel,group):
		message="没看清三个人。再找找。" if group else "没看清。换一帧找找人影。"
	elif marks.size()==1 and int(marks[0][0])==index:
		marks.clear(); message="已取消标记"
	elif not group and not credited and Evidence.entry_index(rows)>=0 and rows[index].get("phase","")=="release":
		message="还在卷帘外　·　再看下一帧"
	elif marks.size()==1 and not Evidence.distinct(rows[marks[0][0]],rows[index],group):
		message="他们还在原地。把录像往前或往后拖。" if group else "还是同一个镜头。换另一边。"
	else:
		if is_instance_valid(sound): sound.effect("recorder_arm",-20)
		if marks.size()!=1: marks=[hit]
		else:
			marks.append(hit); comparing=true; pending_age=0; message=""
			if marks[0][0]>marks[1][0]: marks.reverse()
			if not filed and (not credited or (ready_to_mark and (not group or recognized_before_credit))):
				matched.emit(Evidence.encode(marks))
	refresh()

func describe():
	var text=message
	if text.is_empty():
		if comparing:
			text=("三个人，一路同行。" if group else "从侧院到车库。") if credited else "正在核对两帧…"
		elif group and ready_to_mark and not credited and source_index()>=0 and Evidence.usable(rows[source_index()],true):
			text="三人同框　·　单击人影框识别"
		elif not group and marks.is_empty() and not credited and Evidence.entry_index(rows)>=0:
			text="找到跨进车库的人影"
		elif returns_to_live and marks.is_empty() and playing:
			text="已确认有人进入" if credited else "回看入口录像"
		elif not credited and not ready_to_mark:
			text="历史画面" if not images.is_empty() else "等候信号…"
		elif not can_pair:
			if credited: text="已留存　·　"+("门前" if group else "入口")
			else: text="历史画面　·　回放中" if playing else "继续播放以留存录像"
		elif not rows[index].has("subjects"):
			text="旧底片　·　换一帧标记"
		elif marks.size()==1:
			text="已识别　·　可另选一帧对照" if credited else "换一帧，再点一次他们" if group else ("找车库里的人影" if rows[marks[0][0]].camera=="yard" else "回到侧院，找人影")
		elif credited: text="已留存　·　点人影对照"
		else: text="历史画面　·　点出同框的三人" if group else "在侧院和车库各点一次人影"
	if caption.text!=text: caption.text=text

func refresh():
	describe()
	var ended=comparing or (not playing and index==images.size()-1 and elapsed>=period)
	var verb="播放" if ended else "暂停" if playing else "继续"
	if bindings[KEY_SPACE].caption!=verb: bindings[KEY_SPACE].rename_verb(verb)
	bindings[KEY_R].visible=not ended and (not playing or credited)
	glass.queue_redraw(); track.queue_redraw()

func image_rect() -> Rect2:
	var size_px=Evidence.SIZE*minf(glass.size.x/384.,glass.size.y/216.)
	return Rect2((glass.size-size_px)*.5,size_px)

func point_input(event: InputEvent):
	if images.is_empty(): return
	if event is InputEventMouseMotion or event is InputEventMouseButton:
		var rect=image_rect()
		# Only real pointer travel displaces keyboard focus.
		if event is InputEventMouseMotion and keyboard and event.relative.is_zero_approx(): return
		keyboard=false
		pointer=(event.position-rect.position)*Evidence.SIZE/rect.size if rect.has_point(event.position) else Vector2(-1,-1)
		glass.queue_redraw()
	if event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				if pointer.x>=0: mark(pointer)
			MOUSE_BUTTON_RIGHT: toggle()
			MOUSE_BUTTON_WHEEL_UP: select(index-1)
			MOUSE_BUTTON_WHEEL_DOWN: select(index+1)
		glass.accept_event()

func track_input(event: InputEvent):
	if images.is_empty(): return
	if event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_LEFT: dragging=event.pressed
			MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN:
				if event.pressed: select(index+(-1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1))
				track.accept_event()
				return
		track.accept_event()
	if dragging and (event is InputEventMouseButton or event is InputEventMouseMotion):
		if event is InputEventMouseMotion and not (event.button_mask&MOUSE_BUTTON_MASK_LEFT):
			dragging=false; return
		select(int(floor(event.position.x*images.size()/track.size.x)))

func key_input(event: InputEvent) -> bool:
	if not is_visible_in_tree() or not event is InputEventKey: return false
	if event.is_command_or_control_pressed() or event.alt_pressed: return false
	var key=event.physical_keycode if event.physical_keycode else event.keycode
	if key in [KEY_LEFT,KEY_RIGHT]:
		if event.pressed: select(index+(-1 if key==KEY_LEFT else 1))
		return true
	if key in [KEY_W,KEY_A,KEY_S,KEY_D,KEY_ENTER,KEY_KP_ENTER]:
		if not event.pressed or images.is_empty() or comparing: return true
		if pointer.x<0: pointer=Evidence.SIZE*.5
		keyboard=true
		if key in [KEY_ENTER,KEY_KP_ENTER]:
			if not event.echo: mark(pointer)
		else:
			if playing: toggle()
			var direction={KEY_W:Vector2.UP,KEY_A:Vector2.LEFT,KEY_S:Vector2.DOWN,KEY_D:Vector2.RIGHT}
			pointer=(pointer+direction[key]*12.).clamp(Vector2.ZERO,Evidence.SIZE-Vector2.ONE)
			glass.queue_redraw()
		return true
	if key==KEY_R:
		if event.pressed and not event.echo: restart()
		return true
	if not bindings.has(key): return false
	var b=bindings[key]
	if event.pressed and not event.echo and b.visible and not b.disabled: b.pressed.emit()
	return true

func stamp(i: int) -> String:
	var seconds=maxi(0,roundi(float(rows[i].at)-float(rows[0].at)))
	return "+%02d:%02d"%[seconds/60,seconds%60]

func camera(i: int) -> String:
	return "门前" if group else "侧院" if rows[i].get("camera")=="yard" else "车库"

func badge(pos: Vector2,text: String,tint: Color):
	var width=FONT.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+22
	glass.draw_rect(Rect2(pos,Vector2(width,33)),Color(BLACK,.89))
	glass.draw_string(FONT,pos+Vector2(11,23),text,HORIZONTAL_ALIGNMENT_LEFT,-1,17,tint)

func crop(i: int,at: Vector2,dest: Rect2,zoom: float):
	var extent=dest.size/zoom
	var from=(at-extent*.5).clamp(Vector2.ZERO,Evidence.SIZE-extent)
	glass.draw_texture_rect_region(images[i],dest,Rect2(from,extent))

func draw_compare(bounds: Rect2):
	glass.draw_rect(Rect2(Vector2.ZERO,glass.size),BLACK)
	var part=Vector2(bounds.size.x*.5-3,bounds.size.y)
	for n in 2:
		var shot=marks[n]; var i=int(shot[0])
		var region=Rect2(bounds.position+Vector2(n*(part.x+6),0),part)
		var at=Evidence.focus(rows[i]) if group else Evidence.point(shot)
		crop(i,at,region,part.x/(110.0 if group else 125.0))
		badge(region.position+Vector2(11,11),camera(i)+"    "+stamp(i),ICE)
		glass.draw_rect(Rect2(region.position+Vector2(0,part.y-3),Vector2(part.x,3)),ICE)

func draw_glass():
	if images.is_empty(): return
	var frame=image_rect()
	if comparing:
		draw_compare(frame); return
	var source=source_index()
	if source<0: return
	badge(frame.position+Vector2(12,12),camera(source)+"    "+stamp(source),TAPE)
	var line=("回放" if playing else "定格")+"    %02d / %02d"%[index+1,images.size()]
	badge(Vector2(frame.end.x-139,frame.position.y+12),line,WHITE)
	if pointer.x<0 and not credited and can_pair and ready_to_mark:
		badge(Vector2(frame.position.x+12,frame.end.y-46),"拖动底片　·　← → 逐帧",WHITE)
	var boxes=Evidence.still_boxes(rows[source],group)
	var hovered=Evidence.hit_box(boxes,pointer)
	for i in boxes.size():
		var rect=Rect2(frame.position+boxes[i].position*frame.size/Evidence.SIZE,boxes[i].size*frame.size/Evidence.SIZE)
		Bank.VisitorBox.paint(glass,rect,recognized.has(Vector2i(source,i)),hovered==i)
	for m in marks:
		if int(m[0])!=index: continue
		var position_px=frame.position+Evidence.point(m)*frame.size/Evidence.SIZE
		glass.draw_arc(position_px,33,0,TAU,42,ICE,2.6,true)
	if pointer.x<0: return
	var center=frame.position+pointer*frame.size/Evidence.SIZE
	for dir in [Vector2.LEFT,Vector2.UP,Vector2.RIGHT,Vector2.DOWN]:
		glass.draw_line(center+dir*5,center+dir*14,BLACK,4,true)
		glass.draw_line(center+dir*5,center+dir*14,TAPE,2,true)
	var edge=frame.size.y*.44
	var corner=Vector2(frame.position.x+14 if pointer.x>192 else frame.end.x-edge-14,frame.end.y-edge-16)
	var inset=Rect2(corner,Vector2.ONE*edge)
	glass.draw_rect(inset.grow(5),Color(BLACK,.95))
	crop(index,pointer,inset,edge/72)
	glass.draw_rect(inset,TAPE,false,1.5)
	if keyboard: badge(corner-Vector2(0,37),"Enter  标记",TAPE)

func draw_track():
	if images.is_empty(): return
	var stride=track.size.x/images.size()
	for i in images.size():
		var hot=i==index and not comparing
		var tint=TAPE if hot else Color("455052")
		var chosen=marks.any(func(m):return int(m[0])==i)
		if chosen: tint=ICE
		var tile=Rect2(i*stride+3,3,stride-6,track.size.y-7)
		var h=tile.size.y*384./216.
		var thumb=Rect2(Vector2(tile.get_center().x-h*.5,tile.position.y),Vector2(h,tile.size.y))
		track.draw_rect(tile,Color("151d20"))
		track.draw_texture_rect(images[i],thumb,false,Color.WHITE if hot or chosen else Color(.66,.68,.68))
		track.draw_rect(tile,tint,false,2. if hot or chosen else 1.)
		var marker=Rect2(tile.position,Vector2(29,24))
		track.draw_rect(marker,tint if hot or chosen else Color(BLACK,.85))
		track.draw_string(NUMBER,marker.position+Vector2(0,18),"%02d"%(i+1),HORIZONTAL_ALIGNMENT_CENTER,29,16,BLACK if hot or chosen else WHITE)
		if chosen:
			var pos=Vector2(tile.end.x-15,tile.position.y+13)
			track.draw_circle(pos,10,ICE,true,-1,true)
			track.draw_polyline(PackedVector2Array([pos+Vector2(-5,0),pos+Vector2(-1,4),pos+Vector2(5,-4)]),BLACK,2.4,true)
		if hot and playing:
			track.draw_rect(Rect2(tile.position.x,tile.end.y-3,tile.size.x*minf(1.,elapsed/period),4),TAPE)
