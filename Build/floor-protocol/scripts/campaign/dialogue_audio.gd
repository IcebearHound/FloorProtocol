extends RefCounted
## Replicated transcripts drive one positional voice per speaker on every peer.
## VN presentation stays silent so it cannot duplicate the world voice.
const Voice=preload("res://scripts/dialogue/qwen_voice.gd")
const Repair=preload("res://scripts/campaign/five_day_repair_tool.gd")
const Actor=preload("res://scripts/dialogue/dialogue_actor.gd")
const Origin=preload("res://scripts/campaign/five_day_speech_origin.gd")
const Rules=preload("res://scripts/campaign/five_day_rules.gd")
const Pace=preload("res://scripts/dialogue/dialogue_pace.gd")
var articulation=preload("res://scripts/dialogue/articulation.gd").new()
var replay=preload("res://scripts/campaign/repair_surveillance_cg.gd").new()
var c
var seen=-1
var voices={}
var pending: Array[Dictionary]=[]
var current={}
var current_voice
var caption_until=0

func reset():
	articulation.clear()
	replay.close(); replay.dismissed=false
	for voice in voices.values():
		if is_instance_valid(voice): voice.queue_free()
	voices.clear(); pending.clear(); current={}; current_voice=null
	caption_until=0; seen=-1

func tick():
	if c.failure: return
	replay.c=c; replay.tick()
	var records=c.public.get("dialogue_log",[])
	if seen<0: seen=int(c.public.get("dialogue_serial",0)); return
	for entry in records:
		if int(entry.get("id",0))<=seen: continue
		seen=int(entry.id)
		if entry.get("cinema","")=="east": continue
		if Rules.procedural_history(entry): continue
		# A carried phone belongs to its caller; broadcasts explicitly use id 0.
		if remote_call(entry) and int(entry.get("actor",0)) not in [0,c.game.multiplayer.get_unique_id()]: continue
		if not str(entry.get("voice_source","")).is_empty() and not audible(entry): continue
		enqueue(entry)
	# The actor's physical attack supersedes her earlier spoken invitation.
	# Keep the phone call, other speakers, and the original transcript intact.
	var f: Dictionary=c.public.get("five_day",{})
	if preload("res://scripts/campaign/east_signal.gd").running(f):
		# A quick collection can supersede a queued remark about the toast.
		if not pending.is_empty(): pending=pending.filter(func(row): return row.get("source_key","")!="pizza_host")
		return
	# Don't tell someone to examine a badge after they've already shown
	# the diagram and moved to the landline. Keep the full exchange on file.
	if f.get("event","")=="E-02" and f.done.has("route"):
		if not pending.is_empty(): pending=pending.filter(func(row): return row.get("station","")!="evac_staff")
		if current.get("station","")=="evac_staff": interrupt_presentation()
	var pursuing=f.get("world",{}).get("actors",{}).get("aunt",{}).get("chasing",false)
	if f.get("event","")=="D1-02" and (pursuing or f.get("world",{}).get("invitation",{}).get("contact_phase","") in ["holding","released"]):
		if not pending.is_empty(): pending=pending.filter(func(row):return not entrance_invitation(row))
		if entrance_invitation(current): interrupt_presentation()
	update_origin()
	if not current.is_empty():
		if is_instance_valid(current_voice) and current_voice.active: return
		if Time.get_ticks_msec()<caption_until: return
		current={}; current_voice=null
	# The first morning transcript can arrive one frame before the sleep camera lets go.
	if not pending.is_empty() and pending[0].get("station","")=="safe_wake" and c.life_view.sleeping: return
	if not pending.is_empty(): play(pending.pop_front())

func local_intake_line(entry: Dictionary) -> bool:
	return int(entry.get("actor",0))==c.game.multiplayer.get_unique_id() and str(entry.get("station","")) in ["register","medical","meal"]

# Stop only the abandoned interaction. Preserve the transcript and
# other patients' turns, including a completed doctor's follow-up.
func cancel_service(peer: int,station: String):
	var belongs=func(row): return int(row.get("actor",0))==peer and row.get("station","")==station
	pending=pending.filter(func(row): return not belongs.call(row))
	if belongs.call(current): interrupt_presentation()

func entrance_invitation(entry: Dictionary) -> bool:
	return entry.get("voice_source","")=="actor" and entry.get("source_key","")=="aunt" and entry.get("station","")=="five_aunt"

func interrupt_presentation():
	articulation.clear()
	if is_instance_valid(current_voice): current_voice.stop()
	var box=c.actions.textbox
	if is_instance_valid(box) and str(box.identity)==str(current.get("id",0)) and c.actions.talking.is_empty():
		box.hide(); c.actions.transcript_until=0
	current={}; current_voice=null; caption_until=0

func door_busy() -> bool:
	if current.get("station","")=="visitor": return true
	if pending.any(func(row): return row.get("station","")=="visitor"): return true
	# A local commit refreshes choices before the audio tick takes its copy.
	if seen>=0 and seen<int(c.public.get("dialogue_serial",0)):
		for row in c.public.get("dialogue_log",[]):
			if int(row.id)>seen and row.get("station","")=="visitor" and not Rules.procedural_history(row): return true
	return false

