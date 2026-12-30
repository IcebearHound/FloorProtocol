extends RefCounted

const Items=preload("res://scripts/inventory.gd")
const Storage=preload("res://scripts/storage.gd")
const Icons=preload("res://scripts/item_icons.gd")
const Prompt=preload("res://scripts/field_prompt.gd")
const Caps=preload("res://scripts/pad_caps.gd")
const BagSkin=preload("res://scripts/campaign/inventory_skin.gd")
const Ink=preload("res://scripts/registry_skin.gd")
const INK=Color("f4efe5")
const DIM=Color("b5c7ba")
const GOLD=Color("ffca8e")
const MINT=Color("9be6cb")
const CASE=Color("0c1514f2")
const TRAY=Rect2(60,90,490,735)
const CLOSE=Vector2(1221,114)
const BATCH=Vector2(876,749)
const DROP=Vector2(1191,749)
const FACTS={"battery":"终端电量  +45%","aid":"身份暴露  −40","lure":"延时播放  /  3 秒","tool":"职业配给  /  1 次","detector":"扫描耗电  5%","fuse":"配电柜  /  插槽件"}
var wells: Texture2D
var batch=false
var panel_ref: WeakRef
var panel:
	get: return panel_ref.get_ref() if panel_ref else null
	set(value): panel_ref=weakref(value) if value!=null else null
var selected=0
var side=0
var inspection
# Keep the first six indices bound to the physical wells. Personal gear
# can be selected and dropped without becoming shared container stock.
var types=Storage.ITEMS+Items.ORDER.filter(func(item): return item not in Storage.ITEMS)

func stock() -> Dictionary:
	return panel.hud.game.state.containers.get(panel.container,{}).get("items",{})

func present():
	var g=panel.hud.game; var p=g.local_player
	panel.pack.sync(g,true)
	if panel.container=="supply_campaign" and is_instance_valid(g.campaign.facility_story):
		var chest=g.campaign.facility_story.custody
		if is_instance_valid(chest):
			inspection=chest.inspection
			inspection.begin(p)
	selected=0; side=0; batch=false
	if not at_case() and not wells: wells=load("res://assets/night_round/supply_drawer.png")
	for which in 2:
		for i in Storage.ITEMS.size():
			if Storage.room(p,stock(),Storage.ITEMS[i],which==0)>0:
				selected=i; side=which
				return

func dismiss():
	if is_instance_valid(inspection): inspection.dismiss()
	inspection=null

func at_case() -> bool:
	return is_instance_valid(inspection) and inspection.active

func cell(index: int,which: int) -> Rect2:
	if which==1: return panel.pack.area(panel.pack.cells.find(types[index]))
	if at_case(): return inspection.well_rect(Storage.ITEMS[index])
	# One stationary well per type, even if the other player's hand
	# empties a neighbouring well between hover and click.
	var y=[239.,422.,607.][index/2]
	return Rect2(74+index%2*239,y,222,166 if index<4 else 193)

func available(which: int) -> int:
	if selected>=Storage.ITEMS.size(): return 0
	return Storage.room(panel.hud.game.local_player,stock(),Storage.ITEMS[selected],which==0)

func transfer(which: int,all_items: bool):
	var amount=available(which)
	if amount<1: return
	var g=panel.hud.game
	g.sound.ui("move")
	# A late deposit from a teammate must not grow an already chosen stack.
	g.request_action("container_transfer",("take:" if which==0 else "put:")+panel.container+":"+Storage.ITEMS[selected]+":"+str(amount if all_items else 1))

func commands(stack: bool) -> Array:
	var rows=[]
	for which in 2:
		var amount=available(which)
		if not amount: continue
		var key="E" if which==0 else "Q"
		if Caps.active: key="LMB"
		var caption=Prompt.Caption.new("取出" if which==0 else "放入",""," ×%d"%amount if stack and amount>1 else "")
		var title=str(caption)
		var span=Prompt.width(key,title)
		rows.append({"key":key,"title":title,"caption":caption,"which":which,"rect":Rect2(876.+which*218.,688.,span,46)})
	return rows

func can_drop() -> bool:
	if side!=1: return false
	var p=panel.hud.game.local_player
	var item=types[selected]
	return p.inventory.available(item,p) and (not panel.pack.layout or panel.pack.layout.can_drop(item))

func drop_one():
	if can_drop(): panel.hud.game.ground.send("ground_bag",types[selected])

func drop_rect() -> Rect2:
	return Rect2(DROP,Vector2(Prompt.width("LMB" if Caps.active else "G","丢到地上"),46))

func select_pocket(index: int) -> bool:
	var item=panel.pack.cells[index]
	var p=panel.hud.game.local_player
	if item.is_empty() or not p.inventory.available(item,p): return false
	selected=types.find(item); side=1
	return true

