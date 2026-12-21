extends "res://dev/qa_five_day_continuous.gd"
## Save the original shot and stock outside this normal-input kitchen visit.
const Cold=preload("res://scripts/campaign/cold_shelves.gd")
const Shelf=preload("res://scripts/campaign/fridge_storage.gd")

func move_feet(home: Node3D,x: float,z: float):
	p.global_position=home.to_global(Vector3(x,.504,z))
	p.target_pos=p.position; p.last_safe=p.position; p.velocity=Vector3.ZERO
	await step(14)

func point_at(home: Node3D,at: Vector3):
	var mark=Marker3D.new()
	home.add_child(mark); mark.position=at
	await aim(mark); mark.queue_free()
	await step(8)

func shelf_test(home: Node3D):
	var box=home.get_node("Icebox")
	var hinge=home.get_node("Gameplay/FridgeDoor")
	var index=c.targets.fridge
	print("ICEBOX closed=",home.to_local(hinge.global_position)," shell=",box.position," aim=",home.to_local(index.global_position))
	await move_feet(home,3.595,-2.235)
	await aim(index)
	await step(8)
	print("ICEBOX key=",c.aim()," body=",home.to_local(p.global_position)," hint=",c.prompt.text)
	await capture_endpoint("cold-door")
	if not check(c.aim()=="fridge","actual door target still owns the cabinet"): return
	dispatched_key(KEY_E); dispatched_key(KEY_E,false)
	await step(57)
	if not check(c.panel.visible and c.modal_key=="fridge" and c.public.flags.fridge_open and absf(hinge.rotation.y+1.6)<.014,"E opens the same hinge and stock surface"):return
	check(box.get_node("ColdLamp").visible,"powered refrigerator lights only after release")
	await capture_endpoint("first-open")
	var before=c.campaign_inventory.contents()
	var key_name="water" if int(before.get("water",0))>0 else "food"
	var store_button=find_slot(false,key_name)
	if not is_instance_valid(store_button): print("ICEBOX held=",before," stock=",Shelf.contents(c.public.flags))
	if not await opening_click(store_button,"place "+key_name+" on the real shelf"):return
	await step(15)
	var f=c.public.flags
	var stock=Shelf.contents(f)
	check(int(stock.get(key_name,0))>=1 and int(c.campaign_inventory.contents().get(key_name,0))==int(before[key_name])-1,"the bag relinquishes the placed object")
	check(see(box,stock),"shelf geometry and storage count agree after placement")
	await capture_endpoint("one-stored")
	if not await opening_click(find_slot(true,key_name),"take "+key_name+" back out"):return
	await step(15)
	check(int(c.campaign_inventory.contents().get(key_name,0))==int(before[key_name]) and see(box,Shelf.contents(c.public.flags)),"retrieval restores physical stock without a phantom carton")
	var reserve=c.model.data.flags.duplicate(true)
	c.model.data.flags.fridge_storage={"dumplings":1,"noodle_soup":1,"pizza":1,"sandwich":1,"muffin":1,"curry":1}
	c.public=c.model.public_view()
	c.open_panel("fridge")
	await step(20)
	check(see(box,c.public.flags.fridge_storage) and find_slot(false,key_name).disabled,"six different entries occupy six places and block the seventh")
	await capture_endpoint("full-case")
	check(c.panel.position.x>c.panel.get_parent().size.x*.5 and c.panel.position.y+c.panel.size.y<c.panel.get_parent().size.y and c.panel_body.get_parent().get_h_scroll_bar().max_value<=c.panel_body.get_parent().size.x+1.,"right hand rack fits and leaves the real door in view")
	c.panel.hide()
	await capture_endpoint("lit-shelf")
	c.panel.show()
	dispatched_key(KEY_ESCAPE); dispatched_key(KEY_ESCAPE,false)
	await step(54)
	check(not c.panel.visible and absf(hinge.rotation.y)<.01 and not box.get_node("ColdLamp").visible,"Escape returns the doors and turns off the light without touching stock")
	c.model.data.flags=reserve; c.model.data.flags.fridge_open=false
	c.public=c.model.public_view()
	c.open_panel("bath_storage")
	await step(15)
	await capture_endpoint("spare-rack")
	check(c.panel.visible and c.panel_body.has_node("Transfer"),"the same storage trays accept medical supplies at the reserve")
	c.close_panel()

