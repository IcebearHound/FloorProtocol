extends Control
## One detent previews a stack, not its Use action. A fast spin makes one
## equip request for the final stack. The host still owns hand and stock.
const Type=preload("res://scripts/registry_skin.gd")
const Item=preload("res://scripts/campaign/inventory_slot.gd")
const SETTLE=112
const FADE=1040
const SLIDE=85
const HUB=Vector2(214,210)
const INNER=119.
const OUTER=205.
const TRACK=(INNER+OUTER)*.5
const RADIUS=TRACK+1.
const AMBER=Color("ffca88")
const MINT=Color("93dccc")
# The archive viewer owns the wheel when aimed at the live negative.
# A phone has its own key; a quest item can be pocketed without dropping it.
const NIGHT=["flashlight","fuse","case","aid","detector","lure","battery","tapes","tool","powerbank"]
const SUGGESTED=["flashlight","repair_pliers","powerbank","bandage","aid","medicine","water","bread","food","paper_map"]+preload("res://scripts/campaign/food_catalog.gd").PACKAGED
var detents=[]
# Visible entries include the fixed Tab shortcut; detents are equip targets only.
var arc_items=[]
var bindings=[]
var amounts={}
var icons={}
var cursor=0.
var slide_from=0.
var target=0.
var choice=""
var origin=""
var title=""
var caption=""
var deadline=0
var hide_at=0
var fraction=0.

func _init():
	name="FieldBelt"
	mouse_filter=MOUSE_FILTER_IGNORE
	focus_mode=FOCUS_NONE
	hide()

func mount(screen: Control):
	screen.add_child(self)
	set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT)
	# Centred over the six-slot rail, outside the footer and its prompts.
	offset_left=-240-HUB.x; offset_right=-240+HUB.x
	offset_top=-134-HUB.y-6; offset_bottom=-134

static func ring(quick: Array,stock: Dictionary,night:=false) -> Array:
	# The automatic plan shortcut alone shouldn't hide the usual tools.
	# Other numbered choices still replace the suggested kit.
	var items=["none"]
	for key in quick:
		if key not in ["","phone"] and int(stock.get(key,0))>0 and key not in items: items.append(key)
	if items.size()==1 or (not night and items==["none","blueprint"] and quick[0]=="blueprint"):
		for key in (NIGHT if night else SUGGESTED):
			if int(stock.get(key,0))>0:
				items.append(key)
				if not night and items.size()==7: break
	return items

static func next(items: Array,from: String,step: int) -> String:
	var start=items.find(from)
	if start<0: start=0
	return items[posmod(start+step,items.size())]

static func allowed(c,p) -> bool:
	if not c.enabled or c.game.phase!="playing" or not is_instance_valid(p): return false
	if c.game.ui_block or c.paused or c.failure or c.panel.visible or not c.game.pointer.gameplay() or not c.actions.talking.is_empty() or not c.camera_install.key.is_empty(): return false
	if p.hidden or p.captured or p.downed or p.traversing or p.monitor or p.lift_riding or p.revive_target!=0 or p.inventory.bag_open: return false
	if p.inventory.busy(p) and p.inventory.action not in ["bag","equip"]: return false
	if not c.active:
		var g=c.game
		if not g.guidance.campaign_facility() or g.hud.grabbed() or g.hud.rules_visible or g.hud.backpack.visible or g.hud.modal!="": return false
		if g.speech.is_open() or g.reception.talking or g.field_devices.inspecting() or g.field_devices.pulling(): return false
		return p.turn_phase>=1. and p.hold_key.is_empty() and not Input.is_action_pressed("interact") and p.death_until<=g.state.elapsed
	if c.public.get("stage","")!="home": return false
	if p.carrying_cargo() or c.Household.carrying(c.public,p.peer_id) or c.nutrition_view.effects.has(p.peer_id) or c.rides.riders.has(p.peer_id): return false
	if c.life_view.sleeping or c.game.speech.is_open() or c.survival.close_call.visible or not c.furniture.session(p.peer_id).is_empty(): return false
	var f=c.public.get("five_day",{})
	if f.is_empty() or f.get("event","")=="D5-06" or c.five_day.pizza.seated(p.peer_id) or c.five_day.medical_care.rest.sleeping() or c.five_day.preparation.reserve.packing.active(): return false
	if c.fence_vault.sessions.has(p.peer_id) or not c.five_day.camp.operating(p.peer_id).is_empty(): return false
	# Saved holds keep interrupted progress and its owner even after a reload.
	# Only the live local attempt occupies the hand; it clears on key release.
	return c.five_day.local_hold.is_empty()

