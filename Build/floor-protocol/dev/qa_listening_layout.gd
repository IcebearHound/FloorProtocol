extends SceneTree
## Render the real receiver with a fixed playback clock for typography,
## hardware and key activation checks. The route test checks actual clock,
## spatial listening, game controls and personal credit.
const Film=preload("res://scripts/campaign/five_day_broadcast.gd")
class Stub extends Control:
	const Domestic=preload("res://scripts/campaign/domestic.gd")
	var public={}
	var model={}
	var game
	var pointer={"focused":true}
	var players={1:{}}
	var tv={"suspended":false}
	var media={"speech":AudioStreamPlayer3D.new(),"section":""}
	var authority=true
	var member_tokens={1:"first"}
	var paused=false
	var failure=false
	var actions={"gathering":false}
	var panel=PanelContainer.new()
	var panel_body=VBoxContainer.new()
	var closed=false
	func close_panel(): closed=true; panel.hide()
	func request(_action,_value,_key): pass
	func open_panel(_key): pass

var r=preload("res://scripts/campaign/five_day_refuge_radio.gd").new()
var c=Stub.new()
var folder=""
var checks=0
var failures=0
func _initialize(): call_deferred("run")
func check(ok: bool,text: String):
	checks+=1
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",text)
func tap(key):
	var event=InputEventKey.new(); event.pressed=true; event.physical_keycode=key
	return r.deck.key_input(event)
func snap(name: String):
	await process_frame; await process_frame; await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_webp(folder.path_join(name+".webp"),true,.94)
