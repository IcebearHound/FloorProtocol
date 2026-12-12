extends RefCounted

const Items=preload("res://scripts/inventory.gd")
const Storage=preload("res://scripts/storage.gd")
const Icons=preload("res://scripts/item_icons.gd")
const InventorySkin=preload("res://scripts/campaign/inventory_skin.gd")
const INK=Color("eeeeee")
const DIM=Color("999999")
const GOLD=Color("cccccc")
var panel_ref: WeakRef
var panel:
	get: return panel_ref.get_ref() if panel_ref else null
	set(value): panel_ref=weakref(value) if value!=null else null
var selected=0
var side=0

func cell(index: int,which: int) -> Rect2:
	return Rect2(118+which*690+(index%3)*165,291+(index/3)*143,151,126)

func transfer(direction: String,all_items: bool=false):
	panel.hud.game.sound.ui("move")
	panel.hud.game.request_action("container_transfer",direction+":"+panel.container+":"+Storage.ITEMS[selected]+":"+("24" if all_items else "1"))

func input(event: InputEvent):
	var previous=Vector2i(selected,side)
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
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
		for i in range(4):
			if Rect2(631,316+i*65,166,49).has_point(pos): transfer("take" if i%2==0 else "put",i>=2)
		if Rect2(1220,171,90,44).has_point(pos): panel.close()
	if previous!=Vector2i(selected,side): panel.hud.game.sound.ui("tab")

func draw():
	var h=panel.hud; var p=h.game.local_player
	var data=h.game.state.containers.get(panel.container,{"items":{}})
	var total=0
	for value in data.items.values(): total+=int(value)
	h.rect(Rect2(0,0,1440,900),Color(0.01,0.01,0.01,.69))
	h.canvas.draw_style_box(InventorySkin.slot("panel"),Rect2(86,151,1268,600))
	h.text(Vector2(118,206),"物 资 中 转  /  "+panel.container.trim_prefix("supply_"),29,INK)
	h.text(Vector2(1230,205),"Esc 收起",15,GOLD)
	h.line(Vector2(118,230),Vector2(1321,230),DIM)
	h.text(Vector2(118,265),"箱内物资  %s / %s" % [total,Storage.CAPACITY],19,GOLD)
	h.text(Vector2(808,265),"个人背包  /  物品需要实际交接",19,GOLD)
	for which in range(2):
		for i in range(Storage.ITEMS.size()):
			var key=Storage.ITEMS[i]; var r=cell(i,which)
			var count=int(data.items.get(key,0)) if which==0 else p.inventory.amount(key,p)
			h.canvas.draw_style_box(InventorySkin.slot("selected" if i==selected else "normal"),r)
			Icons.draw(h.canvas,key,Rect2(r.position+Vector2(20,5),Vector2(88,88)),count>0)
			h.text(r.position+Vector2(115,76),str(count),23,INK if count>0 else DIM)
			h.text(r.position+Vector2(12,113),Items.NAMES[key],17,INK)
	for i in range(4):
		h.canvas.draw_style_box(InventorySkin.slot("normal"),Rect2(631,316+i*65,166,49))
		h.text(Vector2(646,347+i*65),["E  取出一份 →","← Q  存入一份","取出整组 →","← 存入整组"][i],16,INK)
	var key=Storage.ITEMS[selected]
	h.text(Vector2(118,617),Items.NAMES[key],24,INK)
	h.paragraph(Vector2(320,594),Items.DESCRIPTIONS[key],970,17,DIM)
	h.line(Vector2(118,659),Vector2(1321,659),DIM)
	h.text(Vector2(118,690),"选择领取或存放后，关包对准箱柜按 E · 存放前需要拿出物品",17,GOLD)
	h.text(Vector2(118,723),"正在翻找物资。时间继续流逝，注意附近的脚步。",15,DIM)