func turn(inv,event: InputEventMouseButton,now: int) -> bool:
	if not event.pressed or event.alt_pressed or event.ctrl_pressed or event.meta_pressed or event.shift_pressed: return false
	var step=1 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1
	return advance(inv,-step if inv.c.game.reverse_belt else step,event.factor if event.factor>0. else 1.,now)

func advance(inv,step: int,clicks: float,now: int) -> bool:
	var p=inv.c.game.local_player
	if not allowed(inv.c,p) or not inv.inventory_ready(): return false
	var stock=inv.contents()
	var items=ring(inv.quick,stock,not inv.c.active)
	if items.size()<2: return false
	fraction=clampf(fraction+step*clicks,-4.,4.)
	var ticks=int(fraction)
	if ticks==0: return true
	fraction-=ticks
	origin=p.inventory.equipped
	var continuing=visible and (deadline>0 or now<hide_at-620) and items==detents
	choice=next(items,choice if continuing else origin,ticks)
	preview(inv,items,stock,continuing)
	deadline=now+SETTLE; hide_at=now+FADE
	modulate.a=1.
	show(); queue_redraw()
	inv.c.game.sound.ui("tab",&"inventory")
	return true

static func display_order(items: Array,quick: Array,stock: Dictionary) -> Array:
	var shown=items.duplicate()
	if "phone" in quick and stock.get("phone",0)>0:
		var index=1
		for key in quick:
			if key=="phone": break
			if key in items: index=items.find(key)+1
		shown.insert(index,"phone")
	return shown

static func angle_at(index: int,count: int) -> float:
	return PI+PI*(index+.5)/count

func preview(inv,items: Array,stock: Dictionary,animate: bool):
	detents=items
	bindings=inv.quick.duplicate()
	amounts=stock.duplicate()
	arc_items=display_order(items,bindings,amounts)
	icons.clear()
	for key in arc_items:
		if key!="none": icons[key]=inv.item_icon(key)
	target=angle_at(arc_items.find(choice),arc_items.size())
	# On wrapping from one end to the other, don't sweep over unrelated items.
	if not animate or absf(cursor-target)>PI*.5: cursor=target
	slide_from=cursor
	var slot=bindings.find(choice)
	title="空手" if choice=="none" else Item.TAGS.get(choice,inv.item_title(choice))
	caption="收起手中物品" if choice=="none" else ("快捷格 %d"%(slot+1) if slot>=0 else "主袋")
	if amounts.get(choice,0)>1: caption+="    × %d"%amounts[choice]
	accessibility_name=title+" · "+caption

func input_during_turn(inv,event: InputEvent) -> bool:
	if not visible: return false
	if inv.c.game.ui_block or inv.c.panel.visible:
		cancel(); return false
	var item_action=false
	if event is InputEventKey and event.pressed and not event.echo:
		var code=event.physical_keycode if event.physical_keycode else event.keycode
		if code==KEY_N and not inv.c.active: return false
		if code==KEY_ESCAPE and deadline:
			cancel(); return true
		# E can pass the held item to a teammate, put a whole stack into
		# storage or connect a bank. Never do that with the previous hand.
		item_action=code in [KEY_T,KEY_G] or (code==KEY_E and inv.c.active and choice!=origin)
	elif event is InputEventMouseButton and event.pressed:
		# At home the left button operates scenery, not the item in hand.
		item_action=event.button_index==MOUSE_BUTTON_RIGHT or (not inv.c.active and event.button_index==MOUSE_BUTTON_LEFT)
	if item_action:
		# Confirm the preview once. While a guest waits for the host's
		# equip snapshot, never send a use/drop for the previous stack.
		var p=inv.c.game.local_player
		if deadline or (choice!=origin and is_instance_valid(p) and p.inventory.equipped==origin):
			tick(inv,Time.get_ticks_msec(),true)
			return true
	interrupt(event)
	return false

func interrupt(event: InputEvent):
	if not visible: return
	if event is InputEventKey and event.pressed and not event.echo:
		var code=event.physical_keycode if event.physical_keycode else event.keycode
		if code not in [KEY_W,KEY_A,KEY_S,KEY_D,KEY_SHIFT,KEY_CTRL]: cancel()
	elif event is InputEventMouseButton and event.pressed and event.button_index not in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		cancel()

func cancel():
	deadline=0; hide_at=0; fraction=0.; choice=""
	hide()

