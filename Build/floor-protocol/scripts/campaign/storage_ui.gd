extends RefCounted
## Both grids render authoritative stock; only requests may transfer items.
const InventorySkin=preload("res://scripts/campaign/inventory_skin.gd")

static func build(c,station: String,action: String,stock: Dictionary,allowed: Array,capacity: int,title: String):
	var inv=c.campaign_inventory; inv.reconcile()
	c.panel.add_theme_stylebox_override("panel",InventorySkin.slot("panel"))
	c.panel.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	var used=0
	for n in stock.values(): used+=int(n)
	var stored=[]
	for item in stock:
		if int(stock[item])>0: stored.append(item)
	var held=inv.contents(); var items=[]
	for item in inv.order+inv.quick:
		if not item.is_empty() and item in held and item not in items: items.append(item)
	var header=HBoxContainer.new(); c.panel_body.add_child(header)
	var heading=c.label(title,30); heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	InventorySkin.Registry.type(heading,InventorySkin.Registry.DISPLAY,32,InventorySkin.Registry.INK)
	header.add_child(heading)
	var close=preload("res://scripts/field_key.gd").new()
	close.configure("Esc","关上",c.close_panel); header.add_child(close)
	var work=HBoxContainer.new(); work.add_theme_constant_override("separation",32); c.panel_body.add_child(work)
	var status=c.label("",19)
	status.add_theme_color_override("font_color",Color("ffc388"))
	var lines=clampi(ceili(maxi(stored.size(),items.size())/4.0),2,4)
	var area=lines*89
	c.panel.size.y=239+area+(175 if station=="cabinet_housea_tools" and c.five_day.enabled() else 0)
	c.panel.position.y=(c.panel.get_parent().size.y-c.panel.size.y)*.5
	var left=column(c,work,area,"取出   →        %d / %d"%[used,capacity])
	var right=column(c,work,area,"←   存入        随身背包")
	grid(c,stored,stock,allowed,station,action,"take",used<capacity,left,status)
	grid(c,items,held,allowed,station,action,"store",used<capacity,right,status)
	c.panel_body.add_child(status)
	InventorySkin.apply(c.panel)

static func column(c,work: HBoxContainer,area: int,title: String):
	var col=VBoxContainer.new(); col.size_flags_horizontal=Control.SIZE_EXPAND_FILL; work.add_child(col)
	var heading=c.label(title,20); heading.add_theme_color_override("font_color",InventorySkin.Registry.WARM); col.add_child(heading)
	var scroll=ScrollContainer.new(); scroll.custom_minimum_size.y=area; scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus=true; col.add_child(scroll)
	var grid=GridContainer.new(); grid.columns=4; grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation",8); grid.add_theme_constant_override("v_separation",8)
	scroll.add_child(grid)
	return grid

static func grid(c,items: Array,counts: Dictionary,allowed: Array,station: String,action: String,mode: String,has_room: bool,parent: GridContainer,status: Label):
	var count=maxi(4,ceili(items.size()/4.0)*4)
	for i in range(count):
		var item=items[i] if i<items.size() else ""
		var slot=c.campaign_inventory.make_slot(item,int(counts.get(item,0)),i,"storage",Vector2(72,81)); slot.size_flags_horizontal=Control.SIZE_EXPAND_FILL; parent.add_child(slot)
		var enabled=not item.is_empty() and item in allowed
		if mode=="store": enabled=enabled and has_room and int(c.public.supplies.get(item,0))>0
		else: enabled=enabled and int(c.public.supplies.get(item,0))<12
		slot.disabled=not enabled
		if item.is_empty(): continue
		var label=c.campaign_inventory.item_title(item)
		var move="取出" if mode=="take" else "存入"
		var reason="不适合存放在这里" if item not in allowed else "随身已满" if mode=="take" else "没有空位" if not has_room else "这件物品不能存入"
		var prompt=move+"   "+label+"  × 1" if enabled else label+"    /    "+reason
		slot.accessibility_name=prompt
		slot.tooltip_text=""
		slot.mouse_entered.connect(func(): status.text=prompt)
		slot.focus_entered.connect(func(): status.text=prompt)
		if enabled:
			slot.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
			if status.text.is_empty(): status.text=prompt
		else: slot.item_image.modulate=Color(1,1,1,.42)
		slot.pressed.connect(c.request.bind(action,mode+":"+item,station))
