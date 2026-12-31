extends Button
## The second exposure is optional. Offer the next real camera control
## only when the same two files would qualify on the album's light table.
const Sheet=preload("res://scripts/campaign/phone_album.gd")
const CREAM=Color("fff3dd")
const AMBER=Color("ffbf75")
const MINT=Color("93ead4")
const BLACK=Color("101416")
var finder
var print_file=""
var print_at=0
var last_file=""
var prior: Texture2D
var completed=false
var action_key=0
var armed=0
var wording=""
var next_sample=0
var mode=-1
var show_until=0

func attach(host):
	finder=host
	name="ContactFlag"
	flat=true
	size=Vector2(204,71)
	hide()
	focus_mode=FOCUS_NONE
	mouse_default_cursor_shape=CURSOR_POINTING_HAND
	for skin in ["normal","pressed","hover","hover_pressed","disabled"]:
		add_theme_stylebox_override(skin,StyleBoxEmpty.new())
	finder.add_child(self)
	finder.resized.connect(place)
	button_down.connect(func(): armed=action_key)
	pressed.connect(commit)
	if not finder.sensor.photos.is_empty(): last_file=finder.sensor.photos.front().file

func commit():
	if armed==0 or not is_visible_in_tree() or finder.sensor.finder!=finder: return
	# Recheck at release. A mode change mid-click cannot fire a shutter.
	sample()
	var which=armed
	armed=0
	if which==action_key: finder.sensor.command(which)

func place():
	if action_key==0: return
	var key=finder.buttons[action_key]
	position=(key.position+Vector2(key.size.x*.5-size.x*.5,-size.y)).round()

func expose(previous: Texture2D):
	var film=finder.sensor.photos
	var shot=film.front()
	completed=film.size()>1 and Sheet.matches(shot,film[1])
	prior=previous if completed and last_file==film[1].file else null
	print_file=shot.file
	last_file=print_file
	print_at=Time.get_ticks_msec()
	clear()
	mode=-1
	next_sample=0
	sample()

static func offer(shot: Dictionary,partner: Dictionary,thermal: bool,completed: bool,room: bool) -> int:
	if completed or not room or not Sheet.matches(shot,partner): return KEY_G
	return KEY_T if shot.thermal==thermal else KEY_P

func tick():
	if not print_file.is_empty() and Time.get_ticks_msec()>=next_sample: sample()

func sample():
	var s=finder.sensor
	var now=Time.get_ticks_msec()
	next_sample=now+80
	if print_file.is_empty(): return
	var age=now-print_at
	if age>120000 or s.photos.is_empty() or s.photos.front().file!=print_file:
		clear()
		print_file=""
		prior=null
		return
	if s.busy or finder.calibrating or not finder.message.is_empty() or s.front!=(s.photos.front().get("lens")=="前置"):
		clear()
		return
	if mode!=int(s.thermal):
		mode=int(s.thermal)
		show_until=now+(4100 if completed else 6500)
	if now>=show_until:
		clear()
		# Let the next mode change recheck alignment without polling.
		next_sample=print_at+120001
		return
	var shot=s.photos.front()
	var other={}
	if not completed and not s.front and shot.get("lens")=="后置":
		other={"lens":"后置","thermal":not shot.thermal,"day":s.phone.c.public.get("day",1),
			"scene":s.phone.c.public.get("stage","home"),"zoom":s.zoom,
			"frame":s.rear_frame(),"taken":int(Time.get_unix_time_from_system())}
	var key=offer(shot,other,s.thermal,completed,s.photos.size()<60)
	if key==KEY_G and age>(4100 if completed else 2100):
		clear()
		return
	var word="两张已配对" if completed else "已存  "+shot.time
	if key==KEY_T: word="换到照片" if shot.thermal else "换到热像"
	if key==KEY_P: word="同机位补拍"
	if key==action_key and wording==word and visible: return
	action_key=key
	wording=word
	accessibility_name=word+" · "+finder.KEYS[key][1]
	place()
	show()
	queue_redraw()

func clear():
	armed=0
	action_key=0
	hide()

func _draw():
	if action_key==0: return
	var accent=MINT if completed or action_key==KEY_P else AMBER
	var bright=is_hovered() and not finder.aim
	var center=Vector2(size.x*.5,29.)
	var box=StyleBoxFlat.new()
	box.bg_color=Color("22282afc" if bright else "0c1013ed")
	box.set_corner_radius_all(9)
	box.set_border_width_all(1)
	box.border_color=Color(accent,.9 if bright else .38)
	draw_style_box(box,Rect2(Vector2.ZERO,Vector2(size.x,58)))
	draw_colored_polygon(PackedVector2Array([center+Vector2(-7,29),center+Vector2(7,29),center+Vector2(0,36)]),accent)
	var pair=completed or action_key!=KEY_G
	var first=Rect2(10,11,36,36)
	var second=Rect2(51,11,36,36)
	for rect in ([first,second] if pair else [first]):
		var current=(rect==second) if completed else (rect==first)
		var photo=finder.thumb if current else prior
		if photo:
			draw_texture_rect(photo,rect,false)
			draw_rect(rect,CREAM,false,1.)
		else:
			draw_rect(rect,Color(accent,.07))
			draw_rect(rect,Color(accent,.72),false,1.)
			var at=rect.get_center()
			draw_line(at-Vector2(7,0),at+Vector2(7,0),accent,2.)
			draw_line(at-Vector2(0,7),at+Vector2(0,7),accent,2.)
	if action_key==KEY_G:
		var point=Vector2(81 if completed else 48,43)
		draw_circle(point,9,BLACK,true,-1,true)
		draw_polyline(PackedVector2Array([point+Vector2(-5,0),point+Vector2(-1,4),point+Vector2(5,-4)]),MINT,2.,true)
	var typeface=Sheet.Registry.BODY
	draw_string(typeface,Vector2(94 if pair else 59,roundf(29.+(typeface.get_ascent(19)-typeface.get_descent(19))*.5)),wording,HORIZONTAL_ALIGNMENT_CENTER,102 if pair else 135,19,CREAM)
