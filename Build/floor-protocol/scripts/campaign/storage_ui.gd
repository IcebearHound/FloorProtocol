extends RefCounted
## A physical place on the left, stacks carried by this player on the right.
## The grids issue one request; only an authoritative inventory rebuild moves
## anything. The dark strip between them stays clear of click targets.
const RackSkin=preload("res://scripts/campaign/inventory_skin.gd")
const Ink=RackSkin.Registry
const MINT=Color("94cebc")
const GOLD=Color("f5ba80")
const ROW=80
const GAP=6

class Meter extends Control:
	var title: String
	var used: int
	var capacity: int
	var cold: bool
	var mains: bool

	func _draw():
		var tint=GOLD if used==capacity else MINT
		# A cut metal badge on the cabinet and a lit divider on the cooler.
		var k=Rect2(2,6,32,43)
		draw_rect(k,Color("2c394c")); draw_rect(k,tint,false,1.6)
		if cold:
			draw_line(Vector2(3,21),Vector2(34,21),tint,2.)
			for y in [10,26]: draw_rect(Rect2(26,y,3,9),tint)
			draw_circle(Vector2(12,13),2.7,MINT if mains else Ink.RED,true,-1.,true)
		else:
			draw_rect(Rect2(17,7,2,42),tint)
			for x in [11,22]: draw_rect(Rect2(x,23,3,10),tint)
		draw_string(Ink.DISPLAY,Vector2(51,29),title,HORIZONTAL_ALIGNMENT_LEFT,size.x-123,26,Ink.INK)
		draw_string(Ink.INDEX,Vector2(size.x-74,28),"%02d / %02d"%[used,capacity],HORIZONTAL_ALIGNMENT_RIGHT,72,20,tint)
		var unit=(size.x-50.)/capacity
		for i in capacity:
			draw_rect(Rect2(51+i*unit,41,unit-4.,5),tint if i<used else Color("4d5c72"))

class Transfer extends Control:
	var take=true
	var enabled=false
	var label=""
	var status=""
	func point(direction: bool,available: bool,caption: String,reason: String):
		take=direction; enabled=available; label=caption; status=reason; queue_redraw()
	func _draw():
		var tint=MINT if take else GOLD
		var sign=1 if take else -1
		if not enabled: tint=Ink.MUTED
		draw_rect(Rect2(0,0,size.x,49),Color("233042"))
		draw_rect(Rect2(0,0,3,49),tint)
		if enabled:
			var head=Vector2(31+sign*11,25)
			draw_line(head-Vector2(sign*22,0),head,tint,2.5,true)
			for s in [-1,1]: draw_line(head-Vector2(sign*7,s*7),head,tint,2.5,true)
		else: draw_rect(Rect2(22,24,17,2),tint)
		draw_string(Ink.BODY,Vector2(58,31),status,HORIZONTAL_ALIGNMENT_LEFT,163,18,tint)
		draw_string(Ink.BODY,Vector2(222,31),label,HORIZONTAL_ALIGNMENT_RIGHT,size.x-238,18,Ink.INK)

static func build(c,station: String,action: String,stock: Dictionary,allowed: Array,capacity: int,title: String):
	var inv=c.campaign_inventory
	inv.reconcile()
	var held=inv.contents()
	var bag=[]
	var places=[]
	for item in allowed:
		for j in int(stock.get(item,0)): places.append(item)
		if int(held.get(item,0))>0: bag.append(item)
	var used=places.size()
	var full=used>=capacity
	var b=c.panel_body
	c.panel.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	RackSkin.apply(c.panel)
	var header=HBoxContainer.new(); b.add_child(header)
	var meter=Meter.new()
	meter.name="ColdGauge" if action=="fridge" else "CabinetGauge"
	meter.title=title; meter.capacity=capacity; meter.used=used
	meter.cold=action=="fridge"; meter.mains=c.home_lighting.powered(c.public)
	meter.custom_minimum_size=Vector2(271,55)
	meter.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	meter.accessibility_name="%s  %d / %d"%[title,used,capacity]
	header.add_child(meter)
	var close=preload("res://scripts/field_key.gd").new()
	close.configure("Esc","关上",c.close_panel)
	header.add_child(close)
	var trays=HBoxContainer.new()
	trays.add_theme_constant_override("separation",20); b.add_child(trays)
	var left=tray(trays,"取出",MINT)
	var right=tray(trays,"背包  ·  存入",GOLD)
	var notice=Transfer.new()
	notice.name="Transfer"; notice.custom_minimum_size.y=49; b.add_child(notice)
	var choices=[]
	for take in [true,false]:
		var grid=left if take else right
		var items=places if take else bag
		var cells=capacity if take else maxi(2,ceili(items.size()*.5)*2)
		for i in cells:
			var item=items[i] if i<items.size() else ""
			var slot=inv.make_slot(item,1 if take else int(held.get(item,0)),i,"storage",Vector2(94,ROW),true)
			slot.name=("Take" if take else "Store")+str(i)
			slot.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			slot.tooltip_text=""
			grid.add_child(slot)
			if item.is_empty():
				slot.accessibility_name="空位"
				slot.disabled=true; slot.focus_mode=Control.FOCUS_NONE
				slot.add_theme_stylebox_override("disabled",RackSkin.slot("disabled"))
				continue
			var n=int(c.public.supplies.get(item,0))
			var enabled=n<12 if take else not full and n>0
			var label=inv.item_title(item)
			var move="取出一份" if take else "存入一份"
			if not enabled: move="背包已满" if take else "没有空位" if full else "无法存入"
			slot.accessibility_name=move+"  "+label
			slot.disabled=not enabled
			var indicate=notice.point.bind(take,enabled,label,move)
			slot.mouse_entered.connect(indicate)
			if enabled:
				slot.focus_entered.connect(indicate)
				slot.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
				slot.pressed.connect(c.request.bind(action,("take:" if take else "store:")+item,station))
				choices.append(slot)
				if choices.size()==1: indicate.call()
			else:
				slot.focus_mode=Control.FOCUS_NONE
				slot.item_image.modulate=Color(1,1,1,.47)
	if choices.is_empty():
		notice.point(false,false,"","没有可转移的物品")
	else:
		choices[0].grab_focus.call_deferred()
	# The camera stays on the open door; leave the centre unobstructed.
	var rows=ceili(maxi(capacity,bag.size())*.5)
	var width=546
	var height=76+55+24+40+rows*(ROW+GAP)+49
	var extent=c.panel.get_parent().size
	c.panel.size=Vector2(width,minf(height,extent.y-48))
	c.panel.position=Vector2(extent.x-width-36,roundf((extent.y-c.panel.size.y)*.5))

static func tray(parent: Container,title: String,tint: Color) -> GridContainer:
	var col=VBoxContainer.new(); parent.add_child(col)
	col.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation",6)
	var caption=Label.new()
	Ink.type(caption,Ink.BODY,19,tint)
	caption.text=title; caption.custom_minimum_size.y=30
	col.add_child(caption)
	var grid=GridContainer.new()
	grid.columns=2
	grid.add_theme_constant_override("h_separation",GAP)
	grid.add_theme_constant_override("v_separation",GAP)
	col.add_child(grid)
	return grid
