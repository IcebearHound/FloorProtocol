extends Control
## The last call lives on a real handset. The envelope comes from the
## message on this ticket. There is no active microphone or player profile.
const Face=preload("res://scripts/registry_skin.gd")
const Handset=preload("res://scripts/campaign/phone_device.gd")
const BACK=preload("res://assets/fieldwork/blue_stock.png")
const IVORY=Color("ffe8c6")
const CORAL=Color("ff8964")
const ICE=Color("96ded8")
const INK=Color("14252d")
const WIDTH=412
var replay: AudioStreamPlayer
var office=false
var raised=false
var view: SubViewport
var playhead=0.
# RMS over 33 equal windows in return_call.wav, normalized to its loudest
# syllable and raised to .72. The imported stream is QOA, not PCM.
const waveform=[
	.047,.541,.571,.444,.09,.051,.052,.099,.444,.421,.428,
	.582,.62,.836,.668,.402,.169,.993,1.,.351,.291,.381,
	.156,.061,.052,.052,.051,.228,.24,.397,.37,.052,.032
]
var issued=false
var suspended=false

func install(holder: Node3D,is_office: bool):
	office=is_office
	name="MissedCall" if office else "VoiceMemo"
	var body=Node3D.new(); holder.add_child(body); body.scale=Vector3.ONE*.071
	Handset.build_handset(body)
	var pixels=body.get_node("HandsetOLED")
	view=SubViewport.new()
	view.name="EveningGlass"; view.size=Vector2i(WIDTH,672)
	view.disable_3d=true; view.render_target_update_mode=SubViewport.UPDATE_ONCE
	pixels.add_child(view)
	size=Vector2(view.size); view.add_child(self)
	pixels.material_override.set_shader_parameter("work_order",view.get_texture())
	Handset.set_display(body,Handset.Display.WORK_ORDER)
	replay=AudioStreamPlayer.new()
	replay.name="Earpiece"; replay.bus="Voice"
	replay.stream=preload("res://assets/coda/office.wav") if office else preload("res://assets/coda/return_call.wav")
	holder.add_child(replay)
	replay.finished.connect(heard)

func heard():
	playhead=1.
	paint()

func paint():
	view.render_target_update_mode=SubViewport.UPDATE_ONCE
	queue_redraw()

func refresh(examining: bool,lean: float,covered: bool):
	if suspended!=covered:
		suspended=covered
		replay.stream_paused=suspended
	if covered: return
	var changed=false
	if examining!=raised:
		raised=examining
		issued=false; playhead=0.; replay.stop()
		changed=true
	if raised and not issued and lean>=.64:
		issued=true
		replay.play()
	if replay.playing:
		var fraction=clampf(replay.get_playback_position()/replay.stream.get_length(),0.,1.)
		if absf(playhead-fraction)>.012:
			playhead=fraction
			changed=true
	if changed: paint()

func line(text: String,base: int,px: int,col: Color,font: Font=Face.BODY):
	draw_string(font,Vector2(0,base),text,HORIZONTAL_ALIGNMENT_CENTER,WIDTH,px,col)

func _draw():
	draw_texture_rect(BACK,Rect2(Vector2.ZERO,size),false)
	draw_rect(Rect2(Vector2.ZERO,size),Color("0c182880"))
	for i in 4: draw_rect(Rect2(314+i*8,49-i*5,5,5+i*5),IVORY)
	draw_rect(Rect2(354,36,29,18),IVORY,false,2.)
	draw_rect(Rect2(358,40,8,10),CORAL)
	draw_rect(Rect2(384,41,4,8),IVORY)
	draw_string(Face.BODY,Vector2(39,56),"无服务",HORIZONTAL_ALIGNMENT_LEFT,92,26,IVORY)
	var accent=CORAL if office else ICE
	draw_circle(Vector2(206,185),73.,Color(accent,.08))
	draw_arc(Vector2(206,185),73.,-.8,5.28,76,accent,2.6,true)
	draw_arc(Vector2(206,185),64.,PI*.2,PI*1.27,60,Color(accent,.37),1.7,true)
	if office:
		var points=PackedVector2Array([Vector2(168,207),Vector2(168,176),Vector2(206,148),Vector2(244,176),Vector2(244,207)])
		draw_polyline(points,accent,5.,true)
		draw_rect(Rect2(191,183,30,38),accent,false,4.)
		draw_circle(Vector2(211,201),3.8,accent)
	else:
		draw_arc(Vector2(206,170),17.,0,TAU,35,accent,5.,true)
		draw_arc(Vector2(206,224),31.,PI*1.05,PI*1.95,36,accent,6.,true)
	line("一〇一" if office else "本机号码",348,65,IVORY)
	line(("未接来电" if office else "语音留言") if raised else "来 电",410,36,accent)
	if raised and not office:
		draw_rect(Rect2(37,454,338,104),Color(INK,.85))
		for i in waveform.size():
			var h=5.+waveform[i]*71.
			var color=IVORY if playhead*waveform.size()>i else Color(ICE,.4)
			draw_rect(Rect2(51+9.5*i,506.-h*.5,5.3,h),color)
		var shown=floori(playhead*replay.stream.get_length()) if playhead<1. else ceili(replay.stream.get_length())
		line("00:%02d  /  00:%02d"%[shown,ceili(replay.stream.get_length())],605,30,IVORY,Face.INDEX)
	else:
		draw_arc(Vector2(206,554),57.,0.,TAU,60,CORAL,4.,true)
		draw_arc(Vector2(206,598),55.,4.03,5.39,26,CORAL,8.,true)
		for s in [-1,1]:
			draw_circle(Vector2(206+s*33,557),9,CORAL)
