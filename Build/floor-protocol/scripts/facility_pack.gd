extends RefCounted
## The open drawer is a second view of the B bag, not another inventory.
## Only slot identities live here. Quantities always come from the player.
const BagSkin=preload("res://scripts/campaign/inventory_skin.gd")
const Slot=preload("res://scripts/campaign/inventory_slot.gd")
const Icons=preload("res://scripts/item_icons.gd")
const Type=preload("res://scripts/registry_skin.gd")
const Caps=preload("res://scripts/pad_caps.gd")
const MINT=Color("b4d7bd")
const BRASS=Color("efbd78")
const DARK=Color("18211c")
const POCKETS=18
const WIDTH=6
var quick=["battery","aid","lure","tool","flashlight","terminal"]
var cells=[]
var origin: Vector2
var step: Vector2
var layout

func sync(g,drawer: bool):
	origin=Vector2(876,297) if drawer else Vector2(220,225)
	step=Vector2(80,84) if drawer else Vector2(110,105)
	var p=g.local_player
	layout=g.campaign.campaign_inventory if is_instance_valid(g.campaign) and g.campaign.enabled and not g.campaign.active else null
	if layout:
		if layout.context!="facility" or layout.contents()!=layout.cached_contents: layout.reconcile()
		cells=layout.order.slice(0,POCKETS)
		# Older saves may have gaps from dragging into the last rows.
		# All 13 facility types fit without rewriting those saved positions.
		for i in range(POCKETS,layout.order.size()):
			if not layout.order[i].is_empty(): cells[cells.find("")]=layout.order[i]
	else:
		# Independent shifts have a reference catalogue, including greyed-out
		# unissued kit for the inspection lens, but no phone or power bank.
		cells=[]
		for item in p.inventory.ORDER:
			if item not in ["phone","powerbank"] and item not in quick: cells.append(item)
	while cells.size()<POCKETS: cells.append("")
	cells.append_array(layout.quick if layout else quick)

func area(i: int) -> Rect2:
	if i<0: return Rect2()
	var offset=Vector2(i%WIDTH*step.x,i/WIDTH*step.y)
	if i>=POCKETS: offset.y+=40
	return Rect2(origin+offset,step-Vector2(6,6))

func hit(at: Vector2) -> int:
	for i in cells.size():
		if area(i).has_point(at): return i
	return -1

func bind(g,key: String,index: int,drawer: bool):
	var p=g.local_player
	if not p.inventory.available(key,p): return
	if layout:
		if layout.quick[index]==key: layout.return_to_bag(index)
		else: layout.assign("quick",index,{"item":key})
	else:
		var old=quick.find(key)
		if old>=0: quick[old]=quick[index]
		quick[index]="" if old==index else key
		g.sound.ui("move")
	sync(g,drawer)

func draw(h,chosen: String):
	var c=h.canvas; var p=h.game.local_player
	var pointer=Caps.pointer_at(c)
	var belt_at=area(POCKETS).position
	h.text(origin-Vector2(0,13),"物品栏",18,MINT)
	h.text(belt_at-Vector2(0,13),"快捷栏",18,MINT)
	var tip="点空格放入快捷栏" if Caps.active else "1–6  绑定 / 移出"
	c.draw_string(Type.BODY,belt_at+Vector2(100,-13),tip,HORIZONTAL_ALIGNMENT_RIGHT,step.x*WIDTH-106,16,Color("d6d2bf"))
	for i in cells.size():
		var key=cells[i]; var r=area(i)
		var hot=not key.is_empty() and chosen==key
		var belt=i>=POCKETS
		c.draw_style_box(BagSkin.slot("mark" if hot else "rollover" if r.has_point(pointer) else "belt" if belt else "pocket"),r)
		if key.is_empty():
			c.draw_dashed_line(r.position+Vector2(8,r.size.y-10),r.end-Vector2(8,10),Color("b2c6b343"),1.,3.)
		else:
			var count=p.inventory.amount(key,p)
			var width=minf(r.size.y-26,r.size.x-12)
			var art=Rect2(r.position+Vector2((r.size.x-width)*.5,2),Vector2.ONE*width)
			Icons.draw(c,key,art,count>0)
			var title=Slot.TAGS.get(key,p.inventory.NAMES[key])
			var color=Color("f2ecdb") if count else Color("a3a79d")
			c.draw_rect(Rect2(r.position+Vector2(1,r.size.y-23),Vector2(r.size.x-2,22)),BRASS if hot else Color("0e1514ae"))
			c.draw_string(Type.BODY,r.position+Vector2(1,r.size.y-6),title,HORIZONTAL_ALIGNMENT_CENTER,r.size.x-2,16,DARK if hot else color)
			if count>1:
				c.draw_rect(Rect2(r.end.x-24,r.position.y+1,23,21),Color("0a1315e8"))
				c.draw_string(Type.INDEX,Vector2(r.end.x-24,r.position.y+18),str(count),HORIZONTAL_ALIGNMENT_CENTER,23,16,color)
			if p.inventory.equipped==key: c.draw_rect(Rect2(r.get_center().x-10,r.position.y,20,3),MINT)
		if belt:
			c.draw_rect(Rect2(r.position+Vector2.ONE,Vector2(20,22)),BRASS if hot else MINT)
			c.draw_string(Type.INDEX,r.position+Vector2(1,18),str(i-POCKETS+1),HORIZONTAL_ALIGNMENT_CENTER,20,16,DARK)
