extends SceneTree
## Identifier matching and actual offline AudioStreamPlaylist playback.
const Sequence=preload("res://scripts/dialogue/story_speech_sequence.gd")
const Voice=preload("res://scripts/dialogue/qwen_voice.gd")
var checks=0
var failures=[]
func check(ok: bool,label: String):
	checks+=1
	if not ok: failures.append(label); push_error(label)
func _initialize(): call_deferred("run")
func run():
	preload("res://scripts/sound.gd").ensure_buses()
	Voice.reload_catalog()
	var catalog={"lines":{}}
	for row in Sequence.export_lines():
		catalog.lines[(str(row.speaker)+"\n"+str(row.text)).sha256_text()]={"file":str(row.text).sha256_text()+".wav","seconds":.2}
	for key in Sequence.RULES:
		var rule=Sequence.RULES[key]
		var samples=["210","226","555","890","999"] if key=="safe07_registration" else ["1000","1234","9072","5555","9999"]
		for number in samples:
			var utterance=Sequence.sentence(key,number)
			var resolved=Sequence.compose(catalog,str(rule.speaker),utterance)
			var expected=[str(rule.prefix).strip_edges().sha256_text()+".wav"]
			for pos in number.length():
				var mark=["","","。"][pos] if key=="safe07_registration" else ["","，","","。"][pos]
				expected.append((Sequence.DIGITS[int(number[pos])]+mark).sha256_text()+".wav")
			expected.append(str(rule.suffix).strip_edges().sha256_text()+".wav")
			check(resolved.get("files",[])==expected,"every audible digit follows actual identifier in order: "+key+"/"+number)
		check(Sequence.compose(catalog,"错误人物",Sequence.sentence(key,samples[1])).is_empty(),"other speakers cannot borrow number voice: "+key)
		var bad_numbers=["12","1234","2A6","-26","二二六"] if key=="safe07_registration" else ["12","12345","12A4","-234","一二三四"]
		for number in bad_numbers:
			check(Sequence.compose(catalog,str(rule.speaker),Sequence.sentence(key,number)).is_empty(),"unsupported identifier cannot play guessed number: "+key+"/"+number)
		check(Sequence.compose(catalog,str(rule.speaker),Sequence.sentence(key,samples[1])+"另外一句").is_empty(),"unmatched suffix cannot reuse unrelated utterance: "+key)
	for number in range(210,891):
		var resolved=Sequence.compose(catalog,"接待员",Sequence.sentence("safe07_registration",str(number)))
		var expected=[]
		for pos in 3:
			var syllable=Sequence.DIGITS[int(str(number)[pos])]+("。" if pos==2 else "")
			expected.append(syllable.sha256_text()+".wav")
		check(resolved.get("files",[]).size()==5 and resolved.files.slice(1,4)==expected,"every actual generated registration code retains its own three spoken digits: "+str(number))
	var missing=catalog.duplicate(true); var rule=Sequence.RULES.repair_slip
	missing.lines.erase((str(rule.speaker)+"\n"+"四。").sha256_text())
	check(Sequence.compose(missing,str(rule.speaker),Sequence.sentence("repair_slip","1234")).is_empty(),"missing digit refuses a partial or wrong spoken code")
	var voice=Voice.new(); root.add_child(voice)
	var line=Sequence.sentence("repair_slip","9072")
	check(voice.play_line(str(rule.speaker),line),"runtime exact lookup accepts complete generated identifier")
	for frame in 120:
		await process_frame
		if voice.player.playing: break
	check(voice.player.playing and voice.player.stream is AudioStreamPlaylist,"actual repair WAVs start through the playlist")
	check(voice.player.stream is AudioStreamPlaylist and voice.player.stream.stream_count==6 and not voice.player.stream.shuffle and not voice.player.stream.loop,"prefix, four digits and suffix stay ordered and play once")
	check(Voice.active_players==1,"piece sequence counts as one voice for music ducking")
	voice.stop()
	check(not voice.active and voice.sequence_requests.is_empty() and voice.sequence_streams.is_empty() and Voice.active_players==0,"cancellation stops every piece and clears pending requests")
	check(voice.play_line(str(rule.speaker),line),"replaying starts a fresh sequence after cancellation")
	voice.stop()
	for frame in 12: await process_frame
	check(not voice.player.playing and not voice.active,"late callbacks cannot resume cancelled dialogue")
	voice.queue_free()
	for frame in 4: await process_frame
	print("STORY_SPEECH_SEQUENCE ",checks," checks ",failures.size()," failures; repair readback and cancellation")
	var output=OS.get_environment("FLOOR_PROTOCOL_SEQUENCE_RESULT")
	if not output.is_empty():
		if FileAccess.file_exists(output): push_error("Preserve sequence result"); quit(2); return
		FileAccess.open(output,FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures,"scope":"Exact 210–890 registration and four-digit rules, real repair playlist and cancellation."},"\t"))
	quit(0 if failures.is_empty() else 1)
