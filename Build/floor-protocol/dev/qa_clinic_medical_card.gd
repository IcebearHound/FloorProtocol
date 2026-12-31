extends SceneTree
## Original nurse/props and a tiny washer surrogate. No main/map scene, audio
## playback, screenshots or full-speed playthrough claims.
const State=preload("res://scripts/campaign/campaign_state.gd")
const Rules=preload("res://scripts/campaign/five_day_rules.gd")
const Card=preload("res://scripts/campaign/five_day_medical_card.gd")
class Game extends RefCounted:
	var authority=true
	var players={}
class Context extends RefCounted:
	const Layout=preload("res://scripts/campaign/neighborhood_layout.gd")
	var modal_key=""
	var model=State.new()
	var public={}
	var map: Node3D
	var ORIGIN=Vector3.ZERO
	var targets={}
	var game=Game.new()
	var member_tokens={}
	var paused=true
	var failure=false
	func remember_members(): pass
class Receiver extends RefCounted:
	var speaker: Node3D
	func ringing(_view: Dictionary) -> bool: return false
class World extends RefCounted:
	var c
	var root: Node3D
	var refuge_radio=Receiver.new()
	var clinic=preload("res://scripts/campaign/five_day_clinic.gd").new()
	var visitors=preload("res://scripts/campaign/five_day_visitors.gd").new()
	var Assets=preload("res://scripts/campaign/five_day_assets.gd")
	var preparation={"reserve":preload("res://scripts/campaign/five_day_reserve.gd").new()}
	func anchor(key,title,at,approach):
		var area=Area3D.new(); root.add_child(area); area.name=key; area.position=at; area.set_meta("title",title); area.set_meta("approach",approach)
		var shape=CollisionShape3D.new(); area.add_child(shape); shape.shape=BoxShape3D.new(); c.targets[key]=area
	func bind_leaf(site: String,leaf: String):
		c.targets[site].set_meta("door_proxy",leaf)
		c.targets[site].collision_layer=0
	func set_door(_key,_open): pass
	func approach(_key): return Vector3.ZERO
var c=Context.new()
var w=World.new()
var care=preload("res://scripts/campaign/five_day_medical_care.gd").new()
var checks=0
var failures=[]
func _initialize():
	create_timer(25).timeout.connect(func(): print("CLINIC_MEDICAL_CARD watchdog"); quit(2))
	call_deferred("run")
func check(ok,label):
	checks+=1; print("PASS " if ok else "FAIL ",label)
	if not ok: failures.append(label)
func view(): c.public=c.model.public_view()
func hold(task,amount):
	c.model.data.five_day.holds={task:{"actor":1,"station":"nurse","progress":amount*2}}
	view(); w.clinic.demo.visuals()
var gap=Vector2.INF
func measure():
	var hands=w.clinic.demo.hands
	if not hands.opening:return
	gap=Vector2.INF
	for side in ["left","right"]:
		var turn=Basis.IDENTITY if side=="left" else Basis(Vector3.BACK,hands.flap_angle)
		var center=hands.sample_at if side=="left" else hands.flap_at
		var offset=turn.inverse()*(hands.world_pose(hands.chains[side].hand).origin-center)
		for v in hands.palm_points(side,turn):
			var local=v+offset
			if maxf(absf(local.x),absf(local.z))>.075:continue
			if side=="left":gap.x=minf(gap.x,-local.y-.0105)
			else:gap.y=minf(gap.y,local.y-.0005)

