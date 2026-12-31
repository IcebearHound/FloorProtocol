extends SceneTree
## Production receipt widgets and inventory request path. World/authority are
## small fixtures; the continuous route separately verifies real tool handoff.
const Chapter=preload("res://scripts/campaign/chapter_director.gd")
const Intro=preload("res://scripts/campaign/item_introduction.gd")
const Inventory=preload("res://scripts/inventory.gd")
class Caption extends Label:
	var identity="17"
	var bottom_limit=865.
class Phone extends RefCounted:
	var inventory_view=null
	func retain_inventory_view(): pass
	func reset_layout(): pass
	func stow_for_item(_key): pass
class Handbook extends RefCounted:
	var phone=Phone.new()
	var page=""
class Pointer extends RefCounted:
	func suspend(): pass
	func gameplay(): return true
class Game extends Node:
	var local_player
	var campaign
	var ui_block=false
	var phase="playing"
	var pointer=Pointer.new()
	var state={"elapsed":0.0}
class Pawn extends Node3D:
	var game
	var peer_id=1
	var downed=false
	var hidden=false
	var captured=false
	var monitor=false
	var traversing=false
	var revive_target=0
	var hold_key=""
	var inventory=Inventory.new()
class ReceiptChapter extends Chapter:
	var requests=[]
	var closes=0
	func request(action: String,value: String="",station: String=""):
		requests.append({"action":action,"value":value,"station":station})
	func close_panel(_teardown: bool=false):
		closes+=1; modal_key=""; panel.hide(); game.ui_block=false
var checks=[]
var failures=[]
var output="user://qa/item-receipts"
func _initialize(): call_deferred("run")
func check(ok: bool,detail: String):
	checks.append({"pass":ok,"detail":detail})
	if not ok: failures.append(detail); push_error(detail)
func capture(tag: String):
	await process_frame; await process_frame
	if DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(output.path_join(tag+"-"+RenderingServer.get_current_rendering_method()+".png"))

func fully_visible_in(area: ScrollContainer,control: Control) -> bool:
	return control.is_visible_in_tree() and control.size.y>0 and area.get_global_rect().grow(1).encloses(control.get_global_rect())

func multi_row_receipts(c,token: String):
	var intro=c.item_intro
	var outer=c.panel_body.get_parent() as ScrollContainer
	var caption=Caption.new(); caption.text="驿站员"
	c.panel.get_parent().add_child(caption); c.actions.textbox=caption
	var stock={"battery":1,"parts":2,"fixed_alarm":1,"camera":3,"bread":2}
	var previous=c.public.physical_items.bags[token].duplicate()
	c.public.physical_items.bags[token].merge(stock,true)
	var rows=[]
	for key in stock: rows.append({"key":key,"count":stock[key],"caption_id":17})
	rows.append({"key":"spiderbot","count":1,"caption_id":17})
	intro.pending=rows.duplicate(true); intro.tick()
	await capture("station-six")
	c.actions.layout_receipt_caption()
	var list=intro.receipt_grid.get_parent() as ScrollContainer
	check(intro.tiles.size()==6 and intro.selected_key=="spiderbot" and not intro.equip.disabled,"station shipment opens with the robot selected")
	check(not list.get_v_scroll_bar().visible and intro.tiles.values().all(func(card): return fully_visible_in(list,card)),"all six cards fit without scrolling")
	var buttons=[intro.receipt_bag,intro.equip,intro.receipt_dismiss]
	check(not outer.get_v_scroll_bar().visible and buttons.all(func(button): return fully_visible_in(outer,button) and not button.disabled),"all three actions are visible on first display")
	check(c.panel.get_global_rect().end.y<caption.get_global_rect().position.y,"the original station caption stays below the tray")
	intro.receipt_dismiss.pressed.emit()
	c.actions.restore_receipt_caption_layout(); caption.hide()

	# A third row must remain reachable without taking the controls with it.
	for key in ["repair_pliers","flashlight","tester","strap","wedge"]:
		rows.append({"key":key,"count":1,"caption_id":17})
	intro.shown.clear(); intro.pending=rows; intro.tick()
	await process_frame; await process_frame
	list=intro.receipt_grid.get_parent() as ScrollContainer
	var footer=intro.receipt_dismiss.get_parent()
	var original=footer.get_global_rect()
	intro.tiles.wedge.grab_focus()
	await capture("overflow-focus")
	check(list.scroll_vertical>0 and fully_visible_in(list,intro.tiles.wedge),"focus reveals the final row within the item list")
	check(not outer.get_v_scroll_bar().visible and original==footer.get_global_rect() and fully_visible_in(outer,footer),"the full action row stays fixed when the list scrolls")
	intro.receipt_dismiss.pressed.emit()
	c.public.physical_items.bags[token]=previous
	c.actions.textbox=null; caption.queue_free()

