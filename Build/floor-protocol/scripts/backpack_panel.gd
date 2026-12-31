extends RefCounted
const FieldInput=preload("res://scripts/field_mouse.gd")

const Caps=preload("res://scripts/pad_caps.gd")
const Items=preload("res://scripts/inventory.gd")
const InventorySkin=preload("res://scripts/campaign/inventory_skin.gd")
const Prompt=preload("res://scripts/field_prompt.gd")
const INK=Color("eee9db")
const DIM=Color("b7bdb0")
const GOLD=Color("efbd78")
const BINDINGS=["Space","Enter","G"]
const ShiftUse=preload("res://scripts/shift_use.gd")
const USE={"flashlight":"开关手电","terminal":"查看监控","badge":"出示证件","tool":"使用工具","detector":"扫描附近","battery":"换电池","aid":"使用急救包","lure":"放置录音机","tapes":"选带回放"}
# Keep the actual catalogue index for saves, storage and the equipped mark.
# The independent shift never issues the story handset or its power bank.
var slots: Array[int]=[]
var pack=preload("res://scripts/facility_pack.gd").new()
var storage_view=preload("res://scripts/storage_panel.gd").new()
var container=""
var storage_seen=-1
var hud
const Inspector=preload("res://scripts/campaign/pack_inspector.gd")
const DETAIL=Rect2(924,266,298,222)
const LENS=Rect2(220,195,1002,580)
const CLOSE=Rect2(1138,116,92,51)
var inspection: Inspector
var visible=false:
	set(value):
		visible=value
		if not visible and is_instance_valid(inspection):
			inspection.hide(); inspection.queue_free(); inspection=null
var selected=0

func close(audible: bool=true):
	if not visible: return
	pack.sync(hud.game,container!="")
	if container!="":
		storage_view.dismiss()
		hud.game.request_action("container_close")
	container=""
	visible=false; hud.game.ui_block=hud.game.phase!="playing" or hud.modal!=""
	if is_instance_valid(hud.game.local_player):
		hud.game.request_action("inventory_bag","close")
	if audible: hud.game.sound.ui("close",&"inventory")
	if audible: hud.game.pointer.resume_from_ui()

func sync_storage():
	var p=hud.game.local_player
	if not is_instance_valid(p): return
	if container!="" and p.storage_key=="": close(false)
	if p.storage_key!="" and p.storage_serial!=storage_seen:
		storage_seen=p.storage_serial
		open(); container=p.storage_key; storage_view.panel=self
		storage_view.present()
	if not visible: return
	if container!="":
		if is_instance_valid(inspection): inspection.hide()
		return
	if not is_instance_valid(inspection):
		inspection=Inspector.new()
		hud.canvas.add_child(inspection)
		inspection.position=DETAIL.position; inspection.size=DETAIL.size
		inspection.request_lens.connect(focus_item)
	inspection.show()
	var key=Items.ORDER[selected]
	if inspection.current!=key:
		inspection.examine({"game":hud.game},key,null)

func focus_item(large: bool):
	var area=LENS if large else DETAIL
	inspection.position=area.position; inspection.size=area.size
	inspection.focus_on(large,Items.NAMES[Items.ORDER[selected]])

func open():
	var g=hud.game; var p=g.local_player
	if not is_instance_valid(p) or p.captured or p.hidden or p.death_until>g.state.get("elapsed",0) or hud.modal!="": return
	slots.clear()
	for i in Items.ORDER.size():
		if Items.ORDER[i] in ["phone","powerbank"] and not (is_instance_valid(g.campaign) and g.campaign.enabled): continue
		slots.append(i)
	if selected not in slots: selected=slots[0]
	pack.sync(g,false)
	visible=true; g.ui_block=true; p.monitor=false; p.badge=false
	hud.rules_visible=false; p.task_hold=false
	g.request_action("inventory_bag","open")
	g.sound.ui("open",&"inventory")
	g.pointer.suspend()

func choose(index: int):
	if slots.is_empty(): return
	var next=slots[clampi(index,0,slots.size()-1)]
	if next==selected: return
	selected=next
	hud.game.sound.ui("tab")

func equip():
	var key=Items.ORDER[selected]
	if not hud.game.local_player.inventory.available(key,hud.game.local_player):
		hud.game.sound.ui("error"); return
	hud.game.sound.ui("confirm")
	hud.game.request_action("inventory_equip","none" if key==hud.game.local_player.inventory.equipped else key)

