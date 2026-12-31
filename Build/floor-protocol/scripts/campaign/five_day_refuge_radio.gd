extends RefCounted
const FieldInput=preload("res://scripts/field_mouse.gd")
## Shared programme clock; nearby listening and deliberate review are identity-bound.
const Tape=preload("res://scripts/campaign/night_line.gd")
const Band=preload("res://scripts/campaign/radio_sideband.gd")
var band
const Film=preload("res://scripts/campaign/five_day_broadcast.gd")
const BINDINGS={"wired_speaker":"five_wired_speaker","broadcast_record":"five_wired_speaker","portable_radio":"pipe"}
const LENGTH={"wire":25.0,"archive":6.0,"radio":6.0,"correction":30.0}
const STATION={"wire":"wired_speaker","archive":"broadcast_record","radio":"portable_radio","correction":"portable_radio"}
var _world: WeakRef
var w:
	get: return _world.get_ref() if _world else null
var c
var speaker: Node3D
var washroom
func length(kind: String) -> float:
	if kind=="dawn": return Film.Media.duration("morning") if Film.Media.matches(c.public.five_day.codes) else 40.
	if Film.Media.matches((c.model.data if c.game.authority else c.public).five_day.codes) and kind in ["wire","correction"]:
		return Film.Media.duration("night" if kind=="wire" else "correction")
	return LENGTH[kind]
var sessions={}
var page="wire"
var pulse=0.0
var deck
var update_button: Button
var signal_strip
var following_night=false
var correction_on_air=false
var rang={}
var ring_until=0

func playback_held() -> bool:
	return c.paused or c.failure or (w!=null and w.tv.suspended)

func ringing(view: Dictionary) -> bool:
	return Tape.at_receiver(view) and powered(view) and not Tape.rescued(view.five_day)

# The general household "pack" action runs before the chapter handler.
# Both the input and the authority use this same reservation of the set.
func in_use(view: Dictionary) -> bool:
	var f=view.get("five_day",{})
	match f.get("event",""):
		"D5-05": return true
		"D5-07": return ringing(view)
		"E-01": return not f.done.has("radio")
	return false

func incoming():
	var event=c.public.five_day.event
	if rang.has(event): return
	rang[event]=true
	ring_until=Time.get_ticks_msec()+6500
	c.game.sound.handset_ring()


func state() -> Dictionary: return c.model.data.five_day.world.get("refuge_radio",{})
func setup(world):
	_world=weakref(world); c=w.c; sessions={}
	var machine=c.map.get_node("Buildings/A02/Washing_machine_d_02")
	var shelf=machine.global_transform*machine.mesh.get_aabb()
	washroom=preload("res://scripts/campaign/swallow_room.gd").new()
	w.root.add_child(washroom)
	washroom.fit(Vector3(shelf.get_center().x,shelf.end.y,shelf.get_center().z)-c.ORIGIN,machine.get_parent())
	var at=Vector3(shelf.end.x-.07,shelf.end.y+.105,shelf.get_center().z)-c.ORIGIN
	w.anchor("five_wired_speaker","红牌 · 有线喇叭",at,w.approach("pipe")-c.ORIGIN)
	c.targets.five_wired_speaker.get_child(0).shape.size=Vector3(.14,.22,.15)
	speaker=preload("res://scripts/campaign/line_cabinet.gd").new()
	w.root.add_child(speaker); speaker.build(true)
	speaker.position=at; speaker.scale=Vector3.ONE*(.20/2.22); speaker.rotation.y=PI*.5
	var layer=CanvasLayer.new(); layer.layer=6; w.root.add_child(layer)
	signal_strip=preload("res://scripts/campaign/refuge_signal.gd").new()
	signal_strip.install(layer)

