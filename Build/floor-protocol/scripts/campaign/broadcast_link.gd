extends Button
## A live thumbnail, not another player. The emergency carrier remains
## available when the news app has no internet edition to download.
const Glass=preload("res://scripts/campaign/phone_glass_theme.gd")
const Ink=preload("res://scripts/registry_skin.gd")
var tv
var seconds=-1
var on_air=false

static func mount(phone):
	var c=phone.c
	if not c.five_day.enabled() or c.public.five_day.event!="D5-01" or not c.public.five_day.world.has("broadcast"): return
	var card=new()
	card.tv=c.five_day.tv
	card.name="EmergencyBroadcast"
	card.custom_minimum_size.y=78
	card.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	card.add_theme_stylebox_override("normal",Glass.plate(Color("172534f5"),17))
	card.add_theme_stylebox_override("hover",Glass.plate(Color("304658"),17))
	card.add_theme_stylebox_override("pressed",Glass.plate(Color("0d1925"),17))
	card.add_theme_stylebox_override("disabled",Glass.plate(Color("222934"),17))
	card.pressed.connect(card.tv.watch_phone)
	c.panel_body.add_child(card)
	card.refresh()

func _process(_delta):
	if is_visible_in_tree(): refresh()

func refresh():
	var f=tv.c.public.five_day
	if not f.world.has("broadcast") or not is_instance_valid(tv.viewport):
		hide(); return
	var live=tv.live()
	var left=maxi(0,ceili(tv.LEAD+tv.duration()-float(f.world.broadcast.elapsed)))
	var blocked=live and not tv.can_receive()
	if left==seconds and live==on_air and blocked==disabled: return
	seconds=left
	on_air=live
	disabled=blocked
	accessibility_name="应急直播 · 关闭飞行模式后收看" if blocked else "看应急直播" if live else "电视回放"
	queue_redraw()

func _draw():
	var frame=Rect2(12,9,80,60)
	if disabled: draw_rect(frame,Color("111922"))
	else: draw_texture_rect(tv.viewport.get_texture() if on_air else tv.SIGNOFF,frame,false)
	var accent=Color("ff8c76") if on_air else Color("a7d9d0")
	draw_string(Glass.emphasis(),Vector2(107,33),"国家应急广播",HORIZONTAL_ALIGNMENT_LEFT,-1,20,Glass.INK)
	var detail="关闭飞行模式后收看" if disabled else "多机位直播   %02d:%02d"%[seconds/60,seconds%60] if on_air else "回放  ·  编号与完整规则"
	draw_circle(Vector2(111,55),4,accent)
	draw_string(Ink.BODY,Vector2(123,61),detail,HORIZONTAL_ALIGNMENT_LEFT,-1,16,accent)
	if disabled: return
	var at=Vector2(size.x-37,39)
	draw_circle(at,20,accent)
	draw_colored_polygon(PackedVector2Array([at+Vector2(-5,-9),at+Vector2(10,0),at+Vector2(-5,9)]),Color("12202b"))
