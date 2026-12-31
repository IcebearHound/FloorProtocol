extends Control
## Contents of the moulded field case. Selecting an object stages it in the
## world; only the usual aimed, host-authorized handoff moves inventory.
const Catalog=preload("res://scripts/campaign/item_catalog.gd")
const Tray=preload("res://scripts/campaign/reserve_strip.gd")
const ENAMEL=preload("res://assets/fieldwork/hammertone.png")
const PAPER=Color("f5ebcf")
const ASH=Color("bcc4d2")
const OCHRE=Color("ffc375")
const MINT=Color("8bd9bb")
const INK=Color("131b26")
const TARGET="five_lower_stock"
const PITCH=Vector2(202,147)
const ORIGIN=Vector2(23,78)
var detail: Label
var hint: Label
var prompt=""
var neutral=""
var tiers=3
var slots=[]

static func coat(tone: Color,radius: int=5,border: Color=Color.TRANSPARENT,width: int=0) -> StyleBoxFlat:
	var bg=StyleBoxFlat.new(); bg.bg_color=tone
	bg.set_corner_radius_all(radius); bg.set_border_width_all(width); bg.border_color=border
	return bg

func _draw():
	var rim=Rect2(1,2,size.x-2,size.y-6)
	draw_style_box(coat(Color("101520"),22),rim.grow(1))
	draw_style_box(coat(Color("495369"),18,Color("758299"),3),rim.grow(-3))
	draw_style_box(coat(Color("293447"),13,Color("182231"),3),rim.grow(-12))
	draw_style_box(coat(Color("0c111b"),9,Color("556379"),2),Rect2(18,73,814,tiers*147+6))
	# Same hammered finish, stencil and recessed foam as the case in hand.
	for y in [16,size.y-94]:
		draw_texture_rect_region(ENAMEL,Rect2(18,y,814,67 if y>16 else 55),Rect2(0,0,730,64),Color(1.,.94,.89,.56))
	for i in slots.size():
		var at=ORIGIN+Vector2(i%4,floori(i/4.))*PITCH
		draw_texture_rect(Tray.POCKET,Rect2(at-Vector2(2,2),PITCH),false)
	for x in [71,674]:
		draw_rect(Rect2(x,0,105,16),INK)
		for i in 6:
			draw_rect(Rect2(x+3+i*17,1,14,10),Color("8a92a2"))
			draw_rect(Rect2(x+3+i*17,6,14,6),Color("4f596d"))
	for x in [31,819]:
		for y in [31,size.y-35]:
			draw_circle(Vector2(x,y),6,Color("141f30"))
			draw_circle(Vector2(x,y),4,Color("8d95a5"))
			draw_line(Vector2(x-3,y+2),Vector2(x+3,y-2),INK,1.8,true)
	# Ceramic number plate, taped name and worn paint stripe.
	draw_style_box(coat(Color("e7dfc4"),2),Rect2(53,26,152,37))
	Tray.badge(self,Rect2(53,26,37,37))
	for i in 8:
		var x=365+12*i
		draw_line(Vector2(x,55),Vector2(x+9,35),Color("90825c"),5,true)
	for x in [129,641]:
		draw_style_box(coat(INK,3),Rect2(x,size.y-23,80,22))
		draw_rect(Rect2(x+5,size.y-22,70,16),Color("6d7686"))
		draw_rect(Rect2(x+9,size.y-18,62,3),Color("adb0a1"))
	draw_style_box(coat(INK,6),Rect2(307,size.y-17,236,15))
	for i in 30: draw_rect(Rect2(322+i*7,size.y-15,3,9),Color("313d50"))

