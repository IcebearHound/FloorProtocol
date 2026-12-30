extends Control
## The two shutters follow the final gate shot, never an intermediate stop. Only the
## committed arrival can start the projector. No story time or save lives here.
const PrintStyle=preload("res://scripts/registry_skin.gd")
const MOVIE=preload("res://scripts/campaign/five_day_assets.gd").DEFINITIONS.safe07_arrival.video
const GATE=Vector2(1280.,720.)
const INK=Color("0a2346")
const Prompts=preload("res://scripts/campaign/safe07_actions.gd")
const DEPARTURE=preload("res://assets/safe07/printing/entry_gate.png")
const ARRIVAL=preload("res://assets/safe07/printing/exit_gate.png")
const NOTICE=preload("res://assets/safe07/printing/onboard.png")
const AMBER=Color("ffbc41")
const MINT=Color("8fcaff")
# In/out points on the delivered 24 fps print (Tools/game/passenger-film).
const LENGTH=1170./24.
const MEAL_AT=654./24.
const MEAL_LENGTH=166./24.
# End two frames before the viewer drops the ticket.
const BEDSIDE_TICKET=Vector2(1057.,1093.)/24.
const NOTICE_SECONDS=10.
enum { APPROACH, LATCHED, SHOWING, CLOSING, CLOSED, REVEAL }
var phase=APPROACH
var game
var player: VideoStreamPlayer
var glass: Control
var aperture=1.
var platform=0.
var elapsed=0.
var position_s=0.
var hint=0.
var serial=""
var skipped=false
var pad=false
var picture=Rect2()

func mount(owner):
	game=owner; name="PassengerFilm"; mouse_filter=MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	# The stream opens during the receipt shot. No media clock may tick through
	# generation changes, the old map's deletion or the first heavy draw.
	if ResourceLoader.exists(MOVIE):
		var file=FileAccess.open(MOVIE,FileAccess.READ)
		if file and file.get_buffer(4).get_string_from_ascii()=="OggS":
			player=VideoStreamPlayer.new()
			player.name="Onboard"; player.expand=true; player.bus="Voice"
			player.mouse_filter=MOUSE_FILTER_IGNORE; player.buffering_msec=200
			add_child(player); player.hide()
			player.stream=load(MOVIE)
			player.finished.connect(close_shutters)
	glass=Control.new(); glass.mouse_filter=MOUSE_FILTER_IGNORE; add_child(glass)
	glass.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	glass.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	glass.draw.connect(paint)
	resized.connect(fit)
	fit()
	set_process_input(false)

func fit():
	var span=GATE*minf(size.x/GATE.x,size.y/GATE.y)
	picture=Rect2((size-span)*.5,span)
	if is_instance_valid(player):
		player.size=span; player.position=picture.position
	glass.queue_redraw()

func approach(remaining: float):
	if phase!=APPROACH: return
	# Leave the gate opening, clerk and station caption visible before
	# catching the existing fade. Hold the seal for the last peer receipt.
	aperture=smoothstep(.24,1.33,remaining)
	visible=aperture<1.
	if visible: glass.queue_redraw()

func latch():
	phase=LATCHED; aperture=0.; show()
	var view=game.campaign.public
	serial="S-"+str(view.code)
	if not view.get("wristbands",{}).is_empty():
		serial=preload("res://scripts/campaign/replacement.gd").personal(view,game.multiplayer.get_unique_id()).serial
	pad=not Input.get_connected_joypads().is_empty()
	glass.queue_redraw()

func roll():
	if phase!=LATCHED: return
	phase=SHOWING; hint=4.
	if is_instance_valid(player) and player.stream:
		player.show(); player.play()
		if not player.is_playing(): player.hide()
	set_process_input(true)
	queue_redraw()
	glass.queue_redraw()

func has_picture() -> bool:
	return is_instance_valid(player) and player.visible

func _input(event: InputEvent):
	if phase!=SHOWING or not game.pointer.owns_focus(): return
	var yes=false
	if event is InputEventKey and event.pressed and not event.echo:
		yes=event.keycode in [KEY_SPACE,KEY_ESCAPE] or event.physical_keycode==KEY_SPACE
		pad=false
	elif event is InputEventJoypadButton and event.pressed:
		yes=event.button_index==JOY_BUTTON_A; pad=true
	elif event is InputEventMouseButton and event.pressed:
		var local=(get_local_mouse_position()-picture.position)*GATE.x/maxf(picture.size.x,1.)
		yes=event.button_index==MOUSE_BUTTON_LEFT and hint>0. and Rect2(1090,615,190,105).has_point(local)
		pad=false
	elif not event is InputEventMouseMotion or event.relative.length()<2.: return
	get_viewport().set_input_as_handled()
	hint=3.
	if yes: skip()

func skip():
	if phase!=SHOWING: return
	skipped=true
	close_shutters()

func close_shutters():
	if phase!=SHOWING: return
	set_process_input(false)
	if has_picture():
		player.volume_db=-80.
		player.paused=true
	phase=CLOSING; hint=0.

func reveal(amount: float):
	if phase!=REVEAL:
		phase=REVEAL
		game.sound.effect("lift_seal",-19.,.93)
		queue_redraw()
	aperture=amount
	glass.queue_redraw()

func retire():
	set_process_input(false)
	set_process(false)
	if is_instance_valid(player): player.stop()
	hide()
	queue_free()

