extends Button
## Print-ready artwork and hit regions are separate. A long primary key
## stretches just the two bare gutters, never the lettering or end caps.
const ACTIONS=preload("res://assets/dealership/actions.webp")
const CHOICES=preload("res://assets/dealership/selectors.webp")
const NAV=preload("res://assets/dealership/navigation.webp")
const PRIMARY=["核对购车单","确认支付","选这辆","继续选车","去展厅","离开柜台","导航去提车","完成","还一期","全部车型"]
const CHOICE=["12期","24期","全款","1F 臻选","2F BWC","3F 典藏"]
const AUX=["返回","提前结清"]
const TOP=["展厅","我的车","到店导航"]
const SYMBOLS=["上一款","下一款","关闭"]

var texture: Texture2D
var region: Rect2
var selected=false

func setup(face: String,enabled: bool,lit: bool):
	accessibility_name=face
	selected=lit
	disabled=not enabled
	clip_text=true
	mouse_filter=Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND if enabled else Control.CURSOR_ARROW
	var empty=StyleBoxEmpty.new()
	for state in ["normal","hover","pressed","disabled","hover_pressed","focus"]:
		add_theme_stylebox_override(state,empty)
	if face in PRIMARY:
		var i=PRIMARY.find(face)
		var row=i/2
		texture=ACTIONS
		region=Rect2(4+766*(i%2),[30,231,427,618,807][row],762,[193,190,185,184,188][row])
	elif face in CHOICE or face in AUX:
		var i=CHOICE.find(face)
		var row=4 if i<0 else (i/3)*2+int(not lit)
		var col=AUX.find(face) if i<0 else i%3
		texture=CHOICES
		region=Rect2([12,519,1023][col],[52,241,435,621,809][row],501,[177,183,177,175,178][row])
	elif face in TOP:
		texture=NAV
		region=Rect2([33,528,1022][TOP.find(face)],119 if lit else 397,484,227)
	elif face in SYMBOLS:
		texture=NAV
		region=Rect2([116,613,1109][SYMBOLS.find(face)],665,311,315)
	else:
		assert(face.is_empty() and name.begins_with("ArcPick_"),"Missing printed control: "+face)

func _draw():
	var mode=get_draw_mode()
	var tint=Color.WHITE
	if disabled: tint=Color(1.,1.,1.,.42)
	elif mode in [DRAW_PRESSED,DRAW_HOVER_PRESSED]: tint=Color(.81,.88,.88)
	elif mode==DRAW_HOVER: tint=Color(1.11,1.12,1.12)
	if texture==null:
		# Dynamic stock rows: their own thumbnail and live quote sit
		# above this transparent target, with only a selection underline.
		if selected or mode!=DRAW_NORMAL:
			draw_line(Vector2(1,size.y-2),Vector2(size.x-1,size.y-2),Color("187068") if selected else Color("b49462"),3)
		return
	var dest=Rect2(Vector2.ZERO,size)
	if region.size.aspect()<1.2:
		var span=Vector2.ONE*minf(size.x,size.y)
		dest=Rect2((size-span)*.5,span)
	var natural=dest.size.y*region.size.aspect()
	if dest.size.x<=natural*1.12:
		draw_texture_rect_region(texture,dest,region,tint)
		return
	var pad=.14 if texture==ACTIONS else .12
	var cuts=[0.,.09,pad,1.-pad,.91,1.]
	var positions=[0.,roundf(.09*natural),roundf((dest.size.x-natural*(1.-pad*2))*.5)]
	positions.append_array([dest.size.x-positions[2],dest.size.x-positions[1],dest.size.x])
	for index in 5:
		var portion=Rect2(region.position.x+cuts[index]*region.size.x,region.position.y,(cuts[index+1]-cuts[index])*region.size.x,region.size.y)
		draw_texture_rect_region(texture,Rect2(positions[index],0,positions[index+1]-positions[index],size.y),portion,tint)