func initialize():
	var f=c.model.data.five_day
	if f.event!="D5-05" or not state().is_empty(): return
	# A legacy save keeps the original deadline; a fresh entry starts one programme.
	f.world.refuge_radio={"started":float(f.elapsed) if float(f.wire_finished_at)<0 else maxf(0,float(f.wire_finished_at)-length("wire")),"receipts":{},"announced":false}
	c.model.record_activity("卫生间设备","洗衣机上方，红牌喇叭接着楼里的线。蓝牌那台用的是电池，两边都能听。",0)

func powered(view: Dictionary) -> bool:
	return c.Domestic.radio_location(view)=="bathroom" and view.five_day.world.get("reserve",{}).get("radio_cell",false)

# Both mornings and evenings use the one physical set. The blue plate is
# also its return point; a packed receiver cannot issue a listening receipt.
func recovery(view: Dictionary,id: int) -> Dictionary:
	match c.Domestic.radio_location(view):
		"living": return {"key":"portable_radio","title":"到客厅电视柜拿收音机"}
		"packed":
			var items=preload("res://scripts/campaign/physical_items.gd")
			for member in view.get("physical_items",{}).get("members",{}):
				if int(member)!=id and int(items.owned(view,int(member)).get("radio",0))>0:
					return {"key":"pipe","title":"收音机在队友手里，请他放回蓝牌处"}
			var reason=items.custody_hint(view,id,"radio","收音机")
			if not reason.is_empty(): return {"key":"pipe","title":reason}
			if int(items.owned(view,id).get("radio",0))==0:
				return {"key":"pipe","title":"等携带者把收音机放回蓝牌处"}
			var p=c.game.players.get(id)
			var ready=is_instance_valid(p) and p.inventory.equipped=="radio"
			return {"key":"pipe","title":"对准蓝牌按 E 放回收音机" if ready else "从背包拿出收音机，放回蓝牌处"}
	if not powered(view): return {"key":"five_lower_stock","title":"左键开储备箱，点收音机装电池"}
	return {}

func listening_goal(f: Dictionary) -> String:
	var goal=w.Rules.refuge_goal(f)
	# Recorded evidence needs the handset; waiting for the live programme
	# does not. Never make a flat phone a reason to open the hatch.
	return "radio" if goal=="archive" and c.phone_power.level()<=0 else goal

func next_step() -> Dictionary:
	var f=c.public.five_day
	if f.event!="D5-05" or w.Rules.platform_sealed(f): return {}
	var goal=listening_goal(f)
	if goal=="back": return w.false_platform.return_step()
	if goal not in ["radio","correction","wait"] or f.done.has("correction"): return {}
	var missing=recovery(c.public,c.game.local_player.peer_id)
	if not missing.is_empty(): return missing
	if not f.correction_published and c.phone_power.level()<=0 and not f.done.has("archive"):
		return {"key":"pipe","title":"手机没电，守在蓝牌收音机旁等通告"}
	return {}

func nearby(id: int,key: String) -> bool:
	var p=c.game.players.get(id); var target=c.targets.get(key)
	if not is_instance_valid(p) or not is_instance_valid(target) or p.downed or p.hidden or p.traversing: return false
	# The receiver's interaction belongs to the washer it rests on. A ray
	# to the target centre hits that real shelf and would mute live listening
	# while the same visible front surface remains normally interactable.
	return p.global_position.distance_to(target.global_position)<3.1 and c.Reach.accessible(p,target,3.1)

func standby_caption_available(id: int) -> bool:
	# This standby line is shown in the world, not carried on the spatial
	# audio stream. An unrelated open page cannot attest it by proximity.
	var player=c.game.players.get(id)
	if not is_instance_valid(player): return false
	return not c.game.ui_block and not c.panel.visible if player.local else not player.focus_blocked

func receipt(id: int) -> Dictionary:
	var token=str(c.member_tokens.get(id,"")); var s=state()
	if s.is_empty() or token.is_empty(): return {}
	if not s.receipts.has(token):
		if s.receipts.size()>=128: return {}
		s.receipts[token]={"wire":0.0,"archive":0.0,"radio":0.0,"correction":0.0}
	return s.receipts[token]

