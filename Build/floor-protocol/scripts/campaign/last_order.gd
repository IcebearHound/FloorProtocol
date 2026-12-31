extends RefCounted
## One live counter, a forced turn through its doorway, two street angles
## and the two horizons. Each viewport follows the same saved host time.
const Edit=preload("res://scripts/campaign/east_signal.gd")
const Space=preload("res://scripts/campaign/campaign_space.gd")
const Other=preload("res://scripts/campaign/other_windows.gd")
const Arrivals=preload("res://scripts/campaign/east_arrivals.gd")
const Ink=preload("res://scripts/registry_skin.gd")
const SCOPE=2.35
const RETURN=20.14
const AUDIO="res://assets/after_hours/"
const TRACKS=[
	["east_score.wav",0.,"Music",false],["east_street.wav",0.,"SFX",false],
	["pie04.wav",.02,"Voice",true],["pie05.wav",2.04,"Voice",true],
	[Edit.ORDER_FILE,Edit.CALL,"Voice",false]
]
var active=false
var skipped=false
var skip_hold
var time=0.
var camera: Camera3D
var street_beacon: OmniLight3D
var gate_beacon: OmniLight3D
var scene: Node3D
var arrivals
var other
var layer: CanvasLayer
var picture: ColorRect
var mask: ShaderMaterial
var caption: Label
var bars=[]
var cues=[]
var saved_ui=true
var hidden={}
var opening=Transform3D.IDENTITY
var lips=preload("res://scripts/dialogue/articulation.gd").new()

# Read only immutable resources, one at a time. All skeletons, poses and
# sound players still belong to their original cues on the host clock.
var upcoming: Array[String]=[]
var ready: Array[Resource]=[]
var pending=""
var next_file=0

func collect_read():
	if pending.is_empty(): return
	var asset=ResourceLoader.load_threaded_get(pending)
	if asset: ready.append(asset)
	pending=""

func release_reads():
	collect_read()
	ready.clear()
	upcoming.clear()
	next_file=0

func read_ahead(rolling: bool):
	if DisplayServer.get_name()=="headless": return
	if upcoming.is_empty():
		for cue in TRACKS: upcoming.append(AUDIO+cue[0])
		Arrivals.queue_arrivals(upcoming)
	if not pending.is_empty():
		if ResourceLoader.load_threaded_get_status(pending)==ResourceLoader.THREAD_LOAD_IN_PROGRESS: return
		collect_read()
	# If the player lingers at the till, hold only the first wave.
	if next_file>=upcoming.size() or (not rolling and next_file>=TRACKS.size()+16): return
	var path=upcoming[next_file]
	next_file+=1
	if not ResourceLoader.has_cached(path) and ResourceLoader.exists(path) and ResourceLoader.load_threaded_request(path)==OK:
		pending=path

func rect() -> ColorRect:
	var surface=ColorRect.new()
	surface.mouse_filter=Control.MOUSE_FILTER_IGNORE
	surface.color=Color.BLACK
	layer.add_child(surface)
	return surface

func compose():
	picture=rect()
	picture.color=Color.WHITE
	mask=ShaderMaterial.new()
	mask.shader=preload("res://shaders/second_neighborhood.gdshader")
	picture.material=mask
	for i in 4: bars.append(rect())
	caption=Label.new()
	Ink.type(caption,Ink.BODY,26,Ink.INK)
	caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	caption.add_theme_constant_override("outline_size",5)
	caption.add_theme_color_override("font_outline_color",Color("07090ae0"))
	caption.mouse_filter=Control.MOUSE_FILTER_IGNORE
	layer.add_child(caption)

