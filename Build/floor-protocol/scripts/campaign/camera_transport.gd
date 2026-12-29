extends HBoxContainer
## The archive owns all frames and the live/replay decision. Playback stops
## on a recorded exposure; it cannot silently turn into an attended watch.
const Desk=preload("res://scripts/campaign/camera_desk.gd")
const Ink=preload("res://scripts/registry_skin.gd")
var archive
var previous: Button
var play: Button
var following: Button
var live: Button
var ruler: Ruler
var running=false
var elapsed=0.
var last_state=[]

func setup(dvr,parent: Control):
	name="CameraTransport"
	archive=dvr
	add_theme_constant_override("separation",6)
	parent.add_child(self)
	previous=Desk.command(self,"before","上一帧",step_frame.bind(-1))
	play=Desk.command(self,"play","播放录像",toggle)
	following=Desk.command(self,"after","下一帧",step_frame.bind(1))
	ruler=Ruler.new()
	ruler.name="OpticalTimeline"; ruler.step=1
	ruler.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	ruler.custom_minimum_size=Vector2(160,48)
	add_child(ruler)
	ruler.value_changed.connect(seek)
	ruler.reselect.connect(seek)
	ruler.accessibility_name="回看最近一分钟"
	live=Desk.command(self,"live","结束回看，返回当前镜头",resume)
	live.icon_alignment=HORIZONTAL_ALIGNMENT_LEFT
	live.custom_minimum_size.x=124; live.text="返回实时"
	live.add_theme_color_override("icon_normal_color",Desk.LIVE)
	archive.slider=ruler; archive.resume_button=live

func resume():
	running=false; elapsed=0.
	archive.selected=-1
	archive.refresh()

func seek(index: float):
	running=false; elapsed=0.
	archive.selected=int(index)
	archive.refresh()

func step_frame(direction: int):
	var last=int(ruler.max_value)
	var now=archive.selected if archive.selected>=0 else last+1
	seek(clampi(now+direction,0,last))

func toggle():
	if running:
		running=false
		update_buttons()
		return
	if not ruler.editable: return
	if archive.selected<0 or archive.selected>=int(ruler.max_value):
		archive.selected=0
	elapsed=0.
	running=true
	archive.refresh()

func update_buttons():
	var index=archive.selected
	var end=int(ruler.max_value)
	if index<0 or not ruler.editable or index>=end: running=false
	previous.disabled=not ruler.editable or index==0
	following.disabled=index<0 or index>=end
	play.disabled=not ruler.editable or end<1
	play.icon=Desk.Symbols.glyph("pause" if running else "play")
	play.tooltip_text="暂停回放" if running else "从头播放" if index==end or index<0 else "继续播放"
	play.accessibility_name=play.tooltip_text

func sync(rows: Array):
	var state=[archive.chapter.channel,archive.selected,rows.size(),rows.back().total if not rows.is_empty() else -1,running]
	if state==last_state: return
	last_state=state
	ruler.read(rows,archive.selected)
	update_buttons()

func _process(delta: float):
	if not running or not is_visible_in_tree() or not is_instance_valid(archive) or archive.slider!=ruler: return
	var rows=archive.frames.get(archive.chapter.channel,[])
	var index=archive.selected
	if index<0 or index+1>=rows.size():
		running=false; update_buttons()
		return
	elapsed+=delta
	# Real exposure spacing, skipping only dead air across signal breaks.
	var gap=clampf(float(rows[index+1].total)-float(rows[index].total),.1,2.)
	if elapsed>=gap:
		elapsed-=gap
		archive.selected+=1
		archive.refresh()

