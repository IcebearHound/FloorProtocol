extends RefCounted

const Items=preload("res://scripts/inventory.gd")
const InventorySkin=preload("res://scripts/campaign/inventory_skin.gd")
const INK=Color("eeeeee")
const DIM=Color("999999")
const GOLD=Color("cccccc")
const Icons=preload("res://scripts/item_icons.gd")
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
var tape_index=0

func close(audible: bool=true):
	if not visible: return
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
	visible=true; g.ui_block=true; p.monitor=false; p.badge=false
	hud.rules_visible=false; p.task_hold=false
	g.request_action("inventory_bag","open")
	g.sound.ui("open",&"inventory")
	g.pointer.suspend()

func choose(index: int):
	var next=clampi(index,0,Items.ORDER.size()-1)
	if next==selected: return
	selected=next
	hud.game.sound.ui("tab")

func equip():
	hud.game.sound.ui("tab")
	var key=Items.ORDER[selected]
	hud.game.request_action("inventory_equip","none" if key==hud.game.local_player.inventory.equipped else key)

func use():
	var g=hud.game; var p=g.local_player; var key=Items.ORDER[selected]
	if not p.inventory.available(key,p): g.sound.ui("error"); return
	if key=="fuse": g.hud.notify("拿出保险丝，对准配电面板按 E 安装。",3); return
	if key=="tapes":
		var tapes=p.inventory.tape_ids
		var id=int(str(tapes[tape_index%tapes.size()]).trim_prefix("tape_")); tape_index+=1
		g.hud.notify(g.expedition.RECORDS[id],8); g.sound.effect("record",-23); return
	close()
	if key=="flashlight": p.toggle_flashlight(); g.sound.effect("switch",-25)
	elif key=="terminal": g.toggle_monitor()
	elif key=="badge": p.badge_until=g.state.elapsed+2.5; g.sound.effect("cloth",-25)
	elif Items.USE_ACTIONS.has(key): g.request_action(Items.USE_ACTIONS[key],key if key in ["battery","aid","lure"] else "")

func input(event: InputEvent) -> bool:
	var g=hud.game
	if g.phase!="playing": return false
	if event.is_action_pressed("inventory") and not event.is_echo():
		if visible: close()
		else: open()
		return true
	if not visible:
		# Right before the physical hand-off, let the player change
		# their mind without leaving and re-entering the room.
		if event is InputEventKey and event.pressed and not event.echo and KEY_BACKSPACE in [event.keycode,event.physical_keycode] and g.pointer.gameplay() and not g.ui_block:
			var p=g.local_player
			if is_instance_valid(p) and p.has_meta("physical_container"):
				var key=p.aim_target()
				if not g.storage.intent(p,key).is_empty():
					g.request_action("container_open",key)
					return true
		return false
	if event.is_action_pressed("pause"):
		if is_instance_valid(inspection) and inspection.enlarged: focus_item(false)
		else: close()
		return true
	if container!="": storage_view.input(event); return true
	if is_instance_valid(inspection):
		# Let the Control receive drags and releases, including outside its
		# bounds. Never dispatch a click through the lens to a hidden slot.
		if event is InputEventMouseMotion: return false
		if event is InputEventMouseButton:
			if not event.pressed or inspection.turning or inspection.pulling: return false
			var at=event.position/hud.canvas.scale
			if inspection.get_rect().has_point(at): return false
			if inspection.enlarged and event.button_index==MOUSE_BUTTON_LEFT and CLOSE.has_point(at):
				close(); return true
		if inspection.enlarged: return true
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode if event.physical_keycode else event.keycode:
			KEY_LEFT,KEY_A: choose(selected-1)
			KEY_RIGHT,KEY_D: choose(selected+1)
			KEY_UP,KEY_W: choose(selected-4)
			KEY_DOWN,KEY_S: choose(selected+4)
			KEY_ENTER,KEY_E: use()
			KEY_SPACE: equip()
			KEY_G: g.ground.send("ground_bag",Items.ORDER[selected])
			KEY_T: g.request_action("inventory_give",Items.ORDER[selected])
	if event is InputEventMouseButton and event.pressed:
		var mouse=event.position/hud.canvas.scale
		if event.button_index==MOUSE_BUTTON_LEFT:
			for i in range(Items.ORDER.size()):
				if cell(i).has_point(mouse): choose(i)
			if action_box(0).has_point(mouse): equip()
			if action_box(1).has_point(mouse): use()
			if action_box(2).has_point(mouse): g.request_action("inventory_give",Items.ORDER[selected])
			if CLOSE.has_point(mouse): close()
	return true

func cell(i: int) -> Rect2:
	return Rect2(220+(i%4)*170,226+(i/4)*125,156,114)

func action_box(i: int) -> Rect2:
	return Rect2(924,609+i*51,298,43)

func draw():
	if not visible: return
	if container!="": storage_view.draw(); return
	var h=hud; var p=h.game.local_player; var bag=p.inventory; var key=Items.ORDER[selected]
	h.rect(Rect2(0,0,1440,900),Color(0.009,0.009,0.009,.66))
	h.canvas.draw_style_box(InventorySkin.slot("panel"),Rect2(188,96,1064,708))
	h.text(Vector2(220,149),"随 身 配 给",30,INK)
	h.text(Vector2(451,147),"07 / PERSONAL EFFECTS",13,DIM)
	h.text(Vector2(1158,146),"B 收起",15,GOLD)
	h.line(Vector2(220,170),Vector2(1222,170),DIM)
	if is_instance_valid(inspection) and inspection.enlarged: return
	h.text(Vector2(220,205),"物资每类 3 份   /   任务物品单独登记",15,DIM)
	h.text(Vector2(924,205),"终端电量  %03d%%" % p.battery,16,GOLD)
	for i in range(Items.ORDER.size()):
		var item=Items.ORDER[i]; var r=cell(i); var count=bag.amount(item,p)
		var ink=INK if count>0 else DIM
		h.canvas.draw_style_box(InventorySkin.slot("selected" if i==selected else "normal"),r)
		h.text(r.position+Vector2(12,23),"%02d" % (i+1),12,GOLD if i==selected else DIM)
		Icons.draw(h.canvas,item,Rect2(r.position+Vector2(24,18),Vector2(83,74)),count>0)
		h.text(r.position+Vector2(112,67),str(count),23,ink)
		h.text(r.position+Vector2(12,102),Items.NAMES[item],17,ink)
		if item==bag.equipped: h.text(r.position+Vector2(79,22),"已装备",12,GOLD)
	h.line(Vector2(902,226),Vector2(902,755),Color("4d4c4f"))
	h.text(Vector2(924,252),Items.NAMES[key],25,INK)
	h.text(Vector2(1140,248),"任务携带位" if key=="case" else "个人物品",13,GOLD)
	h.paragraph(Vector2(924,503),Items.DESCRIPTIONS[key],298,17,DIM)
	var verbs=["收起" if key==bag.equipped else "装备","使用 / 查看","交给身边同事"]
	for i in range(3):
		var enabled=bag.available(key,p) and (i!=0 or key!="case") and (i!=2 or key in ["battery","aid","lure","fuse","tapes","case"])
		var r=action_box(i)
		var hover=r.has_point(h.canvas.get_local_mouse_position())
		preload("res://scripts/field_prompt.gd").paint(h.canvas,r.position,["Space","Enter","T"][i],verbs[i],hover and enabled,enabled)
	h.text(Vector2(220,755),"G 放下一件    /    对准地上的物品按 E 捡起",15,GOLD)
