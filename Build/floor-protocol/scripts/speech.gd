extends Node

var game
var bubbles={}
var captions={}
var facing={}
var echo_box
const Textbox=preload("res://scripts/dialogue/ev_textbox.gd")
var cooldowns={}
var pending=[]
var recent=[]
var panel: Control
var entry: LineEdit
var draft=""
var send_after=0
var local_history: VBoxContainer
var history_signature=0
var transcript_view: ScrollContainer
var quotes: GridContainer
var return_key: Button
const Registry=preload("res://scripts/registry_skin.gd")
const FieldKey=preload("res://scripts/field_key.gd")
const QUICK_KEYS=[KEY_F5,KEY_F6,KEY_F7,KEY_F8]
var echo=""
var echo_until=0.0
var next_idle=10.0
const QUICK=["等等，先检查车厢。","跟我上车，别掉队。","先核对一下你的签章。","我在这里，别认错人。"]

const FLOOR_QUOTES=["等等，我听见脚步了。","跟紧我，先别开灯。","举一下工作证。","我在这里，别认错人。"]

func phrases() -> Array:
	return QUICK if game.subway.active() else FLOOR_QUOTES

func reset():
	clear_captions()
	cooldowns.clear(); pending.clear(); recent.clear(); next_idle=10
	game.state["speech"]={}
	close(); draft=""; send_after=0; echo=""; echo_until=0
	for bubble in bubbles.values(): bubble.queue_free()
	bubbles.clear()

func clean(value: String) -> String:
	var result=""
	for i in range(value.length()):
		var code=value.unicode_at(i)
		if code>=32 and code!=127: result+=String.chr(code)
	return result.strip_edges().left(64)

func emit_line(speaker: String, name_tag: String, value: String, at_counter: bool=false):
	var message=clean(value)
	if message.is_empty(): return
	var s=game.state
	if not s.has("speech"): s.speech={}
	if not s.has("dialogue_log"): s.dialogue_log=[]
	s.dialogue_log.append({"speaker":name_tag.left(16),"text":message,"time":s.elapsed})
	if s.dialogue_log.size()>200: s.dialogue_log.pop_front()
	s.speech[speaker]={"name":name_tag.left(16),"text":message,"until":s.elapsed+6.0,"serial":int(s.elapsed*1000)+randi_range(0,999)}
	# The counter already displays these choices and saves both lines.
	# Unlike free chat, the clerk's reply does not travel with the speaker.
	if at_counter: s.speech[speaker]["counter"]=true
	if speaker=="p"+str(game.local_player.peer_id):
		echo="你："+message; echo_until=0. if at_counter else s.elapsed+6.

func action(p, action_name: String, value: String) -> bool:
	if action_name not in ["say","say_quick"]: return false
	if p.hidden or p.captured or p.death_until>game.state.elapsed: return true
	if game.state.elapsed<float(cooldowns.get(p.peer_id,0)): return true
	var message=clean(value)
	if action_name=="say_quick":
		var index=int(value)
		if not value.is_valid_int() or index<0 or index>=QUICK.size(): return true
		message=phrases()[index]
	if message.is_empty(): return true
	cooldowns[p.peer_id]=game.state.elapsed+1.2
	emit_line("p"+str(p.peer_id),p.name_tag,message)
	recent.append({"text":message,"name":p.name_tag,"pos":p.position})
	if recent.size()>8: recent.pop_front()
	# Text dialogue is heard in the game world, including by sound-sensitive foes.
	if not game.subway.active(): game.expedition.noise(p,p.position)
	var candidates=[]
	if game.subway.active():
		for actor in game.state.metro.actors:
			if actor.mode not in ["gone","flee"] and actor.pos.distance_to(p.position)<18: candidates.append("n"+str(actor.id))
	else:
		for i in range(game.state.get("monsters",[]).size()):
			var m=game.state.monsters[i]
			if m.kind=="borrower" and m.pos.distance_to(p.position)<18: candidates.append("m"+str(i))
		if game.world.reception_npc.visible and game.world.reception_npc.position.distance_to(p.position)<10: candidates.append("visitor")
	if not candidates.is_empty() and pending.size()<8:
		pending.append({"speaker":candidates[game.rng.randi_range(0,candidates.size()-1)],"text":message,"at":game.state.elapsed+game.rng.randf_range(2.0,4.3)})
	return true