func tick(inv,now: int,confirm:=false):
	if not visible: return
	var p=inv.c.game.local_player
	if now>=hide_at or not allowed(inv.c,p):
		cancel(); return
	if inv.quick!=bindings or inv.cached_contents!=amounts:
		var items=ring(inv.quick,inv.cached_contents,not inv.c.active)
		if items.size()<2 or choice not in items:
			cancel(); return
		preview(inv,items,inv.cached_contents,false)
		queue_redraw()
	if deadline:
		if p.inventory.equipped!=origin:
			cancel(); return
		if cursor!=target:
			var progress=smoothstep(0.,SLIDE,now-(deadline-SETTLE))
			cursor=lerpf(slide_from,target,progress)
			queue_redraw()
		if confirm or now>=deadline:
			cursor=target; deadline=0
			if choice!=origin:
				if choice!="none" and not p.inventory.available(choice,p):
					cancel(); return
				inv.equip(choice)
			queue_redraw()
	elif p.inventory.equipped!=choice and (p.inventory.equipped!=origin or now>hide_at-490):
		cancel(); return
	modulate.a=smoothstep(0.,223.,hide_at-now)

func _draw():
	if choice not in arc_items: return
	var tone=AMBER if deadline else MINT
	var count=arc_items.size()
	var step=PI/count
	# The smoked dial has a flat lower edge. Keep all art upright as the
	# brass pointer travels; the positions remain a map of the actual belt.
	var plate=PackedVector2Array()
	for i in 81: plate.append(HUB+Vector2.from_angle(PI+PI*i/80.)*OUTER)
	draw_colored_polygon(plate,Color("091419e8"))
	draw_arc(HUB,TRACK,PI,TAU,81,Color("18282dd9"),OUTER-INNER,true)
	draw_arc(HUB,OUTER,PI,TAU,81,Color("bacfcc73"),1.5,true)
	draw_arc(HUB,INNER,PI,TAU,65,Color("9ab8bb59"),1.,true)
	draw_line(HUB+Vector2.LEFT*OUTER,HUB+Vector2.RIGHT*OUTER,Color("bccac960"),1.5,true)
	for i in range(1,count):
		var ray=Vector2.from_angle(PI+i*step)
		draw_line(HUB+ray*(INNER+2.),HUB+ray*(OUTER-2.),Color("acbec748"),1.,true)
	var span=step*.5-.009
	draw_arc(HUB,TRACK,target-span,target+span,32,Color(tone,.17),OUTER-INNER,true)
	draw_arc(HUB,OUTER,cursor-span,cursor+span,32,tone,4.,true)
	var normal=Vector2.from_angle(cursor)
	var pin=HUB+normal*(INNER-1.)
	var wing=normal.orthogonal()*6.
	draw_colored_polygon([pin+wing,pin-wing,pin-normal*8.],tone)
	# A full night kit has tighter spacing than the six numbered pockets.
	var side=minf(46.,RADIUS*1.6*sin(step*.5))
	for i in count:
		var key=arc_items[i]
		var ray=Vector2.from_angle(angle_at(i,count))
		var active=key==choice
		var ink=tone if active else Color("d6dfdf")
		var tint=Color.WHITE if active else Color("e2eaeaf2")
		if key=="phone": tint.a=.6
		draw_item(key,HUB+ray*RADIUS,side*(1.13 if active else 1.),tint)
		var slot=bindings.find(key)
		if slot>=0:
			var badge=(HUB+ray*194.).round()
			draw_circle(badge,9.,ink if active else Color("0a161be0"),true,-1.,true)
			draw_string(Type.INDEX,badge+Vector2(-9,5),str(slot+1),HORIZONTAL_ALIGNMENT_CENTER,18,14,Color("0a181b") if active else ink)
		var qty=int(amounts.get(key,0))
		if key=="phone" or qty>1:
			var text="Tab" if key=="phone" else "×"+str(qty)
			var at=(HUB+ray*131.).round()
			draw_string(Type.INDEX,at+Vector2(-19,5),text,HORIZONTAL_ALIGNMENT_CENTER,38,15,ink)
	draw_item(choice,HUB+Vector2(0,-77),56.,Color.WHITE)
	draw_string(Type.BODY,HUB+Vector2(-98,-27),title,HORIZONTAL_ALIGNMENT_CENTER,196,21,Type.INK)
	draw_string(Type.BODY,HUB+Vector2(-105,-6),caption,HORIZONTAL_ALIGNMENT_CENTER,210,15,tone)

func draw_item(key: String,at: Vector2,side: float,tint: Color):
	if key=="none":
		draw_circle(at,side*.32,tint,false,2.,true)
		var slash=Vector2(1,-1)*side*.226
		draw_line(at-slash,at+slash,tint,2.,true)
		return
	var icon=icons[key]
	if icon:
		var extent=icon.get_size()
		extent*=side/maxf(extent.x,extent.y)
		draw_texture_rect(icon,Rect2((at-extent*.5).round(),extent),false,tint)
	else:
		draw_string(Type.BODY,at+Vector2(-side*.5,6),str(Item.TAGS.get(key,key)).left(2),HORIZONTAL_ALIGNMENT_CENTER,side,16,tint)
