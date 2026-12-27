extends CanvasLayer
## Shared over the radio once; local replays only use the physical originals.
## This deck is a child of the existing backpack, not a second pause mode.
const Tapes=preload("res://scripts/shift_tapes.gd")
const DeckFace=preload("res://scripts/reel_face.gd")
var hud
var voice=AudioStreamPlayer.new()
var face=DeckFace.new()
var open=false
var selected=-1
var last=-1
var elapsed=0.
var duration=0.
var held=false
var scrubbing=false
var upcoming: Array[int]=[]
var received: Array[int]=[]
var originals: Array[int]=[]
var peaks: PackedFloat32Array
var award=0.
var suspended=false
var playing=false
var transmission=false

func install(owner):
	hud=owner; layer=23; name="ShiftRecorder"
	hud.add_child(self)
	voice.name="OriginalTape"; voice.bus="Voice"; voice.volume_db=-1.
	add_child(voice); voice.finished.connect(end_side)
	add_child(face); face.deck=self
	get_viewport().size_changed.connect(refit)
	get_window().focus_exited.connect(release_head)
	refit()
	clear()

func refit():
	var span=get_viewport().get_visible_rect().size
	var scale_by=minf(span.x/1440.,span.y/900.)
	face.size=Vector2(1440,900)
	face.scale=Vector2.ONE*scale_by
	face.position=((span-face.size*scale_by)*.5).round()
	if face.mask: face.mask.size=span

func clear():
	open=false
	received.clear(); upcoming.clear(); originals.clear()
	last=-1; award=0.
	eject()
	face.hide(); face.fold()
	set_process(false)

func eject():
	voice.stop()
	voice.stream=null
	selected=-1; duration=0.; elapsed=0.
	suspended=false; held=false; playing=false; scrubbing=false; transmission=false

func receive(key: String,reward: bool):
	var id=Tapes.KEYS.find(key)
	if id<0 or id in received or hud.game.phase!="playing": return
	received.append(id)
	if id!=selected: upcoming.append(id)
	if reward: award=6.
	set_process(true)

func stock() -> Array[int]:
	return Tapes.available(hud.game.local_player.inventory.tape_ids)

func bag_visible() -> bool:
	if hud.backpack.visible: return hud.backpack.container.is_empty()
	var c=hud.game.campaign
	return is_instance_valid(c) and c.enabled and not c.active and c.modal_key=="handbook" and c.handbook.page=="inventory" and c.panel.visible

func review() -> bool:
	if open: return false
	var g=hud.game
	if g.state.get("grip",{}).get(g.local_player.peer_id,0.)>0.: return false
	originals=stock()
	if originals.is_empty(): return false
	if not bag_visible():
		# Secondary use from a belt slot keeps the hands and the view free.
		last=originals[(originals.find(last)+1)%originals.size()]
		load_side(last)
		set_process(true)
		return true
	open=true; transmission=false
	face.build()
	refit()
	face.unfold()
	var target=selected if selected in originals else last if last in originals else originals[0]
	if selected==target and playing:
		peaks=Tapes.envelope(voice.stream,88)
		# Opening the case during a transmission picks up the same syllable.
		upcoming.erase(target); last=target
		suspended=false; voice.stream_paused=false; held=false
	else: load_side(target)
	face.show(); face.update_keys(); face.queue_redraw()
	set_process(true)
	return true

func close_case(audible=true):
	if not open: return
	open=false; face.fold(); face.hide(); eject()
	if audible: hud.game.sound.ui("close",&"inventory")
	if upcoming.is_empty() and award<=0.: set_process(false)

func load_side(id: int,over_radio=false):
	if id<0 or id>=Tapes.KEYS.size() or (open and id not in originals): return
	eject()
	face.prepare_texture()
	selected=id; upcoming.erase(id); transmission=over_radio
	voice.stream=load(Tapes.SOURCES[id])
	duration=voice.stream.get_length()
	if open:
		peaks=Tapes.envelope(voice.stream,88)
		last=id
		hud.game.sound.effect("record",-24)
	voice.stream_paused=false; voice.play()
	playing=true
	if open: face.update_keys()
	hud.game.sound.duck_for_cue("record",duration)

func end_side():
	playing=false
	elapsed=duration
	if open: face.update_keys()
	else: eject()

func pick(id: int):
	if open and id in stock(): load_side(id)

func next_side(delta: int):
	if not open or originals.size()<2: return
	pick(originals[posmod(originals.find(selected)+delta,originals.size())])

