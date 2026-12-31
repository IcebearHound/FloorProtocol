extends "res://dev/qa_maintenance.gd"
## Isolate the real medical cabinet. Directly seed injury/stock only to
## exercise edge cases. Use normal requests, aim, holds, HUD, and disk saves.
const Care=preload("res://scripts/campaign/facility_care.gd")
const Feedback=preload("res://scripts/interaction_feedback.gd")
var s
var guide

func drill():
	p=game.local_player; s=game.state; guide=game.guidance
	game.pointer=TestPointer.new(); game.pointer.game=game; game.pointer.focused=true; game.pointer.engaged=true
	game.director.automatic=false; game.monsters.automatic=false
	var station=game.world.targets[Care.KEY]
	var meter=c.survival.condition
	var cabinet=c.facility_story.medical
	floor_test.pose(station.position+Vector3(0,-station.position.y,1.65),station.position)
	await floor_test.wait(.52)
	guide.choose_route(true); guide.refresh()
	if not check(p.aim_target()==Care.KEY and game._near(p,Care.KEY),"counter is physically reachable"): return
	await floor_test.shot("full")
	var main=guide.selected
	await tap(KEY_H); await key_event(KEY_E,true); await floor_test.wait(1.8); await key_event(KEY_E,false)
	check(Feedback.facility(game,Care.KEY).is_empty() and not meter.visible and guide.selected==main and s.medical_uses==2,"no false action when unwounded")
	guide.track("supply_campaign")
	var original=guide.selected
	if not check(original=="supply_campaign","manual stop in maintenance route"): return
	c.vitals.damage(p,90)
	await floor_test.wait(.5)
	await floor_test.shot("injury")
	check_saved(10,2,0)
	check(meter.visible and meter.mode=="find" and Care.ready(game,p),"injury reveals empty-hand action")
	await tap(KEY_H); await floor_test.wait(.3)
	check(guide.selected==Care.KEY and meter.mode=="return","H makes a detour")
	await tap(KEY_H)
	check(guide.selected==original and guide.prefer_maintenance,"H returns to the original pinned stop")
	await tap(KEY_H)
	await key_event(KEY_E,true); await floor_test.wait(.78)
	await floor_test.shot("pull")
	check(cabinet.slide>.3 and cabinet.packs[0].position.z>.2 and p.health==10 and s.medical_uses==2,"pack moves before stock commits")
	await key_event(KEY_E,false); await floor_test.wait(.32)
	check(cabinet.slide==0. and s.medical_uses==2 and p.health==10,"early release retracts the pack")
	check_saved(10,2,0)
	await key_event(KEY_E,true); await floor_test.wait(1.8)
	await floor_test.shot("treated")
	check(s.medical_uses==1 and p.health==60 and not cabinet.packs[0].visible and cabinet.packs[1].visible,"one dose visibly removed")
	check(guide.selected==original and not guide.medical_detour,"detour ends at treatment")
	await floor_test.wait(3.4)
	check(s.medical_uses==1 and p.health==60 and Feedback.facility(game,Care.KEY).is_empty(),"holding through the animation cannot spend a second")
	await key_event(KEY_E,false); await floor_test.wait(.2)
	check_saved(60,1,0)
	p.supplies.aid=1
	await floor_test.wait(.2)
	await floor_test.shot("packed")
	check(meter.mode=="kit" and meter.treatment==40,"H now previews a personal dressing")
	var uses=s.supplies_used
	await tap(KEY_H); await tap(KEY_H); await floor_test.wait(.3)
	await floor_test.shot("used")
	check(p.health==100 and p.supplies.aid==0 and s.supplies_used==uses+1 and s.medical_uses==1 and meter.flash>0.,"personal use and repeat")
	var slip=c.stock_slip
	check(is_instance_valid(slip) and slip.flow=="treat" and slip.item=="aid" and slip.amount==1 and slip.legend=="生命 100  暴露 0","one receipt for the player's own dressing, with both readings")
	check_saved(100,1,0)
	await floor_test.wait(1.4)
	check(not meter.visible,"hint clears on recovery")
	p.exposure=43.
	await key_event(KEY_E,true); await floor_test.wait(1.8); await key_event(KEY_E,false)
	check(p.exposure<1 and s.medical_uses==0 and not cabinet.packs[1].visible,"identity-only use still works")
	await floor_test.wait(1.6)
	c.vitals.damage(p,45); await tap(KEY_H); await floor_test.wait(.2)
	await floor_test.shot("empty")
	check(meter.mode.is_empty() and Feedback.facility(game,Care.KEY).is_empty() and guide.selected==original,"no hint or automatic reroute to an empty cabinet")
	p.supplies.aid=3
	await floor_test.wait(.28)
	await open_kit(true)
	var phone=c.handbook.phone
	await click(phone.inventory_use)
	await floor_test.wait(1.6)
	check(not game.ui_block and p.health==95 and p.supplies.aid==2,"backpack use returns to play and consumes one")
	await tap(KEY_H); await floor_test.wait(1.6)
	check(p.health==100 and p.supplies.aid==1,"last five points clamp to maximum")
	await open_kit(false)
	await floor_test.shot("reserve")
	var spare=phone.inventory_bag_slots.filter(func(button):return button.item=="aid")[0]
	await click(spare,Vector2.INF,MOUSE_BUTTON_RIGHT)
	check(phone.inventory_view.is_visible_in_tree() and "右键使用" not in spare.tooltip_text,"unavailable right-click stays in bag")
	await tap(KEY_B); await floor_test.wait(.25)
	await tap(KEY_H)
	check(not game.ui_block and p.supplies.aid==1,"no expenditure at full health")
	neighbor_aid()

