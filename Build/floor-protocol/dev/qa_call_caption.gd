extends SceneTree
## Exercise the native Ev reveal and passive layout, without starting a game
## or playing a recording. Only the observed transport position is simulated.
const Actions=preload("res://scripts/campaign/scene_actions.gd")
const Box=preload("res://scripts/campaign/handset_caption.gd")
const Stories=preload("res://scripts/campaign/five_day_story_feedback.gd")
const ROUTE=Stories.SPOKEN["D4-02/route"][0][1]

class Device extends RefCounted:
	var raised=true
	var rest=Vector2(430,10)

class Recording extends RefCounted:
	var seconds=21.12
	func get_length(): return seconds

class Take extends RefCounted:
	var now=0.
	var stream=Recording.new()
	func get_playback_position(): return now

class Voice extends RefCounted:
	var active=true
	var player=Take.new()
	var in_point=0.

class Audio extends RefCounted:
	var current={}
	var current_voice=Voice.new()
	func remote_call(row): return row.voice_source=="phone"

var checks=0
var failures=0
var screen=Control.new()
var box=Box.new()
var actions=Actions.new()
var audio=Audio.new()
var glass=Device.new()
var book={"page":"home","phone":{"device":glass}}

func _initialize():
	run.call_deferred()

func check(ok: bool,text: String):
	checks+=1
	if not ok:
		failures+=1
		push_error(text)

func settle():
	for frame in 4:
		actions.layout_handset_caption(false)
		await process_frame

func show_line(who: String,text: String,token: int,source: String,community=false):
	actions.restore_handset_caption_layer()
	audio.current={"voice_source":source,"id":token,"text":text,"community_call":"HY-D1-1299" if community else ""}
	box.present(who,text,str(token))
	box.show()
	actions.transcript_until=Time.get_ticks_msec()+17500
	actions.layout_handset_caption(false)
	box.details("","退格  跳过")

func inspect(label: String):
	var r=box.get_rect()
	var body=box.body
	check(box.on_line and r.position.x>0 and r.end.x<glass.rest.x and r.end.y<900 and r.position.y>=0,label+" clear of handset and edges")
	check(body.get_parsed_text()==box.source_text and body.get_total_character_count()==box.source_text.length(),label+" no added reveal characters")
	check(body.get_content_height()<=body.size.y+2 and body.get_content_width()<=body.size.x+1,label+" full text fits")
	var span=box.focus_span()
	check(span.x>=0 and span.x<span.y and span.y<=body.size.y+2,label+" active phrase within text")
	check(box.hints.is_visible_in_tree() and box.hints.text=="退格  跳过" and is_instance_valid(box.track) and box.track.size.x>50,label+" skip and progress")
	check(box.speaker.get_global_rect().end.x<r.end.x and box.hints.get_global_rect().end.x<r.end.x,label+" mast and controls fit")

func sample(fraction: float):
	audio.current_voice.player.now=21.12*fraction
	box.next_sample=0
	actions.layout_handset_caption(false)

func shot(tag: String):
	var dir=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if dir.is_empty() or DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(dir.path_join("call-"+tag+".png"))==OK,"capture "+tag)

func check_walking_cues():
	glass.raised=false
	audio.current_voice=Voice.new()
	var player=audio.current_voice.player
	var token=50
	box.apply_captions({"subtitle_size":2,"dark_subtitles":true})
	for text in Box.WALK_CUES:
		var cues=Box.WALK_CUES[text]
		player.stream.seconds=cues[-1][0]
		var whole=""
		show_line("值班员",text,token,"phone")
		box.complete(false)
		var deadline=actions.transcript_until
		for i in cues.size()-1:
			player.now=cues[i][0]+.01
			box.follow_walk(audio)
			box.place_walk(true)
			var part=box.body.get_parsed_text()
			whole+=part
			check(not part.is_empty() and part[-1] in "。，！？…" and box.line_span(part)<=984,"one breath at large size: "+part)
			check(box.source_text==text and box.identity==str(token) and actions.transcript_until==deadline,"one serial, transcript and deadline")
		check(whole==text,"the walk never loses punctuation, IDs or an instruction")
		token+=1
	# Move from walking to a full handset and back on the same take.
	player.stream.seconds=21.12; player.now=0.
	show_line("社区值班员",ROUTE,token,"phone")
	box.follow_walk(audio); box._process(.34)
	check(box.reveal and box.walk_beat==0,"a short opening does not finish the whole reveal")
	glass.raised=true
	await settle()
	check(box.on_line and box.body.get_parsed_text()==ROUTE and box.body.visible_characters==20,"raising mid-word keeps the original reveal clock")
	box.complete(false)
	glass.raised=false
	await settle()
	player.now=10.
	box.follow_walk(audio)
	check(box.walk_beat==2 and box.body.get_parsed_text().begins_with("主折叠门"),"stowing resumes at the active phrase")
	player.stream=null
	box.follow_walk(audio)
	check(box.walk_beat==0,"pending audio waits at the first phrase")
	audio.current_voice.active=false
	box.follow_walk(audio)
	check(box.walk_beat<0 and box.body.get_parsed_text().replace("\n","")==ROUTE,"missing take keeps the entire caption")
	box.place_walk(false)