func aperture():
	var screen=picture.get_viewport_rect().size
	var width=minf(screen.x,screen.y*SCOPE)
	var frame=Vector2(width,width/SCOPE)
	var gap=(screen-frame)*.5
	var amount=smoothstep(0.,.51,time)*(1.-smoothstep(RETURN,Edit.LENGTH,time))
	picture.position=gap
	picture.size=frame
	for i in 2:
		var strip=bars[i]
		strip.size=Vector2(screen.x,ceilf(gap.y*amount))
		strip.position=Vector2(0,(screen.y-strip.size.y)*i)
		strip=bars[i+2]
		strip.size=Vector2(ceilf(gap.x*amount),screen.y)
		strip.position=Vector2((screen.x-strip.size.x)*i,0)
	var words=Edit.line(time)
	caption.visible=not words.is_empty()
	if caption.text!=words: caption.text=words
	var px=clampi(roundi(width/54.),18,34)
	if caption.get_theme_font_size("font_size")!=px: caption.add_theme_font_size_override("font_size",px)
	caption.size=Vector2(width,px*2.)
	caption.position=Vector2(gap.x,minf(gap.y+frame.y+6.,screen.y-caption.size.y-12.))
	mask.set_shader_parameter("beat",time-Edit.SKY if time<RETURN else -1.)
	mask.set_shader_parameter("iris",1.-smoothstep(RETURN,Edit.LENGTH,time) if time>=RETURN else 0.)

func light(at: Vector3,zone: String,c,tint: Color,reach: float,energy: float):
	var lamp=OmniLight3D.new()
	scene.add_child(lamp)
	lamp.position=Space.point(c,zone,at)
	lamp.light_color=tint
	lamp.omni_range=reach
	lamp.light_energy=energy
	lamp.light_volumetric_fog_energy=0.
	return lamp

func track(file: String,start: float,bus: String,shop: bool=false):
	var player=AudioStreamPlayer.new()
	player.stream=load(AUDIO+file)
	player.bus=bus
	player.volume_db=-1.5 if bus=="Voice" else -2.
	scene.add_child(player)
	cues.append({"player":player,"at":start,"end":start+player.stream.get_length(),"file":file,"shop":shop,"fired":false})

func mix(host):
	for cue in cues:
		if time<cue.at: continue
		var player=cue.player
		if time>=cue.end:
			if player.playing: player.stop()
			continue
		var elapsed=time-cue.at
		if not cue.fired:
			cue.fired=true
			player.play(elapsed)
			if cue.shop: lips.begin(cue,host)
		elif player.playing and absf(player.get_playback_position()-elapsed)>.38:
			player.seek(elapsed)
		if cue.shop: lips.follow({"active":player.playing,"player":player},host)
	if time>=4.76 and not lips.track.is_empty(): lips.clear()

func start(meal):
	var c=meal.c
	c.actions.finish(true)
	c.close_panel()
	if not c.dialogue_audio.current.is_empty(): c.dialogue_audio.interrupt_presentation()
	saved_ui=c.ui.visible
	c.ui.hide()
	c.game.ui_block=true
	c.game.pointer.screening=true
	c.game.pointer.refresh()
	active=true
	scene=Node3D.new()
	scene.name="TheOtherWindows"
	meal.w.root.add_child(scene)
	camera=Camera3D.new()
	camera.name="CounterToEastGate"
	camera.near=.028
	camera.far=220.
	camera.cull_mask=1048571
	camera.environment=c.environment
	camera.keep_aspect=Camera3D.KEEP_WIDTH
	scene.add_child(camera)
	var p=c.game.local_player
	# Use the operator's own angle only at the till. A distant teammate
	# cuts here too, instead of flying through a wall or the other booths.
	opening=pose(c,"B06",Vector3(59.84,1.62,-66.14),Vector3(60,1.31,-67.3))
	var eye=p.camera.global_transform
	if eye.origin.distance_to(opening.origin)<1.15 and eye.basis.z.dot(opening.basis.z)>.48:
		opening=eye
	camera.global_transform=opening
	camera.current=true
	layer=CanvasLayer.new()
	layer.layer=121
	scene.add_child(layer)
	compose()
	skip_hold=preload("res://scripts/media_skip.gd").mount(picture,c.game,skip)
	if not skipped: skip_hold.hint()
	# Keep the cast under the meal rather than under the temporary
	# camera. Pausing drops the camera and audio, not all 42 fitted rigs.
	if not is_instance_valid(arrivals):
		arrivals=Arrivals.new()
		meal.props.add_child(arrivals)
		arrivals.install(c)
	light(Vector3(60.9,3.06,-55.13),"B06",c,Color("a3c9e3"),10.8,2.35)
	light(Vector3(65.5,3.32,-49.4),"B06",c,Color("94aeca"),11.,1.32)
	light(Vector3(72.28,3.9,-53.71),"B06",c,Color("78b2cf"),10.,1.6)
	street_beacon=light(Vector3(57.21,2.94,-59.4),"B06",c,Color("ff622e"),9.8,0.)
	gate_beacon=light(Vector3(35.56,2.63,1.91),"east_gate",c,Color("ff4c26"),8.,0.)
	light(Vector3(33.1,3.52,-1.55),"east_gate",c,Color("ffbb81"),10.,2.3)
	light(Vector3(41.1,4.,.1),"east_gate",c,Color("8caecb"),11.,1.6)
	for cue in TRACKS: track(cue[0],cue[1],cue[2],cue[3])
	time=Edit.elapsed(c.public.five_day)