func permitted(id: int,kind: String) -> bool:
	if kind not in LENGTH or c.model.data.five_day.event!="D5-05" or w.request_context(id,STATION[kind]).is_empty(): return false
	if kind in ["radio","correction"] and not powered(c.model.data): return false
	if kind=="archive" and float(c.phone_power.state(id).get("level",100))<=0: return false
	return kind!="correction" or c.model.data.five_day.correction_published

func request(id: int,action: String,kind: String):
	if action=="stop": sessions.erase(id); return
	if action=="link":
		var halves=kind.split(":")
		if halves.size()!=2 or str(c.member_tokens.get(id,"")).is_empty(): return
		if not powered(c.model.data) or not nearby(id,"pipe"): return
		var refuse=Tape.link(c.model,halves[0],halves[1])
		if refuse.is_empty(): w.commit()
		else: c.send_message(id,refuse)
		return
	var dial=-1; var watch=false; var wait=false
	if action=="pulse" and kind.begins_with("radio:"):
		var position=kind.trim_prefix("radio:")
		if position=="watch": watch=true
		elif position=="wait": wait=true
		elif position.is_valid_int() and int(position)>=0 and int(position)<=100: dial=int(position)
		else: return
		kind="radio"
	if not permitted(id,kind): return
	var token=str(c.member_tokens.get(id,""))
	if token.is_empty(): return
	if action=="read": sessions[id]={"kind":kind,"token":token,"at":float(c.model.data.total_time)}; return
	if action=="pulse":
		var session=sessions.get(id,{})
		if session.get("token","")==token and session.get("kind","")==kind:
			session.at=float(c.model.data.total_time)
			session["dial"]=dial
			var f=c.model.data.five_day
			session["watch"]=(watch and Band.can_watch(f)) or (wait and Band.can_wait(f))
		return
	if action!="confirm": return
	var reason=guard(kind,id)
	if not reason.is_empty(): c.send_message(id,reason); return
	if kind in ["wire","correction"]: c.model.data.five_day.holds[kind]={"actor":id,"station":STATION[kind],"progress":LENGTH[kind]}
	w.finish_task("D5-05",kind,w.request_context(id,STATION[kind]))

func guard(task: String,id: int) -> String:
	if task not in LENGTH: return ""
	if not permitted(id,task): return "请走到设备前，检查电量和频道，再查看广播记录。"
	var f=c.model.data.five_day
	if task=="wire" and float(f.wire_finished_at)<0: return "红牌喇叭还在播报。离开后广播不会暂停。"
	if float(receipt(id).get(task,0))<length(task)-.05: return "请听完通知，或在设备记录中补看遗漏的部分。"
	var correction_duration=Film.Media.duration("correction") if Film.Media.matches(f.codes) else 30.0
	if task=="correction" and Film.correction_offset(f)<correction_duration: return "正式更正仍在播出，请听完再确认。"
	return ""