func neighbor_aid():
	var key="campaign_neighbor"
	c.model.data.saved_neighbors=[0,1]
	c.public=c.model.public_view()
	s.campaign_neighbors=c.public.saved_neighbors.duplicate()
	s.campaign_help=false
	if not reach(key): return
	var box=s.containers.supply_campaign
	# Two neighbors' worth of time, but only the units that fit. Check
	# existing deposits, full, almost full, support ceiling and normal.
	for row in [[12,0,12],[8,10,8],[8,9,9],[9,0,10],[1,0,3]]:
		s.campaign_help=false
		box.items={"aid":row[0],"battery":row[1],"lure":3,"tool":3}
		var remaining=s.remaining
		var revision=box.revision
		var kits=row[2]-row[0]
		var jobs=[]
		guide.campaign_alternatives(jobs,s)
		var offers=jobs.filter(func(job):return job.key==key)
		check(offers.size()==1 and (("不补药" if kits==0 else "%d 包"%kits) in offers[0].hint),"the crew sees the current delivery "+str(row))
		floor_test.held(key,6.2)
		check(s.campaign_help and s.remaining==remaining+90. and box.items.aid==row[2] and box.revision==revision+int(kits>0),"a long hold cannot repeat the call or displace existing stock "+str(row))
	var disk=c.State.new()
	if not check(disk.load_game(c.model.save_path),"reopen the neighbor checkpoint"): return
	var saved=bytes_to_var(Marshalls.base64_to_raw(disk.data.facility_snapshot))
	check(saved.campaign_help and saved.remaining==s.remaining and saved.containers.supply_campaign==box,"one persisted grant, revision and time bonus")

func open_kit(needed: bool):
	await tap(KEY_B)
	await floor_test.wait(.4)
	var phone=c.handbook.phone
	var slots=phone.inventory_bag_slots.filter(func(button):return button.item=="aid" and button.is_visible_in_tree())
	if not check(slots.size()==1,"one visible pack stack"): return
	await click(slots[0]); await floor_test.wait(.3)
	check(phone.selected_item=="aid" and phone.inventory_use.visible==needed,"only offer usable treatment")
	check(phone.inventory_inspection.visible and not phone.inventory_preview_box.visible and phone.field_benefit.rows.size()==2 and phone.field_benefit.rows[0][3]==(40 if needed else 0),"inspected item with live health preview")
	if needed: await floor_test.shot("bag")

func check_saved(health: int,stock: int,packs: int):
	var disk=c.State.new()
	if not check(disk.load_game(c.model.save_path),"rolling checkpoint on disk"): return
	var who=c.member_tokens[p.peer_id]
	var saved=bytes_to_var(Marshalls.base64_to_raw(disk.data.facility_snapshot))
	var member=disk.data.facility_players[who]
	check(member.health==health and disk.data.vitals_profiles[who].health==health and member.counts.aid==packs and saved.medical_uses==stock,"condition, personal stock, and shared cabinet saved together")