func request_grip(c,key: String,qty: int=1):
	var intro=c.item_intro
	var held=c.game.local_player.inventory.equipped
	var before=c.public.duplicate(true)
	var count=c.requests.size()
	intro.pending=[{"key":key,"count":qty}]; intro.tick()
	check(not c.panel.visible and not c.game.ui_block and c.requests.size()==count and held==c.game.local_player.inventory.equipped,"no modal, auto-equip or input capture for "+key)
	var grip=intro.grip
	check(is_instance_valid(grip) and grip.visible and grip.item==key and grip.quantity==qty and grip.art==Intro.Catalog.ui_icon(key),"one shortcut for actual quantity and texture: "+key)
	if not is_instance_valid(grip): return
	grip.elapsed=250; grip.refresh(c,Time.get_ticks_msec())
	await capture(key)
	var press=grip_key()
	press.echo=true
	check(not grip.input(c,press) and c.requests.size()==count,"auto-repeat cannot equip: "+key)
	press.echo=false
	check(grip.input(c,press) and c.requests.size()==count+1 and c.requests[-1].action=="equip_item" and c.requests[-1].value==key,"T requests only the tool held by this player: "+key)
	check(not grip.input(c,press) and c.requests.size()==count+1,"no duplicate request while awaiting ownership: "+key)
	check(c.public==before,"receipt does not move, consume or duplicate stock, change custody, flags or route: "+key)
	c.game.local_player.inventory.equipped=key
	grip.refresh(c,Time.get_ticks_msec())
	check(grip.raised and not grip.input(c,press),"confirmation only after the equipment snapshot: "+key)
	c.game.local_player.inventory.equipped=held
	grip.refresh(c,Time.get_ticks_msec())
	check(not grip.visible,"stowing withdraws T for "+key)

func grip_key() -> InputEventKey:
	var press=InputEventKey.new(); press.physical_keycode=KEY_T; press.pressed=true
	return press

# Medical handoffs and the evacuation toolbox go directly into the hands.
# No duplicate receipt or shortcut. Re-equipping from the bag stays possible.
func transfer(c,key: String):
	var intro=c.item_intro
	var before=c.public.duplicate(true)
	var count=c.requests.size()
	intro.pending=[{"key":key,"count":1}]; intro.tick()
	check(intro.pending.is_empty() and not c.panel.visible and not intro.grip.visible and not intro.recent.has(key) and c.requests.size()==count,"no second acquisition on transfer: "+key)
	check(intro.can_take(key),"the player actually owns the delivered "+key)
	c.campaign_inventory.equip(key)
	check(c.requests.size()==count+1 and c.requests[-1].action=="equip_item" and c.requests[-1].value==key and c.public==before,"explicit bag request preserves the original item: "+key)

func denied(c,key: String):
	var intro=c.item_intro
	var count=c.requests.size()
	intro.pending=[{"key":key,"count":1}]; intro.tick()
	check(not c.panel.visible and not intro.can_take(key) and not intro.grip.visible,"spent or another player's item has no prompt: "+key)
	check(not intro.grip.input(c,grip_key()),"stale key rejected: "+key)
	intro.take_out(key); c.campaign_inventory.equip(key)
	check(c.requests.size()==count,"both requests recheck custody: "+key)

