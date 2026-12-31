extends Control
## The repair slip shown in the chat and the visitor's handset are issued
## from one order. In a draft there is no order, and no number to leak.
const Ink=preload("res://scripts/registry_skin.gd")
const DARK=Color("25282a")
const PRINT=Color("8b3a28")
const FORM=preload("res://assets/fieldwork/waybill.png")
const BLUE=preload("res://assets/fieldwork/blue_stock.png")
const SERIAL=Color("1e352f")
const OYSTER=Color("f1e3c9")
const PINE=Color("135448")

# The lens reads only the actual text delivered to the player. Never
# regenerate a missing receipt from host state or from the man's phone.
const REPLY="D1-01/repair_reply"
const ISSUER="周师傅 · 通讯录"

static func issued(sms: Dictionary) -> String:
	if sms.get("message_id","")!=REPLY: return ""
	var n=str(sms.get("text","")).get_slice("维修单尾号 ",1).get_slice("，",0)
	return n if n.length()==4 and n.is_valid_int() else ""

static func words(sms: Dictionary) -> String:
	var body=str(sms.get("text",""))
	return body if issued(sms).is_empty() else body.get_slice("　维修单尾号 ",0).strip_edges()

static func retained(story: Dictionary) -> String:
	for sms in story.get("messages",[]):
		var n=issued(sms)
		if not n.is_empty(): return n
	return ""

class Paper:
	static func stock(canvas: Control,at: Rect2):
		canvas.draw_texture_rect_region(FORM,at,Rect2(FORM.get_size()*Vector2(.102,.335),FORM.get_size()*Vector2(.834,.38)))

	static func punch(canvas: Control,center: Vector2,ink: Color):
		var path=PackedVector2Array([Vector2(-14,2),Vector2(0,-10),Vector2(14,2)])
		canvas.draw_set_transform(center)
		canvas.draw_polyline(path,ink,3.,true)
		canvas.draw_line(Vector2(-9,8),Vector2(9,8),ink,3.,true)
		canvas.draw_set_transform(Vector2.ZERO)

# A paired, perforated stub in the lens rim, not another menu. No automated
# "safe" judgement; the comparison is between two independent objects.
static func remembered(canvas: Control,serial: String,at: Vector2):
	var rect=Rect2(at,Vector2(196,143))
	canvas.draw_rect(Rect2(at+Vector2(3,5),rect.size),Color("00000075"))
	Paper.stock(canvas,rect)
	canvas.draw_rect(Rect2(at,Vector2(196,44)),PINE)
	Paper.punch(canvas,at+Vector2(23,23),OYSTER)
	canvas.draw_string(Ink.BODY,at+Vector2(47,29),"报修短信",HORIZONTAL_ALIGNMENT_LEFT,135,20,OYSTER)
	canvas.draw_string(Ink.INDEX,at+Vector2(0,104),serial,HORIZONTAL_ALIGNMENT_CENTER,196,65,SERIAL)
	canvas.draw_dashed_line(at+Vector2(5,115),at+Vector2(191,115),Color("806c50"),1.35,4.)
	for i in 2: canvas.draw_circle(at+Vector2(i*196,115),6.,Color("0b0b0b"),true,-1,true)
	canvas.draw_texture_rect_region(FORM,Rect2(at+Vector2(16,121),Vector2(164,17)),Rect2(FORM.get_size()*Vector2(.103,.765),FORM.get_size()*Vector2(.54,.16)))