func _process(delta: float):
	if phase==APPROACH:
		if visible:
			var c=game.campaign
			if c.paused or c.failure or c.panel.visible or game.phase!="playing": hide()
			else:
				game.sound.hold_breath(1.-aperture)
				if aperture<=0.: platform=fmod(platform+delta,2.8)
		return
	game.sound.hold_breath(1.)
	if phase in [LATCHED,CLOSED]:
		# The platform is still sliding past if the resident skipped before
		# the desk was ready. Keep the glass alive right up to the release.
		platform=fmod(platform+delta,2.8)
		glass.queue_redraw()
	if phase==SHOWING:
		elapsed+=delta
		hint=maxf(0.,hint-delta)
		var end=NOTICE_SECONDS
		if has_picture():
			position_s=player.stream_position
			end=LENGTH
			# A missing decoder cannot hold the input lock indefinitely.
			if position_s<.01 and elapsed>1.5:
				player.stop(); player.hide(); elapsed=0.
		else: position_s=elapsed
		aperture=smoothstep(.04,.68,position_s)*(1.-smoothstep(end-.67,end-.11,position_s))
		if position_s>=end or elapsed>end+2.: close_shutters()
		glass.queue_redraw()
	if phase==CLOSING:
		aperture=move_toward(aperture,0.,minf(delta,.05)/.27)
		if aperture<=0.:
			if is_instance_valid(player):
				player.stop(); player.hide()
			phase=CLOSED
		glass.queue_redraw()

func _draw():
	if phase in [SHOWING,CLOSING,CLOSED]: draw_rect(Rect2(Vector2.ZERO,size),INK)

func paint():
	if picture.size.x<=0.: return
	var zoom=picture.size.x/GATE.x
	glass.draw_set_transform(picture.position,0.,Vector2.ONE*zoom)
	if phase in [SHOWING,CLOSING]:
		if not has_picture():
			glass.draw_texture_rect(NOTICE,Rect2(Vector2.ZERO,GATE),false)
		else:
			# Both slips carry this run's actual public wristband, before it
			# has been issued. The extra one comes back in the dark.
			var at=(position_s-MEAL_AT)/MEAL_LENGTH*6.8
			if at>3.61 and at<6.67: overprint(302)
			if at>5.17 and at<5.86: overprint(476)
			if position_s>=BEDSIDE_TICKET.x and position_s<BEDSIDE_TICKET.y:
				overprint(476,true)
		if hint>0.:
			Prompts.show_print(glass,Rect2(1100,640,138,45),Prompts.SKIP_PAD if pad else Prompts.SKIP,Color(Color.WHITE,minf(hint*2.,1.)))
	if aperture<1.:
		var half=size*.5/zoom
		for side in [-1.,1.]:
			var edge=size*.5+Vector2(side*size.x*.5*aperture,0.)
			glass.draw_set_transform(edge,0.,Vector2.ONE*zoom)
			door(side,half)

func overprint(y: float,underexposed: bool=false):
	# Match the two exposure levels in the film. Only the serial varies.
	var tint=Color("b89a7a") if underexposed else Color.WHITE
	Prompts.show_print(glass,Rect2(224,y+1,125,40),Prompts.PAPER,tint)
	var font=PrintStyle.INDEX
	var baseline=y+21.+(font.get_ascent(29)-font.get_descent(29))*.5
	glass.draw_string(font,Vector2(228,baseline),serial,HORIZONTAL_ALIGNMENT_CENTER,117,29,INK)

func door(side: float,half: Vector2):
	var left=side<0.
	var print_run=ARRIVAL if phase in [CLOSED,REVEAL] else DEPARTURE
	var span=print_run.get_size()
	var pane=Rect2(0. if left else span.x*.5,0.,span.x*.5,span.y)
	var start=-640. if left else -.5
	# At wide and tall aspects extend the outside rails only. Names and
	# the central rubber seal stay in register with the 1280 x 720 film.
	if half.x>640.:
		var width=half.x-640.+1.
		var strip=Rect2(span.x*(.025 if left else .97),0.,span.x*.005,span.y)
		glass.draw_texture_rect_region(print_run,Rect2(-half.x if left else 639.,-360,width,720),strip)
	if half.y>360.:
		var height=half.y-360.+1.
		for above in [true,false]:
			var bar=Rect2(pane.position.x,span.y*(.022 if above else .969),pane.size.x,span.y*.007)
			glass.draw_texture_rect_region(print_run,Rect2(start,-half.y if above else 359.,640.5,height),bar)
	glass.draw_texture_rect_region(print_run,Rect2(start,-360,640.5,720),pane)
	var x=side*320.
	var moving=phase in [LATCHED,CLOSED] or phase==APPROACH and aperture<=0.
	var progress=fposmod(platform/2.8+(.5 if left else 0.),1.)
	if moving:
		var shine=Vector2(x+156.-337.*progress,-266)
		glass.draw_line(shine,shine+Vector2(32.,207.),Color(MINT,.105*sin(PI*progress)),32.)
	for i in 6:
		var lamp=Vector2(x-100+i*40,-71)
		var light=1.-smoothstep(0.,2.,absf(i-6.+8.*progress)) if moving else 1.
		if moving: glass.draw_circle(lamp,13.,Color(AMBER,.15*light))
		glass.draw_circle(lamp,5.,Color(AMBER,.46+.54*light))