func tick(delta: float):
	var s=state(); var f=c.model.data.five_day
	if s.is_empty() or f.event!="D5-05": sessions.clear(); return
	var dt=clampf(delta,0,.25); var programme=float(f.elapsed)-float(s.started)
	if float(f.wire_finished_at)<0 and programme>=length("wire"):
		f.wire_finished_at=float(s.started)+length("wire")
		w.commit()
	if f.correction_published and not s.announced:
		s.announced=true; c.model.record_activity("正式频道更新","正式频道在"+Film.correction_time(f.codes)+"发布了新通告。可在收音机核对编号、补听记录。",0); w.commit()
	for id in c.game.players:
		var r=receipt(int(id))
		if r.is_empty(): continue
		var credited={}
		# Credit the part of this frame occupied by the programme, including
		# a last frame that straddles its end. A full live listener must not
		# lose the last syllable to floating-point clock rounding.
		if nearby(int(id),"five_wired_speaker"):
			var overlap=maxf(0,minf(programme,length("wire"))-maxf(0,programme-dt))
			if overlap>0: credited.wire=overlap
		if powered(c.model.data) and nearby(int(id),"pipe"):
			if not f.correction_published and float(f.wire_finished_at)>=0 and standby_caption_available(int(id)): credited.radio=dt
			elif f.correction_published:
				var correction_at=Film.correction_offset(f)
				var overlap=maxf(0,minf(correction_at,length("correction"))-maxf(0,correction_at-dt))
				if overlap>0: credited.correction=overlap
		var session=sessions.get(id,{})
		if not session.is_empty():
			if session.token!=c.member_tokens.get(id,"!") or float(c.model.data.total_time)-float(session.at)>.6 or not permitted(int(id),session.kind): sessions.erase(id)
			else:
				credited[session.kind]=dt # A screen and live audio never count twice.
				if Band.hear(c.model,session,dt): w.commit()
		for kind in credited: r[kind]=minf(length(kind),float(r[kind])+float(credited[kind]))
		for kind in ["wire","archive","radio","correction"]:
			var task=w.Rules.find_task(c.model.data,kind)
			if not w.Rules.available(c.model.data,task) or float(r.get(kind,0))<length(kind)-.001: continue
			if not guard(kind,int(id)).is_empty(): continue
			var who=w.request_context(int(id),STATION[kind])
			if who.is_empty(): continue
			# Keep earned playback credit while the return prerequisite is unresolved.
			# Explicit confirmation still goes through the ordinary rejection path.
			if kind=="correction" and not w.Rules.special_guard(c.model,"D5-05",kind,who).ok: continue
			if kind in ["wire","correction"]: f.holds[kind]={"actor":int(id),"station":STATION[kind],"progress":float(task.seconds)}
			w.finish_task("D5-05",kind,who)
			return
	Band.watch(f,c.game.players,sessions,dt)

# Only the count goes over the live channel, never a vote or elapsed
# time in the save. Losing power, range or membership revokes the session.
func votes() -> int:
	if c.game.authority: return Band.votes(c.game.players,sessions)
	return int(c.public.get("radio_waiting",0))

func input(event: InputEvent) -> bool:
	var code=FieldInput.pressed(event)
	if code==KEY_NONE: return false
	var evening=c.public.five_day.event
	if evening not in ["D5-05","D5-07"] or code not in [KEY_E,KEY_R,MOUSE_BUTTON_LEFT]: return false
	if (code==KEY_R or (evening=="D5-07" and code==KEY_E)) and c.aim()=="pipe" and ringing(c.public):
		open("splice"); return true
	if evening!="D5-05" or code==KEY_R: return false
	if c.aim()=="five_wired_speaker":
		open("archive" if code==MOUSE_BUTTON_LEFT else "wire"); return true
	if c.aim()=="pipe":
		var f=c.public.five_day
		if not powered(c.public): return true
		if code==MOUSE_BUTTON_LEFT and (f.correction_published or not Band.can_wait(f)): return true
		open("correction" if f.correction_published else "radio")
		if code==MOUSE_BUTTON_LEFT and is_instance_valid(band):
			band.toggle_watch()
		return true
	return false

func open(kind: String):
	if kind=="archive" and c.phone_power.level()<=0:
		c.message("手机没电，白天的录音暂时打不开。可以在蓝牌收音机旁等通知。")
		return
	if kind=="splice":
		if not ringing(c.public): return
		c.request("five_refuge_radio","stop","")
		# An answered call is never a vote to fast-forward the broadcast.
		rang[c.public.five_day.event]=true; ring_until=0
	page=kind; pulse=0; c.open_panel("five_refuge_radio")

