extends Control
## A disposable, local transport. It never opens a TV/monitor session or
## submits story actions. Destroying the surface drops the decoder and file.
const Catalog=preload("res://scripts/campaign/phone_media_catalog.gd")
const Broadcast=preload("res://scripts/campaign/five_day_media.gd")
const Deck=preload("res://scripts/listening_deck.gd")
const Glass=preload("res://scripts/campaign/phone_glass_theme.gd")
const Ink=preload("res://scripts/registry_skin.gd")
const Arrival=preload("res://scripts/campaign/safe07_film.gd")
const Bank=preload("res://scripts/campaign/lens_bank.gd")
const Evidence=preload("res://scripts/campaign/optical_evidence.gd")
signal picked(marker: Bank.VisitorBox)
var markers=[]
var bounds={}
var item={}
var picture: TextureRect
var film: VideoStreamPlayer
var audio: AudioStreamPlayer
var clip
var door
var counter
var trace
var visit
var current_frame=-1
var motion_times=PackedFloat64Array()
var duration=0.
var elapsed=0.
var in_point=0.
var paused=false
var ended=false
var seekable=true
var error=""

func setup(c,entry: Dictionary,album: String):
	item=entry
	clip_contents=true
	mouse_filter=MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	resized.connect(fit)
	match item.kind:
		"clip":
			clip=Catalog.Clip.new()
			if not clip.open(album.path_join(item.value.file)): fail(); return
			duration=item.value.duration
			draw_frame()
		"frames":
			duration=float(item.value.size())
			if item.get("reel","")=="group_visit": duration=preload("res://scripts/campaign/porch_motion.gd").timebase(item.value,motion_times)
			draw_frame()
			if picture: picture.resized.connect(fit_targets)
		"still","print":
			show_texture(c.services.photo(item.value) if item.kind=="still" else item.value)
			paused=true
		"film","arrival","legacy","soundtrack":
			start_video()
		"door":
			door=preload("res://scripts/campaign/inner_door_tape.gd").new()
			door.mount(self,not c.game.head_bob or not c.game.horror_fx)
			duration=door.RUN
			door.seek(0.,true)
		"counter":
			counter=preload("res://scripts/campaign/safe07_echo_tape.gd").new()
			var fittings=preload("res://scripts/campaign/safe07_fittings.gd").new()
			add_child(counter)
			counter.prepare(c,fittings)
			fittings.free()
			duration=float(counter.LAST)/counter.RATE
			show_texture(counter.get_texture())
		"echo":
			trace=Catalog.Trace.new()
			add_child(trace); trace.setup(c,item.value)
			trace.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
			duration=(2.*item.value.offsets.back()+trace.GAP+trace.EXTRA+540.)*.001
			seekable=false
			trace.begin()
		"visit":
			visit=Catalog.Visit.new()
			visit.attach(self,c.public.five_day)
			visit.mouse_filter=MOUSE_FILTER_IGNORE; visit.focus_mode=FOCUS_NONE
			duration=visit.rows[1].back()*.001+.97
			seekable=false
			visit.toggle_tape()
		_:
			start_audio(c)
	fit()

func show_texture(texture: Texture2D):
	if not texture: fail(); return
	if not picture:
		picture=TextureRect.new()
		picture.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.mouse_filter=MOUSE_FILTER_IGNORE
		add_child(picture)
		picture.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	picture.texture=texture

func draw_frame():
	var idx=clip.frame(elapsed) if clip else mini(int(elapsed),item.value.size()-1)
	if not motion_times.is_empty(): idx=maxi(0,motion_times.bsearch(elapsed,false)-1)
	if current_frame==idx: return
	current_frame=idx
	for marker in markers: marker.hide()
	bounds={}
	var image: Image
	if clip:
		image=clip.read(idx)
	else:
		var row=item.value[idx]
		if row.has("image"): image=row.image
		elif item.get("reel","")=="group_visit": image=preload("res://scripts/campaign/porch_motion.gd").exposure(item.value,idx)
		else:
			image=Image.new()
			if image.load_jpg_from_buffer(Marshalls.base64_to_raw(row.get("jpeg","")))!=OK:
				fail(); return
	if not image or image.is_empty(): fail(); return
	var texture=picture.texture as ImageTexture if picture else null
	if texture and texture.get_size()==Vector2(image.get_size()) and texture.get_format()==image.get_format():
		texture.update(image)
	else:
		show_texture(ImageTexture.create_from_image(image))
	if not clip:
		var shot=item.value[idx]
		if item.has("lens"): bounds=shot.get("targets",{})
		elif item.has("reel"):
			var boxes=Evidence.still_boxes(shot,item.reel=="group_visit")
			for i in boxes.size():
				bounds[str(i)]=Rect2(boxes[i].position/Evidence.SIZE,boxes[i].size/Evidence.SIZE)
		fit_targets()

