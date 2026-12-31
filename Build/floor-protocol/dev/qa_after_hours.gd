extends SceneTree
## Follow the real dispatch, stop/restart and the notebook's shared replay path.
const Voice=preload("res://scripts/dialogue/qwen_voice.gd")
const Dialogue=preload("res://scripts/campaign/five_day_story_feedback.gd")
const Captions=preload("res://scripts/campaign/handset_caption.gd")
const Shop=preload("res://scripts/campaign/five_day_shop_sequence.gd")
var count=0
var bad=[]
func check(ok: bool,reason: String):
	count+=1
	if not ok: bad.append(reason); push_error(reason)
func _initialize(): call_deferred("run")
func run():
	preload("res://scripts/sound.gd").ensure_buses()
	var reader=Voice.new(); root.add_child(reader)
	var recordings={}
	for actor in Voice.Night.TAKES:
		for text in Voice.Night.TAKES[actor]:
			var entry=Voice.lookup(actor,text)
			var path=Voice.recording(entry)
			check(Voice.playable(entry) and path.begins_with(Voice.Night.DIRECTORY) and not recordings.has(path),"distinct take: "+text)
			recordings[path]=true
			check(reader.play_line(actor,text),"queue: "+text)
			for frame in 180:
				await process_frame
				if reader.player.playing: break
			var clip=reader.player.stream
			check(reader.active and reader.player.playing and clip is AudioStreamWAV and clip.resource_path==path and absf(clip.get_length()-entry.seconds)<.001,"actual stream and caption clock: "+text)
			reader.stop()
			check(not reader.player.playing and reader.player.stream==null,"interrupt before next line: "+text)
	check(recordings.size()==24 and recordings.has(Voice.Night.DIRECTORY+"east_order.wav") and recordings.has(Voice.Night.DIRECTORY+"east_call.wav"),"all local takes including the original and corrected east gate alerts")
	var pickup=Dialogue.SPOKEN["D4-02/pickup"][0]
	var desk=Voice.lookup(pickup[0],pickup[1])
	check(desk.get("file","")=="desk01.wav" and pickup[1].ends_with("木条也装好了。") and Dialogue.MIXED_ACTIVITY["D4-02/pickup"].contains("一楼卫生间"),"stop before the obsolete shaft directions; keep the actual case location in the receipt")
	check(preload("res://scripts/dialogue/speech_curves.gd").CLIPS.has("desk01.wav"),"the clerk has a mouth track for the short take")
	var callback=Dialogue.SPOKEN["D4-01/callback"][0]
	var reply=Voice.lookup(callback[0],callback[1])
	check(reply.get("file","")=="porch_breakup.wav" and callback[1]==Voice.Night.BROKEN_CALL,"the interrupted call and the notebook use the same take")
	check(preload("res://scripts/campaign/night_line.gd").ROLLS.visit[3]==callback[1],"the unaltered night line repeats only the missed answer")
	var wake=preload("res://scripts/campaign/forecourt_shift.gd").WAKE_LINE
	check(Voice.lookup("加油站店长",wake).get("file","")=="bay00.wav","wake line has its own voice, also on replay")
	check(Voice.lookup("张阿姨 · 原号码","东西给我。").is_empty(),"the private number never borrows the imitator")
	check(not Voice.playable({"file":"../shop01.wav","after_hours":true}),"a recording is a filename, not an arbitrary resource")
	check(not Voice.playable({}) and not Voice.playable({"files":[]}),"no empty replay buttons")
	# qa_call_caption drives a simulated transport. Also check the durations
	# against the actual catalog, where a newly recorded line can change them.
	var timed={}
	for event in Dialogue.SPOKEN:
		for row in Dialogue.SPOKEN[event]:
			var source=Voice.lookup(row[0],row[1])
			check(Voice.playable(source),"authored line: "+event+" / "+row[1])
			if Captions.WALK_CUES.has(row[1]):
				var tail=Captions.WALK_CUES[row[1]].back()
				check(tail[1]==row[1].length() and absf(tail[0]-float(source.get("seconds",0)))<.002,"walk caption matches the installed take: "+event)
				timed[row[1]]=true
	check(timed.size()==Captions.WALK_CUES.size(),"all walk captions point at current dialogue")
	var seconds=0.
	for row in Shop.LINES:
		var take=Voice.lookup(row[0],row[1])
		var beat=Shop.beat(row)
		check(Voice.playable(take) and beat>take.seconds/Voice.Pace.SPEECH_RATE,"glass reply finishes: "+row[1])
		seconds+=beat
	check(seconds<10.5,"no five-second fixed timer between the four replies")
	var original=Shop.LINES[0]
	reader.play_line(original[0],original[1]); reader.stop()
	var last=Shop.LINES[-1]
	reader.play_line(last[0],last[1])
	for frame in 120:
		await process_frame
		if reader.player.playing: break
	check(reader.player.playing and reader.player.stream.resource_path==Voice.recording(Voice.lookup(last[0],last[1])),"newest two-sentence request wins")
	reader.stop(); reader.queue_free()
	await process_frame
	check(Voice.active_players==0,"no orphaned voice")
	print("AFTER_HOURS ",count," checks ",bad.size()," failures; window ",seconds," seconds")
	quit(0 if bad.is_empty() else 1)
