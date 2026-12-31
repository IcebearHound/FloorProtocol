extends SceneTree
## Authored takes, source identity and variant continuity. Native inputs and
## actual playback are covered by qa_handset and qa_repair_cut.
const Call=preload("res://scripts/campaign/five_day_community_call.gd")
const Speech=preload("res://scripts/dialogue/story_speech_sequence.gd")
const Voice=preload("res://scripts/dialogue/qwen_voice.gd")
const Repair=preload("res://scripts/campaign/five_day_repair_tool.gd")

class Pawn extends Node3D:
	var health=100
	func max_health(): return 100

class Home extends RefCounted:
	func inside_home(_c,at): return at.x<5

class Visit extends RefCounted:
	var c

var failures=[]
var checks=0
var heard={}

func check(ok: bool,label: String):
	checks+=1
	if not ok:
		failures.append(label)
		push_error(label)

func take(speaker: String,text: String):
	if heard.has(text): return
	heard[text]=true
	var clip=Voice.lookup(speaker,text)
	check(clip.get("name","")==speaker and clip.get("text","")==text,"exact caption and voice: "+text)
	var files=clip.get("files",[clip.get("file","")])
	var seconds=0.
	for file in files:
		var path=Voice.DIRECTORY+file
		if file=="" or not ResourceLoader.exists(path):
			check(false,"missing take for "+text); return
		var stream=load(path)
		check(stream is AudioStreamWAV,"offline audio "+text)
		seconds+=stream.get_length()
	var cut=float(clip.get("in_point",0.))
	check(cut>=0 and seconds>cut and absf(seconds-cut-clip.seconds)<.03,"clip length "+text)

func _initialize(): call_deferred("run")

func check_cuts():
	preload("res://scripts/sound.gd").ensure_buses()
	var voice=Voice.new(); root.add_child(voice)
	var door="张阿姨 · 101：是我，开个门缝就行，给你留了点东西。今天跑了好几趟，17:20 才刷卡进楼。"
	for row in [["张阿姨 · 101",door,3.90],[Speech.GATE_OUTSIDE,Speech.GATE_REPLY,3.57],[Speech.GATE_VOICE,Speech.GATE_WARNING,0.]]:
		take(row[0],row[1])
		var clip=Voice.lookup(row[0],row[1])
		check(voice.play_line(row[0],row[1]),"load spoken line "+row[0])
		for frame in 120:
			await process_frame
			if voice.player.playing: break
		check(voice.player.playing and absf(voice.player.get_playback_position()-row[2])<.15,"seek only within the selected line "+row[0])
		check(absf(voice.duration()*Voice.Pace.SPEECH_RATE-clip.seconds)<.03,"caption clock counts only audible audio "+row[0])
	check(AudioServer.get_bus_send(AudioServer.get_bus_index(voice.player.bus))=="Voice","tempo channel feeds the dialogue mixer")
	voice.stop(); voice.queue_free()
	check(Voice.active_players==0,"stopping a reused player releases ducking")

