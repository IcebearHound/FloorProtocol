extends Button
## Two stamped prints in the drawer. The entire print is a native button:
## keyboard focus, pad clicks, the accessible label and the artwork agree.
const Paper=preload("res://scripts/registry_skin.gd")
const INK=Color("31251e")
const RED=Color("82221b")
const MAT=Color("f4e3bb")
const GREEN=Color("17362d")
const COLOR=[GREEN,Color("533829")]
const TITLE=["设施夜班","末班列车"]
const CAPTION=["独自值守","快速体验"]
const GRADES=["实习","正式","封楼"]
const TIME=[18,15,12]
const JOBS=["2 单","4–6 单","6 单"]
const PHOTO="res://assets/night_round/night_choices.png"
var prints: Texture2D
var index=0
var grade=false
var ink_density=0.
var dissolve: Tween
var pointed=false

func install(parent: Control,id: String,area: Rect2,caption: String,which: int,bank: ButtonGroup=null):
	name=id
	position=area.position
	size=area.size
	index=which
	grade=bank!=null
	if grade:
		toggle_mode=true
		button_group=bank
	else: prints=load(PHOTO)
	accessibility_name=caption
	mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	focus_mode=Control.FOCUS_ALL
	var empty=StyleBoxEmpty.new()
	for status in ["normal","hover","pressed","focus","hover_pressed","disabled"]:
		add_theme_stylebox_override(status,empty)
	parent.add_child(self)
	# Let native keyboard activation follow a moving pointer. An unmoving
	# cursor under the arriving sheet must not select a post by itself.
	gui_input.connect(follow_pointer)
	mouse_exited.connect(leave_print)
	focus_exited.connect(func(): pointed=false)
	if not grade and index==0 and parent.game.horror_fx:
		focus_entered.connect(focus_print)
		focus_exited.connect(focus_print)

func follow_pointer(event: InputEvent):
	if event is InputEventMouseMotion and not disabled:
		pointed=true
		if not has_focus(): grab_focus()

func leave_print():
	if pointed and has_focus(): release_focus()
	pointed=false

func caption(at: Vector2,word: String,px: int,color: Color,font: Font=Paper.BODY,width=-1):
	draw_string(font,at,word,HORIZONTAL_ALIGNMENT_CENTER if width>0 else HORIZONTAL_ALIGNMENT_LEFT,width,px,color)

func _draw():
	var lit=has_focus()
	var pressed_now=is_pressed() and not grade
	if grade:
		stamp(lit)
		return
	# A short lift without moving the hit test away from a stationary hand.
	var tone=RED if lit else COLOR[index]
	var offset=2. if pressed_now else -4. if lit else 0.
	draw_rect(Rect2(4,7,size.x,size.y),Color("25150d49"))
	draw_set_transform(Vector2(0,offset))
	draw_rect(Rect2(Vector2.ZERO,size),MAT)
	draw_rect(Rect2(Vector2.ZERO,size),tone if lit else Color("8b7358"),false,3. if lit else 1.)
	var src=prints.get_size()
	var half=src.y*.5
	# Inset the crop so trilinear sampling never pulls in the adjacent print.
	draw_texture_rect_region(prints,Rect2(11,11,392,195),Rect2(9,half*index+6,src.x-18,half-12))
	if ink_density>0.: double_exposure()
	draw_rect(Rect2(11,11,392,195),Color("140e09ab"),false,2.)
	draw_rect(Rect2(11,216,392,60),tone)
	caption(Vector2(30,257),TITLE[index],28,MAT,Paper.DISPLAY)
	caption(Vector2(215,254),CAPTION[index],18,MAT)
	var tip=Vector2(370,246)
	draw_line(tip-Vector2(26,0),tip,MAT,2.,true)
	draw_polyline(PackedVector2Array([tip-Vector2(10,9),tip,tip-Vector2(10,-9)]),MAT,2.,true)
	draw_set_transform(Vector2.ZERO)


# The print shows an empty monitor and a figure at the far end of the
# hall. On a long look the other camera resolves the same person, closer.
# No flash or pulse; cropped straight from the print, not a new texture.
func focus_print():
	if dissolve and dissolve.is_valid(): dissolve.kill()
	dissolve=create_tween()
	if has_focus():
		dissolve.tween_interval(1.05)
		dissolve.tween_method(develop,ink_density,1.,.44).set_trans(Tween.TRANS_SINE)
	elif ink_density>0.:
		dissolve.tween_method(develop,ink_density,0.,.28)
	else:
		dissolve.kill()

func develop(value: float):
	ink_density=value
	queue_redraw()

func double_exposure():
	# Coordinates on the contact sheet, prior to the trilinear guard band.
	var face=PackedVector2Array()
	var sample=PackedVector2Array()
	var outline=[Vector2(237,233),Vector2(246,224),Vector2(405,225),Vector2(415,234),Vector2(415,386),Vector2(408,394),Vector2(246,396),Vector2(237,387)]
	for corner in outline:
		var uv=corner/1254.
		var scale=prints.get_size()
		face.append(Vector2(11,11)+(uv*scale-Vector2(9,6))*Vector2(392,195)/(scale*Vector2(1,.5)-Vector2(18,12)))
		sample.append((Vector2(888,208)+(corner-Vector2(237,224))*.96)/1254.)
	draw_polygon(face,PackedColorArray([Color(1.,1.,1.,ink_density*.9)]),sample,prints)

func stamp(lit: bool):
	var filled=button_pressed
	var ink=MAT if filled else RED if lit else INK
	draw_rect(Rect2(Vector2.ZERO,size),RED if filled else Color("f7e7c8a6") if lit else Color("f7e7c833"))
	draw_rect(Rect2(Vector2.ZERO,size),RED if lit or filled else Color("927152"),false,2. if lit else 1.)
	if filled:
		draw_rect(Rect2(Vector2.ONE*4,size-Vector2.ONE*8),Color("e6c393"),false,2. if lit else 1.)
		draw_polyline(PackedVector2Array([Vector2(21,24),Vector2(26,29),Vector2(36,17)]),ink,2.5,true)
	caption(Vector2(0,31),GRADES[index],19,ink,Paper.BODY,size.x)
	caption(Vector2(0,56),"%d 分 · %s"%[TIME[index],JOBS[index]],15,ink,Paper.BODY,size.x)
