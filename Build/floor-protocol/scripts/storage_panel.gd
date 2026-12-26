extends RefCounted

const Items=preload("res://scripts/inventory.gd")
const Storage=preload("res://scripts/storage.gd")
const Icons=preload("res://scripts/item_icons.gd")
const Prompt=preload("res://scripts/field_prompt.gd")
const INK=Color("f4efe5")
const DIM=Color("b9c4d4")
const GOLD=Color("ffbe80")
const MINT=Color("8ee2c5")
const CASE=Color("10151ff4")
const CLOSE=Vector2(1235,98)
const FACTS={"battery":"终端电量  +45%","aid":"身份暴露  −40","lure":"延时播放  /  3 秒","tool":"职业技能  /  1 次","detector":"扫描附近的异常","fuse":"备用配电  /  B"}
var panel_ref: WeakRef
var panel:
	get: return panel_ref.get_ref() if panel_ref else null
	set(value): panel_ref=weakref(value) if value!=null else null
var selected=0
var side=0
var inspection

func stock() -> Dictionary:
	return panel.hud.game.state.containers.get(panel.container,{}).get("items",{})

func present():
	var g=panel.hud.game; var p=g.local_player
	if panel.container=="supply_campaign" and is_instance_valid(g.campaign.facility_story):
		var chest=g.campaign.facility_story.custody
		if is_instance_valid(chest):
			inspection=chest.inspection
			inspection.begin(p)
	selected=0; side=0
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
	if which==1: return Rect2(1008,355+index*51,336,47)
	if at_case(): return inspection.well_rect(Storage.ITEMS[index])
	var occupied=stock()
	if occupied.get(Storage.ITEMS[index],0)<1: return Rect2()
	var row=0
	for i in index:
		if occupied.get(Storage.ITEMS[i],0)>0: row+=1
	return Rect2(78,215+row*94,333,86)

func available(which: int) -> int:
	return Storage.room(panel.hud.game.local_player,stock(),Storage.ITEMS[selected],which==0)

func transfer(which: int,all_items: bool):
	if available(which)<1: return
	var g=panel.hud.game
	g.sound.ui("move")
	g.request_action("container_transfer",("take:" if which==0 else "put:")+panel.container+":"+Storage.ITEMS[selected]+":"+("24" if all_items else "1"))

func commands(stack: bool) -> Array:
	var rows=[]
	var x=1004.
	for which in 2:
		var amount=available(which)
		if not amount: continue
		var key="E" if which==0 else "Q"
		var title=("取出" if which==0 else "存入")+(" ×%d"%amount if stack and amount>1 else "")
		var span=Prompt.width(key,title)
		rows.append({"key":key,"title":title,"which":which,"rect":Rect2(x,701,span,46)})
		x+=span+10.
	return rows

func point(pos: Vector2):
	for which in 2:
		for i in Storage.ITEMS.size():
			if not cell(i,which).has_point(pos): continue
			var key=Storage.ITEMS[i]
			var count=stock().get(key,0) if which==0 else panel.hud.game.local_player.inventory.amount(key,panel.hud.game.local_player)
			if count<1: continue
			selected=i; side=which
			return true
	return false

func step(direction: int,vertical: bool):
	var size=Storage.ITEMS.size()
	if at_case():
		selected=posmod(selected+direction*(3 if vertical else 1),size)
		return
	# A partially looted box has no inactive rows between items.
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
		match event.physical_keycode if event.physical_keycode else event.keycode:
			KEY_LEFT,KEY_A: step(-1,false)
			KEY_RIGHT,KEY_D: step(1,false)
			KEY_UP,KEY_W: step(-1,true)
			KEY_DOWN,KEY_S: step(1,true)
			KEY_E: transfer(0,event.shift_pressed)
			KEY_Q: transfer(1,event.shift_pressed)
			KEY_ENTER: transfer(side if available(side)>0 else 1-side,event.shift_pressed)
	if event is InputEventMouseMotion:
		if event.relative.length_squared()>0.: point(event.position/panel.hud.canvas.scale)
	if event is InputEventMouseButton and event.pressed:
		if event.button_index==MOUSE_BUTTON_RIGHT: panel.close(); return
		if event.button_index!=MOUSE_BUTTON_LEFT: return
		var pos=event.position/panel.hud.canvas.scale
		if Rect2(CLOSE,Vector2(125,46)).has_point(pos): panel.close(); return
		for cmd in commands(event.shift_pressed):
			if cmd.rect.has_point(pos): transfer(cmd.which,event.shift_pressed); return
		if point(pos): transfer(side,event.shift_pressed)
	if previous!=Vector2i(selected,side): panel.hud.game.sound.ui("tab")

