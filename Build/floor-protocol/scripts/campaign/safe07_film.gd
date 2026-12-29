extends Control
## The two shutters follow the final gate shot, never an intermediate stop. Only the
## committed arrival can start the projector. No story time or save lives here.
const PrintStyle=preload("res://scripts/registry_skin.gd")
const MOVIE=preload("res://scripts/campaign/five_day_assets.gd").DEFINITIONS.safe07_arrival.video
const GATE=Vector2(1280.,720.)
const INK=Color("092733")
const JADE=Color("00716b")
const CREAM=Color("fff5d9")
const AMBER=Color("ffbc41")
const MINT=Color("80cfb8")
# In/out points on the delivered 24 fps print (Tools/game/passenger-film).
const LENGTH=1170./24.
const MEAL_AT=654./24.
const MEAL_LENGTH=166./24.
# End two frames before the "good night" card returns: no number on the card.
const BEDSIDE_TICKET=Vector2(1057.,1098.)/24.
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
	serial="S-"+str(game.campaign.public.code)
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

func text_at(value: String,x: float,y: float,span: float,px: int,color: Color,face: Font=PrintStyle.BODY):
	glass.draw_string(face,Vector2(x-span*.5,y+(face.get_ascent(px)-face.get_descent(px))*.5),value,HORIZONTAL_ALIGNMENT_CENTER,span,px,color)

func paint():
	if picture.size.x<=0.: return
	var zoom=picture.size.x/GATE.x
	glass.draw_set_transform(picture.position,0.,Vector2.ONE*zoom)
	if phase in [SHOWING,CLOSING]:
		if not has_picture():
			text_at("SAFE-07   入住须知",640,136,1150,55,AMBER)
			var lines=["手机请随身保管，离线也能在「任务」里查看入住流程。",
				"工具箱和随车物资寄存于设备仓 B-07，凭清单取回。",
				"先去接待台签收并留好副联，再到右侧找陈医生体检。",
				"领餐后在绿色餐垫上用餐，留好餐票。按腕带就寝，从里面关门。"]
			for i in lines.size(): text_at(lines[i],640,261+i*79,1220,32,CREAM)
		else:
			# Both slips carry this run's actual public wristband, before it
			# has been issued. The extra one comes back in the dark.
			var at=(position_s-MEAL_AT)/MEAL_LENGTH*6.8
			if at>3.61 and at<6.67: overprint(302)
			if at>5.17 and at<5.86: overprint(476)
			if position_s>=BEDSIDE_TICKET.x and position_s<BEDSIDE_TICKET.y:
				overprint(476,Color("948f6c"))
		if hint>0.:
			text_at("A   跳过" if pad else "空格   跳过",1180,666,178,23,Color(CREAM,minf(hint*2.,.86)))
	if aperture<1.:
		var half=size*.5/zoom
		for side in [-1.,1.]:
			var edge=size*.5+Vector2(side*size.x*.5*aperture,0.)
			glass.draw_set_transform(edge,0.,Vector2.ONE*zoom)
			door(side,half)

func overprint(y: float,stock: Color=Color("eadfbd")):
	glass.draw_rect(Rect2(224,y+1,125,40),stock)
	text_at(serial,287,y+21,120,31,INK,PrintStyle.INDEX)

func door(side: float,half: Vector2):
	var x=side*320.
	var left=side<0.
	var width=half.x+2.
	var start=-width if left else 0.
	glass.draw_rect(Rect2(start,-half.y,width,half.y*2.),Color("145158"))
	glass.draw_rect(Rect2(start,-half.y,width,half.y+111.),JADE)
	for y in [116,137]:
		glass.draw_rect(Rect2(start,y,width,11.),AMBER if y==116 else MINT)
	glass.draw_rect(Rect2(-14 if left else 0,-half.y,14,half.y*2.),INK)
	glass.draw_line(Vector2(22.*side,-half.y),Vector2(22.*side,half.y),MINT,3.)
	var pane=Rect2(x-239,-204,478,250)
	glass.draw_rect(pane.grow(11),INK)
	glass.draw_rect(pane.grow(6),MINT,false,3.)
	glass.draw_rect(pane,Color("163b47"))
	for i in 2:
		var origin=Vector2(x-212+i*52,20)
		glass.draw_line(origin,origin+Vector2(117,-197),Color("c8f9dc13"),33. if not i else 10.)
	var moving=phase in [LATCHED,CLOSED] or phase==APPROACH and aperture<=0.
	var progress=fposmod(platform/2.8+(.5 if left else 0.),1.)
	if moving:
		var shine=Vector2(x+170.-370.*progress,-189)
		glass.draw_line(shine,shine+Vector2(35.,216.),Color(MINT,.13*sin(PI*progress)),36.)
	var landing=phase in [CLOSED,REVEAL]
	text_at(("接待台" if left else "医务台") if landing else ("槐荫里" if left else "SAFE-07"),x,-85,430,74,CREAM,PrintStyle.INDEX if not landing and not left else PrintStyle.BODY)
	for i in 6:
		var lamp=Vector2(x-100+i*40,-6)
		var light=1.-smoothstep(0.,2.,absf(i-6.+8.*progress)) if moving else 1.
		if moving: glass.draw_circle(lamp,13.,Color(AMBER,.15*light))
		glass.draw_circle(lamp,6.,Color(AMBER,.48+.52*light))
	text_at(("先登记" if left else "后体检") if landing else ("转运专列" if left else "终点站"),x,223,440,31,CREAM)
	for y in [-265.,275.]:
		glass.draw_circle(Vector2(59.*side,y),8.,INK)
		glass.draw_circle(Vector2(57.*side,y-2.),4.,MINT)