# One draw on the handset, including the clock, ink, tear line and number.
# No floating face or camera-aligned digits. Keep a locator on the device
# for the real host frustum and line tests.
class ServiceFace extends Control:
	var order=""
	func _draw():
		draw_texture_rect(BLUE,Rect2(0,0,388,634),false)
		draw_rect(Rect2(0,0,388,634),Color("0b221e44"))
		draw_string(Ink.INDEX,Vector2(38,47),"08:00",HORIZONTAL_ALIGNMENT_LEFT,92,25,OYSTER)
		for j in 4:
			draw_rect(Rect2(291+j*8,40-j*4,5,5+j*4),OYSTER)
		draw_rect(Rect2(329,29,31,16),OYSTER,false,2.)
		draw_rect(Rect2(333,33,19,8),OYSTER)
		draw_rect(Rect2(361,33,3,8),OYSTER)
		draw_string(Ink.BODY,Vector2(0,138),"槐荫里  /  上门服务",HORIZONTAL_ALIGNMENT_CENTER,388,33,OYSTER)
		Paper.stock(self,Rect2(14,174,360,334))
		draw_rect(Rect2(14,174,360,86),PINE)
		Paper.punch(self,Vector2(64,218),OYSTER)
		draw_string(Ink.BODY,Vector2(90,236),"维修单",HORIZONTAL_ALIGNMENT_CENTER,218,54,OYSTER)
		draw_string(Ink.INDEX,Vector2(14,398),order,HORIZONTAL_ALIGNMENT_CENTER,360,155,SERIAL)
		draw_dashed_line(Vector2(23,424),Vector2(365,424),Color("806c50"),2.,8.)
		for i in 2: draw_circle(Vector2(14+360*i,424),11.,Color("0c2430"),true,-1,true)
		draw_texture_rect_region(FORM,Rect2(39,442,212,46),Rect2(FORM.get_size()*Vector2(.103,.765),FORM.get_size()*Vector2(.54,.16)))
		draw_rect(Rect2(265,442,87,44),PRINT,false,3.)
		draw_string(Ink.BODY,Vector2(265,474),"派工",HORIZONTAL_ALIGNMENT_CENTER,87,26,PRINT)
		draw_string(Ink.BODY,Vector2(0,571),"住宅宽带",HORIZONTAL_ALIGNMENT_CENTER,388,33,OYSTER)

static func handset(body: Node3D,serial: String) -> Node3D:
	var pixels=body.get_node("HandsetOLED")
	var screen=SubViewport.new()
	screen.name="WorkOrder"
	screen.size=Vector2i(388,634)
	screen.disable_3d=true
	screen.render_target_update_mode=SubViewport.UPDATE_ONCE
	pixels.add_child(screen)
	var face=ServiceFace.new()
	face.name="Original"
	face.size=Vector2(screen.size)
	face.order=serial
	screen.add_child(face)
	pixels.material_override.set_shader_parameter("work_order",screen.get_texture())
	var locator=Marker3D.new()
	locator.name="RepairWorkOrderNumber"
	locator.position=Vector3(0,-.345,.025)
	pixels.add_child(locator)
	return locator

var code=""

func setup(serial: String):
	name="ServiceTicket"
	size_flags_horizontal=SIZE_EXPAND_FILL
	mouse_filter=MOUSE_FILTER_IGNORE
	custom_minimum_size.y=126
	code=serial
	accessibility_name="住宅宽带报修草稿" if code.is_empty() else "物业已登记，维修单尾号 "+code+"。开门前回拨物业核对，座机拨 07。"

func text(at: Vector2,copy: String,px: int,col: Color):
	draw_string(Ink.BODY,at,copy,HORIZONTAL_ALIGNMENT_LEFT,-1,px,col)

func _draw():
	var w=size.x
	var draft=code.is_empty()
	var paper=StyleBoxFlat.new()
	paper.bg_color=Color("e9e1ce"); paper.set_corner_radius_all(8)
	draw_style_box(paper,Rect2(0,0,w,126))
	Paper.stock(self,Rect2(4,4,w-8,118))
	draw_rect(Rect2(4,5,5,116),PINE)
	var split=w-132.
	draw_dashed_line(Vector2(split,7),Vector2(split,119),Color("8b7e6c"),1.4,5)
	for y in [0,126]: draw_circle(Vector2(split,y),7,Color("191a1e"),true,-1,true)
	draw_rect(Rect2(16,15,28,28),PINE)
	var o=Vector2(30,27)
	draw_polyline(PackedVector2Array([o+Vector2(-10,3),o+Vector2(0,-6),o+Vector2(10,3)]),paper.bg_color,2,true)
	draw_line(o+Vector2(-6,6),o+Vector2(6,6),paper.bg_color,2,true)
	text(Vector2(53,36),"槐荫里   /   物业",16,DARK)
	text(Vector2(16,75),"住宅宽带报修",23,DARK)
	text(Vector2(16,105),"外线断开   ·   申请上门" if draft else "物业回拨   /   座机 07",16,PRINT)
	if draft:
		draw_rect(Rect2(split+21,34,90,56),Color("bfb59c"),false,1.5)
		text(Vector2(split+45,69),"草稿",20,Color("796c54"))
	else:
		text(Vector2(split+26,32),"维修单尾号",16,PRINT)
		draw_string(Ink.INDEX,Vector2(split,80),code,HORIZONTAL_ALIGNMENT_CENTER,132,43,DARK)
		draw_line(Vector2(split+26,89),Vector2(w-26,89),Color("ba9b82"),1)
		text(Vector2(split+42,111),"已登记",16,PRINT)