func run():
	if not OS.get_environment("FLOOR_PROTOCOL_RECEIPT_RESULT_DIR").is_empty(): output=OS.get_environment("FLOOR_PROTOCOL_RECEIPT_RESULT_DIR")
	var receipt_suffix="headless" if DisplayServer.get_name()=="headless" else RenderingServer.get_current_rendering_method()
	if FileAccess.file_exists(output.path_join("report-"+receipt_suffix+".json")):
		push_error("Preserve receipt evidence; set FLOOR_PROTOCOL_RECEIPT_RESULT_DIR to a fresh directory")
		quit(1); return
	DirAccess.make_dir_recursive_absolute(output)
	var game=Game.new(); root.add_child(game)
	var p=Pawn.new(); game.add_child(p); game.local_player=p; p.game=game
	var c=ReceiptChapter.new(); c.game=game; game.campaign=c; c.active=true
	c.actions.c=c; c.handbook=Handbook.new(); c.campaign_inventory.c=c; c.item_intro.c=c
	var token="receipt-test-owner"
	c.public={"stage":"home","five_day":{"version":2,"event":"D1-01","world":{}},"physical_items":{"members":{"1":token},"bags":{token:{"repair_pliers":1,"flashlight":1,"camera":2}},"charged_banks":{}},"phone_profiles":{}}
	c.ui=CanvasLayer.new(); root.add_child(c.ui)
	c.panel=PanelContainer.new(); c.panel.position=Vector2(245,158); c.panel.size=Vector2(950,595); c.panel.theme=load("res://assets/ui/bloodlines/theme.tres"); var screen=Control.new(); c.ui.add_child(screen); screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.add_child(c.panel)
	var margin=MarginContainer.new(); c.panel.add_child(margin)
	# Match Chapter.build_ui: omitting the 40 px vertical padding hides overflow.
	for side in ["left","right"]: margin.add_theme_constant_override("margin_"+side,26)
	for side in ["top","bottom"]: margin.add_theme_constant_override("margin_"+side,20)
	var scroll=ScrollContainer.new(); scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED; margin.add_child(scroll)
	c.panel_body=VBoxContainer.new(); c.panel_body.size_flags_horizontal=Control.SIZE_EXPAND_FILL; scroll.add_child(c.panel_body); c.panel.hide()
	var intro=c.item_intro
	var before=c.public.duplicate(true)
	var equipped_before=p.inventory.equipped
	check(Intro.description("parcel",c.public).contains("先放你家") and not Intro.description("parcel",c.public).contains("签收"),"current parcel receipt agrees with already-read original SMS")
	check(Intro.description("spiderbot",c.public).contains("车库") and not Intro.description("spiderbot",c.public).contains("二楼"),"robot receipt points to current garage dock")
	check(Intro.description("repair_pliers",c.public).contains("拿在手里") and Intro.description("repair_pliers",c.public).contains("周师傅"),"pliers receipt explains actual physical handoff")
	var lens=Intro.description("camera",c.public)
	check("按 E 取景" in lens and "回车安装" in lens and "Esc" in lens,"E previews a lens; only confirmation installs it")
	var glass=Intro.description("replacement_glass",c.public)
	check("清理碎玻璃" in glass and "按 E 拿出" in glass and "按住 E" in glass,"the replacement pane explains clearing, drawing and fitting")
	var linen=Intro.description("cloth",c.public)
	check("绿箱" in linen and "按 E 拿出" in linen and "再按 E 放进去" in linen and "关好前门" in linen,"the clean cloth has a real handoff, not a generic storage suggestion")
	check(Intro.description("parcel",{}).contains("签收"),"non-story description remains separate from current story")
	for item in ["repair_stock","spiderbot","portable_power","fixed_alarm","hatch_brace","cloth","camera"]:
		var steps=Intro.description(item,c.public).split("\n")
		check(steps.size()>=3 and not steps.has(""),"distinct actions in the optional notes: "+item)
	var papers={"five_day":{"codes":{"section":"M-36"},"items":{}}}
	for item in ["blueprint","plate_rubbing"]:
		check("M-36" not in Intro.description(item,papers),"no unearned section before collecting "+item)
		papers.five_day.items[item]=true
		check(Intro.description(item,papers).begins_with("维护段 M-36\n"),"player can compare the two real section numbers: "+item)
	check("右键" in Intro.description("blueprint",papers) and "维护入口" in Intro.description("plate_rubbing",papers),"inspect the drawing and use the rubbing at the entrance")
	var tools=[{"key":"repair_pliers","count":1},{"key":"flashlight","count":1},{"key":"camera","count":1},{"key":"camera","count":1}]
	intro.pending=tools.duplicate(true)
	intro.tick()
	check(intro.pending.is_empty() and intro.current.get("entries",[]).size()==3,"only identical item stacks merge")
	check(c.modal_key=="item_intro" and c.panel.visible and game.ui_block,"mixed receipt is a deliberate selection")
	check(intro.tiles.size()==3 and c.panel_body.find_children("TakeOut_*","Button",true,false).size()==1,"one action belongs to the selected item")
	check(c.requests.is_empty() and p.inventory.equipped==equipped_before,"showing receipt never automatically equips or spends")
	for key in ["camera","flashlight","repair_pliers"]:
		var tile=intro.tiles[key]
		tile.pressed.emit()
		check(tile.button_pressed and intro.selected_key==key and not intro.equip.disabled and intro.equip.name=="TakeOut_"+key,"select then take out: "+key)
	check(intro.tiles.camera.get_node("QuantityLane/ItemQuantity").text=="×2" and intro.tiles.camera.get_node("ItemName").text.contains("摄像头"),"merged stack has a separate quantity lane")
	await capture("bundle")
	var button=intro.equip
	button.pressed.emit()
	check(c.requests.size()==1 and c.requests[0].action=="equip_item" and c.requests[0].value=="repair_pliers","selection uses the original inventory request")
	check(not c.panel.visible and not game.ui_block,"take-out returns control before requesting equip")
	button.pressed.emit()
	check(c.requests.size()==1,"stale double-click cannot repeat request after receipt closes")
	check(c.public==before,"selection never grants items, money or story flags")
	intro.tick(); check(not c.panel.visible,"bundle does not reopen separate per-item modals")
	# The already acknowledged set is now a passive pickup, with a live expiry.
	intro.pending=tools.duplicate(true); intro.tick()
	check(not c.panel.visible and intro.recent.camera.count==2 and intro.recent.size()==3,"repeated acquisitions keep the player in control")
	check(intro.pickup_stack.get_node("Pickup_camera/Delta").text=="+2","receipt shows the gain rather than the current inventory count")
	await capture("collected")
	var deadline=intro.until
	intro.retire_spent({"camera":2},{"camera":0})
	check(not intro.recent.has("camera") and intro.recent.size()==2 and intro.until==deadline,"handoff removes only the spent row and never restarts the timer")
	intro.until=Time.get_ticks_msec()+185; intro.tick()
	check(intro.pickup.modulate.a>0. and intro.pickup.modulate.a<1.,"passive rail recedes before its deadline")
	intro.until=0; intro.tick()
	check(intro.recent.is_empty() and not intro.pickup.visible,"the passive rail retires")
	intro.pending=[{"key":"flashlight","count":1},{"key":"journal","count":1},{"key":"camera","count":2}]; intro.tick()
	check(intro.pickup.modulate.a==1.,"new acquisition is immediately legible")
	check(intro.pending.size()==2 and intro.pending.front().key=="journal" and intro.recent.keys()==["flashlight"],"journal never merges with adjacent acquisitions")
	intro.until=0; intro.pending=[{"key":"battery","count":1,"facility":true},{"key":"aid","count":1,"facility":true},{"key":"camera","count":1}]; intro.tick()
	check(intro.recent.keys()==["battery","aid"] and intro.pending.size()==1 and intro.pending.front().key=="camera" and not c.panel.visible,"facility pickups share a rail but never merge with campaign receipts")
	intro.until=0; intro.shown.clear()
	intro.pending=tools.duplicate(true)+[{"key":"blueprint","count":1}]; intro.tick()
	intro.tiles.blueprint.pressed.emit()
	check(intro.equip.disabled,"an unowned item is not actionable")
	intro.take_out("blueprint")
	intro.tiles.camera.pressed.emit()
	c.public.physical_items.bags[token].camera=0; intro.equip.pressed.emit()
	check(c.requests.size()==1 and c.panel.visible,"loss of custody after selection prevents equip")
	c.public.physical_items.bags[token].camera=2
	intro.receipt_dismiss.pressed.emit()
	check(c.requests.size()==1 and not c.panel.visible,"one stow acknowledges all items without a request")
	c.public.five_day.world.cargo={"holder":1,"stored":false}
	check(Intro.description("parcel",c.public).contains("按 B") and Intro.description("parcel",c.public).contains("收起后"),"parcel receipt explains re-equipping deliberately stowed cargo")
	await request_grip(c,"parcel")
	c.public.five_day.world.erase("cargo")
	c.close_panel(); c.public.physical_items.bags[token].dirty_sheet=1; c.public.physical_items.bags[token].laundry_ticket=1
	intro.pending=[{"key":"laundry_ticket","count":1},{"key":"dirty_sheet","count":1}]; intro.tick()
	check(Intro.Catalog.title("dirty_sheet")=="待洗外套" and Intro.Catalog.title("laundry_ticket")=="4号取衣票","laundry item titles match the authored coat and ticket dialogue")
	check(Intro.description("dirty_sheet",c.public).contains("04 号洗衣机") and Intro.description("laundry_ticket",c.public).contains("对面自取"),"receipt preserves actual machine instruction and already-issued ticket clue")
	var coat_icon=Intro.Catalog.icon("dirty_sheet"); var ticket_icon=Intro.Catalog.icon("laundry_ticket")
	check(coat_icon!=ticket_icon and not coat_icon.resource_path.ends_with("inventory.png") and not ticket_icon.resource_path.ends_with("inventory.png"),"laundry clothing and paper ticket have distinct semantic icons instead of two fallback backpacks")
	check(coat_icon.get_width()>0 and coat_icon.get_height()>0 and ticket_icon.get_width()>0 and ticket_icon.get_height()>0,"existing clothing and paper icon assets both load as usable textures")
	intro.tiles.laundry_ticket.pressed.emit()
	check(intro.equip.disabled,"the ticket cannot be equipped")
	intro.tiles.dirty_sheet.pressed.emit()
	var coat=c.panel_body.find_child("TakeOut_dirty_sheet",true,false)
	check(intro.current.get("entries",[]).size()==2 and is_instance_valid(coat) and c.panel_body.find_child("TakeOut_laundry_ticket",true,false)==null,"ticket and coat share one readable receipt with explicit coat take-out")
	check(c.requests.size()==2,"laundry receipt does not auto-equip or consume clothing")
	await capture("laundry")
	coat.pressed.emit()
	check(c.requests.size()==3 and c.requests[-1].action=="equip_item" and c.requests[-1].value=="dirty_sheet" and c.public.physical_items.bags[token].dirty_sheet==1,"coat shortcut uses original equip request and preserves stock until actual loading")
	coat.pressed.emit(); check(c.requests.size()==3,"closed laundry receipt cannot repeat an old equip callback")
	c.close_panel()
	var fuel_items=["portable_power","tester","strap","alley_module","wedge"]
	var fuel_rows=[]; var fuel_textures=[]
	for fuel_item in fuel_items:
		var quantity=2 if fuel_item=="wedge" else 1
		c.public.physical_items.bags[token][fuel_item]=quantity; fuel_rows.append({"key":fuel_item,"count":quantity})
		var texture=Intro.Catalog.icon(fuel_item)
		check(texture!=null and texture.get_width()>0 and texture.get_height()>0 and texture.resource_path=="res://assets/phone/icons/five_"+fuel_item+".res","fuel item loads its actual prop texture: "+fuel_item)
		fuel_textures.append(texture)
	check(fuel_textures.size()==5 and fuel_textures.all(func(texture): return fuel_textures.count(texture)==1),"all five fuel tools have different prop icons")
	var power_text=Intro.description("portable_power",c.public)
	check("备餐台的墙插" in power_text and "按住 E" in power_text and "五格灯" in power_text and "厨房物资台" in power_text,"distinguish the actual charging outlet and the later backup connection")
	var module_text=Intro.description("alley_module",c.public)
	check("断路检查" in module_text and "按住 E" in module_text and "背包取用" in module_text and Intro.description("tester",c.public).contains("测试接点"),"the panel consumes a packed spare after the prepared contact check")
	check(Intro.description("dirty_sheet",c.public).contains("按 E 放进去") and not Intro.description("dirty_sheet",c.public).contains("保留取衣票"),"coat instruction does not promise to retain the ticket consumed by loading")
	var fuel_before=c.public.duplicate(true); intro.pending=fuel_rows.duplicate(true); intro.tick()
	check(intro.current.get("entries",[]).size()==5,"the tools and both wedges share one acquisition receipt")
	await capture("fuel")
	check(c.panel.size.x<=728 and c.panel.size.y<=350 and fully_visible_in(scroll,intro.receipt_dismiss) and intro.receipt_grid.columns==5,"the five-tool tray fits one row with its actions visible")
	check(c.panel_body.find_children("ItemIntroDismiss","Button",true,false).size()==1,"one stow for the five types of supplies")
	for fuel_item in fuel_items:
		if not c.panel.visible:
			intro.shown.clear(); intro.pending=fuel_rows.duplicate(true); intro.tick()
		intro.tiles[fuel_item].pressed.emit()
		var take=c.panel_body.find_child("TakeOut_"+fuel_item,true,false)
		var request_count=c.requests.size()
		take.pressed.emit()
		check(c.requests.size()==request_count+1 and c.requests[-1].action=="equip_item" and c.requests[-1].value==fuel_item,"fuel tool shortcut requests deliberate original equipment: "+fuel_item)
		take.pressed.emit(); check(c.requests.size()==request_count+1,"closed fuel receipt rejects stale tool shortcut: "+fuel_item)
	check(c.public==fuel_before,"fuel receipt and take-out shortcuts never grant, consume or duplicate original supplies")
	var physical=preload("res://scripts/campaign/physical_items.gd")
	check(physical.ASSETS.strap=="fixed_strap" and physical.ASSETS.cloth=="canvas" and physical.ASSETS.dirty_sheet=="canvas","only fixed strap changes model; laundry cloth and coat keep their authored meshes")
	var library=preload("res://scripts/asset_library.gd").new()
	var held=preload("res://scripts/held_prop_factory.gd").create("strap",library)
	check(held.get_child(0).name=="FoldedFixedStrap" and held.get_child(0).has_node("FoldedWovenBand") and held.get_child(0).has_node("ShortFreeEnd"),"production held-prop factory uses original folded strap and buckle model")
	check(library.bounds(held).size.length()>.2 and library.bounds(held).size.length()<.5,"original fixed strap is scaled to an actual handheld size")
	held.free(); library.cache.clear(); library.material_cache.clear(); library.manifest_cache.clear()
	c.close_panel(); c.public.physical_items.bags[token].clinic_crate=1
	check(Intro.Catalog.icon("clinic_crate")==Intro.Catalog.icon("parcel") and not Intro.Catalog.icon("clinic_crate").resource_path.ends_with("inventory.png"),"medical crate world stamp uses the box, never a fallback backpack")
	check(Intro.description("clinic_crate",c.public).contains("按 E 放上车") and Intro.description("clinic_crate",c.public).contains("按住 E 握把"),"medical crate instruction distinguishes loading from pushing")
	await request_grip(c,"clinic_crate")
	c.public.physical_items.bags[token].repair_stock=4
	var repair_icon=Intro.Catalog.icon("repair_stock")
	check(Intro.Catalog.title("repair_stock")=="四门固定配件" and repair_icon.resource_path.ends_with("five_repair_stock.res") and repair_icon.get_width()>=128 and repair_icon.get_height()>=128,"four-door sets keep their authored world stamp")
	var frame_text=Intro.description("repair_stock",c.public)
	check("每扇门用一组" in frame_text and "门框" in frame_text and "按住 R" in frame_text and "按住左键" in frame_text and "按住 E" not in frame_text,"frame stock distinguishes the front-door work key from the other doors and the handle")
	await request_grip(c,"repair_stock",4)
	c.public.spiderbot={"owned":true,"packed":true,"inventory_holder":token}
	await multi_row_receipts(c,token)
	var robot_description=Intro.description("spiderbot",c.public)
	check("充电座按 E 放下" in robot_description and "按 R 遥控" in robot_description and "机器狗按 E 收起" in robot_description,"robot distinguishes deployment, remote connection and packing")
	await request_grip(c,"spiderbot")
	c.public.spiderbot.inventory_holder="another-owner"
	denied(c,"spiderbot")
	c.public.spiderbot.inventory_holder=token; c.public.spiderbot.packed=false
	denied(c,"spiderbot")
	c.public.five_day.event="D5-03"
	c.public.five_day.world.well_repair={"selected":1,"holder":1,"inserted":false}
	c.public.five_day.world.well_lift={"owner":1}
	await request_grip(c,"well_bypass")
	intro.pending=[{"key":"well_bypass","count":1}]; intro.tick()
	var n=c.requests.size()
	check(intro.grip.visible,"well bypass held before the transfer")
	c.public.five_day.world.well_repair.holder=2
	check(not intro.grip.input(c,grip_key()) and c.requests.size()==n,"custody lost even between draw and input prevents equip")
	denied(c,"well_bypass")
	c.public.five_day.world.well_repair.holder=1; c.public.five_day.world.well_repair.inserted=true
	denied(c,"well_bypass")
	for brace_key in ["hatch_brace","hatch_bar"]:
		var place="hatch_brace" if brace_key=="hatch_brace" else "hatch_struggle"
		var mode="mode" if brace_key=="hatch_brace" else "bar"
		c.public.five_day.event="D5-04" if brace_key=="hatch_brace" else "D5-06"
		c.public.five_day.world[place]={mode:"carried","holder":1,"token":token}
		await request_grip(c,brace_key)
		c.public.five_day.world[place].holder=2
		denied(c,brace_key)
		c.public.five_day.world[place].holder=1; c.public.five_day.world[place][mode]="installed"
		denied(c,brace_key)
	c.public.five_day.event="D5-07"
	for item in ["dirty_canvas","medical_kit","dressing","water"]:
		var key=str(physical.CARE[item])
		c.public.five_day.world.medical_care={"supplies":{item:{"mode":"held","holder":token}}}
		transfer(c,key)
		c.public.five_day.world.medical_care.supplies[item].holder="another-owner"
		denied(c,key)
		c.public.five_day.world.medical_care.supplies[item]={"mode":"dirty" if item=="dirty_canvas" else "clean","holder":""}
		denied(c,key)
	c.public.five_day.event="D5-03"
	c.public.five_day.world.well_tools={"mode":"taken","holder":1,"token":token}
	await request_grip(c,"well_toolbox")
	c.public.five_day.world.well_tools.holder=2
	denied(c,"well_toolbox")
	c.public.five_day.world.well_tools={"mode":"stored","holder":0,"token":""}
	denied(c,"well_toolbox")
	c.public.five_day.event="E-01"
	c.public.five_day.world.evacuation={"route":{"cargo":{"mode":"held","holder":token}}}
	transfer(c,"evac_toolbox")
	c.public.five_day.world.evacuation.route.cargo.holder="another-owner"
	denied(c,"evac_toolbox")
	c.public.five_day.world.evacuation.route.cargo={"mode":"packed","holder":"","stowed":true}
	denied(c,"evac_toolbox")
	c.ui.queue_free(); c.free(); game.queue_free(); await process_frame
	preload("res://scripts/campaign/item_catalog.gd").icon_cache.clear()
	var suffix="headless" if DisplayServer.get_name()=="headless" else RenderingServer.get_current_rendering_method()
	FileAccess.open(output.path_join("report-"+suffix+".json"),FileAccess.WRITE).store_string(JSON.stringify({"checks":checks.size(),"failures":failures,"details":checks,"scope":"Production receipt widget and inventory request path; authority and world are fixtures. No actual gameplay handoff or full acquisition sequence claim."},"\t"))
	print("ITEM_RECEIPT_RESULT ",checks.size()," checks; ",failures.size()," failures")
	quit(0 if failures.is_empty() else 1)
