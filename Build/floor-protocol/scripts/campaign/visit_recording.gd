extends Button
## Lin's next-morning photo and the part of the switchboard tape that
## actually reached bed 06. This is a player, not another network action.
const Ink=preload("res://scripts/registry_skin.gd")
const Visit=preload("res://scripts/campaign/visit_line.gd")
const KEY="D4-02/sill"
const FOLDER="res://assets/clinic_2013/"
const TEA=Color("ffca8d")
const JADE=Color("9be4cb")
const STRIP=42.
var pictures: Array[Texture2D]
var knock=AudioStreamPlayer.new()
var rows: Array
var clock=0.
var running=false
var side=1
var played=0
var description=""

static func available(f: Dictionary) -> bool:
	return Visit.result(f) in [Visit.HOME,Visit.ECHO] and Visit.taps_valid(f.get("visit_line",{}).get("beats"))

func attach(column: Control,f: Dictionary):
	name="WindowSeat"
	var original=Visit.result(f)==Visit.HOME
	pictures=[load(FOLDER+"window_seat.png"),load(FOLDER+("sill.png" if original else "sill_echo.png"))]
	description="窗玻璃上写着「我在」。厂车里，"+("桂兰穿着红衣服。" if original else "坐着另一个老钱。")
	rows=Visit.recording(f)
	knock.stream=load("res://assets/audio/field/desk_knock.wav")
	knock.bus="SFX"; knock.volume_db=-10.; knock.max_polyphony=3
	add_child(knock)
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	size_flags_horizontal=Control.SIZE_EXPAND_FILL
	custom_minimum_size=Vector2(237.,STRIP+158.)
	for style in ["normal","hover","pressed","focus","disabled"]:
		add_theme_stylebox_override(style,StyleBoxEmpty.new())
	for event in [mouse_entered,mouse_exited,focus_entered,focus_exited]:
		event.connect(queue_redraw)
	resized.connect(fit)
	visibility_changed.connect(func():
		if not is_visible_in_tree(): stop())
	pressed.connect(toggle_tape)
	column.add_child(self)
	stop()

func fit():
	custom_minimum_size.y=roundf(size.x/1.5)+STRIP
	queue_redraw()

func stop():
	knock.stop()
	running=false; side=1
	set_process(false)
	accessibility_name="06 床 · 回放昨天的录音。试音 %d 下，回音 %d 下。"%[rows[0].size(),rows[1].size()]+description
	queue_redraw()

func toggle_tape():
	if running:
		stop()
		return
	clock=-.07; played=0; side=0; running=true
	accessibility_name="停止回放"
	set_process(true)
	queue_redraw()

func _process(delta: float):
	clock+=delta
	var now=roundi(clock*1000.)
	if side==0 and now>=rows[1][0]:
		played=0; side=1
	while played<rows[side].size() and rows[side][played]<=now:
		knock.pitch_scale=.93 if played==rows[0].size() else 1.17
		knock.play()
		played+=1
	if now>=rows[1].back()+900: stop()
	else: queue_redraw()

func _draw():
	var box=Rect2(Vector2.ZERO,size)
	draw_rect(box,Color("192424"))
	draw_texture_rect(pictures[side],Rect2(0.,0.,size.x,size.y-STRIP),false)
	var lit=is_hovered() or has_focus()
	var mid=size.y-STRIP*.5
	var ink=JADE if side==1 else TEA
	if running:
		draw_rect(Rect2(12.,mid-6.,12.,12.),ink)
	else:
		draw_colored_polygon([Vector2(13.,mid-8.),Vector2(13.,mid+8.),Vector2(26.,mid)],ink)
	var label=("你的试音" if side==0 else "听筒回音") if running else "06 床   听录音"
	draw_string(Ink.BODY,Vector2(34.,mid+6.),label,HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color("f0eee7"))
	var now=roundi(clock*1000.)
	for i in rows[side].size():
		var point=Vector2(size.x-17.-(rows[side].size()-1-i)*17.,mid)
		var bright=running and i<played
		var radius=4.
		if bright: radius+=maxf(0.,1.-float(now-rows[side][i])/144.)*3.
		draw_circle(point,radius,ink if bright else Color(ink,.42),true,-1.,true)
	if lit: draw_rect(box.grow(-1.),Color(ink,.78),false,2.)