func next_pocket():
	var pack=panel.pack
	var start=pack.cells.find(types[selected]) if side==1 else -1
	for n in range(1,pack.cells.size()+1):
		if select_pocket(posmod(start+n,pack.cells.size())): return

func step(direction: int,vertical: bool):
	var size=Storage.ITEMS.size()
	if selected>=size: selected=0; side=0; return
	if at_case():
		selected=posmod(selected+direction*(3 if vertical else 1),size)
		return
	# Cycle across reachable stock, skipping types absent from both containers.
	var p=panel.hud.game.local_player
	var items=stock()
	for i in range(1,size+1):
		var other=posmod(selected+i*direction,size)
		var key=Storage.ITEMS[other]
		var in_box=items.get(key,0)>0
		var in_bag=p.inventory.amount(key,p)>0
		if not in_box and not in_bag: continue
		selected=other
		if not in_box: side=1
		elif not in_bag: side=0
		return

func input(event: InputEvent):
	var previous=Vector2i(selected,side)
	if event is InputEventKey and event.pressed and not event.echo:
		var code=event.physical_keycode if event.physical_keycode else event.keycode
		if event.alt_pressed or event.is_command_or_control_pressed(): return
		if code>=KEY_1 and code<=KEY_6 and side==1:
			panel.pack.bind(panel.hud.game,types[selected],code-KEY_1,true)
			return
		match code:
			KEY_TAB: next_pocket()
			KEY_G: drop_one()
			KEY_LEFT,KEY_A: step(-1,false)
			KEY_RIGHT,KEY_D: step(1,false)
			KEY_UP,KEY_W: step(-1,true)
			KEY_DOWN,KEY_S: step(1,true)
			KEY_E: transfer(0,event.shift_pressed or batch)
			KEY_Q: transfer(1,event.shift_pressed or batch)
			KEY_ENTER: transfer(side,event.shift_pressed or batch)
	if event is InputEventMouseButton and event.pressed:
		if event.button_index==MOUSE_BUTTON_RIGHT: panel.close(); return
		if event.button_index!=MOUSE_BUTTON_LEFT: return
		var pos=panel.hud.canvas.get_global_transform_with_canvas().affine_inverse()*event.position
		if Rect2(CLOSE,Vector2(Prompt.width("Esc","收起"),46)).has_point(pos): panel.close(); return
		if drop_rect().has_point(pos): drop_one(); return
		if multi() and batch_rect().has_point(pos):
			batch=not batch; panel.hud.game.sound.ui("tab"); return
		var stack=batch or event.shift_pressed
		for cmd in commands(stack):
			if cmd.rect.has_point(pos): transfer(cmd.which,stack); return
		var index=panel.pack.hit(pos)
		if index>=0:
			if panel.pack.cells[index].is_empty() and index>=panel.pack.POCKETS and side==1:
				panel.pack.bind(panel.hud.game,types[selected],index-panel.pack.POCKETS,true)
				return
			if select_pocket(index) and stack: transfer(1,true)
		else:
			for i in Storage.ITEMS.size():
				if cell(i,0).has_point(pos) and stock().get(Storage.ITEMS[i],0)>0:
					selected=i; side=0; transfer(0,stack)
					return
	if previous!=Vector2i(selected,side): panel.hud.game.sound.ui("tab")

func highlight(h,r: Rect2):
	var bar=Color(GOLD,.96)
	for x in [-1,1]:
		for y in [-1,1]:
			var a=r.get_center()+.5*r.size*Vector2(x,y)
			h.line(a,a-Vector2(25*x,0),bar,3.)
			h.line(a,a-Vector2(0,23*y),bar,3.)

func multi() -> bool:
	return maxi(available(0),available(1))>1

func batch_rect() -> Rect2:
	return Rect2(BATCH,Vector2(Prompt.width("LMB" if Caps.active else "Shift","整组"),46.))

func draw_shelf(h,items: Dictionary,total: int):
	var rack=panel.container in ["supply_6","supply_9"]
	var title="寄存柜  /  B-07" if panel.container=="supply_campaign" else ("保险丝架" if rack else "物资箱")+"   %02d"%int(panel.container.trim_prefix("supply_"))
	var c=h.canvas
	c.draw_texture_rect(wells,TRAY,false)
	h.text(Vector2(112,158),title,27,INK)
	c.draw_string(Ink.INDEX,Vector2(364,158),"%02d  /  %02d"%[total,Storage.CAPACITY],HORIZONTAL_ALIGNMENT_RIGHT,139,27,MINT if total else DIM)
	for i in Storage.CAPACITY:
		h.rect(Rect2(112+i*16.25,181,13,6),MINT if i<total else Color("6678758f"))
	if total==0:
		c.draw_string(Ink.BODY,Vector2(105,327),"已取空",HORIZONTAL_ALIGNMENT_CENTER,160,20,DIM)
	for i in Storage.ITEMS.size():
		var key=Storage.ITEMS[i]
		var n=int(items.get(key,0))
		if n<1: continue
		var r=cell(i,0)
		if i==selected:
			h.rect(r.grow(-6),Color(GOLD,.08))
			if side==0: highlight(h,r.grow(-7))
		var middle=r.get_center()
		var extent=112. if i<4 else 132.
		var pic=Rect2(middle-Vector2(extent*.5,extent*.5+14.),Vector2.ONE*extent)
		var icon=Icons.texture(key)
		c.draw_texture_rect(icon,Rect2(pic.position+Vector2(2,6),pic.size),false,Color(0,0,0,.72))
		c.draw_texture_rect(icon,pic,false)
		var words=Items.NAMES[key]+"  ×%d"%n
		c.draw_string(Ink.BODY,Vector2(r.position.x,r.end.y-18),words,HORIZONTAL_ALIGNMENT_CENTER,r.size.x,18,GOLD if selected==i else INK)

