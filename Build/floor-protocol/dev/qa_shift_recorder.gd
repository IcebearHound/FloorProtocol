extends SceneTree
## Run with either a real display or Dummy audio. The loudspeaker, belt,
## pop-up and slot all share the same playhead; none of them owns the tape.
const Bank=preload("res://scripts/shift_tapes.gd")
const Deck=preload("res://scripts/shift_recorder.gd")
const Caps=preload("res://scripts/pad_caps.gd")

class Listener extends Node:
	var hidden=false
	var downed=false
	var captured=false
	var death_until=0.
	var monitor=false
	var peer_id=1
	var inventory={"tape_ids":[]}

class Booth extends Node:
	var local_player=Listener.new()
	var phase="playing"
	var reception
	var speech
	var campaign
	var backpack={"visible":false,"container":""}
	var state={"elapsed":24.}
	var ui_block=false
	var rules_visible=false
	var modal=""
	var game:
		get: return self
	var sound:
		get: return self
	var ducks=0
	func effect(t,_db): assert(t=="record")
	func ui(_action,_context=&""): pass
	func duck_for_cue(t,duration):
		assert(t=="record" and duration>0.)
		ducks+=1

var checks=0
var failed=0
var deck=Deck.new()
var h=Booth.new()

func _initialize(): run.call_deferred()

func expect(ok: bool,reason: String):
	checks+=1
	if not ok: failed+=1; print("FAIL ",reason)

func shot(label: String):
	var folder=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if folder.is_empty() or DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_webp(folder.path_join(label+".webp"),false,.96)

func key(code: int):
	var event=InputEventKey.new()
	event.keycode=code; event.physical_keycode=code; event.pressed=true
	expect(deck.intercept(event),"handled key "+str(code))

func pointer(at: Vector2,down: bool):
	var event=InputEventMouseButton.new()
	event.button_index=MOUSE_BUTTON_LEFT
	event.position=at; event.global_position=at; event.pressed=down
	root.push_input(event,true)
	await process_frame

func tap(b: Control):
	var at=b.get_global_transform_with_canvas()*(b.size*.5)
	await pointer(at,true); await pointer(at,false)
	await process_frame

