extends Node
const Transport=preload("res://scripts/campaign/camera_transport.gd")
var controls: Transport
## Local optical frames with screen-space bounds only for visible story targets.
class GpuFrameRequest extends RefCounted:
	# Only RenderingDevice work runs on the render thread. A weak receiver and
	# a monotonic channel token make delayed delivery safe across map changes.
	var receiver: WeakRef
	var key=""
	var serial=0
	var transparent=false
	var source: Texture2D
	var raw_format=Image.FORMAT_RGBA8
	var target_format=Image.FORMAT_RGB8
	var width=0
	var height=0
	var pixel_bytes=0
	func submit(texture: RID):
		var rd=RenderingServer.get_rendering_device()
		if rd==null: queue_result(PackedByteArray(),false); return
		var native=RenderingServer.texture_get_rd_texture(texture,false)
		if not native.is_valid() or not rd.texture_is_valid(native): queue_result(PackedByteArray(),false); return
		var format=rd.texture_get_format(native)
		width=format.width; height=format.height
		if format.texture_type!=RenderingDevice.TEXTURE_TYPE_2D or format.array_layers!=1 or format.samples!=RenderingDevice.TEXTURE_SAMPLES_1 or (format.usage_bits&RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT)==0:
			queue_result(PackedByteArray(),false); return
		if format.format in [RenderingDevice.DATA_FORMAT_R8G8B8A8_UNORM,RenderingDevice.DATA_FORMAT_R8G8B8A8_SRGB]:
			raw_format=Image.FORMAT_RGBA8; target_format=Image.FORMAT_RGBA8 if transparent else Image.FORMAT_RGB8; pixel_bytes=4
		elif format.format==RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT:
			raw_format=Image.FORMAT_RGBAH; target_format=Image.FORMAT_RGBAH if transparent else Image.FORMAT_RGBH; pixel_bytes=8
		else: queue_result(PackedByteArray(),false); return
		if rd.texture_get_data_async(native,0,bytes_ready)!=OK: queue_result(PackedByteArray(),false)
	func bytes_ready(bytes: PackedByteArray): queue_result(bytes,true)
	func queue_result(bytes: PackedByteArray,ok: bool):
		# Keep this ticket alive until main-thread delivery even if clear/free
		# already released the archive's pending reference.
		var job=self
		var delivery=func(): job.deliver(bytes,ok)
		delivery.call_deferred()
	func deliver(bytes: PackedByteArray,ok: bool):
		var owner=receiver.get_ref(); var image: Image
		var expected=width*height*pixel_bytes
		if ok and expected>0 and bytes.size()>=expected:
			image=Image.create_from_data(width,height,false,raw_format,bytes.slice(0,expected))
			if raw_format!=target_format: image.convert(target_format)
		if is_instance_valid(owner): owner._receive_optical_frame(key,serial,image)
		source=null

# All camera surfaces show the same amber mark on recorded pixels.
# Put it on the texture control, never in the viewport being recorded.
class ReplayMark extends Control:
	const Ink=preload("res://scripts/registry_skin.gd")
	const AMBER=Color("f5bd7d")
	func _draw():
		var height=minf(size.y,size.x*9./16.)
		var start=(size-Vector2(height*16./9.,height))*.5+Vector2(16,16)
		var desk=preload("res://scripts/campaign/camera_desk.gd")
		draw_style_box(desk.Glass.plate(Color("201e19ed"),20),Rect2(start,Vector2(143,40)))
		draw_texture_rect(desk.Symbols.glyph("history"),Rect2(start+Vector2(11,7),Vector2(26,26)),false,AMBER)
		draw_string(Ink.BODY,start+Vector2(45,26),"录像回放",HORIZONTAL_ALIGNMENT_LEFT,-1,18,AMBER)

const LIMIT=60
const PhoneClock=preload("res://scripts/campaign/phone_clock.gd")
var chapter
var frames={}
var sample_at={}
var sample_stamps={}
var selected=-1
var feed: TextureRect
var replay_mark: ReplayMark
var caption: Label
var slider: HSlider
var resume_button: Button
var shown: Texture2D
var shown_image: Image
var _readback_pending={}
var _readback_serial=0
var _readback_sync={}

