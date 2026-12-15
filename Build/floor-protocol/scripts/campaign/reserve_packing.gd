extends RefCounted
## A local gesture, never a queued host operation. Each handoff waits for the
## previous host snapshot. Releasing E or losing the box discards the plan.
const Physical=preload("res://scripts/campaign/physical_items.gd")
const TARGET="five_lower_stock"
const REACH_SECONDS=.68
var order=[]
var index=0
var event=""
var phase=""
var clock=0.0
var spent=0.0

func clear():
	order=[]; index=0; event=""; phase=""; clock=0; spent=0

func active() -> bool: return not order.is_empty()

func available(box) -> Array:
	var c=box.c
	return box.manifest(c.public,c.game.local_player.peer_id).filter(func(r): return r.amount>0)

# Directly holding at the latch is an alternative to the full F drawer.
# A tap must not change the equipped item, even before its first handoff.
func hold_at_latch(box) -> bool:
	var c=box.c
	if c.panel.visible or c.failure or c.paused: return false
	clear()
	order=available(box)
	if order.is_empty(): return false
	event=c.public.five_day.event; phase="priming"
	return true

func prepare(box,pressed: bool=false):
	var c=box.c
	if not c.panel.visible or c.modal_key!=TARGET or c.failure or c.paused: return
	clear()
	order=available(box)
	if order.is_empty():
		if pressed and box.w.interaction.primary(TARGET).get("id","")=="cache" and box.first_gap(c.public,c.game.local_player.peer_id).is_empty():
			preload("res://scripts/campaign/reserve_sheet.gd").confirm(c)
		return
	event=c.public.five_day.event
	phase="start" if pressed else "armed"
	c.close_panel()

func input(box,e: InputEvent) -> bool:
	var c=box.c
	if not (e is InputEventKey and not e.echo): return false
	var code=e.physical_keycode if e.physical_keycode else e.keycode
	if c.modal_key==TARGET and c.panel.visible and e.pressed:
		if code==KEY_F: c.close_panel(); return true
		if code in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE,KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN]:
			var b=c.panel_body.get_viewport().gui_get_focus_owner()
			if b is Button and c.panel_body.is_ancestor_of(b):
				if code in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]:
					if not b.disabled: b.pressed.emit()
				else:
					var side={KEY_LEFT:SIDE_LEFT,KEY_RIGHT:SIDE_RIGHT,KEY_UP:SIDE_TOP,KEY_DOWN:SIDE_BOTTOM}[code]
					var next=b.find_valid_focus_neighbor(side)
					if is_instance_valid(next): next.grab_focus()
				return true
		if code==KEY_E: prepare(box,true); return true
	if not active(): return false
	if code in [KEY_F,KEY_ESCAPE] and e.pressed:
		cancel(c)
		if code==KEY_F and c.aim()==TARGET: c.open_panel(TARGET)
		return true
	if code!=KEY_E: return false
	if not e.pressed:
		if phase!="armed": cancel(c)
		return true
	if phase=="armed": phase="start"
	return true

func cancel(c):
	# Never let a cancelled half-drawn stack steal the next E and deposit
	# the whole stack. Also respect a different item the player switched to.
	if phase in ["drawing","placing"] and is_instance_valid(c.game.local_player):
		var p=c.game.local_player
		if p.inventory.equipped==order[index].item and Physical.live(p): c.request("equip_item","none")
	clear()

func tick(box,delta: float):
	if not active(): return
	var c=box.c; var p=c.game.local_player
	if c.failure or c.paused or not Physical.live(p) or c.game.ui_block or not c.actions.talking.is_empty() or not c.game.pointer.gameplay() or c.public.five_day.event!=event or p.revive_target!=0 or p.monitor or p.inventory.bag_open or c.aim()!=TARGET or Physical.peer_target(c,p)>0:
		cancel(c); return
	if phase=="armed": return
	if not Input.is_physical_key_pressed(KEY_E):
		cancel(c); return
	clock+=delta
	if phase=="priming":
		if clock<.18: return
		phase="start"; clock=0.
	if clock>3:
		cancel(c); c.message("没放稳，再开箱试试。"); return
	var row=order[index]
	if phase=="start":
		if p.inventory.busy(p): return
		var fresh=box.line_for(c.public,p.peer_id,row.key)
		if fresh.is_empty() or fresh.amount<=0 or fresh.item!=row.item:
			cancel(c); c.message("箱里的东西变了。按 F 再看看。"); return
		order[index]=fresh
		phase="drawing"; clock=0; spent=0
		if fresh.item!="none" and p.inventory.equipped!=fresh.item: c.request("equip_item",fresh.item)
		return
	if phase=="drawing":
		if row.item!="none" and p.inventory.equipped!=row.item: return
		spent+=delta
		if spent<REACH_SECONDS or p.inventory.busy(p): return
		phase="placing"; clock=0
		c.request("physical_reserve","fill:"+row.key,TARGET)
	if phase=="placing":
		# An increase in shared stock alone could be another player's deposit.
		var s=c.public.five_day.world.reserve
		if row.key=="radio":
			if c.Domestic.radio_location(c.public)!="bathroom" or not s.radio_cell: return
		elif int(Physical.owned(c.public,p.peer_id).get(row.item,0))>=row.mine: return
		preload("res://scripts/world_interaction_audio.gd").play(c,c.targets[TARGET],"cargo_store")
		index+=1
		if index==order.size():
			clear()
			var missing=box.first_gap(c.public,p.peer_id)
			if not missing.is_empty(): c.message(missing,3)
			elif box.w.interaction.primary(TARGET).get("id","")=="cache":
				preload("res://scripts/campaign/reserve_sheet.gd").confirm(c)
		else: phase="start"; clock=0; spent=0

func feedback() -> Dictionary:
	var row=order[index]; var holding=phase!="armed"
	var title="存放"+row.title+"  × "+str(row.amount)
	if row.key=="radio": title=row.info
	var fraction=minf(.96,spent/REACH_SECONDS)
	return {"id":"reserve","source":"packing","kind":"hold","key":"E","title":title,
		"status":"active" if holding else "idle","progress":(index+fraction)/order.size(),
		"tray":order,"index":index,"fraction":fraction}