func content(kind: String,view: Dictionary) -> String:
	var codes=view.five_day.codes
	match kind:
		"dawn": return "清晨撤离广播\n\n"+Film.text("dawn",codes)
		"wire": return "红牌有线喇叭 · "+Film.wire_time(codes)+"提前通知\n来源：楼内有线扩音线路\n\n"+Film.text("wire",codes)
		"archive": return "手机留存 · 白天通告 "+str(codes.notice)+"\n\n"+Film.card(codes)+"\n\n"+Film.format_text(str(Film.data().shots[10].narration),codes)+"\n\n"+Film.format_text(str(Film.data().shots[11].narration),codes)
		"radio": return "独立电池收音机 · 正式频道 "+str(codes.frequency)+"\n报时 "+Film.wire_time(codes)+" · 值守记录\n\n撤离尚未启动，请保持联络，继续待命。"
		"correction": return "独立电池收音机 · 正式频道 "+str(codes.frequency)+"\n报时 "+Film.correction_time(codes)+"。通告编号 "+str(codes.update)+"\n\n"+Film.text("correction",codes)
	return ""

func panel(key: String) -> bool:
	if key!="five_refuge_radio": return false
	if c.actions.gathering: return true
	mount(page)
	if page!="splice": c.request("five_refuge_radio","read",page)
	return true

# Dawn shares the receiver but its confirmation belongs to evacuation,
# not the previous night's member-bound listening sessions.
func mount(kind: String):
	page=kind
	# Compensate for the shared panel's 26/20 margins. The handheld
	# restores the default position and theme before the next screen.
	c.panel.position=Vector2(-26,-20)
	c.panel.size=c.panel.get_parent().size+Vector2(52,40)
	c.panel.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	band=null; update_button=null
	if kind=="splice":
		deck=preload("res://scripts/campaign/last_bell_deck.gd").new()
		deck.name="LastBell"
	else:
		deck=preload("res://scripts/campaign/listening_console.gd").new()
		deck.name="ListeningConsole"
	deck.custom_minimum_size.y=900
	c.panel_body.add_child(deck)
	deck.build(self)

static func subtitle_sentence(kind: String,seconds: float,codes: Dictionary) -> String:
	if Film.Media.matches(codes) and kind in ["wire","correction","dawn"]:
		var clip={"wire":"night","correction":"correction","dawn":"morning"}[kind]
		# These are the original supplied speech boundaries. Captions never
		# change the shared programme clock or a member's listening receipt.
		for cue in Film.Media.manifest().clips[clip].cues:
			if seconds>=float(cue[0]) and seconds<float(cue[1]): return str(cue[2])
		return ""
	# Old saves retain their original wording and recording.
	if kind=="correction": return Film.text(kind,codes)
	var pieces=Film.text(kind,codes).split("。",false)
	if pieces.is_empty(): return ""
	return pieces[mini(pieces.size()-1,int(clampf(seconds/(40. if kind=="dawn" else LENGTH.wire),0,1)*pieces.size()))]+"。"

func room_signal(f: Dictionary,s: Dictionary):
	var id=c.game.multiplayer.get_unique_id()
	var programme=float(f.elapsed)-float(s.started)
	if not f.correction_published and programme<length("wire") and nearby(id,"five_wired_speaker"):
		signal_strip.listen("wire",f.codes,subtitle_sentence("wire",programme,f.codes),programme/length("wire"))
	elif powered(c.public) and nearby(id,"pipe"):
		if f.correction_published:
			var t=Film.correction_offset(f)
			if t<length("correction"):
				signal_strip.listen("correction",f.codes,subtitle_sentence("correction",t,f.codes),t/length("correction"))
			else:
				signal_strip.listen("record",f.codes,"更正通告已播完，可在收音机上复听。",1.)
		elif not f.done.has("radio"):
			signal_strip.listen("radio",f.codes,"撤离尚未启动，请保持联络，继续待命。",0.)
		elif Band.can_wait(f):
			signal_strip.standby(f,votes(),c.game.players.size())
		else: signal_strip.hide()
	else: signal_strip.hide()