func _ready():
	if DisplayServer.get_name()!="headless": RenderingServer.frame_post_draw.connect(capture)

func _exit_tree():
	_readback_pending.clear()
	if RenderingServer.frame_post_draw.is_connected(capture): RenderingServer.frame_post_draw.disconnect(capture)

func clear():
	_readback_pending.clear(); _readback_sync.clear()
	frames.clear(); sample_at.clear(); sample_stamps.clear(); reset_replay()
	if is_instance_valid(feed): feed.texture=null
	if is_instance_valid(slider):
		slider.set_value_no_signal(0); slider.max_value=0; slider.editable=false
	if is_instance_valid(controls): controls.sync([])
	if is_instance_valid(caption): caption.text="等待录像"

func reset_replay():
	if is_instance_valid(replay_mark): replay_mark.hide()
	selected=-1; shown=null; shown_image=null

func remove_channel(key: String):
	_readback_pending.erase(key); _readback_sync.erase(key)
	frames.erase(key); sample_at.erase(key); sample_stamps.erase(key)
	if key==chapter.channel:
		reset_replay()
		if is_instance_valid(feed): feed.texture=null
		refresh()

func note_sample(key: String,view: Dictionary):
	# Bind the camera's story clock at the render request, not when delayed
	# GPU readback arrives, or when the player later opens the timeline.
	var sampled:=float(view.total_time)
	# An in-flight ticket already owns its request stamp. The lens may
	# advance before that ticket returns; preserve the next source's clock.
	if sampled-float(sample_at.get(key,-2))<1: return
	var stamp={"total":sampled}
	if int(view.get("day",0))>0 and view.has("stage") and view.has("clock"):
		stamp["story_day"]=int(view.day)
		stamp["story_clock"]=PhoneClock.text(view)
	# Freeze the projected silhouettes with the exposure, before readback.
	var f=view.get("five_day",{})
	if f.get("event","") in ["D4-01","D4-03","D4-04","D5-04"]:
		var boxes=chapter.five_day.preparation.surveillance.targets(f,key)
		if not boxes.is_empty():
			stamp["targets"]=boxes
			stamp["beat"]=f.event
	sample_stamps[key]=stamp

func capture_stamp(key: String,sampled: float) -> Dictionary:
	var stamp:Dictionary=sample_stamps.get(key,{})
	return stamp if float(stamp.get("total",-1))==sampled else {"total":sampled}

func capture():
	if not chapter.active or chapter.map_kind!="home" or chapter.paused or chapter.failure: return
	var view=chapter.public
	if not chapter.Household.cameras_online(view): return
	for key in chapter.optical_views:
		if not chapter.Household.camera_online(view,key) or _readback_pending.has(key): continue
		# Age the captured pixels, not the viewer. A frozen last live frame
		# must not become a new recording a second after closing the panel.
		var sampled=float(chapter.optical_samples.get(key,-2))
		if sampled-float(sample_at.get(key,-2))<1: continue
		var viewport=chapter.optical_views[key]
		var stamp=capture_stamp(str(key),sampled)
		if not _readback_sync.has(key) and RenderingServer.get_rendering_device()!=null:
			_readback_serial+=1
			var job=GpuFrameRequest.new()
			job.receiver=weakref(self); job.key=str(key); job.serial=_readback_serial
			job.transparent=viewport.transparent_bg; job.source=viewport.get_texture()
			_readback_pending[key]={"id":_readback_serial,"stamp":stamp,"job":job}
			RenderingServer.call_on_render_thread(job.submit.bind(job.source.get_rid()))
			break
		var img=viewport.get_texture().get_image()
		if img==null or img.is_empty(): continue
		_store_optical_frame(key,img,stamp)
		break # At most one GPU readback per frame; all channels retain 1 Hz history.

func _receive_optical_frame(key: String,id: int,img: Image):
	var pending=_readback_pending.get(key,{})
	if pending.is_empty() or int(pending.id)!=id: return
	_readback_pending.erase(key)
	if img==null or img.is_empty(): _readback_sync[key]=true; return
	if not is_instance_valid(chapter) or not chapter.active or chapter.map_kind!="home": return
	_store_optical_frame(key,img,pending.stamp)