func run():
	folder=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if folder.is_empty(): quit(1); return
	DirAccess.make_dir_recursive_absolute(folder)
	root.add_child(c); c.game=c; c.size=Vector2(1440,900)
	c.add_child(c.panel)
	var edges=MarginContainer.new(); c.panel.add_child(edges)
	for key in ["top","bottom","left","right"]: edges.add_theme_constant_override("margin_"+key,20 if key in ["top","bottom"] else 26)
	var scroll=ScrollContainer.new(); edges.add_child(scroll)
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.add_child(c.panel_body); c.panel_body.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	c.panel_body.add_theme_constant_override("separation",12)
	var code=Film.Media.codes(); code.parcel="633248"
	var receipts={"wire":7.0,"archive":6.0,"radio":6.0,"correction":0.0}
	var f={"event":"D5-05","elapsed":7.0,"codes":code,"branches":{},"world":{"refuge_radio":{"started":0,"receipts":{"first":receipts}},"reserve":{"radio_cell":true}},"done":{},"failed":false,"correction_published":false,"wire_finished_at":24.2,"correction_delay":90.0}
	c.public={"total_time":7.0,"five_day":f,"flags":{"radio_location":"bathroom"}}
	c.model={"data":c.public}; r.c=c; r._world=weakref(c)
	c.add_child(c.media.speech); c.media.speech.volume_db=-17.
	var room_db=c.media.speech.volume_db
	for kind in ["wire","archive","radio","correction"]:
		r.page=kind
		if kind!="wire": f.done={"wire":true,"archive":true,"radio":true}; f.elapsed=58.
		if kind=="correction": f.correction_published=true; f.elapsed=125.0
		r.panel("five_refuge_radio")
		await create_timer(.62).timeout
		c.public.total_time+=4.8
		r.deck.refresh(c.public)
		await snap(kind)
		var keys=r.deck.row.get_children().filter(func(b): return b.visible)
		check(keys.all(func(b): return b.text.is_empty() and not b.accessibility_name.is_empty() and b.size.x>=b.custom_minimum_size.x and b.get_rect().end.x+r.deck.row.position.x<1210),"enamel legends and real shortcuts clear the exit: "+kind)
		check(not scroll.get_v_scroll_bar().visible and r.deck.size==Vector2(1440,900),"full viewport at "+kind)
		if kind!="radio":
			check(tap(KEY_C) and r.deck.script_text.visible and not r.deck.subtitle.visible,"key reveals text only on request")
			check(r.deck.shortcuts[KEY_C].caption=="收起原文","transcript toggle switches its printed face")
			await snap(kind+"-text")
			check(r.deck.script_text.get_rect().end.y<750,"transcript clears the command row: "+kind)
			check(tap(KEY_C) and (r.deck.comparison.visible if kind=="archive" else r.deck.subtitle.visible),"key returns to the active receiver: "+kind)
		if kind=="archive":
			var board=r.deck.comparison
			check(board.stored and board.ready_wire and not r.deck.subtitle.visible and not r.deck.stamp.visible,"archive uses live source pairs without a second caption or clock")
			f.done.erase("wire"); r.deck.refresh(c.public)
			check(board.tracks[1].disabled and tap(KEY_2) and not board.player.playing,"wire comparison cannot reveal an unheard notice")
			f.done.wire=true; r.deck.refresh(c.public)
			for i in 3:
				if i>0: check(tap(KEY_RIGHT) and board.topic==i,"move to the next comparison")
				for channel in 2:
					check(tap(KEY_1 if channel==0 else KEY_2) and board.selected==channel and board.player.playing,"hear an actual excerpt, not an estimated progress timer")
					await create_timer(.24).timeout
					if i==0 and channel==0:
						c.tv.suspended=true
						await process_frame; await process_frame
						var held=board.player.get_playback_position()
						await create_timer(.25).timeout
						check(board.player.stream_paused and absf(board.player.get_playback_position()-held)<.08,"Alt-Tab holds a private comparison at its cue")
						c.tv.suspended=false
						await process_frame; await process_frame
					var sample=board.player.get_playback_position()
					check(sample>=float(board.cue[0])-.08 and sample<float(board.cue[1]) and board.elapsed>0. and board.quote.text==board.cue[2],"caption and original playback stay within the chosen source segment")
					check(board.quote.get_visible_line_count()==board.quote.get_line_count() and board.quote.get_rect().end.y<478,"quoted speech clears the archive gauge")
					await snap("compare-%d-%d"%[i,channel])
					if channel==1 and i==1:
						await create_timer(3.2).timeout
						check(board.selected<0 and not board.player.playing and board.quote.text==board.cue[2],"the wire sample stops at the cue end and leaves the chosen quote available")
			check(tap(KEY_C) and not board.visible and not board.player.playing,"opening text stops the sample")
			check(tap(KEY_C) and board.topic==2 and board.visible,"requested topic survives reading")
			check(tap(KEY_LEFT) and tap(KEY_1) and tap(KEY_R) and not board.visible and not board.player.playing,"original film and excerpts never overlap")
			await create_timer(.24).timeout
			check(tap(KEY_R) and board.visible and board.topic==1 and not is_instance_valid(r.deck.film),"closing the film restores the same comparison")
		if kind=="wire":
			check(not r.deck.current_caption.contains("免检") and r.deck.current_caption.contains("二号站台"),"future sentence not shown before its cue")
			check(tap(KEY_R) and is_instance_valid(r.deck.film),"R activates original clip")
			await create_timer(.31).timeout
			r.deck.refresh(c.public)
			await snap("video")
			check(r.deck.film.is_playing() and tap(KEY_R) and not is_instance_valid(r.deck.film) and r.deck.prop.visible,"stop playback restores device")
		if kind=="radio":
			f.world.refuge_radio.fragments=3
			r.band.seen=3; r.band.update_view()
			await snap("locked")
		c.panel_body.remove_child(r.deck); r.deck.queue_free()
		await process_frame
	f.event="E-01"; f.done={}
	f.world.evacuation={"sources":{"radio":{"time":"06:00","batch":code.batch,"section":"M-53","answer":code.answer,"destination":"SAFE-07","carriage":"01"}}}
	r.mount("dawn")
	r.deck.button(KEY_E,"E","抄下通行信息",func(): f.done.radio=true)
	await create_timer(.35).timeout
	check(not r.deck.dispatch_note.visible and not r.deck.script_text.visible,"the answer is not visible over the opening chime")
	check(is_instance_valid(r.deck.replay_audio) and r.deck.replay_audio.playing,"late arrival plays the morning recording")
	var recording=r.deck.replay_audio
	if is_instance_valid(recording):
		c.tv.suspended=true
		await process_frame; await process_frame
		var mark=recording.get_playback_position()
		await create_timer(.25).timeout
		check(recording.stream_paused and absf(recording.get_playback_position()-mark)<.08 and c.media.speech.volume_db< -70.,"losing focus also pauses the audio-only replay")
		c.tv.suspended=false
		await create_timer(.22).timeout
		check(r.deck.replay_audio==recording and recording.get_playback_position()>mark,"focus continues the same private recording")
	check(tap(KEY_C) and r.deck.script_text.visible and r.deck.dispatch_note.visible,"deliberate transcript includes the session slip")
	var note=r.deck.dispatch_note
	check(not note.copied and note.entry.section=="M-53" and code.answer in note.accessibility_name,"reading the slip does not claim the verification")
	await snap("morning-text")
	check(r.deck.script_text.get_rect().end.y<r.deck.dispatch_note.position.y and r.deck.dispatch_note.get_rect().end.y<750,"morning transcript, slip and controls do not overlap")
	check(tap(KEY_C) and not note.visible and note.accessibility_name.is_empty(),"transcript closes without accepting or leaving the answer in the accessibility tree")
	check(tap(KEY_E) and f.done.has("radio"),"E copies a dispatch directly")
	await create_timer(.25).timeout
	check(note.copied and note.pressed==1. and code.answer in note.accessibility_name and "SAFE-07" in note.accessibility_name,"the recorded copy retains this session's answer")
	await snap("morning-saved")
	check(r.deck.dispatch_note.visible and not tap(KEY_E),"acknowledgement leaves codes on the slip without repeated submissions")
	c.close_panel()
	await create_timer(.2).timeout
	check(not is_instance_valid(r.deck.replay_audio) and is_equal_approx(c.media.speech.volume_db,room_db),"leaving the receiver stops private playback and restores the room gain")
	print("LISTENING_LAYOUT ",checks," failures=",failures)
	c.queue_free(); await process_frame; quit(1 if failures else 0)