func run():
	w.c=c; w.root=Node3D.new(); root.add_child(w.root); c.map=Node3D.new(); w.root.add_child(c.map)
	c.model.begin_five_day(81352); Rules.enter(c.model,"D3-02"); c.model.data.five_day["world"]={}; w.clinic.setup(w); w.clinic.initialize("D3-02"); view()
	var f=c.model.data.five_day; var s=f.world.clinic; var provider=w.clinic.medical_card; var original=provider.paper; var demo=w.clinic.demo
	# The isolated rig has no district visual tick to park it at bed 06.
	w.clinic.chair.position=w.clinic.CHAIR_ROUTE.back()
	w.clinic.chair.rotation.y=-PI*.5
	var supply_before=c.model.data.supplies.duplicate(true); var items_before=f.items.duplicate(true); var dialogue_before=c.model.data.get("dialogue_log",[]).duplicate(true)
	check(w.clinic.nurse.appearance=="cast/psx/Character_24_Female_Doctor" and w.clinic.nurse.animation.has_animation("motion/interact"),"original nurse and existing interact animation reused")
	check(demo.hand>=0 and demo.left>=0 and is_instance_valid(demo.hands) and demo.hands.rig==w.clinic.nurse.skeleton and demo.hands.chains.right.arm>=0,"original nurse arms and writing IK resolve original rig")
	check(original.get_meta("asset_source")=="office/paper_single_sheet" and provider.face.get_parent()==original,"physical illustrations are attached to one original paper")
	check(provider.texture.get_width()==900 and provider.texture.get_height()==600,"three authored pictograms use one static readable image")
	check(Card.DIAGRAM.contains("circle") and Card.DIAGRAM.contains("#aa4b39") and Card.STEPS.size()==3,"physical card contains clock, clean/dirty and package pictograms")
	check(provider.labels.all(func(label): return label.billboard==BaseMaterial3D.BILLBOARD_DISABLED and not label.no_depth_test) and not provider.record_label.top_level,"printed captions remain attached depth-tested faces, no floating rule billboard")
	hold("surface",.2); var dirty_from=demo.dirty.global_position; hold("surface",.9)
	check(demo.dirty.global_position.distance_to(dirty_from)>.15 and demo.clean.visible,"optional Q clean hold physically moves original dirty cloth and reveals clean surface")
	var mat=demo.clean.get_node("canvas")
	var cover=mat.global_transform*mat.get_aabb()
	check(provider.face.global_position.y>cover.end.y and provider.face.global_position.y-cover.end.y<.005,"printed face sits on the clean mat without sinking into it")
	w.clinic.effect("D3-02","surface",{"id":1}); hold("supplies",.2); var package_from=w.clinic.dressing.global_position
	demo.hands.modification_processed.connect(measure)
	for phase in [.28,.48,.63,.8]:
		hold("supplies",phase)
		await process_frame; await process_frame
		check(demo.hands.package_error<.005 and gap.abs().length()<.003,"nurse's skinned fingers meet cotton and turning seal at "+str(phase))
	demo.hands.modification_processed.disconnect(measure)
	check(w.clinic.dressing.global_position.distance_to(package_from)>.02 and absf(demo.seal.rotation.z)>1,"optional Q supply hold visibly lifts sealed original package and peels flap")
	check(demo.seal.visible and w.clinic.kit.visible,"hospital sample shows seal and retains reserved emergency kit")
	w.clinic.effect("D3-02","supplies",{"id":1}); hold("record",.2); var pen_from=demo.pen.global_position
	hold("record",.9)
	await process_frame; await process_frame
	# SkeletonModifier3D restores the base pose after skinning. Measure
	# during the modification, not the unposed idle rig in the next tick.
	print("WRITING_GEOMETRY wrist_error=",demo.hands.wrist_error," pen=",demo.pen.global_position," nurse=",w.clinic.nurse.global_position)
	check(demo.pen.global_position.distance_to(pen_from)>.08 and demo.pen.visible,"optional Q record hold physically traces pen over same paper")
	check(demo.hands.writing and demo.hands.wrist_error<.035,"original articulated writing wrist reaches actual pen on original paper")
	check(provider.demo_written and provider.record_label.text.contains("10 : 00") and provider.record.is_empty(),"nurse demonstration prints marked sample time without inventing injury record")
	w.clinic.effect("D3-02","record",{}); w.clinic.effect("D3-02","kit",{}); f.holds={}; view(); demo.visuals()
	check(not original.visible and demo.phase=="done" and w.clinic.nurse.locomotion=="idle","taking kit ends demonstration without extra confirmation")
	f.event_seconds=2; view(); demo.visuals()
	check(w.clinic.nurse.position.distance_to(w.clinic.chair.position)<1 and w.clinic.nurse.locomotion=="interact","original nurse returns to original patient after handing over kit")
	check(c.model.data.supplies==supply_before and f.items==items_before and c.model.data.get("dialogue_log",[])==dialogue_before,"physical demonstration neither spends real supplies nor adds voice/dialogue")
	for key in ["surface","supplies","record"]:
		var task=Rules.catalog()["D3-02"].tasks.filter(func(row): return row.id==key)[0]
		check(task.mode=="hold" and task.seconds==2 and task.station=="nurse" and not task.required,"optional two-second demonstration retained: "+key)
	var restored=State.new(); var path="user://qa-clinic-medical-card.json"
	var saved=c.model.save_game(path); var loaded=restored.load_game(path); print("CLINIC_SAVE saved=",saved," loaded=",loaded," valid=",c.model.valid(c.model.data))
	check(saved and loaded and restored.data.five_day.world.clinic.get("recorded",false) and restored.data.five_day.world.clinic.get("kit",false) and not restored.data.five_day.world.clinic.has("demo"),"actual checkpoint preserves completed original clinic flags without new required fields")
	var box=preload("res://scripts/campaign/reserve_case.gd").new(); w.root.add_child(box); box.position=Vector3(1.2,.47,-2.6); box.build()
	w.preparation.reserve.setup(w,box)
	check(w.preparation.reserve.documents.medical_card==original,"bathroom reserve reuses exact hospital paper identity")
	f.world.reserve={"goods":{},"gear":{"medical_card":true},"radio_cell":false}; Rules.enter(c.model,"D5-04"); view(); w.preparation.reserve.visuals()
	check(original.get_parent()==w.root and original.visible and provider.owner=="reserve","stored same paper appears at original reserve location")
	var card_slot=box.to_local(original.global_position)
	check(absf(card_slot.x)+Card.SIZE.x*.5<box.HALF_WIDTH and absf(card_slot.z)+Card.SIZE.y*.5<.203 and card_slot.y>box.LID and card_slot.y<box.LID+.03,"paper follows the moved lid and stays inside its edges")
	var buildings=Node3D.new(); buildings.name="Buildings"; c.map.add_child(buildings); var room=Node3D.new(); room.name="A02"; buildings.add_child(room)
	# The bedside rack temporarily moves the existing receiver, marker and
	# wall unit. Give this small fixture those same three distinct nodes.
	var home=Node3D.new(); home.name="HouseA"; buildings.add_child(home)
	var marks=Node3D.new(); marks.name="Gameplay"; home.add_child(marks)
	var radio=Marker3D.new(); radio.name="RadioBathroom"; marks.add_child(radio)
	w.refuge_radio.speaker=Node3D.new(); w.root.add_child(w.refuge_radio.speaker)
	for id in ["pipe","bath_door","five_wired_speaker"]: w.anchor(id,id,Vector3.ZERO,Vector3.ZERO)
	var machine=MeshInstance3D.new(); machine.name="Washing_machine_d_02"; room.add_child(machine); machine.mesh=BoxMesh.new(); machine.position.y=.5
	var entries=Node3D.new(); entries.name="Entrances"; c.map.add_child(entries); var entry=Node3D.new(); entry.name="A02_Bathroom"; entries.add_child(entry); entry.set_meta("shaft_center",Vector3.ZERO)
	Rules.enter(c.model,"D5-07"); f.injury={"actor":1,"token":"a".repeat(64),"time":1000,"part":"右前臂","used":["密封敷料","包扎用品"],"treated":true}; care.setup(w); care.initialize(); view()
	check(care.models.card==original and w.preparation.reserve.documents.medical_card==care.models.card,"production Day5 setup uses same hospital/reserve paper")
	var clinical=care.state(); clinical.clean=true; clinical.dirty_separated=true; clinical.lamp_fixed=true; clinical.light_seconds=100; clinical.opened=true; clinical.consumed=true; care.effect("record",{}); f.items.medical_record=true; view()
	var before=c.model.data.duplicate(true); care.visuals(); w.preparation.reserve.visuals(); demo.visuals()
	check(original.visible and provider.owner=="care" and original.get_parent()==w.root,"care owns original card without reserve/clinic visibility overwrite")
	check(provider.record==clinical.record and provider.record_label.text.contains("16 : 40") and provider.record_label.text.contains("右前臂") and provider.record_label.text.contains("密封敷料"),"same printed face contains actual injury time, part and used supplies")
	check(c.model.data==before,"shared paper visual update cannot change treatment, consumption or story state")
	check(c.model.save_game(path) and restored.load_game(path) and restored.data.five_day.world.medical_care.record==clinical.record,"actual save/load preserves injury record while paper/texture remain derived presentation")
	var panel=VBoxContainer.new(); root.add_child(panel); provider.render_readonly(panel)
	check(panel.get_node("MedicalCardDiagrams").texture==provider.texture and panel.get_child_count()==2,"phone read-only card shares texture without viewport or confirm button")
	var texture_id=provider.texture.get_instance_id(); var label_id=provider.record_label.get_instance_id(); provider.update_record(clinical.record)
	check(provider.texture.get_instance_id()==texture_id and provider.record_label.get_instance_id()==label_id,"unchanged record reuses existing static texture and printed face")
	var train=Node3D.new(); w.root.add_child(train); provider.place("train",train,Vector3(0,.7,0)); provider.update_record(clinical.record); view(); care.visuals()
	# During active D5 care rightly retains custody; after boarding reserve and
	# clinic must not move/hide the original paper on the train.
	Rules.enter(c.model,"E-02"); f.world.evacuation={"boarded":true}; view(); provider.place("train",train,Vector3(0,.7,0)); w.preparation.reserve.visuals(); demo.visuals(); care.visuals()
	check(original.get_parent()==train and original.visible and provider.owner=="train","boarded train custody survives earlier modules' visibility updates")
	check(provider.record_label.get_instance_id()==label_id and provider.record==clinical.record,"Day5 to train retains exact printed record face and injury identity")
	var old=s.duplicate(true)
	check(not old.has("demo") and not old.has("card") and c.model.data.five_day.world.clinic==old,"new demonstration needs no required saved clinic fields")
	care.restore(); w.clinic.restore(); panel.free(); w.root.free()
	print("CLINIC_MEDICAL_CARD ",checks," checks ",failures.size()," failures; original resource fixture only; rendered acceptance pending")
	quit(0 if failures.is_empty() else 1)