class Ruler extends HSlider:
	signal reselect(sample: float)
	var rows=[]
	var recorded=-1
	var hover_index=-1
	var still: ImageTexture
	var original: Image

	func _init():
		mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		scrollable=false
		var hidden=StyleBoxEmpty.new()
		for state in ["slider","grabber_area","grabber_area_highlight"]: add_theme_stylebox_override(state,hidden)
		var grip=ImageTexture.create_from_image(Image.create_empty(16,16,false,Image.FORMAT_RGBA8))
		for state in ["grabber","grabber_highlight","grabber_disabled"]: add_theme_icon_override(state,grip)
		mouse_exited.connect(clear_preview)
		visibility_changed.connect(clear_preview)
		gui_input.connect(point)
		z_index=1

	func clear_preview():
		hover_index=-1; original=null; still=null
		queue_redraw()

	func read(list: Array,index: int):
		rows=list; recorded=index
		if rows.is_empty(): clear_preview()
		elif hover_index>=0: preview(pick(get_local_mouse_position().x))
		queue_redraw()

	func pick(x: float) -> int:
		return roundi(clampf((x-8.)/maxf(size.x-16.,1.),0.,1.)*maxi(0,rows.size()-1))

	func point(event: InputEvent):
		if not editable or rows.is_empty(): return
		if event is InputEventMouseMotion: preview(pick(event.position.x))
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
			# A one-frame slider, or the newest tick already under the live
			# head, has no native value_changed edge. It is still seekable.
			var i=pick(event.position.x)
			if i==int(value): reselect.emit(i)

	func preview(index: int):
		if index<0 or index>=rows.size(): return
		var picture=rows[index].image
		if index==hover_index and picture==original: return
		hover_index=index
		if picture!=original:
			original=picture
			if still and still.get_size()==Vector2(picture.get_size()) and still.get_format()==picture.get_format(): still.update(picture)
			else: still=ImageTexture.create_from_image(picture)
		queue_redraw()

	func _draw():
		var x0=8.
		var w=maxf(1.,size.x-16.)
		var axis=Vector2(x0,18.)
		draw_line(axis,axis+Vector2(w,0),Color("364658"),5.,true)
		if rows.is_empty():
			draw_string(Ink.BODY,Vector2(8,42),"暂无录像",HORIZONTAL_ALIGNMENT_LEFT,w,14,Desk.FAINT)
			return
		var unit=w/maxi(1,rows.size()-1)
		var tint=Desk.LIVE if recorded<0 else Desk.HISTORY
		var head=x0+(clampi(recorded,0,rows.size()-1) if recorded>=0 else rows.size()-1)*unit
		# Mark discontinuities instead of drawing a continuous recording
		# through a blackout. Each notch represents one actual exposure.
		for i in rows.size():
			var x=x0+i*unit
			if i>0 and rows[i].total-rows[i-1].total<2.5:
				draw_line(Vector2(x-unit,18),Vector2(x,18),tint if x<=head else Color("6697ae"),4.,true)
			var large=i%5==0 or i==rows.size()-1
			draw_line(Vector2(x,5 if large else 10),Vector2(x,14),Desk.FAINT if large else Color("607682"),1.,true)
		draw_circle(Vector2(head,18),8.,tint,true,-1.,true)
		draw_circle(Vector2(head,18),3.,Desk.WELL,true,-1.,true)
		var duration=maxi(0,roundi(rows.back().total-rows[0].total))
		var start="−%d s"%duration if duration>0 else "1 帧"
		draw_string(Ink.BODY,Vector2(8,43),start,HORIZONTAL_ALIGNMENT_LEFT,w,14,Desk.FAINT)
		draw_string(Ink.BODY,Vector2(8,43),"最近录像",HORIZONTAL_ALIGNMENT_RIGHT,w,14,Desk.FAINT)
		if w>=244.:
			var pos="%02d / %02d"%[recorded+1,rows.size()] if recorded>=0 else "%d 帧"%rows.size()
			draw_string(Ink.BODY,Vector2(8,43),pos,HORIZONTAL_ALIGNMENT_CENTER,w,14,tint)
		if hover_index<0 or hover_index>=rows.size() or not still: return
		var at=Vector2(clampf(x0+unit*hover_index-86.,0.,maxf(0.,size.x-172.)),-135.)
		draw_style_box(Desk.Glass.plate(Color("111e29fa"),10),Rect2(at,Vector2(172,127)))
		draw_texture_rect(still,Rect2(at+Vector2(6,6),Vector2(160,90)),false)
		var frame=rows[hover_index]
		var stamp="第 %s 天   %s"%[frame.story_day,frame.story_clock] if frame.has("story_day") and frame.has("story_clock") else "第 %d 帧"%(hover_index+1)
		draw_string(Ink.BODY,at+Vector2(6,117),stamp,HORIZONTAL_ALIGNMENT_CENTER,160,15,Desk.HISTORY)