# The player only displays a snapshot and reports a press. Seeking or
# autoplaying a video never starts a monitoring or investigation session.
func fit_targets():
	var n=0
	for subject in bounds:
		if n==markers.size():
			var box=Bank.VisitorBox.new()
			picture.add_child(box)
			box.pressed.connect(func(): picked.emit(box))
			markers.append(box)
		markers[n].track(item.get("lens",item.get("reel","")),subject,bounds[subject],false,null,bounds.size()>1)
		n+=1

func start_video():
	var stream: VideoStream
	if item.kind=="film" or item.value=="cctv":
		var key=item.value
		var path="res://assets/menu_cg/%s.mp4"%key
		if ClassDB.class_exists("FFmpegVideoStream") and FileAccess.file_exists(path):
			stream=ClassDB.instantiate("FFmpegVideoStream") as VideoStream
			stream.set_file(path)
		elif key!="cctv":
			stream=load(Catalog.Film.path(key))
		duration=12. if key=="cctv" else Catalog.Film.duration(key)
	elif item.value=="arrival":
		stream=load(Arrival.MOVIE)
		duration=Arrival.LENGTH
	else:
		stream=load(Broadcast.DIR+"broadcast-master.ogv")
	if not stream: fail(); return
	film=VideoStreamPlayer.new()
	film.expand=true; film.bus="Voice"; film.buffering_msec=150
	film.mouse_filter=MOUSE_FILTER_IGNORE
	add_child(film)
	if item.kind=="soundtrack": film.hide()
	film.stream=stream; film.finished.connect(finish)
	film.play()
	if not film.is_playing(): fail()
	elif duration<=0: duration=film.get_stream_length()

func fit():
	if film:
		var span=Vector2(16,9) if item.kind=="arrival" or item.value=="cctv" else Vector2(4,3)
		film.size=span*minf(size.x/span.x,size.y/span.y)
		film.position=(size-film.size)*.5
	if door:
		door.scale=Vector2.ONE*minf(size.x/door.size.x,size.y/door.size.y)
		door.position=(size-door.size*door.scale)*.5
	if visit:
		visit.size=Vector2(540,402)
		visit.scale=Vector2.ONE*minf(size.x/visit.size.x,size.y/visit.size.y)
		visit.position=(size-visit.size*visit.scale)*.5
	queue_redraw()

func sequence(directory: String,files: Array) -> AudioStream:
	if files.is_empty(): return null
	var playlist=AudioStreamPlaylist.new()
	playlist.stream_count=files.size()
	playlist.shuffle=false; playlist.loop=false; playlist.fade_time=.012
	for i in files.size():
		var sound=load(directory+files[i]) as AudioStream
		if not sound: return null
		playlist.set_list_stream(i,sound)
	seekable=false
	return playlist

func start_audio(c):
	audio=AudioStreamPlayer.new()
	audio.bus="Voice"; add_child(audio)
	var v=item.value
	match item.kind:
		"broadcast": audio.stream=load(Catalog.Film.audio(v))
		"legacy_audio": audio.stream=load(Broadcast.DIR+"broadcast-master-audio.wav")
		"legacy_line":
			var plan=JSON.parse_string(FileAccess.get_file_as_string(Broadcast.DIR+"speech-plan.json"))
			if not plan is Dictionary: fail(); return
			var section={"night":"wire","correction":"correction","morning":"dawn"}[v]
			audio.stream=sequence(Broadcast.DIR,Broadcast.legacy_section(plan,section,c.public.five_day.codes))
		"original": audio.stream=load(Catalog.Originals.SOURCES[v])
		"exchange": audio.stream=Catalog.Exchange.replay(c.public.five_day,v)
		"line": audio.stream=Catalog.Exchange.sample(c.public.five_day,v[0],v[1])
		"voice":
			var take=Catalog.Voice.lookup(str(v.speaker),str(v.text))
			if not Catalog.Voice.playable(take): fail(); return
			audio.bus=Catalog.Voice.Pace.voice_bus()
			audio.pitch_scale=Catalog.Voice.Pace.SPEECH_RATE; audio.volume_db=-3.
			in_point=float(take.get("in_point",0.))
			if take.has("files"): audio.stream=sequence(Catalog.Voice.DIRECTORY,take.files)
			else: audio.stream=load(Catalog.Voice.recording(take))
		"music":
			var original=c.game.sound.music_streams.get(v)
			if not original is AudioStreamOggVorbis: fail(); return
			var copy=original.duplicate() as AudioStreamOggVorbis
			copy.loop=false
			audio.stream=copy; audio.bus="Music"
			add_to_group("phone_soundtrack")
	if not audio.stream: fail(); return
	duration=(audio.stream.get_length()-in_point)/audio.pitch_scale
	audio.finished.connect(finish)
	audio.play(in_point)

