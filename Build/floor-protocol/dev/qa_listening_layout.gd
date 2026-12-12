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
	c.model={"data":c.public}; r.c=c
	for kind in ["wire","archive","radio","correction"]:
		r.page=kind
		if kind!="wire": f.done={"wire":true,"archive":true,"radio":true}; f.elapsed=58.
		if kind=="correction": f.correction_published=true; f.elapsed=125.0
		r.panel("five_refuge_radio")
		await create_timer(.62).timeout
		c.public.total_time+=4.8
		r.deck.refresh(c.public)
		await snap(kind)
		check(not scroll.get_v_scroll_bar().visible and r.deck.size==Vector2(1440,900),"full viewport at "+kind)
		if kind!="radio":
			check(tap(KEY_C) and r.deck.script_text.visible and not r.deck.subtitle.visible,"key reveals text only on request")
			await snap(kind+"-text")
			check(r.deck.script_text.get_rect().end.y<750,"transcript clears the command row: "+kind)
			check(tap(KEY_C) and r.deck.subtitle.visible,"key returns to listening")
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
	check(tap(KEY_C) and r.deck.script_text.visible and r.deck.dispatch_note.visible,"deliberate transcript includes the session slip")
	await snap("morning-text")
	check(r.deck.script_text.get_rect().end.y<r.deck.dispatch_note.position.y and r.deck.dispatch_note.get_rect().end.y<750,"morning transcript, slip and controls do not overlap")
	check(tap(KEY_C) and not r.deck.dispatch_note.visible,"transcript closes without accepting the dispatch")
	check(tap(KEY_E) and f.done.has("radio"),"E copies a dispatch directly")
	await snap("morning-saved")
	check(r.deck.dispatch_note.visible and not tap(KEY_E),"acknowledgement leaves codes on the slip without repeated submissions")
	c.close_panel()
	await create_timer(.2).timeout
	check(not is_instance_valid(r.deck.replay_audio),"leaving the receiver stops the private playback")
	print("LISTENING_LAYOUT ",checks," failures=",failures)
	c.queue_free(); await process_frame; quit(1 if failures else 0)
