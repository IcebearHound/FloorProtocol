extends "res://dev/qa_five_day_continuous.gd"
## From New Game through the real tool handoff, film and phone test.
const Repair=preload("res://scripts/campaign/five_day_repair_tool.gd")
const PORTRAIT=preload("res://scripts/campaign/surveillance_impostor.gd").PORTRAIT_PATH
var heard={}
var shots=[]
var started=-1
var duration=0.0
var casts=[]
var smile_peak=0.0
var turn_frames=0
var earlier_us=0
var worst_us=0
var focus_step=0
var compact_width=0.
var step_origin=Vector3.ZERO
var handoff_eye=Vector3.ZERO
var field_cues={}
var probing=false

func side_button(pressed: bool):
	var event=InputEventMouseButton.new()
	event.button_index=MOUSE_BUTTON_XBUTTON1; event.pressed=pressed
	game._input(event)

func look_at_tool():
	# ReviewPointer deliberately never grabs the desktop. Feed only motion
	# passed through by the campaign to the player's normal free-look path.
	var direction=c.five_day.repair_tool.visual.global_position-p.camera.global_position
	var yaw=atan2(-direction.x,-direction.z)
	var pitch=atan2(direction.y,Vector2(direction.x,direction.z).length())
	var motion=InputEventMouseMotion.new()
	motion.screen_relative=Vector2(wrapf(p.yaw-yaw,-PI,PI),p.pitch-pitch)/(game.sensitivity*p.study.scale)
	var before=Vector2(p.yaw,p.pitch)
	if not c.input(motion): p.screen_look(motion.screen_relative)
	check(before.distance_to(Vector2(p.yaw,p.pitch))>.001,"can turn to the pliers without dismissing the recording")

func controls(cut):
	if focus_step==0 and cut.clock>1.24:
		step_origin=p.global_position
		Input.action_press("back")
		focus_step=1
		for i in 8: await physics_frame
		Input.action_release("back")
		check(p.global_position.distance_to(step_origin)>.16,"can take a step back while watching the recording")
		look_at_tool()
		focus_step=2
	elif focus_step==2 and cut.clock>2.1:
		key(KEY_M); look_at_tool(); focus_step=3
	elif focus_step==3 and cut.clock>4.04:
		key(KEY_M,false); focus_step=4
	elif focus_step==4 and cut.empty and cut.clock-cut.empty_clock>.63:
		side_button(true); focus_step=5
	elif focus_step==5 and cut.clock-cut.empty_clock>1.95:
		side_button(false); focus_step=6

