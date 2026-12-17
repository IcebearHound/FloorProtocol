extends Control
## Local emergency newsreel. The images are an editorial layer over the
## approved voice cues. The full teletext always stays on the glass below.
const Ink=preload("res://scripts/registry_skin.gd")
const Media=preload("res://scripts/campaign/five_day_broadcast_media.gd")
const Paper=preload("res://scripts/campaign/operator_controls.gd")
const FOLDER="res://assets/fieldwork/"
const AMBER=Color("ffca86")
const IVORY=Color("f5f1df")
const JADE=Color("95e3c5")
const DARK=Color("0a1719")
# Index into the time-coded master, image, two lines for the lamp box.
# Frames 0–5 are night desk prints, 6–9 are contact sheets.
const CUTS=[
	[1,4,"全区住户","请留意广播"],
	[3,6,"它能模仿","脸和声音"],
	[7,0,"听见熟人","也别急着开门"],
	[11,5,"要回拨","用存过的号码"],
	[12,1,"核对订单","时间和地址"],
	[15,2,"受伤的人","可能需要帮助"],
	[19,3,"门窗之外","别漏了检修口"],
	[21,10,"备好水和食物","手电和药品"],
	[24,11,"先到安全处","记下受伤时间"],
	[27,12,"明日  00:30","槐荫地铁站"],
	[30,9,"再核对一次","编号和批次"],
	[34,13,"有人说免检？","先向值班处核实"]
]

var voice=AudioStreamPlayer.new()
var hand=TextureRect.new()
var shade=GradientTexture2D.new()
var asset: Texture2D
var overlay: Texture2D
var cue: Array
var index=0
var position_s=0.
var minimum=0.
var end=0.
var complete=false
var notice=""
var fixed=false

func _ready():
	name="BulletinStills"
	mouse_filter=MOUSE_FILTER_IGNORE
	size=get_parent().size
	clip_contents=true
	voice.bus="Voice"
	voice.stream=load(Media.audio("main"))
	add_child(voice)
	var print_mix=CanvasItemMaterial.new()
	print_mix.blend_mode=CanvasItemMaterial.BLEND_MODE_ADD
	hand.material=print_mix
	hand.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	hand.size=Vector2(279,349)
	hand.mouse_filter=MOUSE_FILTER_IGNORE
	hand.hide()
	add_child(hand)
	shade.gradient=Gradient.new()
	shade.gradient.offsets=PackedFloat32Array([0.,.32,.63,.81,1.])
	shade.gradient.colors=PackedColorArray([DARK,DARK,Color(DARK,.29),Color(DARK,.03),Color(DARK,.12)])
	shade.fill_from=Vector2.ZERO
	shade.fill_to=Vector2.RIGHT

func image(frame: int) -> Texture2D:
	if frame<6: return Paper.crop(frame)
	if frame<10:
		var photo=AtlasTexture.new()
		photo.atlas=load(FOLDER+"carbon_copy.png")
		var cell=photo.atlas.get_size()*.5
		photo.region=Rect2(Vector2(frame%2,(frame-6)/2)*cell,cell).grow(-9)
		photo.filter_clip=true
		return photo
	return load(FOLDER+["blue_stock","clinic_linen","opposite_track","cross_tunnel"][frame-10]+".png")

func play(n: int,dwell: float,serial: String,steady: bool):
	voice.stop()
	voice.stream_paused=false
	index=n
	cue=Media.manifest().clips.main.cues[CUTS[n][0]]
	asset=image(CUTS[n][1])
	overlay=null
	if n==7: overlay=load(FOLDER+"refuge.png")
	if n==8: overlay=load(FOLDER+"aid.png")
	hand.hide()
	if n==11:
		hand.texture=load(FOLDER+"behind_glass.png")
		hand.modulate=Color("b3e6e700")
		hand.show()
	notice=serial
	fixed=steady
	position_s=0.
	complete=false
	minimum=dwell
	end=float(cue[1])-float(cue[0])
	accessibility_name="快报 %d，%s，%s。%s"%[n+1,CUTS[n][2],CUTS[n][3],cue[2]]
	show()
	voice.play(cue[0])
	queue_redraw()

func close():
	voice.stop()
	hide()

func pause(held: bool):
	voice.stream_paused=held

func advance(delta: float,reduced: bool):
	# Wait for speech, not the render clock. The master has at least
	# half a second of room tone before the chosen cue's out point.
	fixed=reduced
	if voice.playing:
		position_s=clampf(voice.get_playback_position()-float(cue[0]),0.,end)
		if position_s>=end-.23: voice.stop()
	else:
		position_s+=minf(.25,delta)
		complete=position_s>=maxf(end,minimum)
	queue_redraw()

func text(x: float,y: float,line: String,px: int,ink: Color,face: Font=Ink.BODY):
	draw_string(face,Vector2(x,y),line,HORIZONTAL_ALIGNMENT_LEFT,-1,px,ink)

func _draw():
	if not asset: return
	var rect=Rect2(Vector2.ZERO,size)
	draw_rect(rect,DARK)
	var at=clampf(position_s/maxf(minimum,end),0.,1.)
	var pan=.52 if fixed else smoothstep(0.,1.,at)
	var scale_factor=maxf(504./asset.get_width(),size.y/asset.get_height())*(1.+.054*pan)
	var extent=asset.get_size()*scale_factor
	var centre=Vector2(534.+12.*pan,237.)
	draw_texture_rect(asset,Rect2(centre-extent*.5,extent),false,Color.WHITE if not overlay else Color("959c97"))
	if index==7:
		# Real in-game medicine, torch, sealed bottle and dressings.
		var cell=overlay.get_size()/3.
		var cells=[3,5,7,8]
		for i in cells.size():
			var id=cells[i]
			var pos=Vector2(398+i%2*169,72+i/2*167)
			draw_texture_rect_region(overlay,Rect2(pos,Vector2(156,156)),Rect2(Vector2(id%3,id/3)*cell,cell).grow(-2))
	elif index==8:
		draw_texture_rect(overlay,Rect2(380,68,383,350),false)
	elif index==11:
		# One extra hand appears on the viewer's side of the tube.
		var amount=1. if fixed else smoothstep(.23,.74,at)
		hand.position=Vector2(438,80-27*amount)
		hand.modulate.a=.77*amount
	draw_texture_rect(shade,rect,false)
	for y in range(0,474,4):
		draw_line(Vector2(0,y),Vector2(770,y),Color("03070828"),1.)
	draw_rect(Rect2(36,36,130,36),Color("b33e28"))
	text(51,62,"应急快报",24,IVORY)
	text(184,61,"槐荫片区",21,IVORY)
	text(36,147,"%02d"%[index+1],38,AMBER,Ink.INDEX)
	text(81,145,"/   12",23,Color("aeb9b6"),Ink.INDEX)
	text(32,223,CUTS[index][2],49,IVORY)
	text(32,290,CUTS[index][3],47,AMBER)
	draw_line(Vector2(36,340),Vector2(309,340),Color("97afac68"),1.)
	if index==9 or index==10:
		text(36,391,"预计接应   →   SAFE-07" if index==9 else notice+"    ·    以最新通知为准",20,JADE)
	else:
		for i in 22:
			var wave=absf(sin(i*1.34)*cos(i*.224-(0. if fixed else position_s*3.)))
			var level=2.+wave*13. if voice.playing else 2.
			draw_line(Vector2(39+7*i,382-level),Vector2(39+7*i,382+level),JADE,3.)
		text(213,390,"原声摘播",20,JADE)
	draw_rect(Rect2(0,469,770*at,5),AMBER)