static func label(parent: Control,words: String,at: Vector2,extent: Vector2,px: int,tint: Color,align=HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l=Label.new()
	l.text=words; l.position=at; l.size=extent; l.clip_text=true
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER; l.horizontal_alignment=align
	l.add_theme_font_size_override("font_size",px); l.add_theme_color_override("font_color",tint)
	parent.add_child(l); return l

func keycap(words: String,at: Vector2,extent: Vector2,action: Callable,main=false) -> Button:
	var b=Button.new(); b.text=words; b.position=at; b.size=extent
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size",20 if main else 17)
	for state in ["normal","hover","pressed","focus"]:
		var base=Color("db9b58") if main else Color("47546a")
		var skin=coat(base if state=="normal" else base.lightened(.16),6,INK,1)
		skin.border_width_bottom=1 if state=="pressed" else 4
		if state=="focus": skin=coat(Color.TRANSPARENT,6,PAPER,2)
		b.add_theme_stylebox_override(state,skin)
	for field in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		b.add_theme_color_override(field,INK if main else PAPER)
	b.pressed.connect(action); add_child(b)
	return b

func describe(words: String,action: String):
	detail.text=words; hint.text=action

func focus_item(b: Button,words: String,action: String):
	b.mouse_entered.connect(describe.bind(words,action))
	b.focus_entered.connect(describe.bind(words,action))
	b.mouse_exited.connect(describe.bind(neutral,prompt))
	b.focus_exited.connect(describe.bind(neutral,prompt))

static func equip(c,item: String):
	c.close_panel()
	c.request("equip_item",item)

static func confirm(c):
	c.close_panel()
	c.request("five_act",c.public.five_day.event+"/cache","bath_storage")

func item(box,row: Dictionary,index: int):
	var c=box.c; var goods=row.key in box.GOODS
	var at=ORIGIN+Vector2(index%4,floori(index/4.))*PITCH
	var slot=Button.new(); slots.append(slot); add_child(slot); slot.position=at; slot.size=PITCH-Vector2(4,4)
	var tint=OCHRE if row.missing else MINT if row.goal>0 else ASH
	var grab=row.stock>int(row.get("reserved",0)) and row.key!="radio"
	var put=row.mine>0 and (goods or not row.stock)
	var cell=row.key=="radio" and row.stock and not c.public.five_day.world.reserve.radio_cell
	var primary=grab or put or cell
	var action=""
	if grab:
		slot.accessibility_name=("取出一份" if goods else "取回")+row.title
		action="取一份" if goods else "断电取回" if row.info=="正在供电" else "取回"
		slot.pressed.connect(c.request.bind("five_reserve",("take:" if goods else "gear_take:")+row.key,TARGET))
	elif cell:
		slot.accessibility_name="放置收音机并装入一节独立电池"
		action="装电池"
		slot.pressed.connect(c.request.bind("five_reserve","radio",TARGET))
	elif put:
		slot.accessibility_name="拿出"+row.title
		action="从背包拿出"
		slot.pressed.connect(equip.bind(c,row.item))
	else:
		slot.accessibility_name=row.title+" · "+row.info
	slot.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND if primary else Control.CURSOR_ARROW
	for state in ["normal","hover","pressed","focus"]:
		var base=Color("8849182e") if row.missing else Color("14413736") if row.goal>0 else Color.TRANSPARENT
		var skin=coat(base,10)
		if state!="normal": skin=coat(Color.TRANSPARENT if state=="focus" else Color(tint,.13),10,tint,3 if state=="focus" else 2)
		slot.add_theme_stylebox_override(state,skin)
	var icon=Catalog.ui_icon("radio" if row.key=="radio" else row.item)
	for shadow in [true,false]:
		var art=TextureRect.new(); art.texture=icon
		art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE; art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.position=Vector2(35,8)+(Vector2(1,6) if shadow else Vector2.ZERO); art.size=Vector2(126,99)
		art.mouse_filter=Control.MOUSE_FILTER_IGNORE
		art.pivot_offset=art.size*.5; art.rotation=deg_to_rad([-7,4,-4,6][index%4])
		if shadow: art.modulate=Color(0,0,0,.49)
		elif not row.stock and not row.mine: art.modulate=Color(.8,.87,.81,.37)
		slot.add_child(art)
	var count="%d/%d"%[row.stock,row.goal] if row.goal>0 else "×%d"%row.stock
	var slip=label(slot,count,Vector2(8,10),Vector2(49,27),17,tint,HORIZONTAL_ALIGNMENT_CENTER)
	slip.add_theme_stylebox_override("normal",coat(Color("111721ed"),3))
	label(slot,row.title,Vector2(2,104),Vector2(194,32),18,PAPER if primary else ASH,HORIZONTAL_ALIGNMENT_CENTER)
	var info="%s   ·   %s     /     随身 ×%d"%[row.title,row.info,row.mine]
	focus_item(slot,info,action+"    ↵" if primary else "")
	if grab and put:
		var pocket=keycap("存 ×%d"%row.mine,at+Vector2(121,10),Vector2(70,33),equip.bind(c,row.item))
		pocket.accessibility_name="拿出"+row.title
		focus_item(pocket,info,"拿出整叠    ↵")

func focus_first():
	if not is_visible_in_tree(): return
	slots[0].grab_focus()
	describe(neutral,prompt)

func build(box):
	var c=box.c; var id=c.game.local_player.peer_id; var view=c.public
	var rows=box.manifest(view,id)
	tiers=ceili((rows.size()+1)/4.)
	var planned=0; var used=0
	for row in rows:
		if row.amount>0: planned+=1
		if row.key in box.GOODS: used+=row.stock
	var extent=Vector2(850,173+tiers*147)
	c.panel.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	c.panel.size=extent+Vector2(52,40); c.panel.position=(c.panel.get_parent().size-c.panel.size)*.5
	custom_minimum_size=extent; c.panel_body.add_child(self)
	label(self,"避难储备",Vector2(91,24),Vector2(112,40),23,INK,HORIZONTAL_ALIGNMENT_CENTER)
	label(self,"一楼   /   %d 人"%c.game.players.size(),Vector2(224,24),Vector2(139,40),18,ASH)
	label(self,"物资   %02d  /  %d"%[used,box.CAPACITY],Vector2(476,24),Vector2(186,40),18,PAPER,HORIZONTAL_ALIGNMENT_RIGHT)
	keycap("合上   Esc",Vector2(689,24),Vector2(105,42),c.close_panel)
	detail=label(self,"",Vector2(48,extent.y-83),Vector2(566,47),20,PAPER)
	hint=label(self,"",Vector2(607,extent.y-83),Vector2(190,47),18,OCHRE,HORIZONTAL_ALIGNMENT_RIGHT)
	var latch=ORIGIN+Vector2(3,tiers-1)*PITCH
	var gap=box.first_gap(view,id)
	if planned>0:
		neutral="选「装箱」后按住 E，松手就停"; prompt="只补缺口"
		var b=keycap("装箱    ·    %d 项"%planned,latch+Vector2(12,36),Vector2(174,61),box.packing.prepare.bind(box),true)
		b.name="FillShortages"
		b.accessibility_name="按清单存放　%d 项"%planned
		label(self,"选好后按住 E",latch+Vector2(0,98),Vector2(198,34),18,OCHRE,HORIZONTAL_ALIGNMENT_CENTER)
	elif gap.is_empty() and box.w.interaction.primary(TARGET).get("id","")=="cache":
		neutral="都在了。"; prompt="扣上搭扣"
		var b=keycap("封箱",latch+Vector2(12,41),Vector2(174,61),confirm.bind(c),true)
		b.accessibility_name="核对储备"
	else:
		neutral=gap if not gap.is_empty() else "选一件要拿的东西"; prompt="方向键 / 鼠标"
		label(self,"01",latch+Vector2(0,13),Vector2(198,72),49,ASH,HORIZONTAL_ALIGNMENT_CENTER)
		label(self,"卫 生 间",latch+Vector2(0,82),Vector2(198,34),17,ASH,HORIZONTAL_ALIGNMENT_CENTER)
	describe(neutral,prompt)
	for i in rows.size(): item(box,rows[i],i)
	# Stay on the large pocket targets while paging through the contents.
	# Secondary "store stack" caps remain accessible in the normal Tab order.
	for i in slots.size():
		if i%4>0: slots[i].focus_neighbor_left=slots[i].get_path_to(slots[i-1])
		if i%4<3 and i+1<slots.size(): slots[i].focus_neighbor_right=slots[i].get_path_to(slots[i+1])
		if i>=4: slots[i].focus_neighbor_top=slots[i].get_path_to(slots[i-4])
		if i+4<slots.size(): slots[i].focus_neighbor_bottom=slots[i].get_path_to(slots[i+4])
	focus_first.call_deferred()