func use():
	var g=hud.game; var p=g.local_player; var key=Items.ORDER[selected]
	if not p.inventory.available(key,p): g.sound.ui("error"); return
	if key not in USE: equip(); return
	if key=="tapes": g.hud.recorder.review(); return
	if verb(1).is_empty(): return
	close()
	if key=="flashlight": p.toggle_flashlight(true); g.sound.effect("switch",-25)
	elif key=="terminal": g.toggle_monitor()
	elif key=="badge": p.badge_until=g.state.elapsed+2.5; g.sound.effect("cloth",-25)
	elif Items.USE_ACTIONS.has(key): g.request_action(Items.USE_ACTIONS[key],key if key in ["battery","aid","lure"] else "")

# Only a searched case can receive a loose item. The primary action
# owns the exact stack already selected on the tray, even at quantity one.
func deposit_held(event: InputEvent) -> bool:
	var g=hud.game; var p=g.local_player
	if visible or g.ui_block or not is_instance_valid(p) or p.hidden or p.downed or p.captured or p.monitor or not g.pointer.gameplay() or g.pointer.blocked(): return false
	var key=p.aim_target()
	if not key.begins_with("supply_") or not g.state.searched.has(key): return false
	if event is InputEventKey: p.storage_q=true
	var item=g.storage.held_item(p,key)
	if not item.is_empty():
		if g.storage.quick_deposit(p,key): g.request_action("container_put_held",key+":"+item)
	elif not p.inventory.busy(p):
		var hand=p.inventory.equipped
		if not p.badge and hand in g.storage.ITEMS and p.inventory.amount(hand,p)>0: g.hud.notify("物资箱已满。",2)
		else: g.hud.notify("先拿出一件可放入箱子的物资。",2)
	return true

func input(event: InputEvent) -> bool:
	var g=hud.game
	if g.phase!="playing": return false
	if event.is_action_pressed("inventory") and not event.is_echo():
		if visible: close()
		else: open()
		return true
	if not visible:
		if not event is InputEventKey or not event.pressed or event.echo or event.is_command_or_control_pressed() or event.alt_pressed: return false
		var code=event.physical_keycode if event.physical_keycode else event.keycode
		var shortcut=code>=KEY_1 and code<=KEY_6 and not g.campaign.enabled
		if FieldInput.pressed(event)==MOUSE_BUTTON_LEFT: return deposit_held(event)
		if not shortcut and code!=KEY_V: return false
		var p=g.local_player
		if not is_instance_valid(p) or p.hidden or p.downed or not g.pointer.gameplay() or g.pointer.blocked(): return false
		if shortcut:
			var item=pack.quick[code-KEY_1]
			if item.is_empty(): g.request_action("inventory_equip","none")
			elif p.inventory.available(item,p): g.request_action("inventory_equip",item)
			else: g.sound.ui("error")
			return true
		var key=p.aim_target()
		if not key.begins_with("supply_") or not g.state.searched.has(key): return false
		if not g.storage.intent(p,key).is_empty():
			g.request_action("container_open",key)
			return true
		return false
	if event.is_action_pressed("pause"):
		if is_instance_valid(inspection) and inspection.enlarged: focus_item(false)
		else: close()
		return true
	if container!="":
		if event.is_action_pressed("badge"): g.local_player.storage_q=true
		storage_view.input(event)
		return true
	if is_instance_valid(inspection):
		# Let the Control receive drags and releases, including outside its
		# bounds. Never dispatch a click through the lens to a hidden slot.
		if event is InputEventMouseMotion: return false
		if event is InputEventMouseButton:
			if not event.pressed or inspection.turning or inspection.pulling: return false
			var at=hud.canvas.get_global_transform_with_canvas().affine_inverse()*event.position
			if inspection.get_rect().has_point(at): return false
			if inspection.enlarged and event.button_index==MOUSE_BUTTON_LEFT and CLOSE.has_point(at):
				close(); return true
		if inspection.enlarged: return true
	if event is InputEventKey and event.pressed and not event.echo:
		var code=event.physical_keycode if event.physical_keycode else event.keycode
		if code>=KEY_1 and code<=KEY_6:
			pack.bind(g,Items.ORDER[selected],code-KEY_1,false)
			return true
		match code:
			KEY_G:
				if not event.is_command_or_control_pressed() and not event.alt_pressed: put_down()
			KEY_LEFT,KEY_A: move_slot(-1)
			KEY_RIGHT,KEY_D: move_slot(1)
			KEY_UP,KEY_W: move_slot(-pack.WIDTH)
			KEY_DOWN,KEY_S: move_slot(pack.WIDTH)
			KEY_ENTER: use()
			KEY_SPACE: equip()
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		var mouse=hud.canvas.get_global_transform_with_canvas().affine_inverse()*event.position
		var slot=pack.hit(mouse)
		if slot>=0:
			var key=pack.cells[slot]
			if not key.is_empty(): choose(slots.find(Items.ORDER.find(key)))
			elif slot>=pack.POCKETS: pack.bind(g,Items.ORDER[selected],slot-pack.POCKETS,false)
			return true
		for i in BINDINGS.size():
			if command_rect(i).has_point(mouse):
				match i:
					0: equip()
					1: use()
					2: put_down()
				return true
		if CLOSE.has_point(mouse): close()
	return true