func find_slot(take: bool,item: String):
	for b in c.panel_body.find_children("Take*" if take else "Store*","Button",true,false):
		if b.item==item:return b
	return null

func see(box: Node3D,stock: Dictionary) -> bool:
	var names=[]
	for i in 6:
		var loc=box.get_node("Shelf%d"%i)
		if not loc.get_child_count(): continue
		var node=loc.get_child(0)
		var bounds=node.transform*node.get_aabb()
		print("CHILLED ",i," ",node.name," y=",loc.position.y," contact=",bounds.position.y," size=",bounds.size)
		if loc.get_child_count()!=1 or not node.is_visible_in_tree() or absf(bounds.position.y)>.002: return false
		names.append(str(node.name).trim_prefix("Chilled_"))
	return names==Cold.slots(stock)

func table_test(home: Node3D):
	var replica=c.map.get_node("Buildings/A02/Table")
	var pad=c.targets.charger_3
	var z=replica.global_transform*replica.get_aabb()
	var room=home.get_node("DiningRoom")
	var top=z.end.y
	var offset=pad.global_position.y-preload("res://scripts/campaign/wireless_pad.gd").BASE_HEIGHT-top
	var plate=room.get_node("Rotor")
	var angle=plate.rotation.y
	await step(5)
	print("TEA_ROOM dx=",offset," seat=",home.to_local(pad.global_position)," top=",top)
	check(absf(offset)<.001 and not replica.visible and not c.map.get_node("Buildings/A02/Chair_03").visible,"new oak rim uses the live wireless contact plane")
	check(absf(angle_difference(angle,plate.rotation.y))>.0001,"live airfoils use game time")
	const Fan=preload("res://scripts/campaign/tea_room.gd")
	var survey=c.furniture.setup_meshes().map(func(pair):return str(pair[0].name))
	for chair in Fan.CHAIRS:
		check(survey.has(chair[0]) and c.furniture.furniture.has("furniture_a02_"+chair[0]),"chair remains selectable in both build orders: "+chair[0])
	var prev=plate.rotation.y
	Fan.coast(plate,false,.32)
	check(plate.rotation.y!=prev and plate.get_meta("omega")<Fan.AIR,"rotor coasts through a cut")
	Fan.coast(plate,false,6.)
	prev=plate.rotation.y
	Fan.coast(plate,false,.1)
	check(plate.rotation.y==prev and plate.get_meta("omega")==0.,"stationary rotor does not drift")
	Fan.coast(plate,true,.18)
	check(plate.rotation.y!=prev,"powered rotor restarts in place")
	var lens=p.camera
	var saved=lens.global_transform
	var mode=game.process_mode
	game.process_mode=Node.PROCESS_MODE_DISABLED
	for frame in [["laid",Vector3(2.06,2.01,1.04),Vector3(3.88,1.358,-.07)],
		["summer",Vector3(2.013,1.99,-1.813),Vector3(3.664,2.538,.062)],
		["moss",Vector3(4.81,2.097,4.69),Vector3(2.114,1.28,5.527)],
		["herringbone",Vector3(3.266,1.681,5.287),Vector3(3.744,1.18,2.391)]]:
		lens.global_position=home.to_global(frame[1]); lens.look_at(home.to_global(frame[2]))
		for i in 6: await process_frame
		await capture_endpoint(frame[0])
	lens.global_transform=saved
	game.process_mode=mode