func draw_drawer(h,items: Dictionary):
	inspection.selected=types[selected]
	for i in Storage.ITEMS.size():
		var r=cell(i,0); var key=Storage.ITEMS[i]
		var n=int(items.get(key,0))
		var hot=i==selected
		if hot: highlight(h,r)
		if n==0 and not hot: continue
		var title=Items.NAMES[key]+("  ×%d"%n if n else "  ·  空")
		var width=ceilf(h.font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x)+24.
		var chip=Rect2(r.get_center().x-width*.5,r.end.y-39,width,34)
		h.rect(chip,GOLD if hot else CASE)
		h.text(chip.position+Vector2(12,24),title,19,Color("221812") if hot else INK)

func draw():
	var h=panel.hud; var p=h.game.local_player
	var items=stock(); var key=types[selected]
	var stack=Input.is_key_pressed(KEY_SHIFT) or batch
	var total=0
	for value in items.values(): total+=int(value)
	if at_case(): draw_drawer(h,items)
	else:
		h.rect(Rect2(0,0,1440,900),Color("050a1358"))
		draw_shelf(h,items,total)
	# Inspecting supplies is not a pause. Keep the real clock and the two
	# active rules, but never render the navigation dial over an item.
	if h.game.guidance.campaign_facility():
		preload("res://scripts/facility_signals.gd").draw(h,h.game,p)
	preload("res://scripts/facility_dial.gd").clock(h,h.game.state.remaining)
	var c=h.canvas
	var at=Caps.pointer_at(c)
	c.draw_set_transform(Vector2(1380,101),PI/2.)
	c.draw_style_box(BagSkin.canvas_case(),Rect2(0,0,720,534))
	c.draw_set_transform(Vector2.ZERO)
	h.text(Vector2(876,148),"随身背包",26,INK)
	if at_case(): h.text(Vector2(1050,147),"箱内 %d / %d"%[total,Storage.CAPACITY],17,MINT)
	Prompt.paint(c,CLOSE,"Esc","收起",Rect2(CLOSE,Vector2(Prompt.width("Esc","收起"),46)).has_point(at))
	h.line(Vector2(876,175),Vector2(1350,175),Color("789281"))
	Icons.draw(h.canvas,key,Rect2(876,180,82,82),true)
	h.text(Vector2(974,212),Items.NAMES[key],22,GOLD)
	var count=p.inventory.amount(key,p)
	c.draw_string(Ink.BODY,Vector2(1150,211),"随身 ×%d"%count+("   箱内 ×%d"%items.get(key,0) if key in Storage.ITEMS else ""),HORIZONTAL_ALIGNMENT_RIGHT,200,16,MINT)
	var fact="生命 +40  /  暴露 −40" if key=="aid" and h.game.guidance.campaign_facility() else FACTS.get(key,"随身物品，不能放入物资箱")
	if key=="tool": fact="驱散视线内异常" if p.role==1 else "终端电量  +40%"
	h.text(Vector2(974,244),fact,17,DIM)
	panel.pack.draw(h,key if side==1 else "")
	h.line(Vector2(876,674),Vector2(1350,674),Color("789281"))
	var buttons=commands(stack)
	for cmd in buttons:
		Prompt.paint(c,cmd.rect.position,cmd.key,cmd.caption,cmd.rect.has_point(at) or side==cmd.which)
	if buttons.is_empty():
		if key in Storage.ITEMS:
			var state="已满" if items.get(key,0)>0 or count>0 else "没有这件物资"
			h.text(Vector2(876,719),state,19,DIM)
	elif multi():
		Prompt.paint(c,BATCH,"LMB" if Caps.active else "Shift","整组",stack or batch_rect().has_point(at))
		if batch: h.text(BATCH+Vector2(147,30),"已选",16,MINT)
	if can_drop():
		Prompt.paint(c,DROP,"LMB" if Caps.active else "G","丢到地上",drop_rect().has_point(at))
	elif side==0 and not Caps.active:
		h.text(Vector2(1160,780),"Tab  选择随身物品",17,DIM)