func run():
	await check_cuts()
	var visit=Visit.new(); var call=Call.new(); call.setup(visit)
	var local=Pawn.new(); root.add_child(local)
	var mate=Pawn.new(); root.add_child(mate); mate.position.x=8
	var f={"branches":{},"world":{"window":{}}}
	var data={"five_day":f,"cameras":{}}
	var team={1:local}
	visit.c={"game":{"players":team},"model":{"data":data},"residential_space":Home.new(),"member_tokens":{1:"caller",2:"other"}}
	var s={"first_token":"caller","incident":"HY-D1-1871","hits":{}}
	for door in ["open","refuse"]:
		f.branches.door=door
		for pane in [{},{"broken":true},{"broken":true,"boarded":true}]:
			if door=="open" and not pane.is_empty(): continue
			f.world.window=pane
			var incoming=call.incoming_lines(1,s)
			check(incoming.size()==6 and not str(incoming).contains("城西"),"no early confirmation")
			check(("扑过来" in incoming[1][1])==(door=="open"),"door choice")
			check(("砸了侧窗" in incoming[1][1])==pane.get("broken",false),"actual broken pane")
			check(("拿板封住了" in incoming[1][1])==pane.get("boarded",false),"actual boards")
			for cameras in [{},{"entry":{}},{"backyard":{}},{"entry":{},"backyard":{}}]:
				data.cameras=cameras
				var callback=call.callback_lines(1,s)
				check(callback[1]==incoming.back() and "城西" in callback[2][1],"same receipt, then reveal")
				check(("装两个" in str(callback))==cameras.is_empty(),"no redundant purchase advice")
				check(("订块玻璃" in str(callback))==pane.get("boarded",false),"replacement after emergency board")
				for row in incoming+callback:
					if row[2]=="phone": take(row[0],row[1])
	team[2]=mate
	check("我家里人接的" in call.callback_lines(2,s)[0][1],"another caller can take over")
	check("还有人在外面" in call.people_report(1,s),"not everyone is inside")
	mate.position.x=1; s.hits.other=true
	check("人都回屋了。有人被她打中" in call.people_report(1,s),"teammate hit")
	s.hits.caller=true
	check("打中了我" in call.people_report(1,s),"direct hit")
	s.hits.clear(); local.health=85
	check("不舒服" in call.people_report(1,s),"unrelated damage not attributed to intruder")
	for digits in ["0123","4536","7890","1111"]:
		s.incident="HY-D1-"+digits
		var row=call.receipt(s)
		var actual=Voice.lookup(row[0],row[1])
		var expected=[]
		for ch in digits: expected.append(Voice.lookup(Speech.NUMBER_VOICE,Speech.DIGITS[int(ch)]).file)
		check(actual.get("files",[])==expected,"actual digits in order: "+digits)
		take(row[0],row[1])
	for text in ["012","12345","１２３４","1B33","-101","1234。"]:
		check(Voice.lookup("社区值班员",Speech.INCIDENT+text).is_empty(),"reject invalid readback "+text)
	check(Voice.lookup("你",Speech.INCIDENT+"1234").is_empty(),"no wrong speaker")
	var opening=preload("res://scripts/campaign/five_day_story_feedback.gd").SPOKEN["D1-01/ask"][0]
	take(opening[0],opening[1])
	for key in ["repair_slip","repair_callback"]:
		var speaker=Speech.RULES[key].speaker
		var numbers=["9180","1000","7008"]
		for digit in "0123456789": numbers.append(digit.repeat(4))
		for number in numbers:
			var text=Speech.sentence(key,number)
			var files=[]
			for pos in 4:
				var part=Speech.DIGITS[int(number[pos])]+["","，","","。"][pos]
				var piece=Voice.lookup(speaker,part)
				check(piece.get("name")==speaker and piece.get("text")==part,"exact readback take: "+speaker+part)
				files.append(piece.get("file",""))
			var clip=Voice.lookup(speaker,text)
			check(clip.get("files",[]).slice(1,5)==files and files[0]!=files[1] and files[1]!=files[3],"linked digits and two distinct pair endings: "+speaker+number)
			take(speaker,text)
		check(Voice.lookup(speaker,Speech.sentence(key,"12A4")).is_empty(),"no partial ticket readback: "+speaker)
	take("周师傅",Repair.REQUEST)
	for cue in Repair.WORK_LINES.values():
		if not cue[1]: take("周师傅",cue[2])
	take("周师傅","行了。有事再找我。")
	for i in 10:
		check(Repair.valid({"mode":"repairing","holder":0,"token":"","elapsed":float(i)*4,"operator":1,"operator_token":"a".repeat(64),"work_line":i}),"legacy clock and cue "+str(i))
	local.free(); mate.free()
	print("RECEIVER_AUDIO ",checks," checks; ",heard.size()," distinct utterances; ",failures.size()," failures")
	quit(0 if failures.is_empty() else 1)
