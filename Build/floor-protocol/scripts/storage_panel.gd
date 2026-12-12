extends RefCounted

const Items=preload("res://scripts/inventory.gd")
const Storage=preload("res://scripts/storage.gd")
const Icons=preload("res://scripts/item_icons.gd")
const InventorySkin=preload("res://scripts/campaign/inventory_skin.gd")
const INK=Color("eeeeee")
const DIM=Color("999999")
const GOLD=Color("ffbf8d")
const Prompt=preload("res://scripts/field_prompt.gd")
const TAKE=Vector2(383,610)
const PUT=Vector2(796,610)
var panel_ref: WeakRef
var panel:
	get: return panel_ref.get_ref() if panel_ref else null
	set(value): panel_ref=weakref(value) if value!=null else null
var selected=0
var side=0

func cell(index: int,which: int) -> Rect2:
	return Rect2(160+which*600+(index%3)*176,271+(index/3)*150,163,138)

func transfer(direction: String,all_items: bool=false):
	panel.hud.game.sound.ui("move")
	panel.hud.game.request_action("container_transfer",direction+":"+panel.container+":"+Storage.ITEMS[selected]+":"+("24" if all_items else "1"))

func input(event: InputEvent):
	var previous=Vector2i(selected,side)
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode if event.physical_keycode else event.keycode:
			KEY_LEFT,KEY_A: selected=posmod(selected-1,Storage.ITEMS.size())
			KEY_RIGHT,KEY_D: selected=(selected+1)%Storage.ITEMS.size()
			KEY_UP,KEY_W: selected=posmod(selected-3,Storage.ITEMS.size())
			KEY_DOWN,KEY_S: selected=(selected+3)%Storage.ITEMS.size()
			KEY_E: transfer("take",event.shift_pressed)
			KEY_Q: transfer("put",event.shift_pressed)
			KEY_ENTER: transfer("take" if side==0 else "put",event.shift_pressed)
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		var pos=event.position/panel.hud.canvas.scale
		for which in range(2):
			for index in range(Storage.ITEMS.size()):
				if cell(index,which).has_point(pos):
					selected=index; side=which
					if event.double_click: transfer("take" if which==0 else "put",event.shift_pressed)
		for which in 2:
			var verb="取"+Items.NAMES[Storage.ITEMS[selected]] if which==0 else "存"+Items.NAMES[Storage.ITEMS[selected]]
			if Rect2(TAKE if which==0 else PUT,Vector2(Prompt.width("E",verb),46)).has_point(pos): transfer("take" if which==0 else "put",event.shift_pressed)
		if Rect2(1183,188,117,46).has_point(pos): panel.close()
	if previous!=Vector2i(selected,side): panel.hud.game.sound.ui("tab")

func draw():
	var h=panel.hud; var p=h.game.local_player
	var data=h.game.state.containers.get(panel.container,{"items":{}})
	var total=0
	for value in data.items.values(): total+=int(value)
	var tint=Color("9ad9c8")
	var stack=Input.is_key_pressed(KEY_SHIFT)
	var item=Storage.ITEMS[selected]; var title=Items.NAMES[item]
	var crate="B–07   /   寄存柜" if panel.container=="supply_campaign" else "物资箱    %02d"%int(panel.container.trim_prefix("supply_"))
	h.rect(Rect2(0,0,1440,900),Color("#04060888"))
	h.rect(Rect2(132,160,1176,542),Color("#0c1014ed"))
	h.text(Vector2(161,223),crate,24,GOLD)
	h.text(Vector2(529,220),"%d / %d"%[total,Storage.CAPACITY],17,DIM)
	h.text(Vector2(760,223),"随身背包",24,tint)
	Prompt.paint(h.canvas,Vector2(1183,188),"Esc","收起",false)
	h.line(Vector2(160,247),Vector2(1274,247),Color("424447"))
	for which in 2:
		for i in Storage.ITEMS.size():
			var key=Storage.ITEMS[i]; var r=cell(i,which)
			var count=int(data.items.get(key,0)) if which==0 else p.inventory.amount(key,p)
			var state="selected" if i==selected and which==side else "hover" if i==selected else "normal" if count>0 else "disabled"
			h.canvas.draw_style_box(InventorySkin.slot(state),r)
			if count>0:
				Icons.draw(h.canvas,key,Rect2(r.position+Vector2(34,5),Vector2(94,94)),true)
				h.text(r.position+Vector2(122,28),"×%d"%count,18,GOLD if which==0 else tint)
			else:
				h.line(r.position+Vector2(72,65),r.position+Vector2(92,65),Color("505257"),2)
			h.text(r.position+Vector2(16,121),Items.NAMES[key],17,INK if count>0 else DIM)
	var take=int(data.items.get(item,0))>0
	var put=p.inventory.amount(item,p)>0 and total<Storage.CAPACITY
	Prompt.paint(h.canvas,TAKE,"E","取"+title,side==0 or not put,take)
	Prompt.paint(h.canvas,PUT,"Q","存"+title,side==1 or not take,put)
	Prompt.paint(h.canvas,Vector2(627,610),"Shift","整组",stack)
	h.text(Vector2(699,434),"⇄",28,GOLD)