func actor_info(key: String) -> Dictionary:
	if key.begins_with("p"):
		var p=game.players.get(int(key.substr(1)))
		if p and not p.hidden and not p.captured: return {"pos":p.position,"name":p.name_tag}
	elif key.begins_with("n") and game.subway.active():
		for actor in game.state.metro.actors:
			if actor.id==int(key.substr(1)) and actor.mode!="gone": return {"pos":actor.pos,"name":actor.name}
	elif key.begins_with("m"):
		var index=int(key.substr(1)); var cast=game.state.get("monsters",[])
		if index>=0 and index<cast.size():
			var m=cast[index]; var copied=game.players.get(m.get("copied_peer",0))
			return {"pos":m.pos,"name":copied.name_tag if copied else "夜班员工"}
	elif key=="visitor" and game.world.reception_npc.visible:
		return {"pos":game.world.reception_npc.position,"name":"来访员工"}
	return {}

func tick(_delta):
	for key in game.state.get("speech",{}).keys():
		if game.state.speech[key].until<=game.state.elapsed: game.state.speech.erase(key)
	for line in pending.duplicate():
		if game.state.elapsed<line.at: continue
		pending.erase(line)
		var info=actor_info(line.speaker)
		if not info.is_empty(): emit_line(line.speaker,info.name,line.text)
	if game.state.elapsed>=next_idle:
		next_idle=game.state.elapsed+game.rng.randf_range(12,19)
		if game.subway.active():
			if game.state.metro.has("escort"): return
			var actors=game.state.metro.actors.filter(func(a): return a.mode in ["waiting","boarding","boarded"])
			if not actors.is_empty():
				var actor=actors[game.rng.randi_range(0,actors.size()-1)]
				var words=recent[-1].text if not recent.is_empty() and game.rng.randf()<.65 else QUICK[game.rng.randi_range(0,QUICK.size()-1)]
				emit_line("n"+str(actor.id),actor.name,words)
		elif game.world.reception_npc.visible:
			emit_line("visitor","来访员工","我在这层上班，你再看看，是不是见过？")

func _process(_delta):
	if not is_instance_valid(game.hud) or not is_instance_valid(game.local_player): return
	# Losing OS focus releases the pointer, but keeps phone drafts and navigation.
	if is_open() and (game.phase!="playing" or (not game.pointer.focused and is_instance_valid(panel)) or game.local_player.hidden or game.local_player.captured or game.local_player.death_until>game.state.get("elapsed",0)): close()
	if is_instance_valid(panel) and is_instance_valid(local_history) and history_signature!=hash(game.state.get("dialogue_log",[])):
		for child in local_history.get_children(): local_history.remove_child(child); child.queue_free()
		transcript(local_history); history_signature=hash(game.state.get("dialogue_log",[]))
	if game.phase!="playing":
		for bubble in bubbles.values(): bubble.visible=false
		clear_captions()
		return
	var records=game.state.get("speech",{}); var camera=game.local_player.camera
	for key in bubbles.keys():
		if not records.has(key): bubbles[key].queue_free(); bubbles.erase(key)
	for key in records:
		var item=records[key]
		if key=="p"+str(game.local_player.peer_id):
			echo="你："+item.text; echo_until=0. if item.get("counter",false) else item.until; continue
		if not bubbles.has(key):
			var bubble=Node3D.new()
			add_child(bubble); bubbles[key]=bubble
		var label=bubbles[key]; var info=actor_info(key)
		label.visible=not info.is_empty() and item.until>game.state.elapsed
		if key=="visitor" and int(item.serial)==game.reception.caption_serial: label.visible=false
		if label.visible and item.get("counter",false):
			label.visible=game.reception.reachable(game.local_player) and game.within_reach(info.pos,"reception")
		if not label.visible: continue
		var anchor=info.pos+Vector3(0,2.12,0)
		label.visible=not camera.is_position_behind(anchor) and camera.global_position.distance_to(anchor)<16 and game.clear_line(camera.global_position,info.pos+Vector3(0,1.55,0))
		label.position=anchor
	update_captions()

