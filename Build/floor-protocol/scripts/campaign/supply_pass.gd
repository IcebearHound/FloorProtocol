extends Button
## The pass replaces the patrol caller, then tears down to just the stops
## still needed. Only the reservation uses a connection. A pin never buys.
const Rules=preload("res://scripts/campaign/five_day_rules.gd")
const Ink=preload("res://scripts/registry_skin.gd")
const Catalog=preload("res://scripts/campaign/item_catalog.gd")
const MINT=Color("91e0c7")
const WARM=Color("ffd1a2")
const DEEP=Color("152725")
const PLACES={"food":"饭店","water":"便利店","pickup":"驿站"}
var heading=""
var detail=""
var icon_key=""
var booking=false
var loaves=0
var pin=false

static func mount(phone):
	var c=phone.c
	var f=c.public.five_day
	if not f.done.has("route") or f.failed: return
	var tasks=Rules.tasks(c.public)
	var people=c.game.players.size()
	var pending=Rules.Run.at_desk(c.public,people)
	var row=HBoxContainer.new()
	row.name="SupplyRun"
	row.add_theme_constant_override("separation",6)
	c.panel_body.add_child(row)
	for task in tasks:
		if task.id!="order": continue
		var pass_button=new()
		row.add_child(pass_button)
		pass_button.name="ReserveToday"
		pass_button.booking=true
		pass_button.loaves=pending
		pass_button.disabled=not phone.online()
		pass_button.accessibility_name=task.title
		pass_button.accessibility_description="免费预约机器狗、监控和警报器，今天到驿站借用" if not pass_button.disabled else "联网后可预约"
		if pending>0: pass_button.accessibility_description+="，附林护士留的面包 ×%d"%pending
		pass_button.pressed.connect(c.request.bind("five_phone","D4-02/order","phone_shop"))
		return
	for task in tasks:
		if not PLACES.has(task.id): continue
		if task.id=="food" and Rules.Run.covers_food(c.public,people): continue
		var tile=new()
		var station=c.five_day.physical_key(task.station)
		tile.name="Supply_"+str(task.id)
		tile.heading=PLACES[task.id]
		tile.pin=c.handbook.tracked_event==f.event and c.handbook.tracked_place==station
		if task.id=="pickup":
			tile.icon_key="camera" if f.world.preparation.get("supplement",0)>0 else "spiderbot"
			tile.detail="取件 "+str(f.local_order.number).trim_prefix("LOCAL-")
			if pending>0:
				tile.loaves=pending
				tile.heading="驿站 · 面包×%d"%pending
		else:
			var quote=Rules.Run.quote(c.public,task.id,c.game.players.size(),0)
			if quote.goods.is_empty():
				tile.free()
				continue
			tile.icon_key=quote.goods.keys()[0]
			tile.detail="补货" if quote.goods.size()>1 else Rules.Run.NAMES[tile.icon_key]+"×%d"%quote.goods[tile.icon_key]
			tile.detail+="  ¥%d"%quote.total
		row.add_child(tile)
		tile.accessibility_name="地图追踪："+tile.heading+"　"+tile.detail
		tile.pressed.connect(c.five_day.phone.track.bind(phone.apps,station,str(f.event)))
	row.visible=row.get_child_count()>0

func _init():
	custom_minimum_size.y=104
	size_flags_horizontal=SIZE_EXPAND_FILL
	mouse_default_cursor_shape=CURSOR_POINTING_HAND
	for state in ["normal","hover","pressed","hover_pressed","focus","disabled"]:
		add_theme_stylebox_override(state,StyleBoxEmpty.new())
	flat=true

func artwork(key: String,point: Vector2,extent: float):
	var texture=Catalog.ui_icon(key)
	if texture: draw_texture_rect(texture,Rect2(point-Vector2.ONE*extent*.5,Vector2.ONE*extent),false)

func _draw():
	var hot=not disabled and (is_hovered() or has_focus() or button_pressed)
	var tint=Color("a4afa9") if disabled else MINT if booking or icon_key=="spiderbot" else WARM
	var panel=StyleBoxFlat.new()
	panel.set_corner_radius_all(15)
	panel.set_border_width_all(2 if hot or pin else 1)
	panel.border_color=tint if hot or pin else Color(tint,.4)
	panel.bg_color=Color("162325").lerp(tint,.16 if button_pressed else .10 if hot else .025)
	draw_style_box(panel,Rect2(Vector2.ZERO,size))
	if booking:
		artwork("camera",Vector2(35,42),56)
		artwork("fixed_alarm",Vector2(93,44),53)
		artwork("spiderbot",Vector2(59,62),84)
		if loaves>0: artwork("bread",Vector2(98,71),49)
		draw_string(Ink.BODY,Vector2(124,44),"应急设备包",HORIZONTAL_ALIGNMENT_LEFT,-1,21,Ink.INK)
		draw_string(Ink.BODY,Vector2(124,73),"林护士留的面包 ×%d"%loaves if loaves>0 else "驿站 · 今天取",HORIZONTAL_ALIGNMENT_LEFT,-1,16 if loaves>0 else 17,tint)
		panel.bg_color=tint
		panel.set_corner_radius_all(24)
		draw_style_box(panel,Rect2(size.x-114,28,101,48))
		draw_string(Ink.BODY,Vector2(size.x-114,59),"联网预约" if disabled else "免费预约",HORIZONTAL_ALIGNMENT_CENTER,101,18,DEEP)
		return
	var mid=size.x*.5
	var pos=Vector2(size.x-18,19)
	draw_circle(pos,8,tint)
	draw_colored_polygon(PackedVector2Array([pos+Vector2(-7,4),pos+Vector2(7,4),pos+Vector2(0,13)]),tint)
	draw_circle(pos,3,DEEP)
	if loaves>0:
		artwork(icon_key,Vector2(mid-13,26),51)
		artwork("bread",Vector2(mid+18,34),39)
	else: artwork(icon_key,Vector2(mid,28),53)
	draw_string(Ink.BODY,Vector2(0,70),heading,HORIZONTAL_ALIGNMENT_CENTER,size.x,18,Ink.INK)
	draw_string(Ink.BODY,Vector2(0,94),detail,HORIZONTAL_ALIGNMENT_CENTER,size.x,16,tint)
