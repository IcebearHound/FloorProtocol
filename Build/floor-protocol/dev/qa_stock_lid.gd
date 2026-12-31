extends SceneTree
## Empty wells keep their place. If a teammate clears a shelf during a
## click, that click must not select something else or reverse direction.
const Storage=preload("res://scripts/storage_panel.gd")
const Caps=preload("res://scripts/pad_caps.gd")

class Cabinet extends Control:
	var view=Storage.new()
	var pack=preload("res://scripts/facility_pack.gd").new()
	var ground:
		get: return self
	var dropped=[]
	var state={"containers":{"supply_6":{"items":{"battery":3,"aid":1,"fuse":1}}},"remaining":799.}
	var inventory=preload("res://scripts/inventory.gd").new()
	var campaign
	var peer_id=1
	var container="supply_6"
	var role=2
	var font=preload("res://scripts/registry_skin.gd").BODY
	var sent=[]
	var dismissed=false
	var hud:
		get: return self
	var game:
		get: return self
	var local_player:
		get: return self
	var canvas:
		get: return self
	var guidance:
		get: return self
	var sound:
		get: return self

	func campaign_facility(): return false
	func ui(_k): pass
	func close(): dismissed=true
	func send(action,item):
		assert(action=="ground_bag")
		dropped.append(item)
	func request_action(action,detail):
		assert(action=="container_transfer")
		sent.append(detail)

	func line(a,b,ink,w=1.): draw_line(a,b,ink,w)
	func rect(box,ink): draw_rect(box,ink)
	func text(at,words,pt,ink): draw_string(font,at,words,HORIZONTAL_ALIGNMENT_LEFT,-1,pt,ink)
	func _draw(): view.draw()

var box=Cabinet.new()
var checks=0
var failed=0

func _initialize(): go.call_deferred()

func expect(ok: bool,reason: String):
	checks+=1
	if not ok:
		failed+=1
		print("FAIL ",reason)

func click(where: Vector2,stack=false):
	var event=InputEventMouseButton.new()
	event.button_index=MOUSE_BUTTON_LEFT; event.pressed=true
	event.position=box.get_global_transform_with_canvas()*where; event.shift_pressed=stack
	box.view.input(event)

func key(code: int,stack=false):
	var event=InputEventKey.new(); event.keycode=code
	event.pressed=true; event.shift_pressed=stack
	box.view.input(event)

func shot(title: String):
	var dir=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if dir.is_empty() or DisplayServer.get_name()=="headless": return
	box.queue_redraw(); await process_frame; await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_webp(dir.path_join(title+".webp"),false,.92)

func go():
	root.add_child(box)
	box.position=Vector2(0,0)
	box.size=Vector2(1440,900)
	box.scale=root.get_visible_rect().size/box.size
	var v=box.view
	v.panel=box
	v.present()
	var bag=box.inventory.counts
	var stock=v.stock()
	expect(v.selected==0 and v.side==0 and v.multi() and v.commands(false).size()==1,"first reachable loaded well")
	await shot("tray")
	var aid=v.cell(1,0)
	var fuse=v.cell(5,0)
	var cell=v.cell(0,0)
	stock.battery=0
	expect(aid==v.cell(1,0) and fuse==v.cell(5,0),"no shifting targets")
	click(cell.get_center())
	expect(box.sent.is_empty(),"no neighbour activation")
	click(fuse.get_center())
	expect(box.sent.pop_back()=="take:supply_6:fuse:1","one actual object")
	stock.battery=3; bag.battery=1
	v.present()
	var pair=v.commands(true)
	expect(pair.size()==2 and not pair[0].rect.intersects(pair[1].rect),"separate stable commands")
	expect(pair[0].title=="取出 ×2" and pair[1].title=="放入","fits two, not three")
	key(KEY_E,true); key(KEY_Q)
	expect(box.sent.is_empty(),"E and Q never move a stack through the open tray")
	click(pair[0].rect.get_center(),true)
	expect(box.sent.pop_back()=="take:supply_6:battery:2","never arm more than shown")
	click(pair[1].rect.get_center())
	expect(box.sent.pop_back()=="put:supply_6:battery:1","single deposit")
	bag.battery=3
	var one=v.commands(true)
	expect(one.size()==1 and one[0].which==1 and one[0].rect.position==pair[1].rect.position,"deposit never jumps underneath take")
	key(KEY_ENTER)
	click(pair[0].rect.get_center())
	expect(box.sent.is_empty(),"a full pocket must not deposit by mistake")
	await shot("pockets-full")
	bag.battery=0
	Caps.cursor=true; Caps.active=true
	click(v.batch_rect().get_center())
	expect(v.batch and v.commands(true)[0].key=="LMB","pad can switch to a stack by pointing")
	click(cell.get_center())
	expect(box.sent.pop_back()=="take:supply_6:battery:3","pad sends three")
	v.present()
	expect(not v.batch,"stack clears when closing")
	for k in v.Storage.ITEMS: stock[k]=1
	bag.battery=2; bag.aid=1; bag.fuse=1
	v.present()
	await shot("six")
	click(v.cell(1,1).get_center())
	expect(box.sent.is_empty() and v.side==1 and v.selected==1,"selecting the pocket does not put it away")
	click(v.commands(false)[1].rect.get_center())
	expect(box.sent.pop_back()=="put:supply_6:aid:1","right pocket puts back")
	expect(box.pack.cells.size()==24 and box.pack.cells.count("aid")==1,"belt and three rows do not duplicate inventory")
	click(box.pack.area(box.pack.cells.find("flashlight")).get_center())
	expect(v.commands(false).is_empty() and v.can_drop(),"personal light can be dropped, not stored")
	click(v.drop_rect().get_center())
	expect(box.dropped==["flashlight"] and box.sent.is_empty(),"only the chosen object goes to the floor")
	key(KEY_2)
	expect(box.pack.quick[1]=="flashlight" and box.pack.cells.count("flashlight")==1,"rebinding swaps one shortcut")
	key(KEY_G)
	expect(box.dropped==["flashlight","flashlight"],"G follows the same selected stack")
	Caps.active=false; Caps.cursor=false
	stock.clear()
	v.present()
	await shot("return")
	expect(v.side==1 and v.commands(false).size()==1,"can deposit into empty tray")
	click(Storage.CLOSE+Vector2(54,23))
	expect(box.dismissed,"close key is clickable")
	print("STOCK_LID checks=",checks," failures=",failed)
	box.queue_free()
	await process_frame; await process_frame
	quit(int(failed>0))