func draw(h):
	if game.phase!="playing" or not is_instance_valid(game.local_player): return
	var p=game.local_player
	if h.rules_visible or game.ui_block or not game.pointer.focused or game.pointer.blocked() or p.monitor or p.hidden or p.captured or p.downed or p.death_until>game.state.get("elapsed",0): return
	var campaign=is_instance_valid(game.campaign) and game.campaign.enabled
	if not campaign: h.text(Vector2(52,716),"Enter 附近发言",14,Color("c2bbb4"))
	elif game.subway.active():
		preload("res://scripts/facility_dial.gd").keycap(h,Vector2(51,695),"Y")
		h.rect(Rect2(84,698,25,16),Color("101519ed"),Color("d0cabf"))
		for i in 3: h.canvas.draw_circle(Vector2(90+i*6,706),1.6,Color("efeadf"))
		h.line(Vector2(88,714),Vector2(88,719),Color("d0cabf"))
		h.line(Vector2(88,719),Vector2(93,714),Color("d0cabf"))

static func quick_phrase_help(at_station: bool=true) -> String:
	var words=QUICK if at_station else FLOOR_QUOTES
	var labels: Array[String]=[]
	for i in QUICK_KEYS.size():
		labels.append("%s「%s」"%[OS.get_keycode_string(QUICK_KEYS[i]),words[i]])
	return labels[0]+"   "+labels[1]+"\n"+labels[2]+"   "+labels[3]

func clear_captions():
	for actor in facing.values():
		if is_instance_valid(actor): actor.end_dialogue()
	facing.clear()
	for box in captions.values(): box.queue_free()
	captions.clear()
	if is_instance_valid(echo_box): echo_box.queue_free()
	echo_box=null

func speaking_actor(key: String) -> Node3D:
	if key=="visitor": return game.world.reception_npc
	if key.begins_with("n"): return game.subway.actors.get(key.substr(1))
	if key.begins_with("m"):
		var index=int(key.substr(1)); var cast=game.state.get("monsters",[])
		if index>=0 and index<cast.size(): return game.monsters.views.get(str(cast[index].home))
	return null # Human players retain control of their own avatar.