func put_down():
	var p=hud.game.local_player
	var key=Items.ORDER[selected]
	if p.inventory.available(key,p): hud.game.ground.send("ground_bag",key)

func move_slot(delta: int):
	var start=pack.cells.find(Items.ORDER[selected])
	for i in range(1,pack.cells.size()+1):
		var at=posmod(start+i*delta,pack.cells.size())
		if not pack.cells[at].is_empty():
			choose(slots.find(Items.ORDER.find(pack.cells[at])))
			return

func cell(i: int) -> Rect2:
	return pack.area(pack.cells.find(Items.ORDER[i]))

func verb(i: int) -> String:
	var player=hud.game.local_player
	var key=Items.ORDER[selected]
	if not player.inventory.available(key,player): return ""
	match i:
		0: return "收起" if player.inventory.equipped==key else "拿在手里"
		1:
			if key=="tapes": return "选带回放"
			var effect=ShiftUse.verb(player,key)
			if effect.is_empty(): return ""
			return effect if key in ["tool","flashlight"] else USE.get(key,"")
		_: return "丢到地上"

func command_rect(i: int) -> Rect2:
	var title=verb(i)
	if title.is_empty(): return Rect2()
	# A spent charge or a fading injury may retire Use mid-click.
	# Never slide Drop under the waiting mouse pointer.
	var key="LMB" if Caps.active else BINDINGS[i]
	return Rect2(924,609+i*52,Prompt.width(key,title),46)

func description(item: String) -> String:
	var line=Items.DESCRIPTIONS[item]
	if item=="tapes": return "选一盘原带戴耳机听。拿在手里时，朝同事按 E 递出最先封存的一盘。"
	if not Caps.active: return line
	# These are field actions. Pointer mode would turn E and LMB into desk clicks.
	for key in ["X","Q","F","Tab","H","Z","G","E"]:
		var field="View·"+key if key in Caps.BANK else Caps.COMMON.get(key,Caps.WORLD.get(key,key))
		line=line.replace(key+" ",field+" ")
	return line

func draw():
	if not visible: return
	if container!="": storage_view.draw(); return
	var h=hud; var p=h.game.local_player; var bag=p.inventory; var key=Items.ORDER[selected]
	h.rect(Rect2(0,0,1440,900),Color(0.009,0.009,0.009,.66))
	h.canvas.draw_style_box(InventorySkin.canvas_case(),Rect2(188,96,1064,708))
	h.text(Vector2(220,149),"随身背包",30,INK)
	h.text(Vector2(451,147),"07 / PERSONAL EFFECTS",13,DIM)
	h.text(Vector2(1158,146),"RB 收起" if Caps.active else "B 收起",15,GOLD)
	h.line(Vector2(220,170),Vector2(1222,170),DIM)
	if is_instance_valid(inspection) and inspection.enlarged: return
	h.text(Vector2(924,205),"终端电量  %03d%%" % p.battery,16,GOLD)
	h.text(Vector2(1110,205),"暴露  %02d"%floori(p.exposure),16,Color("ff9476") if p.exposure>=65. else DIM)
	var pointer=Caps.pointer_at(h.canvas)
	pack.draw(h,key)
	h.text(Vector2(220,732),"物资每类最多 3 份　·　保险丝 2 枚　·　感应仪 1 台",16,DIM)
	h.line(Vector2(902,226),Vector2(902,755),Color("4d4c4f"))
	h.text(Vector2(924,252),Items.NAMES[key],25,INK)
	var category="任务携带位" if key=="case" else "个人物品"
	if key=="tool" and bag.available(key,p): category="本班剩余  ×%d"%p.tool_charges
	if key=="tapes" and bag.available(key,p):
		category="原带  ×%d" % bag.tape_ids.size()
		if bag.tape_ids.size()>1:
			h.text(Vector2(220,770),"递交  %02d    /    放下  %02d"%[int(str(bag.tape_ids.front()).trim_prefix("tape_"))+1,int(str(bag.tape_ids.back()).trim_prefix("tape_"))+1],17,GOLD)
	h.text(Vector2(1093,249),category,15,GOLD)
	h.paragraph(Vector2(924,503),description(key),298,17,DIM)
	if not bag.available(key,p):
		h.text(Vector2(924,636),"未携带",18,DIM)
		return
	for i in BINDINGS.size():
		var r=command_rect(i)
		if r.has_area(): Prompt.paint(h.canvas,r.position,"LMB" if Caps.active else BINDINGS[i],verb(i),r.has_point(pointer))
