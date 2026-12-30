extends Panel
## The left-hand manifest always remains readable, even from another
## street. The right side is the current player's bag, never team stock.
const Bay=preload("res://scripts/campaign/fleet_load.gd")
const Freight=preload("res://scripts/campaign/fleet_logistics.gd")
const Items=preload("res://scripts/campaign/item_catalog.gd")
const Deck=preload("res://scripts/campaign/drone_hud.gd")
const MINT=Deck.Mint
const PALE=Deck.Pale
var signature=[]
var columns=[]
var instruction: Label
var explanation=""

func label_at(parent: Control,text: String,at: Vector2,extent: Vector2,point: int,tone: Color,align=HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var line=Label.new()
	line.text=text; line.position=at; line.size=extent
	line.add_theme_font_size_override("font_size",point); line.add_theme_color_override("font_color",tone)
	line.vertical_alignment=VERTICAL_ALIGNMENT_CENTER; line.horizontal_alignment=align
	line.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS; line.mouse_filter=MOUSE_FILTER_IGNORE
	parent.add_child(line)
	return line

func slot(hud,root: Control,item: String,count: int,operations: Array,rev: int):
	var card=Panel.new()
	card.name="Slot_"+item
	card.custom_minimum_size=Vector2(0,76); card.size_flags_horizontal=SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel",Deck.box(Color("182e38"),11))
	root.add_child(card)
	var icon=TextureRect.new()
	icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.position=Vector2(12,14); icon.size=Vector2(48,48)
	icon.texture=Items.ui_icon(item); icon.mouse_filter=MOUSE_FILTER_IGNORE
	card.add_child(icon)
	var title=Items.title(item)
	label_at(card,title+"  ×"+str(count),Vector2(71,9),Vector2(189,30),17,Deck.White).tooltip_text=title
	label_at(card,Bay.kg(Bay.GRAMS[item])+" kg / 件",Vector2(71,40),Vector2(180,24),15,PALE)
	var x=414
	for op in operations:
		x-=80
		var b=hud.button(card,"Freight_"+op[0]+"_"+item,"",op[1],op[2]+title,Vector2(72,42),hud.command.bind("freight","%s:%s:%d"%[op[0],item,rev]),op[0] in ["load","take"])
		b.position=Vector2(x,17)
		b.add_theme_font_size_override("font_size",16)
		if op[0]=="full":
			b.disabled=true; b.mouse_default_cursor_shape=CURSOR_ARROW
			b.add_theme_color_override("font_disabled_color",Deck.Amber)

func column(x: int,title: String,tone: Color) -> VBoxContainer:
	label_at(self,title,Vector2(x,80),Vector2(428,32),18,tone)
	var scroller=ScrollContainer.new()
	scroller.position=Vector2(x,122); scroller.size=Vector2(435,333)
	scroller.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroller); columns.append(scroller)
	var stack=VBoxContainer.new(); stack.size_flags_horizontal=SIZE_EXPAND_FILL
	stack.add_theme_constant_override("separation",8)
	scroller.add_child(stack)
	return stack

func refresh(hud,c,info: Dictionary):
	var data=c.public
	var p=c.game.local_player
	var near=info.near
	var dog=info.model==Bay.BOT
	var remote=dog and info.locked=="" and Freight.remote(c,data,p.peer_id)
	var target=Freight.pickup(c,data,p) if remote else ""
	var picked=data.physical_items.ground[target].item if target!="" else ""
	var rev=Bay.revision(data)
	var bag=data.physical_items.bags.get(data.physical_items.members.get(str(p.peer_id),""),{})
	var goods={}
	for item in Bay.GOODS:
		if int(bag.get(item,0))>0: goods[item]=int(bag[item])
	var next=[rev,info.key,info.manifest,info.locked,near,remote,picked,goods]
	if signature==next:
		instruction.text=hud.note if hud.note_time>0. else explanation
		return
	signature=next
	var positions=[]
	for col in columns: positions.append(col.scroll_vertical)
	columns.clear()
	for child in get_children():
		remove_child(child); child.queue_free()
	size=Vector2(950,544); name="FleetManifest"
	add_theme_stylebox_override("panel",Deck.box(Color("091b25fc"),20,Color("44606c")))
	label_at(self,info.name+"   /   货舱",Vector2(30,21),Vector2(402,42),24,Deck.White)
	var weight=Bay.payload(info.model,info.mass)
	var amount=info.rows.size() if not info.rows.is_empty() else info.manifest.size()
	var text="载重  %s      %d / %d 件"%[weight,amount,Bay.SLOTS[info.model]]
	label_at(self,text,Vector2(444,23),Vector2(400,36),18,MINT,HORIZONTAL_ALIGNMENT_RIGHT)
	hud.button(self,"Dismiss","close","","关闭货舱",Vector2(42,42),hud.menu.bind("")).position=Vector2(885,19)
	var left=column(30,"在运货物",MINT)
	var right=column(488,"我的背包",PALE)
	var actions=[]
	if remote: actions.append(["drop","放下","放在机器狗旁："])
	if near: actions.append(["take","收取","收到我的背包："])
	for item in info.manifest: slot(hud,left,item,info.manifest[item],actions,rev)
	if info.manifest.is_empty(): label_at(left,"暂无货物",Vector2.ZERO,Vector2(420,74),17,PALE,HORIZONTAL_ALIGNMENT_CENTER)
	for item in goods:
		var opts=[]
		if near:
			opts.append(["load","装载","装一件："] if Bay.fits(info.model,info.rows,item) else ["full","已满","件数或载重不足："])
		slot(hud,right,item,goods[item],opts,rev)
	if goods.is_empty(): label_at(right,"没有可托运的物品",Vector2.ZERO,Vector2(420,74),17,PALE,HORIZONTAL_ALIGNMENT_CENTER)
	for i in positions.size(): columns[i].set_deferred("scroll_vertical",positions[i])
	var hint=info.locked
	if hint=="":
		hint="每次交接 1 件，队友也可以到设备旁收取。" if near else "走到设备旁，即可与背包交接。"
		if remote: hint+="  机器狗可夹取前方一米内的物品。"
	explanation=hint
	instruction=label_at(self,hud.note if hud.note_time>0. else hint,Vector2(32,472),Vector2(645,46),16,PALE)
	if picked!="" and Bay.fits(info.model,info.rows,picked):
		hud.button(self,"RobotPick","cargo","夹取"+Items.title(picked),"夹取前方货物",Vector2(238,48),hud.command.bind("freight","pick:%s:%d"%[picked,rev]),true).position=Vector2(682,472)