func pause(state: bool):
	if paused==state or ended or not error.is_empty(): return
	paused=state
	if film: film.paused=state
	if audio:
		audio.stream_paused=state
		if item.kind=="music":
			if state: remove_from_group("phone_soundtrack")
			else: add_to_group("phone_soundtrack")
	if door and door.playing==state: door.toggle()
	if counter: counter.rolling=not state
	if trace:
		trace.set_process(not state)
		trace.rap.stream_paused=state; trace.ping.stream_paused=state
	if visit:
		visit.set_process(not state)
		visit.knock.stream_paused=state
	queue_redraw()

func seek(seconds: float):
	if not seekable or duration<=0 or not error.is_empty(): return
	elapsed=clampf(seconds,0.,maxf(0.,duration-.05))
	ended=false
	if film:
		if not film.is_playing(): film.play()
		film.stream_position=elapsed
		film.paused=false; paused=false
	elif audio:
		if item.kind=="music" and not paused and not is_in_group("phone_soundtrack"): add_to_group("phone_soundtrack")
		audio.play(in_point+elapsed*audio.pitch_scale)
		audio.stream_paused=paused
	elif door: door.seek(elapsed,not paused)
	elif counter:
		counter.rolling=not paused
		counter.seek(int(elapsed*counter.RATE))
	else: draw_frame()
	queue_redraw()

func finish():
	if is_in_group("phone_soundtrack"): remove_from_group("phone_soundtrack")
	ended=true; elapsed=duration
	queue_redraw()

func fail():
	error="无法读取这段内容"
	stop_output()
	queue_redraw()

func stop_output():
	if is_in_group("phone_soundtrack"): remove_from_group("phone_soundtrack")
	if audio: audio.stop()
	if film: film.stop()
	if clip: clip.source=null

func _exit_tree():
	stop_output()

func advance(delta: float):
	if paused or ended or not error.is_empty(): return
	if film:
		elapsed=film.stream_position
		if duration<=0: duration=film.get_stream_length()
		if item.kind=="soundtrack": queue_redraw()
	elif audio:
		elapsed=maxf(0.,(audio.get_playback_position()-in_point)/audio.pitch_scale)
		queue_redraw()
	elif door:
		elapsed=door.cursor
		if not door.playing: finish()
	elif counter:
		elapsed=counter.time
		if not counter.rolling: finish()
	elif trace:
		elapsed=trace.elapsed*.001
		if not trace.active: finish()
	elif visit:
		elapsed=visit.clock+.07
		if not visit.running: finish()
	else:
		elapsed+=delta
		draw_frame()
		if elapsed>=duration: finish()

func _draw():
	if not error.is_empty():
		draw_string(Ink.BODY,Vector2(0,size.y*.5),error,HORIZONTAL_ALIGNMENT_CENTER,size.x,21,Glass.MUTED)
	elif audio or item.kind=="soundtrack":
		# Same face and winding centres as the desk recorder.
		var side=minf(size.x*.88,size.y*.86)
		var scale_factor=side/640.
		var corner=(size-Vector2.ONE*side)*.5
		draw_texture_rect(Deck.FACE,Rect2(corner,Vector2.ONE*side),false)
		for i in 2:
			draw_set_transform(corner+Deck.AXLES[i]*scale_factor,.8*i-elapsed*(.65+.11*i),Vector2.ONE*scale_factor)
			draw_texture_rect(Deck.REEL,Rect2(-135,-135,270,270),false)
		draw_set_transform(Vector2.ZERO)