func _store_optical_frame(key: String,img: Image,stamp: Dictionary):
	img.resize(320,180,Image.INTERPOLATE_BILINEAR)
	if not frames.has(key): frames[key]=[]
	var frame=stamp.duplicate()
	frame["image"]=img
	frames[key].append(frame)
	if frames[key].size()>LIMIT:
		frames[key].pop_front()
		if key==chapter.channel and selected>=0: selected=maxi(0,selected-1)
	sample_at[key]=stamp.total
	refresh()

func displayed(key: String) -> Dictionary:
	if selected<0 or key!=chapter.channel or not is_instance_valid(feed) or not feed.is_visible_in_tree(): return {}
	var list=frames.get(key,[])
	if selected>=list.size() or shown_image!=list[selected].image or feed.texture!=shown: return {}
	return list[selected]

func build(parent: VBoxContainer,texture: TextureRect,status: Label=null):
	feed=texture; reset_replay()
	replay_mark=ReplayMark.new(); replay_mark.mouse_filter=Control.MOUSE_FILTER_IGNORE
	replay_mark.hide(); feed.add_child(replay_mark)
	replay_mark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	caption=chapter.label("",17)
	if status!=null:
		var labels=HBoxContainer.new()
		labels.add_theme_constant_override("separation",12)
		parent.add_child(labels)
		caption.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		caption.size_flags_stretch_ratio=1.65
		status.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		status.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		labels.add_child(caption)
		labels.add_child(status)
		controls=Transport.new()
		controls.setup(self,parent)
		refresh()
		return
	controls=null
	parent.add_child(caption)
	var row=HBoxContainer.new(); parent.add_child(row)
	resume_button=Button.new(); resume_button.text="返回实时"; resume_button.custom_minimum_size=Vector2(130,36); row.add_child(resume_button)
	resume_button.pressed.connect(func(): selected=-1; refresh())
	slider=HSlider.new(); slider.custom_minimum_size=Vector2(0 if chapter.modal_key=="handbook" else 590,36); slider.size_flags_horizontal=Control.SIZE_EXPAND_FILL; slider.step=1; row.add_child(slider)
	slider.value_changed.connect(func(value): selected=int(value); refresh())
	slider.tooltip_text="拖动回看最近一分钟。回看时外面仍在继续，离开街区后录像清空。"
	slider.accessibility_name="回看最近一分钟"
	refresh()

func refresh():
	if not is_instance_valid(feed) or not is_instance_valid(slider) or chapter.modal_key not in ["monitor","computer","handbook"]: return
	var list=frames.get(chapter.channel,[])
	var latest=maxi(0,list.size()-1)
	if slider.value>latest: slider.set_value_no_signal(latest)
	slider.max_value=latest; slider.editable=not list.is_empty()
	if list.is_empty() and selected>=0: reset_replay()
	elif selected>latest: selected=latest
	resume_button.disabled=selected<0
	if is_instance_valid(replay_mark): replay_mark.visible=selected>=0
	if is_instance_valid(controls): controls.sync(list)
	if selected<0:
		shown=null; shown_image=null
		feed.texture=chapter.optical_views[chapter.channel].get_texture() if chapter.optical_views.has(chapter.channel) else null
		slider.set_value_no_signal(slider.max_value)
		if chapter.Household.camera_online(chapter.public,chapter.channel):
			caption.text="实时画面    ·    "+("拖动时间轴回看" if not list.is_empty() else "等待录像")
		else: caption.text="信号中断    ·    "+("可回看已录画面" if not list.is_empty() else "无录像")
		return
	var frame=list[selected]
	# Capturing another channel must not re-upload an unchanged replay frame.
	if shown_image!=frame.image:
		shown_image=frame.image
		if shown is ImageTexture: shown.update(shown_image)
		else: shown=ImageTexture.create_from_image(shown_image)
	feed.texture=shown
	slider.set_value_no_signal(selected)
	var recorded=""
	if int(frame.get("story_day",0))>0 and not str(frame.get("story_clock","")).is_empty():
		recorded="第 %s 天 %s · "%[frame.story_day,frame.story_clock]
	caption.text="回放    /    "+recorded+"%s 秒前"%maxi(0,int(float(chapter.public.total_time)-frame.total))