func pose(c,zone: String,eye: Vector3,focus: Vector3) -> Transform3D:
	var base=c.ORIGIN+Space.offset(c,zone)
	return Transform3D(Basis.IDENTITY,base+eye).looking_at(base+focus,Vector3.UP)

func frame(c):
	var t=time
	var view: Transform3D
	var lens: float
	# Reflected patrol light reaches the shopfront. The gate keeps its own amber beacon.
	var signal_pass=Edit.sweep(t)
	street_beacon.light_color=Edit.RED if signal_pass>0. else Edit.BLUE
	var passing=smoothstep(Edit.TURN-.25,Edit.GLASS+1.,t)*(1.-smoothstep(Edit.TRACK,Edit.GATE,t))
	street_beacon.light_energy=absf(signal_pass)*1.64*passing
	gate_beacon.light_energy=absf(signal_pass)*3.1 if t>=Edit.GATE and t<Edit.SKY else 0.
	if t<Edit.TRACK:
		var phone=smoothstep(.55,2.51,t)
		var front=pose(c,"B06",Vector3(59.76+.64*phone,1.51+.06*phone,-66.07-.26*phone),
				Vector3(60.03+.16*phone,1.31+.23*phone,-67.41-.28*phone))
		var glass=smoothstep(Edit.GLASS,Edit.TRACK,t)
		var door=pose(c,"B06",Vector3(59.95,1.44-.18*glass,-62.45+.38*glass),
				Vector3(60.38-1.18*glass,1.07,-55.7))
		var turn=smoothstep(Edit.TURN,Edit.GLASS,t)
		view=opening.interpolate_with(front,smoothstep(.0,.64,t)).interpolate_with(door,turn)
		lens=lerpf(82.-21.*phone,85.-7.*glass,turn)
	elif t<Edit.GATE:
		# Reverse the angle into the oncoming wave. The lens drifts much
		# more slowly than the sprint, letting the nearest bodies wipe it.
		var track_t=(t-Edit.TRACK)/(Edit.GATE-Edit.TRACK)
		view=pose(c,"B06",Vector3(56.92-1.6*track_t,.82+.15*track_t,-60.75),
				Vector3(60.46-2.22*track_t,1.04,-56.61))
		lens=79.-5.*track_t
	elif t<Edit.WINDOWS:
		# Dolly through the gate while the last row is still running.
		# Once the lens clears the crowd, the second street takes its place.
		var push=smoothstep(Edit.GATE,Edit.SKY,t)
		var shoulder=pose(c,"east_gate",Vector3(40.85-1.4*push,1.37-.41*push,5.8-.75*push),
				Vector3(35.46,1.07,-.55))
		var lift=smoothstep(12.22,13.74,t)
		var glide=clampf((t-Edit.SKY)/5.37,0.,1.)
		var up=smoothstep(13.23,17.91,t)
		var avenue=pose(c,"east_gate",Vector3(35.74-10.*glide,4.43+2.26*glide,1.58+.93*glide),
				Vector3(-18.,14.1+15.78*up,-3.35-2.13*up))
		view=shoulder.interpolate_with(avenue,lift)
		lens=lerpf(67.-7.*push,83.-8.*up,lift)
	elif t<RETURN:
		view=other.window_view(t)
		lens=34.5
	else:
		var home=c.game.local_player.camera
		camera.keep_aspect=home.keep_aspect
		camera.global_transform=home.global_transform
		camera.fov=home.fov
		return
	camera.global_transform=view
	var screen=picture.get_viewport_rect().size
	camera.fov=rad_to_deg(2.*atan(tan(deg_to_rad(lens*.5))*maxf(1.,screen.x/maxf(screen.y*SCOPE,1.))))