func run():
	screen.size=Vector2(1440,900)
	screen.theme=preload("res://scripts/registry_skin.gd").THEME
	root.add_child(screen)
	actions.c={"modal_key":"handbook","panel":{"visible":true,"z_index":20},"handbook":book,"dialogue_audio":audio}
	actions.textbox=box
	box.silent=true; box.voiced=false; box.field_subtitles=true
	box.position=Vector2(200,575); box.size=Vector2(1040,0); box.bottom_limit=865
	screen.add_child(box); box.set_process(false)
	show_line("社区值班员",ROUTE,41,"phone")
	var until=actions.transcript_until
	box._process(.2)
	await settle()
	check(box.body.visible_characters==12 and box.reveal,"same native 60 cps")
	check(box.phrases.size()==4 and box.paragraph_starts.size()==5,"four natural stops")
	for size_index in 3:
		box.apply_captions({"subtitle_size":size_index,"dark_subtitles":size_index==2})
		await settle()
		inspect("D4-02 "+str(size_index))
		check(box.body.visible_characters==12 and box.dark_backing==(size_index==2) and box.body.get_theme_font_size("normal_font_size")==25+size_index*5,"live accessibility preserves reveal")
		var counts=[]
		for j in ROUTE.length():
			var line=box.body.get_character_line(j)
			while counts.size()<=line: counts.append(0)
			counts[line]+=1
		check(counts.min()>=5,"no orphan tail at this font size")
		print("CALL_LINES ",counts)
		print("CALL_LAYOUT ",box.letter_size," rect=",box.get_rect()," text=",box.body.size," paragraphs=",box.body.get_paragraph_count())
	book.page="call"; glass.rest.x=808
	await settle()
	inspect("mid-line call page")
	glass.raised=false
	await settle()
	check(not box.on_line and box.size.x==1040 and box.z_index==0 and box.bottom_limit==865 and box.hints.get_parent()==box.mast,"stow restores field ownership")
	box._process(.1)
	check(not "[p]" in box.body.text and box.body.get_parsed_text().replace("\n","")==ROUTE,"stow strips only typesetting tags")
	check(box.reveal and box.body.visible_characters==18 and box.source_text==ROUTE,"field continues same words")
	book.page="home"; glass.rest.x=430; glass.raised=true
	await settle()
	check(box.body.visible_characters==18 and box.identity=="41" and actions.transcript_until==until,"raise retains line, skip target and deadline")
	check(box.complete() and not box.reveal,"Space reveals, no next utterance")
	var stream=audio.current_voice.player.stream
	audio.current_voice.player.stream=null
	sample(.35)
	check(box.progress==0 and box.focus_phrase==0,"asynchronous load cannot advance a phrase")
	audio.current_voice.player.stream=stream
	for edge in [3.24,9.40,17.31]:
		sample((edge-.02)/21.12)
		var before=box.focus_phrase
		sample((edge+.02)/21.12)
		check(box.focus_phrase==before+1,"appearance crosses the recorded pause at "+str(edge))
	for i in 4:
		sample([.08,.19,.55,.92][i])
		await settle()
		inspect("focus "+str(i))
		check(box.body.get_paragraph_count()==box.paragraph_starts[-1],"semantic spans follow display rows")
		check(box.focus_phrase==i and box.body.visible_characters==-1 and box.identity=="41","listen while keeping whole line readable")
		if i==1: await shot("large")
		if i==2:
			box.apply_captions({"subtitle_size":0,"dark_subtitles":false})
			await settle()
			await shot("route")
	audio.current_voice.active=false
	sample(1.)
	check(box.progress==1. and box.is_visible_in_tree() and box.body.get_parsed_text()==ROUTE,"last phrase and all context retained until actual dismissal")
	actions.restore_handset_caption_layer()
	audio.current_voice=null
	show_line("物业值班员 · 原号码","回拨后请按原号码核对。",42,"phone")
	actions.transcript_until=Time.get_ticks_msec()+1200
	box._process(.2); box.next_sample=0
	await settle()
	inspect("no recording")
	check(box.progress>.35 and box.progress<.85,"text-only deadline drives progress")
	book.page="call"; glass.rest.x=808
	show_line("陌生男声","受理号  HY-D1-1299",43,"phone",true)
	box._process(.1)
	await settle()
	check(box.speaker.text=="陌生男声" and box.phrases.size()==1 and box.body.visible_characters==6,"anonymous readback; no pre-reveal of digits")
	box.complete()
	await settle()
	inspect("readback")
	await shot("number")
	show_line("你","我打回来了。再报一遍受理号，行吗？",44,"player",true)
	await settle()
	inspect("callback response")
	check(box.speaker.text=="你" and box.accent==Color("ffbc85"),"owner reply")
	box.hide()
	actions.layout_handset_caption(false)
	check(not box.on_line and box.z_index==0 and not box.hints.is_visible_in_tree(),"skip removes the same caption and transport")
	show_line("周师傅","线路我修好了。",45,"actor")
	await settle()
	check(not box.on_line and box.body.text==box.source_text and box.body.horizontal_alignment==HORIZONTAL_ALIGNMENT_CENTER,"non-call uses ordinary caption")
	box.hide()
	actions.layout_handset_caption(false)
	check(actions.handset_caption_layer.is_empty() and box.size.x==1040 and box.bottom_limit==865,"skip or hide releases layout")
	await check_walking_cues()
	print("CALL_CAPTION checks=",checks," failures=",failures)
	screen.free()
	quit(0 if failures==0 else 1)