func update_captions():
	var h=game.hud; var camera=game.get_viewport().get_camera_3d()
	var blocked=h.rules_visible or game.ui_block or game.local_player.monitor or not game.pointer.focused
	var shown=[]
	if not blocked and is_instance_valid(camera):
		var keys=bubbles.keys().filter(func(key): return bubbles[key].visible and game.state.get("speech",{}).has(key))
		keys.sort_custom(func(a,b): return bubbles[a].position.distance_to(camera.global_position)<bubbles[b].position.distance_to(camera.global_position))
		var occupied=[]
		for key in keys.slice(0,2):
			var anchor=camera.unproject_position(bubbles[key].position)*Vector2(1440,900)/get_viewport().get_visible_rect().size
			if anchor.x<30 or anchor.x>1410 or anchor.y<170 or anchor.y>790: continue
			var item=game.state.speech[key]
			if not captions.has(key):
				var box=Textbox.new(); box.compact=true; box.silent=true; box.voiced=not key.begins_with("p"); box.size=Vector2(320,0); h.canvas.add_child(box); captions[key]=box
			var box=captions[key]
			var source=speaking_actor(key)
			if is_instance_valid(source): box.set_voice_source(source)
			box.voice_name=preload("res://scripts/dialogue/qwen_voice.gd").name_for_skin(str(item.name),str(game.state.get("visitor_skin",""))) if key=="visitor" else ""
			box.present(str(item.name),str(item.text),str(item.serial))
			var height=maxf(box.size.y,72+ceilf(str(item.text).length()/15.0)*23)
			var top=anchor.y-height-13
			if key.begins_with("n") and game.state.get("metro",{}).has("escort"): top=maxf(150.,top)
			var area=Rect2(clampf(anchor.x-160,30,1090),top,320,height)
			for other in occupied:
				if area.grow(7).intersects(other): area.position.y=other.position.y-height-9
			if area.position.y<150: continue
			occupied.append(area); box.position=area.position; box.show(); shown.append(key)
			var actor=speaking_actor(key)
			if is_instance_valid(actor):
				if facing.get(key)!=actor:
					if is_instance_valid(facing.get(key)): facing[key].end_dialogue()
					facing[key]=actor
				actor.begin_dialogue(camera)
	for key in captions.keys():
		if key not in shown: captions[key].queue_free(); captions.erase(key)
	for key in facing.keys():
		if key not in shown:
			# Reception owns the same actor while its dedicated conversation is open.
			if is_instance_valid(facing[key]) and not (key=="visitor" and game.reception.talking): facing[key].end_dialogue()
			facing.erase(key)
	if not blocked and game.state.get("elapsed",0)<echo_until:
		if not is_instance_valid(echo_box):
			echo_box=Textbox.new(); echo_box.compact=true; echo_box.silent=true; echo_box.voiced=false; echo_box.position=Vector2(465,650); echo_box.size=Vector2(535,0); h.canvas.add_child(echo_box)
		echo_box.present("你",echo.trim_prefix("你："),str(echo_until),false); echo_box.show()
	elif is_instance_valid(echo_box): echo_box.hide()

func is_open() -> bool:
	return is_instance_valid(panel)

func input(event: InputEvent) -> bool:
	if game.phase!="playing": return false
	if is_open():
		if not game.pointer.focused: return false
		if event is InputEventKey and event.pressed and not event.echo:
			var key=event.physical_keycode if event.physical_keycode else event.keycode
			if key in [KEY_ESCAPE,KEY_TAB,KEY_F1]:
				close()
				if key==KEY_F1: game.pointer.release()
				return true
			if key in QUICK_KEYS and quotes.visible and entry.text.is_empty():
				say_quote(QUICK_KEYS.find(key))
				return true
		# LineEdit handles text_submitted so IME composition and keyboard focus work.
		return false
	if game.ui_block or not game.pointer.focused or not is_instance_valid(game.local_player) or game.local_player.hidden or game.local_player.captured or game.local_player.monitor: return false
	if event is InputEventKey and event.pressed and not event.echo:
		var key=event.physical_keycode if event.physical_keycode else event.keycode
		if key in QUICK_KEYS:
			game.request_action("say_quick",str(QUICK_KEYS.find(key)))
			send_after=Time.get_ticks_msec()+1250; return true
		if key in [KEY_ENTER,KEY_Y]: open(key==KEY_Y); return true
	return false