func route():
	await step(18)
	var home=c.map.get_node("Buildings/HouseA")
	await table_test(home)
	var board=c.Fruit
	var data=c.model.data
	var rations=data.supplies.duplicate()
	if not check(c.targets.has(board.TARGETS[0]),"fresh or prepared board registers actual fruit surfaces"):return
	var first=c.targets[board.TARGETS[0]]
	var second=c.targets[board.TARGETS[1]]
	var source=c.Nutrition.state(data,p.peer_id)
	source.hunger=75.; source.hydration=68.
	c.public=c.model.public_view()
	await move_feet(home,1.933,-4.194)
	await point_at(home,Vector3(3.249,1.667,-4.085))
	await capture_endpoint("kitchen")
	await move_feet(home,2.229,-4.418)
	await aim(first)
	await step(7)
	print("PEEL key=",c.aim()," red=",home.to_local(first.global_position)," feet=",home.to_local(p.global_position)," prompt=",c.prompt.text)
	await capture_endpoint("apple-aim")
	if not check(c.aim()==board.TARGETS[0] and c.prompt.text.contains("苹果"),"crosshair chooses the individual apple, not the neighbour"):return
	var before=source.duplicate(true)
	dispatched_key(KEY_E); dispatched_key(KEY_E,false)
	await step(7)
	if not check(c.nutrition_view.effects.has(p.peer_id) and int(data.flags.get("apples_taken",0))==1 and not first.visible and second.visible,"one E removes only the red cheek"): return
	c.perform(p.peer_id,"taste_fruit","",board.TARGETS[1])
	check(data.flags.apples_taken==1,"a second resident request cannot spend another object for the same busy player")
	print("PEEL readings=",source," from=",before," gain=",c.survival.supply_gain.gain)
	check(source.hunger>before.hunger+8 and source.hunger<=before.hunger+9.1 and source.hydration>before.hydration+4 and source.hydration<=before.hydration+5.1 and data.supplies==rations,"nine hunger and five hydration minus real time; shared stock unmodified")
	p.pitch=-.423
	var tasted=false
	var seen=false
	var near=INF
	var grip=INF
	var far=0.
	var count=0
	for j in 108:
		var fx=c.nutrition_view.effects.get(p.peer_id,{})
		if fx.is_empty(): break
		var solve=c.nutrition_view.item_hands[p.peer_id].apple
		if solve and is_finite(solve.palm_gap):
			count+=1
			grip=minf(grip,solve.palm_gap)
			far=maxf(far,solve.palm_gap)
			if fx.time>.79: near=minf(near,solve.lip.distance_to(solve.center))
		if not seen and fx.time>=.27:
			seen=true
			await capture_endpoint("apple-lift")
			p.pitch=-.53
		if not tasted and fx.get("tasted",false):
			var prop=c.nutrition_view.props[p.peer_id]
			tasted=prop.get_child(0).mesh==board.specimen(0,true) and game.sound.samples.has("apple_crunch")
			await capture_endpoint("apple-bite")
		if tasted and fx.time>=1.221:
			await capture_endpoint("apple-return")
			break
		await step()
	print("PEEL hand=",count," pad=",grip,"..",far," lip=",near)
	check(count>=4 and grip>-.009 and far<.012 and near<.079,"the skin of the cupped palm and the mouth meet the fruit")
	check(tasted,"original serving changes once at the bite and plays its positional cue")
	await step(85)
	await aim(first)
	c.perform(p.peer_id,"taste_fruit","",board.TARGETS[0])
	check(first.collision_layer==0 and data.flags.apples_taken==1 and c.aim()!=board.TARGETS[0],"no second spend or stale ray on the empty place")
	await capture_endpoint("one-gone")
	await aim(second)
	check(c.aim()==board.TARGETS[1],"green apple remains individually reachable")
	var prior=source.duplicate(true)
	source.hunger=100.; source.hydration=100.
	c.public=c.model.public_view()
	c.perform(p.peer_id,"taste_fruit","",board.TARGETS[1])
	check(board.hint(c,board.TARGETS[1]).is_empty() and data.flags.apples_taken==1,"full needs suppress both the hint and the spend")
	source.merge(prior,true)
	c.public=c.model.public_view()
	var record=JSON.parse_string(JSON.stringify(data))
	check(c.model.valid(record) and record.flags.apples_taken==1,"the shared missing fruit survives a real save round trip")
	record.flags.apples_taken=8
	check(not c.model.valid(record),"no fourth slot accepted on load")
	await move_feet(home,2.023,-3.425)
	await point_at(home,Vector3(3.21,1.542,-3.407))
	await capture_endpoint("paper-box")
	await move_feet(home,4.345,-4.829)
	await point_at(home,Vector3(3.242,1.685,-4.458))
	await capture_endpoint("clear-pitcher")
	await shelf_test(home)
	await move_feet(home,1.923,3.201)
	c.perform(p.peer_id,"taste_fruit","",board.TARGETS[1])
	check(data.flags.apples_taken==1,"authority rejects a distant snack")
