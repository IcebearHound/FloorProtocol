extends "res://dev/qa_five_day_continuous.gd"
## From New Game through the real tool handoff, film and phone test.
const Repair=preload("res://scripts/campaign/five_day_repair_tool.gd")
var heard={}
var shots=[]
var started=-1
var duration=0.0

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
	var shot=""
	if cut.empty and cut.clock-cut.empty_clock>.4: shot="empty"
	elif cut.clock>4.55 and cut.clock<5.5: shot="close"
	elif not cut.empty and cut.clock>3.75: shot="turn"
	elif cut.clock>1.0: shot="visitor"
	if shot!="" and shot not in shots:
		shots.append(shot)
		check(cut.view.own_world_3d and cut.visitor.visible==(shot!="empty") and game.ui_block and not c.ui.visible,"private camera and correct actor visibility: "+shot)
		await capture_endpoint(shot)

func route():
	if not check(qa_timing=="realtime" and current_endpoint()=="D1-01","start before tool handoff at normal speed"): return
	process_frame.connect(observe)
	await super.route()
	process_frame.disconnect(observe)
	if not failures.is_empty(): return
	for line in [Repair.REQUEST,Repair.WORK_LINES[2][2],Repair.WORK_LINES[4][2],Repair.WORK_LINES[8][2],"行了。有事再找我。"]:
		check(heard.has(line),"actual 3D voice: "+line)
	check(shots==["visitor","turn","close","empty"] and not c.dialogue_audio.replay.active and not game.ui_block,"the visitor disappears and play resumes")
	check(duration>=12 and duration<17,"elapsed wall seconds after handing over the pliers: %.2f"%duration)