func observe():
	var s=c.five_day.repair_tool.state()
	if s.mode=="repairing" and started<0: started=Time.get_ticks_msec()
	if s.mode=="finished" and started>0 and duration==0: duration=(Time.get_ticks_msec()-started)*.001
	var audio=c.dialogue_audio
	var voice=audio.current_voice
	if audio.current.get("speaker","")=="周师傅" and is_instance_valid(voice) and voice.player.playing and voice.positional:
		if not heard.has(audio.current.text):
			print("ZHOU ",audio.current.id," at ",s.mode,"/",s.elapsed," modal=",c.modal_key," cut=",audio.replay.active)
		heard[audio.current.text]=true
	var cut=audio.replay
	if not cut.active or probing: return
	controls(cut)
	var box=c.actions.textbox
	if box.is_visible_in_tree() and not audio.current.is_empty() and str(box.identity)==str(audio.current.id):
		field_cues[audio.current.text]=true
	var now=Time.get_ticks_usec()
	var face=cut.performer
	var current=[face.teeth.mesh,face.smile.mesh]
	if casts.is_empty():
		casts=current
		var player=cut.visitor.animation
		check(player.get_animation_list().size()==2 and player.has_animation("motion/idle") and player.has_animation("cctv/knock"),"the recording builds only idle and knock")
		if DisplayServer.get_name()!="headless":
			check(is_instance_valid(face.portrait) and face.portrait.mesh==game.campaign_loading.resources.get(PORTRAIT),"live monitor uses the preloaded face")
		check(casts.all(func(mesh):return is_instance_valid(mesh) and mesh.get_blend_shape_count()==1),"two prepared expression strips before first knock")
	if current!=casts: check(false,"smile geometry rebuilt during shot")
	if cut.clock>=2.80 and cut.clock<3.68:
		turn_frames+=1
		if earlier_us>0: worst_us=maxi(worst_us,now-earlier_us)
	earlier_us=now
	if face.face.is_visible_in_tree() and is_instance_valid(current[0]) and current[0].get_blend_shape_count()==1:
		smile_peak=maxf(smile_peak,face.teeth.get_blend_shape_value(0))
	var shot=""
	if cut.empty and cut.clock-cut.empty_clock>1.5:
		shot="inside"
	elif cut.empty and cut.clock-cut.empty_clock>.4: shot="empty"
	elif cut.clock>4.55 and cut.clock<5.5: shot="close"
	elif not cut.empty and cut.clock>3.75: shot="turn"
	elif cut.clock>1.0: shot="visitor"
	if shot!="" and shot not in shots:
		shots.append(shot)
		check(cut.view.own_world_3d and cut.visitor.visible==(shot not in ["empty","inside"]) and not game.ui_block and c.ui.visible and p.camera.current,"private recording with field camera and controls intact: "+shot)
		var deck=cut.overlay
		var frame=deck.get_global_rect()
		var screen=root.get_visible_rect().size
		if shot=="visitor":
			compact_width=deck.image.size.x
			handoff_eye=p.camera.global_position
		var focused=shot in ["turn","inside"]
		check(frame.position.x>screen.x*.5 and frame.end.y<screen.y*.5 and deck.image.size.x>screen.x*.30,"recording clears center ray and hands: "+shot)
		if shot in ["turn","close"]:
			var tool=c.five_day.repair_tool.visual.global_position
			var on_screen=p.camera.unproject_position(tool)
			print("LIVE_CRIMP ",shot," step_m=",p.global_position.distance_to(step_origin)," screen=",on_screen)
			check(p.camera.is_position_in_frustum(tool) and not frame.has_point(on_screen),"live pliers remain outside the monitor: "+shot)
			check(game.clear_line(handoff_eye,tool) and game.clear_line(p.camera.global_position,tool),"cabinet leaves a clear ray from the handoff and after a step back: "+shot)
		check(deck.held==focused and (deck.image.size.x>compact_width*1.28 if focused else deck.image.size.x==compact_width),"hold or release the monitor lens: "+shot)
		check(deck.stamp.text.begins_with("23:21:" if cut.empty else "23:17:"),"tape time: "+deck.stamp.text)
		check(deck.find_children("*","Control",true,false).all(func(node): return node.mouse_filter==Control.MOUSE_FILTER_IGNORE and node.get_script()!=box.get_script()),"glass passes input with no second transcript")
		check(cut.light_band.is_visible_in_tree()==(shot in ["empty","inside"]),"101: light leak only after the cut")
		if shot=="inside": check(cut.lever.rotation.x<-.41,"with the hall empty, someone tries the latch from inside")
		await capture_endpoint(shot)

func wait_actor(actor: String,phase: String,limit: int=2400) -> bool:
	if not await super.wait_actor(actor,phase,limit): return false
	if actor!="repair" or phase!="left": return true
	var rig=c.wardrobe.cabinets.rig(Repair.CABINET)
	var pivot=rig.get_node("RightDoor")
	var leaf=pivot.get_node("DoorCollision").get_child(0)
	preload("res://dev/qa_repair_hinge.gd").inspect(self,rig,pivot,leaf)
	await aim(leaf)
	if not check(c.aim()==Repair.CABINET,"can target the open service door after repair"): return false
	var before=p.global_position
	key(KEY_E); key(KEY_E,false); await step(72)
	check(rig.reached_opening(0.) and not rig.needs_advance(0.),"E closes and settles the original service door")
	check(p.global_position.distance_to(before)<.03 and p.collision_mask==9 and leaf.get_parent() not in p.get_collision_exceptions(),"closing neither displaces the player nor leaves a collision exception")
	return failures.is_empty()

