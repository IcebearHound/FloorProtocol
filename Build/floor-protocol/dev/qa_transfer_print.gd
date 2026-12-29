extends "res://dev/qa_maintenance.gd"
## Isolate a desk for rendered camera / timing / reach checks; the continuous
## walk test separately runs navigation, active threats and departure.
const KEY="campaign_manifest"
func release():
	game._accept_input(p.peer_id,{"pos":p.position,"yaw":p.yaw,"pitch":p.pitch,"hold":false,"target":KEY})
	game._tick_players(.02)
	await floor_test.wait(.13)

func drill():
	p=game.local_player
	game.set_physics_process(false); p.set_physics_process(false)
	game.director.automatic=false; game.monsters.automatic=false
	game.pointer=TestPointer.new(); game.pointer.game=game; game.pointer.focused=true; game.pointer.engaged=true
	var print_view=c.facility_story.scene.find_child("TransferPrint",true,false)
	if not check(is_instance_valid(print_view) and not game.state.campaign_manifest,"fresh transfer desk"): return
	var at=game.world.targets[KEY].position
	# A remote bed assignment can remain in the old live projection on reload.
	var own=c.public.safe07.live.get(str(p.peer_id),{}).duplicate()
	var stub=c.public.evidence.has("morning_stub")
	if stub and not own.is_empty():
		c.public.safe07.live[str(p.peer_id)]={"bed":(int(own.bed)+1)%8}
	floor_test.pose(Vector3(at.x,0,at.z+3.1),at)
	floor_test.held(KEY,2.4)
	if not check(not game._near(p,KEY) and p.hold_progress==0 and not game.state.campaign_manifest,"the archive cannot be lifted from the doorway"): return
	if not reach(KEY): return
	await floor_test.wait(.25)
	if stub and not own.is_empty():
		c.public.safe07.live[str(p.peer_id)]=own
		if not check(print_view.bed.text=="%02d  床"%(int(own.bed)+1),"ticket belongs to the original guest even after peer id turnover"): return
	var stock=game.state.containers.supply_campaign.duplicate(true)
	var photo=print_view.card
	floor_test.held(KEY,.97)
	await floor_test.wait(.72)
	await floor_test.shot("first-look")
	if not check(print_view.held and not game.state.campaign_manifest and photo.is_visible_in_tree() and print_view.hand.cuff.visible and print_view.hand.arm.patient_arm.is_visible_in_tree(),"original arm shows one print before the hold commits"): return
	if not check(print_view.still.frame==print_view.still.LAST and print_view.still.double.appearance==p.avatar.appearance and print_view.still.left==c.public.evidence.has("morning_bowl") and print_view.serial.text=="S-"+str(c.public.code) and is_instance_valid(print_view.stub)==c.public.evidence.has("morning_stub"),"printed double, stub and number match the morning decision and this avatar"): return
	await release()
	if not check(not game.state.campaign_manifest and not print_view.held and not print_view.hand.cuff.visible and photo.transform.is_equal_approx(print_view.home),"early release returns print and cancels the comparison"): return
	if not check(c.facility_story.manifest_frame()==null,"letting go early cannot file a transfer photograph"): return
	floor_test.held(KEY,2.15)
	await floor_test.wait(.62)
	await floor_test.shot("verified")
	if not check(game.state.campaign_manifest and game.state.containers.supply_campaign==stock and not game.ui_block and p.camera.current,"comparison retains control, inventory and sight line"): return
	await release(); await floor_test.shot("on-desk")
	floor_test.held(KEY,1.1); await floor_test.wait(.61)
	await floor_test.shot("repeat")
	if not check(p.hold_progress==0 and print_view.card==photo and print_view.held,"reopen the same print without restarting the job"): return
	await release()
	check(not print_view.held and photo.visible and not print_view.hand.arm.view_light.visible and p.hold_key.is_empty(),"the print stays on the desk without an overlay")
	if not c.public.evidence.has("morning_return"): return
	var phone=c.handbook.phone
	phone.apps.record_target="fact:morning_return"
	phone.open("evidence"); await floor_test.wait(.48)
	var desk=c.panel.find_child("RecordDesk",true,false)
	if not check(is_instance_valid(desk) and desk.selected=="fact:morning_return","the original control-room record is still addressable"): return
	var pin=desk.find_child("PinRecord",true,false)
	if not check(pin.text.contains("存根" if stub else "碗底"),"the pin offers only the object actually chosen"): return
	await tap(KEY_Q); await floor_test.wait(.32)
	desk=c.panel.find_child("RecordDesk",true,false)
	if not check(desk.fixed=="fact:morning_return" and desk.selected==("fact:morning_stub" if stub else "fact:morning_bowl"),"Q puts the original mark beside the transfer frame"): return
	var paper=desk.find_child("PinnedRecord",true,false).find_child("RecordMedia",true,false)
	var choice=desk.find_child("CurrentRecord",true,false).find_child("RecordMedia",true,false)
	check(paper.still==print_view.still.get_texture() and choice.serial==str(c.public.code),"a single exposure and the same resident, not a new camera or a new number")
	await floor_test.shot("marked")
	await tap(KEY_Q)
	c.close_panel()
	check(game.state.containers.supply_campaign==stock and game.state.campaign_manifest and print_view.card==photo,"reading the record leaves the actual print and inventory alone")
