extends RefCounted
## Both grids render authoritative stock; only requests may transfer items.
const InventorySkin=preload("res://scripts/campaign/inventory_skin.gd")

static func build(c,station: String,action: String,stock: Dictionary,allowed: Array,capacity: int,title: String):
	var inv=c.campaign_inventory; inv.reconcile()
	c.panel.add_theme_stylebox_override("panel",InventorySkin.slot("panel"))
	c.panel.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	var top=HBoxContainer.new(); c.panel_body.add_child(top)
	var used=0
	for n in stock.values(): used+=int(n)
	var heading=c.label("%s    %s / %s"%[title,used,capacity],26); heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL; top.add_child(heading)
	var close=Button.new(); close.text="关闭"; close.pressed.connect(c.close_panel); top.add_child(close)
	c.paragraph("点击上方物品取出 1 份；点击下方物品存入 1 份。悬停查看名称。")
	var stored=[]
	for item in stock:
		if int(stock[item])>0: stored.append(item)
	grid(c,stored,stock,capacity,allowed,station,action,"take",used<capacity)
	c.heading("随身背包")
	var held=inv.contents(); var items=[]
	for item in inv.order+inv.quick:
		if not item.is_empty() and item in held and item not in items: items.append(item)
	var scroll=ScrollContainer.new(); scroll.custom_minimum_size=Vector2(0,216); scroll.size_flags_horizontal=Control.SIZE_EXPAND_FILL; scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED; c.panel_body.add_child(scroll)
	grid(c,items,held,maxi(24,ceili(items.size()/6.0)*6),allowed,station,action,"store",used<capacity,scroll)
	InventorySkin.apply(c.panel)

static func grid(c,items: Array,counts: Dictionary,count: int,allowed: Array,station: String,action: String,mode: String,has_room: bool,parent: Node=null):
	var grid=GridContainer.new(); grid.columns=6; grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL; grid.add_theme_constant_override("h_separation",8); grid.add_theme_constant_override("v_separation",8)
	(parent if parent!=null else c.panel_body).add_child(grid)
	for i in range(count):
		var item=items[i] if i<items.size() else ""
		var slot=c.campaign_inventory.make_slot(item,int(counts.get(item,0)),i,"storage",Vector2(76,64)); slot.size_flags_horizontal=Control.SIZE_EXPAND_FILL; grid.add_child(slot)
		var enabled=not item.is_empty() and item in allowed
		if mode=="store": enabled=enabled and has_room and int(c.public.supplies.get(item,0))>0
		else: enabled=enabled and int(c.public.supplies.get(item,0))<12
		slot.disabled=not enabled
		if not item.is_empty(): slot.tooltip_text+="\n"+(("点击存入 1" if mode=="store" else "点击取出 1") if enabled else "当前无法存取")
		slot.pressed.connect(c.request.bind(action,mode+":"+item,station))