func visuals():
	washroom.sync(c.public,speaker.position)
	var f=c.public.five_day; var s=f.world.get("refuge_radio",{}); var active=f.event=="D5-05" and not s.is_empty()
	# Do not let an open archive hide the moment that a live bulletin
	# breaks in, or the first knock underfoot. This edge is local: a
	# late join or reopening the phone does not close it repeatedly.
	var bulletin=active and f.correction_published and powered(c.public)
	if following_night and c.modal_key in ["handbook","five_broadcast_record"]:
		if f.event=="D5-06" or (bulletin and not correction_on_air and nearby(c.game.multiplayer.get_unique_id(),"pipe")):
			c.close_panel()
	following_night=active
	correction_on_air=bulletin
	var bridging=c.modal_key=="five_refuge_radio" and page=="splice" and c.panel.visible
	if bridging:
		if not Tape.at_receiver(c.public) or not powered(c.public) or not nearby(c.game.multiplayer.get_unique_id(),"pipe"):
			c.close_panel()
		else:
			if is_instance_valid(deck): deck.refresh(c.public)
			signal_strip.hide()
			return
	elif not active and c.modal_key=="five_refuge_radio": c.close_panel()
	speaker.indicator.emission_energy_multiplier=2. if active and not f.done.has("wire") else .06
	speaker.visible=c.public.day>=5; c.targets.five_wired_speaker.collision_layer=4 if active else 0
	if not active or c.panel.visible or c.paused or c.failure: signal_strip.hide()
	if not c.panel.visible and not c.paused and not c.failure and not c.game.ui_block and ringing(c.public):
		if not bulletin or Film.correction_offset(f)>=length("correction"):
			incoming()
			if Time.get_ticks_msec()<ring_until:
				signal_strip.incoming(f.event=="D5-07",nearby(c.game.multiplayer.get_unique_id(),"pipe"),(ring_until-Time.get_ticks_msec())*.001)
				return
	if not active: return
	if c.modal_key=="five_refuge_radio" and c.panel.visible and not c.paused and not c.failure:
		# The host still ticks while a guest is away. Stop credit for this
		# private replay, not the nearby live signal. Pulse cannot recreate
		# a closed session: revalidate the same page once on return.
		if playback_held():
			if pulse>=0.:
				pulse=-1.
				c.request("five_refuge_radio","stop","")
			return
		if pulse<0.:
			pulse=0.
			c.request("five_refuge_radio","read",page)
		# Follow the live programme at the first syllable, even if nobody
		# touches Q. A deliberate trip back to the older record stays put.
		if page=="radio" and is_instance_valid(deck) and not deck.latest and f.correction_published and powered(c.public):
			open("correction")
			return
		if is_instance_valid(band): band.update_view()
		if float(c.public.total_time)>=pulse:
			pulse=float(c.public.total_time)+.2
			var reading=band.position_message() if is_instance_valid(band) and c.game.pointer.focused else page
			c.request("five_refuge_radio","pulse",reading)
		if is_instance_valid(deck): deck.refresh(c.public)
	else:
		if pulse>0: c.request("five_refuge_radio","stop",""); pulse=0
		if not c.panel.visible and not c.paused and not c.failure: room_signal(f,s)

func restore(): rang.clear(); ring_until=0; following_night=false; correction_on_air=false; sessions={}; band=null; speaker=null; washroom=null; signal_strip=null; deck=null; update_button=null; pulse=0

static func valid(s: Variant) -> bool:
	if not s is Dictionary or not s.get("announced") is bool or not s.get("receipts") is Dictionary or s.receipts.size()>128: return false
	if not Tape.valid(s.get("links",{})): return false
	var found=s.get("fragments",0)
	if not (found is float or found is int) or not is_finite(float(found)) or found!=floor(found) or found<0 or found>Band.COUNT: return false
	var n=s.get("started")
	if not (n is float or n is int) or not is_finite(float(n)) or n<0: return false
	for token in s.receipts:
		if not token is String or token.is_empty() or token.length()>64: return false
		var r=s.receipts[token]
		if not r is Dictionary or r.size()!=4: return false
		for kind in LENGTH:
			n=r.get(kind)
			var maximum=maxf(LENGTH[kind],Film.Media.duration("correction")) if kind=="correction" else LENGTH[kind]
			if not (n is float or n is int) or not is_finite(float(n)) or n<0 or n>maximum: return false
	return true
