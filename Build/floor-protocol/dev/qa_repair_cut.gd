extends "res://dev/qa_five_day_continuous.gd"
## From New Game through the real tool handoff, film and phone test.
const Repair=preload("res://scripts/campaign/five_day_repair_tool.gd")
var heard={}
var shots=[]
var started=-1
var duration=0.0
var casts=[]
var smile_peak=0.0
var turn_frames=0
var earlier_us=0
var worst_us=0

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
	if not cut.active: return
	var now=Time.get_ticks_usec()
	var face=cut.performer
	var current=[face.teeth.mesh,face.smile.mesh]
	if casts.is_empty():
		casts=current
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
		check(cut.view.own_world_3d and cut.visitor.visible==(shot not in ["empty","inside"]) and game.ui_block and not c.ui.visible,"private camera and correct actor visibility: "+shot)
		check(cut.light_band.is_visible_in_tree()==(shot in ["empty","inside"]),"101: light leak only after the cut")
		if shot=="inside": check(cut.lever.rotation.x<-.41,"with the hall empty, someone tries the latch from inside")
		await capture_endpoint(shot)

func route():
	if not check(qa_timing=="realtime" and current_endpoint()=="D1-01","start before tool handoff at normal speed"): return
	process_frame.connect(observe)
	await super.route()
	process_frame.disconnect(observe)
	if not failures.is_empty(): return
	for line in [Repair.REQUEST,Repair.WORK_LINES[2][2],Repair.WORK_LINES[4][2],Repair.WORK_LINES[8][2],"行了。有事再找我。"]:
		check(heard.has(line),"actual 3D voice: "+line)
	check(turn_frames>1 and smile_peak>.99,"full smile after the three-second turn")
	print("CCTV_TURN frames=",turn_frames," worst_us=",worst_us," peak=",smile_peak)
	check(shots==["visitor","turn","close","empty","inside"] and not c.dialogue_audio.replay.active and not game.ui_block,"the visitor disappears and play resumes")
	check(duration>=12 and duration<17,"elapsed wall seconds after handing over the pliers: %.2f"%duration)