func d1_repair_tool() -> bool:
	if not await super.d1_repair_tool(): return false
	var cut=c.dialogue_audio.replay
	for i in 180:
		if not cut.active: break
		await step()
	if not check(not cut.active and focus_step==6,"recording ends on the original spoken cue"): return false
	# Only after the complete, timed live take: reopen the local monitor
	# without replaying the handoff or touching the story and voice queues.
	probing=true
	cut.start()
	if not check(cut.active,"interruption probe starts on the same physical scene"): return false
	for code in [KEY_BACKSPACE,KEY_E,KEY_F11,KEY_W]:
		var event=InputEventKey.new()
		event.physical_keycode=code; event.pressed=true
		check(not cut.input(event) and cut.active,"monitor passes original field key: "+OS.get_keycode_string(code))
	# Probe the local death overlay gate synchronously; never send a fake
	# death to simulation, persistence, or the session's other players.
	var alive_until=p.death_until
	p.death_until=game.state.get("elapsed",0)+1.
	cut.guard()
	p.death_until=alive_until
	if not check(not cut.active and not game.ui_block,"death gate drops the monitor without taking UI ownership"): return false
	cut.start(); key(KEY_M); side_button(true); key(KEY_M,false)
	if not check(cut.active and not cut.key_zoom and cut.side_zoom,"focus keys have independent holds"): return false
	key(KEY_ESCAPE); key(KEY_ESCAPE,false); side_button(false)
	key(KEY_SPACE); key(KEY_SPACE,false)
	if not check(cut.active and not cut.side_zoom and not c.panel.visible,"Esc and tapping Space leave the monitor in place"): return false
	await hold_skip()
	if not check(not cut.active and cut.dismissed and not game.ui_block and not c.panel.visible,"holding Space dismisses only the monitor"): return false
	key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(2)
	cut.start()
	if not check(c.panel.visible and c.modal_key=="pause" and not cut.active,"next Escape belongs to pause"): return false
	key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(3)
	cut.start()
	if not check(cut.active,"field restored after closing pause"): return false
	key(KEY_B); key(KEY_B,false); await step(3)
	if not check(not cut.active and c.panel.visible and c.handbook.page=="inventory","B opens the real inventory over the tape"): return false
	key(KEY_B); key(KEY_B,false); await step(3)
	cut.start(); side_button(true)
	if not check(cut.active and cut.side_zoom,"side key available again after inventory"): return false
	key(KEY_TAB); key(KEY_TAB,false); side_button(false); await step(3)
	# The ordinary network task can now use this same open phone.
	return check(not cut.active and not cut.side_zoom and c.modal_key=="handbook" and c.panel.visible,"Tab opens the real phone and releases focus")

func route():
	if not check(qa_timing=="realtime" and current_endpoint()=="D1-01","start before tool handoff at normal speed"): return
	check(game.campaign_loading.resources.has(PORTRAIT),"the recording's face is ready before the first line")
	process_frame.connect(observe)
	await super.route()
	process_frame.disconnect(observe)
	Input.action_release("back")
	if not failures.is_empty(): return
	for line in [Repair.REQUEST,Repair.WORK_LINES[2][2],Repair.WORK_LINES[4][2],Repair.WORK_LINES[8][2],"行了。有事再找我。"]:
		check(heard.has(line),"actual 3D voice: "+line)
	for cue in [2,3,4]:
		check(field_cues.has(Repair.WORK_LINES[cue][2]),"original field caption: "+str(cue))
	c.dialogue_audio.replay.start()
	check(not c.dialogue_audio.replay.active,"the recording cannot follow into the next event")
	check(turn_frames>1 and smile_peak>.99,"full smile after the three-second turn")
	print("CCTV_TURN frames=",turn_frames," worst_us=",worst_us," peak=",smile_peak)
	check(shots==["visitor","turn","close","empty","inside"] and not c.dialogue_audio.replay.active and not game.ui_block,"the visitor disappears and play resumes")
	check(duration>=12 and duration<17,"elapsed wall seconds after handing over the pliers: %.2f"%duration)