func highlight(h,r: Rect2):
	var bar=Color(GOLD,.96)
	for x in [-1,1]:
		for y in [-1,1]:
			var a=r.get_center()+.5*r.size*Vector2(x,y)
			h.line(a,a-Vector2(25*x,0),bar,3.)
			h.line(a,a-Vector2(0,23*y),bar,3.)

func draw_shelf(h,items: Dictionary,total: int):
	var title="B-07  /  寄存柜"
	if panel.container!="supply_campaign":
		var rack=panel.container in ["supply_6","supply_9"]
		title=("保险丝架" if rack else "物资箱")+"    %02d"%int(panel.container.trim_prefix("supply_"))
	var rows=0
	for key in Storage.ITEMS:
		if items.get(key,0)>0: rows+=1
	h.rect(Rect2(62,91,365,130+maxi(1,rows)*94),CASE)
	h.rect(Rect2(62,91,5,75),MINT)
	h.text(Vector2(88,137),title,25,INK)
	h.text(Vector2(319,137),"%d / %d"%[total,Storage.CAPACITY],19,MINT)
	for i in Storage.CAPACITY:
		h.rect(Rect2(89+i*13,176,10,5),MINT if i<total else Color("45536a"))
	if rows==0:
		var at=Vector2(110,244)
		var path=PackedVector2Array([Vector2(-8,0),Vector2(7,0),Vector2(14,10),Vector2(33,10),Vector2(40,0),Vector2(55,0),Vector2(55,28),Vector2(-8,28),Vector2(-8,0),Vector2(3,-17),Vector2(44,-17),Vector2(55,0)])
		for i in path.size()-1: h.line(at+path[i],at+path[i+1],DIM,2.)
		h.text(Vector2(196,262),"已取空",22,DIM)
		return
	for i in Storage.ITEMS.size():
		var key=Storage.ITEMS[i]
		var n=items.get(key,0)
		if n<1: continue
		var r=cell(i,0)
		var hot=i==selected
		h.rect(r,Color("354660") if hot else Color("202939"))
		if hot: highlight(h,r)
		Icons.draw(h.canvas,key,Rect2(r.position+Vector2(6,3),Vector2(80,80)),true)
		h.text(r.position+Vector2(97,51),Items.NAMES[key],20,GOLD if hot else INK)
		h.text(r.position+Vector2(270,51),"×%d"%n,21,DIM)

func draw_drawer(h,items: Dictionary):
	inspection.selected=Storage.ITEMS[selected]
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
	var items=stock(); var key=Storage.ITEMS[selected]
	var stack=Input.is_key_pressed(KEY_SHIFT)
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
	h.rect(Rect2(974,91,404,740),CASE)
	h.rect(Rect2(974,91,5,75),GOLD)
	h.text(Vector2(1008,133),"随身背包",27,INK)
	Prompt.paint(h.canvas,CLOSE,"Esc","收起",false)
	h.line(Vector2(1008,166),Vector2(1344,166),Color("47546a"))
	Icons.draw(h.canvas,key,Rect2(1001,184,113,113),true)
	h.text(Vector2(1130,225),Items.NAMES[key],25,GOLD)
	var fact="生命 +40  /  暴露 −40" if key=="aid" and h.game.guidance.campaign_facility() else FACTS[key]
	h.text(Vector2(1130,264),fact,19,DIM)
	h.text(Vector2(1008,331),"随身数量",18,MINT)
	if at_case(): h.text(Vector2(1207,331),"箱内 %d / %d"%[total,Storage.CAPACITY],18,DIM)
	for i in Storage.ITEMS.size():
		var item=Storage.ITEMS[i]
		var held=p.inventory.amount(item,p)
		var r=cell(i,1)
		var capacity=Storage.limit(item)
		if selected==i: h.rect(r,Color("34455f"))
		Icons.draw(h.canvas,item,Rect2(r.position+Vector2(6,2),Vector2(44,44)),held>0)
		var ink=MINT if selected==i else INK if held else DIM
		h.text(r.position+Vector2(56,31),Items.NAMES[item],19,ink)
		for bar in capacity:
			h.rect(Rect2(r.position+Vector2(210+bar*25,19),Vector2(20,9)),MINT if bar<held else Color("45536a"))
		h.text(r.position+Vector2(306,32),str(held),21,ink)
	h.line(Vector2(1008,679),Vector2(1344,679),Color("47546a"))
	var buttons=commands(stack)
	for cmd in buttons: Prompt.paint(h.canvas,cmd.rect.position,cmd.key,cmd.title,side==cmd.which or buttons.size()==1)
	if buttons.is_empty():
		var state="已满" if items.get(key,0)>0 or p.inventory.amount(key,p)>0 else "没有这件物资"
		h.text(Vector2(1008,735),state,20,DIM)
	elif maxi(available(0),available(1))>1:
		Prompt.paint(h.canvas,Vector2(1004,760),"Shift","整组",stack)
