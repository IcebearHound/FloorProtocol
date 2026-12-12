extends RefCounted
## One field sheet, including the four extra objects brought up from the well.
const Catalog=preload("res://scripts/campaign/item_catalog.gd")
const PAPER="f3ecde"
const ASH="b8b6ad"
const OCHRE="efb573"
const MINT="9ac6b0"
const TARGET="five_lower_stock"

static func surface(tone: String) -> StyleBoxFlat:
	var bg=StyleBoxFlat.new(); bg.bg_color=Color(tone)
	return bg

static func strip(parent: Control,height: int) -> HBoxContainer:
	var line=HBoxContainer.new(); line.custom_minimum_size.y=height
	line.add_theme_constant_override("separation",10); parent.add_child(line)
	return line

static func label(line: Control,text: String,width: int,size: int,color: String,align=HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l=Label.new(); l.text=text; l.custom_minimum_size.x=width
	if width==0: l.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	l.horizontal_alignment=align; l.add_theme_font_size_override("font_size",size)
	l.add_theme_color_override("font_color",Color(color)); line.add_child(l)
	return l

static func button(line: Control,title: String,width: int,action: Callable,primary: bool=false) -> Button:
	var b=Button.new(); b.text=title; b.custom_minimum_size=Vector2(width,42 if primary else 30)
	b.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	b.add_theme_font_size_override("font_size",18 if primary else 16)
	for state in ["normal","hover","pressed","focus"]:
		var bg=surface(("e3ac70" if state=="normal" else "ffdc9f") if primary else ("323432" if state=="normal" else "51514b"))
		if state=="focus":
			bg.bg_color=Color.TRANSPARENT; bg.set_border_width_all(1); bg.border_color=Color(PAPER)
		b.add_theme_stylebox_override(state,bg)
	for field in ["font_color","font_pressed_color","font_hover_color","font_focus_color"]:
		b.add_theme_color_override(field,Color("171b1a" if primary else PAPER))
	b.pressed.connect(action); line.add_child(b); return b

static func equip(c,item: String):
	c.close_panel()
	c.request("equip_item",item)

static func confirm(c):
	c.close_panel()
	c.request("five_act",c.public.five_day.event+"/cache","bath_storage")

static func row_view(box,list: Control,row: Dictionary,height: int):
	var c=box.c; var goods=row.key in box.GOODS
	var wrap=PanelContainer.new()
	var bg=surface("2b2924" if row.amount>0 else "202423" if list.get_child_count()%2 else "1c201f")
	wrap.add_theme_stylebox_override("panel",bg); list.add_child(wrap)
	var line=strip(wrap,height)
	var icon=TextureRect.new(); icon.texture=Catalog.ui_icon("radio" if row.key=="radio" else row.item)
	icon.custom_minimum_size=Vector2(42,32); icon.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE; icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED; line.add_child(icon)
	label(line,row.title,169,18,PAPER)
	label(line,str(row.mine),86,18,PAPER if row.mine>0 else ASH,HORIZONTAL_ALIGNMENT_CENTER)
	label(line,str(row.stock)+("  /  "+str(row.goal) if row.goal>0 else ""),110,18,OCHRE if row.missing else MINT if row.goal>0 else PAPER,HORIZONTAL_ALIGNMENT_CENTER)
	label(line,"   "+row.info,0,16,OCHRE if row.missing or row.amount>0 else MINT if row.goal>0 else ASH)
	if row.mine>0 and (goods or not row.stock):
		var b=button(line,"从包拿出",92,equip.bind(c,row.item))
		b.tooltip_text="拿出"+row.title+"，对准柜子按 E "+("存入整叠" if goods else "存放")
		if row.key=="portable_power" and box.needs_connection(c.public.five_day): b.tooltip_text="拿出便携电源，去厨房接入备用线路"
		b.accessibility_name="拿出"+row.title
	elif row.key=="radio" and row.stock and not c.public.five_day.world.get("reserve",{}).get("radio_cell",false):
		var b=button(line,"装电池",92,c.request.bind("five_reserve","radio",TARGET))
		b.accessibility_name="放置收音机并装入一节独立电池"
	else: label(line,"",92,16,ASH)
	if row.stock>0 and row.key!="radio":
		var b=button(line,"从柜取 1" if goods else "断电取回" if row.key=="portable_power" and row.info=="正在供电" else "取回",100,c.request.bind("five_reserve",("take:" if goods else "gear_take:")+row.key,TARGET))
		b.accessibility_name=("取出一份" if goods else "取回")+row.title
		b.tooltip_text="按 E 取回"+row.title+("，备用供电将中断" if row.key=="portable_power" else "")
	else: label(line,"",100,16,ASH)
	label(line,"",1,16,ASH)

func build(box):
	var c=box.c; var id=c.game.local_player.peer_id; var view=c.public
	var rows=box.manifest(view,id); var dense=rows.size()>8
	var planned=0; var used=0
	for row in rows:
		if row.amount>0: planned+=1
		if row.key in box.GOODS: used+=row.stock
	var bg=surface("151918fb"); bg.border_width_top=3; bg.border_color=Color("d8a263")
	bg.shadow_color=Color(0,0,0,.42); bg.shadow_size=19
	c.panel.add_theme_stylebox_override("panel",bg)
	c.panel.size=Vector2(950,653 if dense else 558)
	c.panel.position=(c.panel.get_parent().size-c.panel.size)*.5
	var list=VBoxContainer.new(); list.add_theme_constant_override("separation",3); c.panel_body.add_child(list)
	var top=strip(list,48)
	label(top,"应急储备",142,30,PAPER)
	label(top,"一楼卫生间    /    %d 人避难"%c.game.players.size(),0,17,ASH)
	label(top,"物资容量    %02d / %d"%[used,box.CAPACITY],166,17,ASH)
	button(top,"收起   F",98,c.close_panel)
	var header=strip(list,32)
	label(header,"    物品",221,16,ASH); label(header,"我携带",86,16,ASH,HORIZONTAL_ALIGNMENT_CENTER)
	label(header,"在柜 / 目标",110,16,ASH,HORIZONTAL_ALIGNMENT_CENTER)
	label(header,"   去向与缺口",0,16,ASH); label(header,"手动存取",214,16,ASH,HORIZONTAL_ALIGNMENT_CENTER)
	for row in rows: row_view(box,list,row,37 if dense else 48)
	var footer=strip(list,66)
	var note=VBoxContainer.new(); note.size_flags_vertical=Control.SIZE_SHRINK_CENTER; note.size_flags_horizontal=Control.SIZE_EXPAND_FILL; footer.add_child(note)
	if planned>0:
		label(note,"按住 E  逐项补缺    /    松手即停",0,19,PAPER)
		var info="按每人两份备好食水，多余的留在身上。"
		if view.five_day.event=="D5-04": info="每人最多留两份食水。多出的随身带，别忘了手电。"
		elif view.five_day.event=="D4-04": info="优先补足两组维修材料，明早井口还要用。"
		label(note,info,0,16,ASH)
		button(footer,"按清单存放　%d 项"%planned,225,box.packing.prepare.bind(box),true)
	else:
		var gap=box.first_gap(view,id); var task=box.w.interaction.primary(TARGET)
		if gap.is_empty() and task.get("id","")=="cache":
			label(note,"已备齐　/　可以核对储备",0,20,MINT)
			label(note,"取回必要物资后，需要重新核对。",0,16,ASH)
			button(footer,"核对储备",225,confirm.bind(c),true)
		else:
			label(note,"选好物品后，对准储备柜按 E。" if gap.is_empty() else gap,0,19,PAPER if gap.is_empty() else OCHRE)
			label(note,"从包拿出后可以整叠存放。取用时每次只领一份。",0,16,ASH)