func run():
	for action in ["inventory","pause"]:
		if not InputMap.has_action(action): InputMap.add_action(action)
	if AudioServer.get_bus_index("Voice")==-1:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count-1,"Voice")
	root.add_child(h); h.add_child(h.local_player)
	deck.install(h)
	var p=h.local_player
	var face=deck.face
	expect(not deck.review() and not deck.is_processing(),"empty bag stays closed")
	deck.receive("tape_6",false)
	expect(deck.upcoming.is_empty() and not deck.is_processing(),"ignore bad ID")
	for id in Bank.KEYS.size():
		var stream=load(Bank.SOURCES[id])
		var d=stream.get_length()
		var waveform=Bank.envelope(stream,88)
		expect(d>8. and d<18. and waveform.size()==88 and waveform.to_byte_array().size()==352,"voice %d"%id)
		var loud=0
		for v in waveform:
			if v>.12: loud+=1
		expect(loud>23 and loud<88,"non-flat signal %d"%id)
		var previous=-1.
		for j in Bank.CUES[id].size():
			var t=Bank.CUES[id][j][0]
			expect(t<d-.8 and t>previous and Bank.cue(id,t)==j and (j==0 or Bank.cue(id,t-.01)==j-1),"seek subtitle %d / %d"%[id,j])
			previous=t
	p.inventory.tape_ids=["tape_2","tape_0","tape_4"]
	h.rules_visible=true
	deck.receive("tape_0",false); deck.receive("tape_0",false); deck.receive("tape_1",true)
	await process_frame; await process_frame
	expect(deck.received==[0,1] and not deck.playing and deck.upcoming==[0,1],"do not speak over a rule call")
	h.rules_visible=false
	await create_timer(.48).timeout
	expect(deck.playing and deck.voice.bus=="Voice" and deck.selected==0 and deck.elapsed>.07 and deck.award>0. and h.ducks==1,"first transmission plays once")
	await shot("dispatch")
	h.backpack.visible=true
	await process_frame; await process_frame
	var at=deck.elapsed
	expect(deck.suspended and deck.voice.stream_paused and not face.visible,"automatic pause in bag")
	expect(deck.review() and deck.open and deck.voice.playing and deck.selected==0 and deck.elapsed>=at-.03 and h.ducks==1,"continue on same word")
	await process_frame
	expect(face.slots[0].visible and not face.slots[1].visible and face.slots[2].visible and not face.slots[3].visible and face.slots[4].visible,"only physical originals")
	await tap(face.slots[2])
	expect(deck.selected==2 and not deck.held,"load handwritten 03")
	await tap(face.run)
	expect(deck.held and deck.voice.stream_paused and face.run.text=="继续","pause")
	await tap(face.head)
	expect(deck.held and not deck.scrubbing and absf(deck.elapsed-deck.duration*.5)<.04,"cue while paused")
	var hold_at=face.head.get_global_transform_with_canvas()*(face.head.size*.5)
	await pointer(hold_at,true)
	var leave=InputEventMouseButton.new()
	leave.position=Vector2(-1000,-1000); leave.global_position=leave.position
	leave.button_index=MOUSE_BUTTON_LEFT; leave.pressed=false; leave.canceled=true
	root.push_input(leave,true)
	await process_frame
	expect(not deck.scrubbing and absf(deck.elapsed-deck.duration*.5)<.04,"cancelled pad drag parks on the last good sample")
	await pointer(hold_at,true)
	root.focus_exited.emit()
	await pointer(hold_at-Vector2(88,0),false)
	expect(not deck.scrubbing and deck.held and absf(deck.elapsed-deck.duration*.5)<.04,"stray release after losing focus")
	await shot("sleeve")
	key(KEY_2); expect(deck.selected==2,"absent tape cannot be requested")
	key(KEY_LEFT); expect(absf(deck.elapsed-deck.duration*.5+2.)<.04,"two second rewind")
	key(KEY_SPACE); await create_timer(.23).timeout
	expect(not deck.held and deck.elapsed>deck.duration*.5-2. and deck.elapsed<deck.duration*.5-1.,"resume at cue")
	await tap(face.head)
	await create_timer(.22).timeout
	expect(not deck.held and not deck.voice.stream_paused and deck.elapsed>=deck.duration*.5 and deck.elapsed<deck.duration*.5+1.,"scrub while rolling")
	key(KEY_DOWN); expect(deck.selected==0,"follow physical order")
	key(KEY_UP); expect(deck.selected==2,"wrap back to third reel")
	for id in [1,3]: p.inventory.tape_ids.append(Bank.KEYS[id])
	await process_frame; await process_frame
	key(KEY_5)
	expect(deck.selected==4 and face.slots[1].visible and face.slots[3].visible,"incoming originals update live")
	deck.locate(8.62)
	await create_timer(.25).timeout
	await shot("full")
	deck.locate(99.)
	await create_timer(.4).timeout
	expect(not deck.playing and deck.open and face.run.text=="重播","stop at tail, keep tray open")
	await tap(face.run)
	expect(deck.playing and deck.selected==4 and deck.elapsed<1.,"replay")
	Caps.cursor=true; Caps.active=true
	expect(face.back.text.begins_with("B"),"keycap follows active pad")
	Caps.active=false; Caps.cursor=false
	await tap(face.back)
	expect(not deck.open and not face.mask.visible and not face.visible and h.backpack.visible and not deck.playing,"return to backpack")
	expect(p.inventory.tape_ids==["tape_2","tape_0","tape_4","tape_1","tape_3"],"review doesn't change custody")
	h.backpack.visible=false
	await process_frame; await process_frame
	expect(deck.selected==1 and deck.upcoming.is_empty() and deck.playing,"queued second call")
	deck.clear()
	expect(not deck.playing and deck.received.is_empty() and deck.award<=0. and not deck.is_processing(),"reset between shifts")
	expect(deck.review() and deck.selected==2 and not deck.open,"belt playback")
	expect(deck.review() and deck.selected==0 and not deck.open,"next original from belt")
	p.inventory.tape_ids.erase("tape_0")
	await process_frame; await process_frame
	expect(not deck.playing and not face.visible,"belt replay stops once ownership changes")
	p.inventory.tape_ids.insert(1,"tape_0")
	h.backpack.visible=true
	deck.review()
	p.inventory.tape_ids.erase("tape_0")
	await process_frame; await process_frame
	expect(deck.selected==2 and not face.slots[0].visible,"lose an original, retune")
	await pointer(Vector2(15,20),true); await pointer(Vector2(15,20),false)
	expect(not deck.open and h.backpack.visible,"dismiss outside the case")
	deck.review()
	p.inventory.tape_ids.clear()
	await process_frame; await process_frame
	expect(not deck.open and not deck.playing and not face.mask.visible,"lose last tape")
	p.inventory.tape_ids.append("tape_3")
	expect(deck.review(),"reopen in the bag")
	h.state.grip={p.peer_id:.05}
	await process_frame; await process_frame
	expect(not deck.open and not deck.playing and not deck.review(),"grip ejects and prevents another replay")
	h.state.grip.clear()
	deck.receive("tape_4",true)
	h.phase="menu"
	await process_frame; await process_frame
	expect(deck.upcoming.is_empty() and not deck.is_processing(),"release on menu")
	print("SHIFT_RECORDER checks=",checks," failures=",failed)
	h.queue_free()
	await process_frame; await process_frame
	quit(int(failed>0))