func toggle_run():
	if not open or scrubbing: return
	if not playing: pick(selected); return
	held=not held
	if held: voice.stream_paused=true
	else: align_head()
	face.update_keys()
	hud.game.sound.ui("move")

func locate(seconds: float):
	if not open or duration<=0.: return
	elapsed=clampf(seconds,0.,maxf(0.,duration-.06))
	if not scrubbing: align_head()

func align_head():
	# A paused AudioStreamPlayer does not commit seek(). Keep the head
	# parked until release, then start from the exact position we drew.
	if not held:
		voice.stream_paused=false
		voice.play(elapsed)
		playing=true
	face.update_keys()

func release_head():
	if not scrubbing: return
	scrubbing=false
	if open: align_head()

func reel_input(event: InputEvent):
	if not open: return
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		# A cancelled pad release uses a deliberately off-screen position.
		# Keep the last good cue, even if the OS ate the physical release.
		if event.canceled:
			release_head()
		elif event.pressed:
			scrubbing=true; voice.stream_paused=true
			locate(duration*event.position.x/face.head.size.x)
		elif scrubbing:
			locate(duration*event.position.x/face.head.size.x)
			release_head()
		face.head.accept_event()
	elif event is InputEventMouseMotion and scrubbing:
		if Rect2(Vector2.ZERO,face.head.size).has_point(event.position):
			locate(duration*event.position.x/face.head.size.x)
		face.head.accept_event()

# The game routes pad buttons to their usual virtual pointer first.
# Native mouse input goes to the real transport buttons, never to the bag.
func intercept(event: InputEvent) -> bool:
	if event is InputEventMouse or event is InputEventScreenTouch or event is InputEventScreenDrag: return false
	if event.is_action_pressed("pause") or event.is_action_pressed("inventory"):
		if not event.is_echo(): close_case()
		return true
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode if event.physical_keycode else event.keycode:
			KEY_SPACE,KEY_ENTER,KEY_KP_ENTER: toggle_run()
			KEY_LEFT,KEY_A: locate(elapsed-2.)
			KEY_RIGHT,KEY_D: locate(elapsed+2.)
			KEY_HOME: locate(0.)
			KEY_UP,KEY_W: next_side(-1)
			KEY_DOWN,KEY_S: next_side(1)
			KEY_1,KEY_2,KEY_3,KEY_4,KEY_5: pick((event.physical_keycode if event.physical_keycode else event.keycode)-KEY_1)
	return true

func quiet(g,p) -> bool:
	if g.ui_block or hud.backpack.visible or hud.rules_visible or not hud.modal.is_empty() or p.monitor: return true
	if p.hidden or p.downed or p.captured or p.death_until>g.state.get("elapsed",0.) or g.state.get("grip",{}).get(p.peer_id,0.)>0.: return true
	if is_instance_valid(g.reception) and (g.reception.talking or g.reception.ending_until>0.): return true
	if is_instance_valid(g.speech) and g.speech.is_open(): return true
	var c=g.campaign
	return is_instance_valid(c) and c.enabled and (c.panel.visible or c.paused or c.failure)

func _process(delta):
	var g=hud.game; var p=g.local_player
	if g.phase!="playing" or not is_instance_valid(p) or (is_instance_valid(g.campaign) and g.campaign.active):
		clear(); return
	# A team transmission does not require possession. A belt replay does,
	# including while temporarily muted by a phone call.
	if not open and playing and not transmission and Tapes.KEYS[selected] not in p.inventory.tape_ids:
		eject()
	if open:
		if not bag_visible() or p.captured or p.downed or p.hidden or g.state.get("grip",{}).get(p.peer_id,0.)>0. or p.death_until>g.state.get("elapsed",0.):
			close_case(); return
		var own=stock()
		if own!=originals:
			originals=own
			if selected not in originals:
				if originals.is_empty(): close_case(); return
				load_side(originals[0])
			face.update_keys()
	elif quiet(g,p):
		if playing and not suspended: suspended=true; voice.stream_paused=true
		face.hide()
		return
	elif suspended:
		suspended=false; voice.stream_paused=false
	if not open:
		if not playing and not upcoming.is_empty(): load_side(upcoming.pop_front(),true)
		if not playing and award<=0.:
			face.hide(); set_process(false); return
		award=maxf(0.,award-delta)
	if playing and not scrubbing and not held: elapsed=clampf(voice.get_playback_position(),0.,duration)
	face.show(); face.queue_redraw()