func enqueue(entry: Dictionary):
	# The call through the glass is timed to the return. Keep the history
	# but don't let an older, unheard remark delay the wake cue.
	if entry.get("station","")=="five_fuel_wake":
		pending.clear()
		if not current.is_empty(): interrupt_presentation()
	# Putting the coat in answers the counter, even on a quick turn.
	# Don't let old instructions push the player's line past the stop
	# cue and the real echo past the moment the bolt is available.
	if entry.get("station","")=="five_laundry_washer" and entry.get("source_key","")=="operator":
		pending=pending.filter(func(row): return row.get("station","")!="laundry_service")
		if current.get("station","")=="laundry_service": interrupt_presentation()
	# Zhou reacts to the new relay or to the shout. Don't let older repair
	# advice play over the turn or the sprint; retain the transcript.
	if entry.get("station","") in ["five_alley_panel","alley_light"]:
		pending=pending.filter(func(row): return row.get("station","")!="five_alley_panel")
		if current.get("station","")=="five_alley_panel": interrupt_presentation()
	# Reading the slip can finish while the resident is still speaking.
	# Preserve Zhou's introduction; only a real callback supersedes it.
	var dialing=entry.get("station","")=="phone" and entry.get("voice_source","")=="player" and int(entry.actor)==c.game.multiplayer.get_unique_id()
	if dialing or entry.get("speaker","")=="物业值班员 · 原号码":
		pending=pending.filter(func(row): return row.get("station","")!="visitor")
		if current.get("station","")=="visitor": interrupt_presentation()
	# Once he has the tool, catch up to the first frame of his story.
	if entry.get("station","")==Repair.WORKER and entry.text==Repair.WORK_LINES[2][2]:
		pending=pending.filter(func(row): return row.get("text","")!=Repair.REQUEST)
		if current.get("text","")==Repair.REQUEST: interrupt_presentation()
	# Lifting the earpiece cuts off the imitation's old sales pitch. The
	# invitation remains in the log; don't play it over or after the real aunt.
	if entry.get("voice_source","")=="phone" and entry.get("station","")=="phone" and c.public.get("five_day",{}).get("event","")=="D1-02":
		pending=pending.filter(func(row): return row.get("station","")!="five_aunt")
		if current.get("station","")=="five_aunt": interrupt_presentation()
	if entry.get("station","")=="safe_wake":
		# The PA and counter conversations belong to yesterday. Their transcripts remain available.
		pending.clear()
		if not current.is_empty(): interrupt_presentation()
	# Starting service at another counter interrupts only this patient's old
	# counter speech. Accepted history, work, other patients and choices stay.
	if c.public.get("stage","")=="intake" and c.map_kind=="intake" and local_intake_line(entry):
		pending=pending.filter(func(row): return not local_intake_line(row) or row.get("station","")==entry.station)
		if local_intake_line(current) and current.get("station","")!=entry.station:
			interrupt_presentation()
	pending.append(entry.duplicate(true))

func update_origin():
	if current.is_empty() or not is_instance_valid(current_voice):
		if not articulation.track.is_empty(): articulation.clear()
		return
	if current.get("voice_source","")=="":
		# Service-counter lines predate explicit source keys. Their audio
		# emitter is a weak reference to the assigned worker, never the caller.
		if not articulation.track.is_empty():
			var source=current_voice.emitter
			articulation.follow(current_voice,source.get_ref() if source!=null else null)
		return
	var origin=Origin.resolve(c,current)
	if not origin.get("available",false):
		articulation.clear(); current_voice.stop(); caption_until=0; return
	if not origin.get("remote",false):
		if not audible(current,origin): articulation.clear(); current_voice.stop(); caption_until=0; return
		current_voice.player.global_position=origin.at
		articulation.follow(current_voice,origin.get("avatar"))

func audible(entry: Dictionary,origin: Dictionary={}) -> bool:
	if origin.is_empty(): origin=Origin.resolve(c,entry)
	if not origin.get("available",false): return int(entry.get("actor",0))==c.game.multiplayer.get_unique_id()
	if origin.get("remote",false): return int(entry.get("actor",0)) in [0,c.game.multiplayer.get_unique_id()]
	var listener=c.game.players.get(c.game.multiplayer.get_unique_id())
	if not is_instance_valid(listener): return false
	var camera=listener.get("camera")
	var at=camera.global_position if is_instance_valid(camera) else listener.global_position+Vector3.UP*1.6
	if entry.get("source_key","")=="lift_control":
		return absf(at.y-origin.at.y)<2.45 and at.distance_to(origin.at)<5.
	return at.distance_to(origin.at)<=18.0

func remote_call(entry: Dictionary) -> bool:
	var source=str(entry.get("voice_source",""))
	if not source.is_empty(): return source=="phone"
	return c.Layout.base_key(str(entry.get("station","")))=="phone" or "电话" in str(entry.get("speaker","")) or "回拨" in str(entry.get("speaker",""))