func open(nearby: bool=false):
	if is_open(): return
	var c=game.campaign
	if not nearby and is_instance_valid(c) and c.enabled:
		# Enter remains private/team chat. Local speech must be deliberate.
		c.handbook.open("messages")
		return
	game.hud.rules_visible=false
	game.ui_block=true; game.pointer.suspend(); game.sound.ui("open")
	panel=PanelContainer.new(); panel.name="NearbySpeech"
	var paper=StyleBoxFlat.new()
	paper.bg_color=Color("0d1316f5")
	paper.content_margin_left=20; paper.content_margin_right=20
	paper.content_margin_bottom=17; paper.content_margin_top=5
	paper.border_width_top=2; paper.border_color=Registry.WARM
	panel.add_theme_stylebox_override("panel",paper)
	game.hud.canvas.add_child(panel)
	panel.custom_minimum_size.x=698
	panel.minimum_size_changed.connect(place_strip)
	var body=VBoxContainer.new(); body.add_theme_constant_override("separation",7); panel.add_child(body)
	var top=HBoxContainer.new(); body.add_child(top)
	var title=Label.new(); title.text="附近发言    /    16 m"
	Registry.type(title,Registry.BODY,19,Registry.WARM); top.add_child(title)
	var warn=Label.new(); warn.text="      你的声音可能被模仿"
	Registry.type(warn,Registry.BODY,16,Registry.MUTED)
	warn.size_flags_horizontal=Control.SIZE_EXPAND_FILL; top.add_child(warn)
	var history=Button.new(); history.text="记录"; history.toggle_mode=true; history.flat=true
	history.custom_minimum_size.x=64; history.add_theme_font_size_override("font_size",17)
	history.toggled.connect(toggle_history); top.add_child(history)
	var leave=FieldKey.new(); leave.configure("Esc","离开",close); top.add_child(leave)
	transcript_view=ScrollContainer.new(); transcript_view.custom_minimum_size.y=218
	transcript_view.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	transcript_view.hide(); body.add_child(transcript_view)
	local_history=VBoxContainer.new(); local_history.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	transcript_view.add_child(local_history)
	transcript(local_history); history_signature=hash(game.state.get("dialogue_log",[]))
	quotes=GridContainer.new(); quotes.columns=2; body.add_child(quotes)
	for index in QUICK.size():
		var say=FieldKey.new()
		say.configure(OS.get_keycode_string(QUICK_KEYS[index]),phrases()[index],say_quote.bind(index))
		say.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		quotes.add_child(say)
	var row=HBoxContainer.new(); body.add_child(row)
	entry=LineEdit.new(); entry.max_length=64; entry.placeholder_text="说点什么…"
	entry.custom_minimum_size.y=50; entry.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	entry.text=draft; row.add_child(entry)
	entry.text_changed.connect(on_draft)
	entry.text_submitted.connect(func(_value): send())
	return_key=FieldKey.new(); return_key.configure("Enter","说话",send)
	row.add_child(return_key)
	on_draft(draft); place_strip(); entry.grab_focus()

func place_strip():
	if not is_instance_valid(panel): return
	panel.reset_size()
	panel.position=Vector2(roundf(720-panel.size.x*.5),844-panel.size.y)

func on_draft(value: String):
	draft=value
	quotes.visible=value.is_empty() and not transcript_view.visible
	return_key.disabled=value.strip_edges().is_empty()
	return_key.modulate.a=.45 if return_key.disabled else 1.

func toggle_history(enabled: bool):
	transcript_view.visible=enabled
	on_draft(entry.text)
	entry.grab_focus()

func say_quote(index: int):
	if not is_open() or not game.pointer.focused or not entry.text.is_empty(): return
	if Time.get_ticks_msec()<send_after: game.sound.ui("error"); return
	game.request_action("say_quick",str(index))
	send_after=Time.get_ticks_msec()+1250
	close()

func transcript(parent: Control):
	var records=game.state.get("dialogue_log",[])
	if records.is_empty():
		var quiet=Label.new(); quiet.text="还没人说话。"
		Registry.type(quiet,Registry.BODY,17,Registry.MUTED); parent.add_child(quiet)
	for i in range(records.size()-1,maxi(-1,records.size()-13),-1):
		Textbox.history(parent,str(records[i].speaker),str(records[i].text))

func send():
	if not is_open() or not is_instance_valid(entry) or not game.pointer.focused: return
	var value=clean(entry.text)
	if value.is_empty() or Time.get_ticks_msec()<send_after:
		game.sound.ui("error"); return
	var p=game.local_player
	if not is_instance_valid(p) or p.hidden or p.captured or p.death_until>game.state.elapsed: return
	game.sound.ui("confirm")
	game.request_action("say",value); send_after=Time.get_ticks_msec()+1250
	entry.text=""; on_draft(""); entry.grab_focus()

func close():
	var was_open=is_open()
	if is_instance_valid(panel):
		game.sound.ui("close"); panel.queue_free(); panel=null; entry=null; game.ui_block=false
	if was_open and is_instance_valid(game.hud): game.pointer.resume_from_ui()
