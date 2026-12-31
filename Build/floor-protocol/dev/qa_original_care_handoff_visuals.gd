extends "res://dev/qa_field_controls.gd"
## Rendered two-body original-map presentation fixture; not ENet or full route.
class ReviewPointer extends "res://scripts/pointer_policy.gd":
	# Test key routing without capturing or requiring focus on the desktop.
	func gameplay(): return true
	func owns_focus(): return true
	func _desktop_capture_allowed(): return false
func run():
	root.unfocusable=true
	game=load("res://scenes/main.tscn").instantiate(); root.add_child(game); await frames(); c=game.campaign
	c.model.save_path="user://qa-original-care-handoff-visuals.json"; await game.campaign_loading.begin(false); await frames()
	game.set_process(false); game.set_physics_process(false); c.set_process(false)
	# Use the initialized campaign world; resetting its model here loses the map bindings.
	game.roster[2]=game.roster[1].duplicate(true); game._spawn_player(2); c.member_tokens[2]="care-visual-patient".sha256_text()
	for p in game.players.values(): p.set_physics_process(false); p.set_process(false)
	var w=c.five_day; var f=c.model.data.five_day; var helper=game.local_player; var patient=game.players[2]
	game.pointer=ReviewPointer.new(); game.pointer.game=game
	c.State.FiveDay.enter(c.model,"D5-07"); f.injury={"actor":2,"token":c.member_tokens[2],"time":90,"part":"前臂","treated":false}
	c.public=c.model.public_view(); w.initialize_structure(); patient.position=w.approach("medical_surface"); helper.position=patient.position+Vector3(.65,0,0)
	# Sealed kit preparation is a presentation fixture. Bandage ownership and
	# handoff below use the same production reach checks and action API as play.
	for key in ["surface","light","kit"]: f.done[key]=true
	var s=w.medical_care.state(); s.clean=true; s.dirty_separated=true; s.lamp_fixed=true; s.light_seconds=100; s.opened=true
	s.supplies.dirty_canvas={"mode":"dirty","holder":""}
	for item in ["medical_kit","dressing"]: s.supplies[item]={"mode":"clean","holder":""}
	f.items.medical_kit=true; w.preparation.reserve.state().gear.medical_kit=false
	c.public=c.model.public_view(); c.update_stage(); c.refresh_objective_hud(); w.update_visuals(0); await frames()
	check(c.home_scene=="res://scenes/neighborhood/huaiyin_v6.scn" and c.Reach.accessible(helper,c.targets.five_patient),"two-body care view uses reachable original bathroom")
	w.transact(1,"five_hold","D5-07/dress","injured_player")
	for i in 90:
		c.model.data.total_time+=1.0/60
		if i%6==0: w.transact(1,"five_hold","D5-07/dress","injured_player")
		w.tick(1.0/60); c.public=c.model.public_view(); w.update_visuals(1.0/60)
		helper.update_locomotion(); patient.update_locomotion(); await process_frame
	check(float(f.holds.get("dress",{}).get("progress",0))>0,"world ticks have real partial dressing to hand over")
	check(helper.avatar.locomotion=="bandage_helper" and patient.avatar.locomotion=="bandage_patient","actual helper and patient select distinct dedicated rig motions")
	check(helper.avatar.animation.current_animation=="motion/bandage_helper" and patient.avatar.animation.current_animation=="motion/bandage_patient","both real original player rigs play their dedicated motions")
	var camera=Camera3D.new(); w.root.add_child(camera)
	var center=patient.global_position+Vector3(.30,.95,0); var visible=false
	for offset in [Vector3(.3,1.2,1.7),Vector3(-.5,1.2,1.4),Vector3(.9,1.3,-.6)]:
		var at=patient.global_position+offset
		if [helper,patient].any(func(p): return Vector2(at.x-p.global_position.x,at.z-p.global_position.z).length()<1.1): continue
		var ray=PhysicsRayQueryParameters3D.create(center,at,9)
		if patient.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(): camera.global_position=at; visible=true; break
	check(visible,"review camera has a clear original-map line of sight to both bodies")
	camera.look_at(center); camera.fov=62; camera.current=true
	# Read final bone poses inside the skeleton update, before Godot restores
	# pre-modifier poses. The remote contact runs on this same signal.
	var sample={}
	var eq=patient.equipment
	var measure=func():
		var arm=eq.chains.right
		var elbow=eq.world_pose(arm.forearm).origin
		var wrist=eq.world_pose(arm.hand).origin
		sample.error=w.wound_visuals.dressing.global_position.distance_to(elbow.lerp(wrist,.62))
	eq.rig.skeleton_updated.connect(measure)
	await frames()
	eq.rig.skeleton_updated.disconnect(measure)
	check(w.wound_visuals.dressing.visible and sample.get("error",INF)<.02,"partial dressing follows actual remote patient's forearm bone")
	await capture_view("original-care-two-body-bandage")
	helper.camera.look_at(c.targets.five_patient.global_position)
	check(c.aim()=="five_patient" and w.hint("five_patient")=="[ 按住 E ] 继续包扎","actual patient ray prioritises the unfinished dressing; R stays on the side cue")
	var key_event=InputEventKey.new(); key_event.physical_keycode=KEY_R; key_event.pressed=true
	check(c.input(key_event) and c.panel.visible and c.modal_key=="five_patient","normal R input opens actual care panel instead of collecting hidden options")
	await frames()
	var buttons=c.panel_body.find_children("*","Button",true,false)
	check(not buttons.any(func(b): return b.accessibility_name=="保留进度，将处理交给同伴"),"injured player is not a handoff target")
	game.roster[3]=game.roster[1].duplicate(true); game._spawn_player(3); c.member_tokens[3]="care-visual-relief".sha256_text()
	var relief=game.players[3]; relief.set_physics_process(false); relief.set_process(false)
	relief.position=patient.position+Vector3(0,0,.85)
	await create_timer(.35).timeout
	buttons=c.panel_body.find_children("*","Button",true,false)
	check(buttons.any(func(b): return b.accessibility_name=="保留进度，将处理交给同伴"),"another nearby caregiver makes handoff available")
	await capture_view("original-care-handoff-panel")
	var progress=float(f.holds.dress.progress)
	for button in buttons:
		if button.accessibility_name=="保留进度，将处理交给同伴": button.pressed.emit(); break
	await frames(); c.close_panel(); camera.current=true
	check(f.holds.dress.get("released",false) and float(f.holds.dress.progress)==progress and not w.inputs.has(1),"panel action preserves partial work and removes previous input")
	for i in 35:
		c.model.data.total_time+=1.0/60; w.tick(1.0/60); c.public=c.model.public_view(); w.update_visuals(1.0/60); helper.update_locomotion(); patient.update_locomotion(); await process_frame
	check(helper.avatar.locomotion!="bandage_helper" and patient.avatar.locomotion=="injured_guard" and f.holds.dress.progress==progress,"handoff stops both treatment gestures while retaining patient's wound and partial wrap")
	await capture_view("original-care-two-body-paused")
	print("ORIGINAL_CARE_HANDOFF_VISUALS ",checks.size()," checks ",failures.size()," failures; rendered fixture only")
	game.return_menu(); game.queue_free(); await frames(); quit(0 if failures.is_empty() else 1)