func play(entry: Dictionary):
	if Rules.procedural_history(entry): return
	current=entry
	caption_until=Time.get_ticks_msec()+Pace.caption_ms(str(entry.text).length())
	if entry.get("voice_source","")=="player" and entry.get("station","") in ["visitor","five_aunt","phone"]:
		# A short, already-read choice needs only a conversational beat. An
		# existing voiced take below still owns its full playback duration.
		caption_until=Time.get_ticks_msec()+maxi(1050,350+str(entry.text).length()*105)
	var explicit=not str(entry.get("voice_source","")).is_empty()
	var wake=entry.get("station","")=="safe_wake" and int(entry.get("actor",-1))==0
	var captioned=wake or int(entry.get("actor",0))==c.game.multiplayer.get_unique_id() or explicit and audible(entry)
	if captioned:
		c.actions.transcript(entry)
		if c.actions.transcript_until>0: c.actions.transcript_until=caption_until
		var box=c.actions.textbox
		if is_instance_valid(box) and box.is_visible_in_tree() and str(box.identity)==str(entry.id):
			if not box.hints.text.contains("退格"):
				box.hints.text+=(" · " if not box.hints.text.is_empty() else "")+"退格  跳过"; box.hints.show()
			c.services.notifications.services=c.services
			c.services.notifications.dialogue_started(entry)
	var origin=Origin.resolve(c,entry) if explicit else {}
	if explicit and not origin.get("available",false): return
	var station=str(entry.get("station",""))
	if not explicit and station.is_empty():
		# Legacy neighbour answers recorded the full door name but no key.
		for i in c.State.RESIDENTS.size():
			if c.State.RESIDENTS[i][0]==entry.speaker and c.targets.has("neighbor_"+str(i)):
				station="neighbor_"+str(i)
				break
	if not explicit and station.is_empty():
		for key in c.targets:
			if c.State.Voice.speaker(c.Layout.base_key(key))==str(entry.speaker): station=key; break
	var remote=bool(origin.get("remote",false)) if explicit else remote_call(entry)
	var assigned=Actor.for_station(c,station,false) if not explicit and not remote else null
	var actor=assigned
	if not explicit and not remote and not is_instance_valid(actor): actor=Actor.for_station(c,station)
	if not explicit and not is_instance_valid(actor) and not remote: return
	var tag=str(entry.speaker)+("/phone" if remote else "/world")+"/"+str(entry.get("source_key",""))
	var voice=voices.get(tag)
	if not is_instance_valid(voice):
		voice=Voice.new(); voice.positional=not remote
		if explicit and not remote: voice.voice_position=origin.at
		elif is_instance_valid(actor): voice.voice_position=Actor.eye(actor); voice.emitter=weakref(actor)
		c.add_child(voice); voices[tag]=voice
	elif explicit:
		voice.emitter=null
		if not remote: voice.player.global_position=origin.at
	elif is_instance_valid(actor): voice.emitter=weakref(actor); voice.player.global_position=Actor.eye(actor)
	current_voice=voice
	var speaker=str(entry.speaker)
	if entry.get("source_key","")=="clinic_echo" and explicit and not remote:
		# The second question has the patient's exact breaths but comes
		# from the empty side of the door, never from his wheelchair.
		speaker="轮椅病人"
		voice.player.pitch_scale=Pace.SPEECH_RATE*.90
		voice.player.attenuation_filter_cutoff_hz=2600.
		voice.player.volume_db=0.
		c.five_day.clinic.fittings.echo()
	var take=preload("res://scripts/campaign/lift_intercom.gd").TAKES.get(entry.text) if station=="lift_control" else null
	if take:
		voice.play_recording(take)
		caption_until=Time.get_ticks_msec()+Pace.caption_ms(str(entry.text).length(),take.get_length())
	elif voice.play_line(speaker,str(entry.text)):
		var clip=Voice.lookup(speaker,str(entry.text))
		articulation.begin(clip,origin.get("avatar") if explicit else assigned)
		var duration=float(clip.get("seconds",0))*Pace.SPEECH_RATE/voice.player.pitch_scale
		caption_until=Time.get_ticks_msec()+Pace.caption_ms(str(entry.text).length(),duration)
	if captioned and c.actions.transcript_until>0:
		c.actions.transcript_until=caption_until
	replay.c=c; replay.on_line(entry,captioned)

func skip_current(entry_id: int) -> bool:
	if current.is_empty() or int(current.get("id",0))!=entry_id: return false
	articulation.clear()
	var call_line=not str(current.get("community_call","")).is_empty() and int(current.get("actor",0))==c.game.multiplayer.get_unique_id()
	if is_instance_valid(current_voice): current_voice.stop()
	var box=c.actions.textbox
	if is_instance_valid(box) and str(box.identity)==str(entry_id):
		box.complete()
		if c.actions.talking.is_empty():
			box.hide(); c.actions.transcript_until=0
	# Ordinary dialogue skips presentation. A marked call line additionally
	# asks its authority to advance this exact serial, never an entire task.
	current={}; current_voice=null; caption_until=0
	if call_line: c.request("five_call_skip",str(entry_id),"phone")
	tick()
	return true
