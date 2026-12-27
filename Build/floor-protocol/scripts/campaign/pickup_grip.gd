extends Control
## One contextual shortcut, never a second inventory. Only the authoritative
## equipment change turns the amber key into a check.
const Ink=preload("res://scripts/registry_skin.gd")
const LIFE=5400
const SETTLE=780
const GOLD=Color("ffbf83")
const MINT=Color("95dfc3")
var item=""
var title=""
var art: Texture2D
var quantity=1
var elapsed=0
var last_tick=0
var ready_once=false
var raised=false
var requested=false

func _init():
	name="PickupGrip"
	mouse_filter=MOUSE_FILTER_IGNORE
	hide()

func offer(entry: Dictionary,label: String,icon: Texture2D,now: int):
	hide()
	item=entry.key; title=label; art=icon; quantity=int(entry.count)
	elapsed=0; last_tick=now; ready_once=false; raised=false; requested=false
	set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	size=Vector2(292,96)
	offset_top=-50; offset_bottom=46

func clear():
	hide(); item=""; art=null

static func allowed(c) -> bool:
	var p=c.game.local_player
	return c.active and not c.failure and not c.paused and not c.panel.visible and not c.game.ui_block and c.game.pointer.gameplay() and c.actions.talking.is_empty() and not c.actions.mandatory() and is_instance_valid(p) and not (p.hidden or p.downed or p.captured or p.monitor or p.traversing) and p.revive_target==0 and p.hold_key.is_empty() and not c.nutrition_view.effects.has(p.peer_id)

func refresh(c,now: int):
	if item.is_empty(): return
	var p=c.game.local_player
	if not is_instance_valid(p) or p.downed or p.captured or p.hidden or not c.active or c.failure:
		clear(); return
	# A guest can see the addressed receipt just before the ownership snapshot.
	# Never expose an action until both have arrived.
	if not p.inventory.available(item,p):
		if ready_once or now-last_tick>1400: clear()
		return
	ready_once=true
	var delta=now-last_tick; last_tick=now
	if p.inventory.equipped==item:
		if not raised: raised=true; elapsed=0
	elif raised:
		clear(); return
	if not allowed(c):
		hide(); return
	if visible: elapsed+=delta
	var lifetime=SETTLE if raised else LIFE
	if elapsed>=lifetime:
		clear(); return
	show()
	var enter=1.0 if raised else smoothstep(0,175,elapsed)
	modulate.a=enter*smoothstep(0,200,lifetime-elapsed)
	offset_right=-32+18*(1-enter); offset_left=offset_right-292
	queue_redraw()

func input(c,event: InputEvent) -> bool:
	if not visible or raised or requested or not event is InputEventKey or not event.pressed or event.echo: return false
	if (event.physical_keycode if event.physical_keycode else event.keycode)!=KEY_T: return false
	if not allowed(c) or elapsed+Time.get_ticks_msec()-last_tick>=LIFE: return false
	var p=c.game.local_player
	if p.inventory.equipped==item or not p.inventory.available(item,p): return false
	if item=="parcel" and c.public.get("five_day",{}).get("event")=="D1-02" and c.five_day.counter_pickup.on_pan(c.five_day):
		c.five_day.counter_pickup.draw(c.five_day)
		return true
	requested=true
	c.campaign_inventory.equip(item)
	return true

func _draw():
	var accent=MINT if raised else GOLD
	var dark=Color("121619")
	draw_rect(Rect2(0,0,292,96),Color("101418ed"))
	draw_rect(Rect2(0,0,292,1),Color("ffffff35"))
	draw_rect(Rect2(0,0,3,96),accent)
	draw_rect(Rect2(12,10,76,76),Color("ffffff0b"))
	for x in [13,87]:
		for y in [11,85]:
			draw_polyline(PackedVector2Array([Vector2(x+signi(50-x)*8,y),Vector2(x,y),Vector2(x,y+signi(48-y)*8)]),Color("fff1d559"),1)
	if art:
		var extent=art.get_size()
		extent*=68.0/maxf(extent.x,extent.y)
		draw_texture_rect(art,Rect2(Vector2(50,48)-extent*.5,extent),false)
	var pt=19 if title.length()<=7 else 16
	draw_string(Ink.BODY,Vector2(103,35),title,HORIZONTAL_ALIGNMENT_LEFT,174,pt,Ink.INK)
	if quantity>1: draw_string(Ink.INDEX,Vector2(67,81),"×"+str(quantity),HORIZONTAL_ALIGNMENT_LEFT,-1,16,accent)
	if raised:
		draw_polyline(PackedVector2Array([Vector2(106,63),Vector2(113,70),Vector2(128,54)]),accent,3,true)
	elif not requested:
		draw_rect(Rect2(103,48,28,28),accent)
		draw_string(Ink.INDEX,Vector2(103,69),"T",HORIZONTAL_ALIGNMENT_CENTER,28,19,dark)
	var verb="抱起包裹" if item=="parcel" else "拿在手里"
	draw_string(Ink.BODY,Vector2(141,69),"已拿起" if raised else ("拿取中" if requested else verb),HORIZONTAL_ALIGNMENT_LEFT,-1,16,accent)
	if not raised: draw_rect(Rect2(3,94,289*(1.0-float(elapsed)/LIFE),2),GOLD)