func input(event: InputEvent) -> bool:
	return active and not skipped and skip_hold.handle(event)

func skip():
	skipped=true
	lips.clear()
	for cue in cues: cue.player.stop()

func present(meal,delta: float):
	var c=meal.c
	var f=c.public.five_day
	var blocked=c.paused or c.failure or (c.panel.visible and c.modal_key=="pause")
	if not Edit.running(f):
		if f.get("event")=="D3-03" and not f.get("failed",false) and not active and not is_instance_valid(arrivals):
			var seat=f.world.get("pizza",{})
			if seat.get("eaten",false) or (seat.get("active",false) and seat.elapsed>.5):
				if not blocked and not c.game.campaign_loading.busy: read_ahead(false)
				return
		finish(c,true)
		return
	if blocked or not is_instance_valid(c.game.local_player) or c.game.campaign_loading.busy:
		finish(c)
		return
	if not active: start(meal)
	# Between ordered host samples, interpolate at most one update. On
	# resync or a mid-call load seek the tape, never replay the first line.
	var stamp=Edit.elapsed(f)
	time=stamp if c.game.authority else clampf(time+delta,stamp,stamp+.115)
	if skipped: time=Edit.LENGTH
	# A late join or saved mid-call resumes normally, without requesting
	# a second copy of the crowd that is about to be placed immediately.
	if not upcoming.is_empty():
		if time<Edit.TURN: read_ahead(true)
		elif time>=Edit.SKY: release_reads()
	if not camera.current: camera.current=true
	c.game.ui_block=true
	# A partner standing at the till must not fill the lens. Keep the
	# collision bodies and network positions in place.
	for p in c.game.players.values():
		if is_instance_valid(p.avatar) and p.avatar.visible:
			if not hidden.has(p.avatar): hidden[p.avatar]=true
			p.avatar.hide()
	var skyline=time>=Edit.GATE and time<RETURN
	if other: other.visible=skyline
	if skyline:
		if not other:
			other=Other.new()
			scene.add_child(other)
			other.install(meal)
		other.sample(time,meal.fittings.host)
	aperture()
	frame(c)
	if skipped:
		# Hold the player's view at the till until the shared crossing ends.
		arrivals.hide()
		caption.text="等待广播结束　%d 秒"%maxi(1,ceili(Edit.LENGTH-stamp))
		caption.visible=not c.solo_screening()
		return
	arrivals.sample(time,camera)
	mix(meal.fittings.host)

func finish(c,release_cast: bool=false):
	if release_cast: skipped=false
	if release_cast and not upcoming.is_empty(): release_reads()
	if is_instance_valid(arrivals):
		arrivals.hide()
		if release_cast:
			arrivals.queue_free()
			arrivals=null
	if not active: return
	active=false
	skip_hold=null
	lips.clear()
	for cue in cues:
		if is_instance_valid(cue.player): cue.player.stop()
	for actor in hidden:
		if is_instance_valid(actor): actor.show()
	hidden.clear()
	if is_instance_valid(layer): layer.hide()
	if is_instance_valid(scene):
		scene.hide()
		scene.queue_free()
	cues.clear(); bars.clear()
	other=null
	street_beacon=null; gate_beacon=null
	scene=null; layer=null; camera=null; mask=null; picture=null; caption=null
	if not is_instance_valid(c): return
	if is_instance_valid(c.game.local_player): c.game.local_player.camera.current=true
	if is_instance_valid(c.ui): c.ui.visible=saved_ui
	c.game.ui_block=c.paused or c.failure or c.panel.visible or c.life_view.sleeping or c.game.campaign_loading.busy
	c.game.pointer.screening=false
	if c.game.ui_block: c.game.pointer.suspend()
	else: c.game.pointer.resume_from_ui()
