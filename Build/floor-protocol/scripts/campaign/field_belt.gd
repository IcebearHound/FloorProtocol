extends Control
## One detent previews a stack, not its Use action. A fast spin makes one
## equip request for the final stack. The host still owns hand and stock.
const Type=preload("res://scripts/registry_skin.gd")
const Ink=preload("res://scripts/campaign/field_ink.gd")
const Item=preload("res://scripts/campaign/inventory_slot.gd")
const SETTLE=112
const FADE=1040
const AMBER=Color("ffca88")
const MINT=Color("93dccc")
# The archive viewer owns the wheel when aimed at the live negative.
# A phone has its own key; a quest item can be pocketed without dropping it.
const NIGHT=["flashlight","fuse","case","aid","detector","lure","battery","tapes","tool","powerbank"]
const SUGGESTED=["flashlight","repair_pliers","powerbank","bandage","aid","medicine","water","bread","food","paper_map"]+preload("res://scripts/campaign/food_catalog.gd").PACKAGED
var detents=[]
var icons=[]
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
	offset_left=-371; offset_right=-52
	offset_top=-209; offset_bottom=-134

static func ring(quick: Array,stock: Dictionary,night:=false) -> Array:
	# A deliberately assigned belt wins. With just the factory Tab slot,
	# offer a few useful objects without editing anyone's saved layout.
	var items=["none"]
	for key in quick:
		if key not in ["","phone"] and int(stock.get(key,0))>0 and key not in items: items.append(key)
	if items.size()==1:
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
	for job in f.get("holds",{}).values():
		if int(job.get("actor",0))==p.peer_id: return false
	return true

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
	var before=choice if visible and (deadline>0 or now<hide_at-620) and items==detents else origin
	detents=items
	choice=next(items,before,ticks)
	icons=[]
	for key in items: icons.append(inv.item_icon(key) if key!="none" else null)
	var slot=inv.quick.find(choice)
	title="空手" if choice=="none" else Item.TAGS.get(choice,inv.item_title(choice))
	caption="收起手中物品" if choice=="none" else ("快捷格 %d"%(slot+1) if slot>=0 else "主袋")
	if int(stock.get(choice,0))>1: caption+="    × %d"%stock[choice]
	accessibility_name=title+" · "+caption
	deadline=now+SETTLE; hide_at=now+FADE
	modulate.a=1.
	show(); queue_redraw()
	inv.c.game.sound.ui("tab",&"inventory")
	return true

func input_during_turn(inv,event: InputEvent) -> bool:
	if not visible: return false
	if event is InputEventKey and event.pressed and not event.echo:
		var code=event.physical_keycode if event.physical_keycode else event.keycode
		if code==KEY_N: return false
		# Never spend or drop an item that has already vanished from
		# the preview. Finish changing the hand; require a fresh edge.
		if deadline and code in [KEY_T,KEY_G]:
			tick(inv,Time.get_ticks_msec(),true)
			return true
	if deadline and event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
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
	if deadline:
		# A phone, a scene action, a teammate or a new key may have taken
		# the hand or moved the stack between the wheel and its last tick.
		if p.inventory.equipped!=origin or choice not in ring(inv.quick,inv.cached_contents,not inv.c.active):
			cancel(); return
		if confirm or now>=deadline:
			deadline=0
			if choice!=origin:
				if choice!="none" and not p.inventory.available(choice,p):
					cancel(); return
				inv.equip(choice)
			queue_redraw()
	elif p.inventory.equipped!=choice and (p.inventory.equipped!=origin or now>hide_at-490):
		cancel(); return
	modulate.a=smoothstep(0.,223.,hide_at-now)

func _draw():
	var current=detents.find(choice)
	if current<0: return
	Ink.shade(self,Rect2(12,10,size.x-24,55))
	draw_rect(Rect2(0,4,size.x,65),Color("0b161bec"))
	var tone=AMBER if deadline else MINT
	draw_rect(Rect2(0,4,3,65),tone)
	var middle=Vector2(70,36)
	for offset in [-1,1,0]:
		if detents.size()==2 and offset==-1: continue
		var index=posmod(current+offset,detents.size())
		var radius=24. if offset==0 else 15.
		var at=middle+Vector2(44*offset,0)
		var color=Color.WHITE if offset==0 else Color("b5c8cc88")
		if offset==0:
			draw_circle(at,27.,Color(tone,.11))
			for side in [-1.,1.]:
				draw_arc(at,27.,side*PI*.5-.56,side*PI*.5+.56,18,tone,1.8,true)
		if icons[index]:
			draw_texture_rect(icons[index],Rect2(at-Vector2.ONE*radius,Vector2.ONE*radius*2.),false,color)
		else:
			draw_circle(at,radius*.55,color,false,1.6,true)
			draw_line(at+Vector2(-1,1)*radius*.39,at+Vector2(1,-1)*radius*.39,color,1.6,true)
	draw_line(Vector2(139,15),Vector2(139,58),Color("e6e4dc3d"))
	draw_string(Type.BODY,Vector2(154,33),title,HORIZONTAL_ALIGNMENT_LEFT,158,19,Type.INK)
	draw_string(Type.BODY,Vector2(154,56),caption,HORIZONTAL_ALIGNMENT_LEFT,158,15,tone)
