extends RefCounted
## Shared source-time programme; each identity retains its own information receipt.
const Fascia=preload("res://scripts/campaign/television_fascia.gd")
const Film=preload("res://scripts/campaign/five_day_broadcast.gd")
const Screen=preload("res://scripts/campaign/five_day_broadcast_screen.gd")
const DURATION=191.0
# Stored zero of the film. Keep the offset for old checkpoints, but start
# directly on that frame instead of displaying the old eight-second slate.
const LEAD=8.0
const TAIL=7.0
const Media=preload("res://scripts/campaign/five_day_broadcast_media.gd")
const SETS={"television":"TV_03","five_tv_west":"TV_03_001","five_tv_south":"TV_FiveDaySouth","five_tv_north":"TV_04"}
const BEDROOMS=["five_tv_west","five_tv_south","five_tv_north"]
var _world: WeakRef
var w:
	get: return _world.get_ref() if _world else null
	set(value): _world=weakref(value)
var c
const SIGNOFF=preload("res://assets/fieldwork/signoff.png")
var last_signal=""
var viewport: SubViewport
var film: Control
var ready_video: VideoStreamPlayer
var suspended=false
var focus_lost=false
var window: Window
var replay_kind="main"
var bindings=[]
var screens=[]
var sessions={}
var consenting_party={}
var pulse=0.0
var record_page=0
var reading=false
var transport: Control
var from_tuner=false
var tuner: Control
var record_finish: Button
var record_next: Button
var record_complete_view=false
var cinema=preload("res://scripts/campaign/five_day_tv_camera.gd").new()
var cinema_sessions={}
var south_tv: MeshInstance3D
var silver=preload("res://scripts/campaign/television_silver.gd").new()

static func screen_surfaces(node: MeshInstance3D) -> Array:
	var cached=node.get_meta("startup_tv_surfaces",{})
	if cached.get("mesh")==node.mesh: return cached.surfaces
	var result=[]
	for i in node.mesh.get_surface_count():
		var material=node.get_active_material(i)
		if not material or material.resource_name!="Idle display glass": continue
		var arrays=node.mesh.surface_get_arrays(i)
		var box=AABB(arrays[Mesh.ARRAY_VERTEX][0],Vector3.ZERO)
		for vertex in arrays[Mesh.ARRAY_VERTEX]: box=box.expand(vertex)
		result.append({"surface":i,"box":box,"normal":arrays[Mesh.ARRAY_NORMAL][0]})
	return result

func setup(world):
	var trace=preload("res://scripts/campaign/loading_trace.gd").new("television")
	w=world; c=w.c; sessions={}
	window=w.root.get_window()
	window.focus_exited.connect(suspend)
	window.focus_entered.connect(resume)
	focus_lost=not c.game.pointer.owns_focus()
	suspended=focus_lost
	silver.fitted=0
	consenting_party.clear()
	if c.game.authority: c.model.tv_lamps=[]
	# Reuse the indexed A02 television mesh; the third bedroom lacked a set.
	# Keep the source's shadow guard long enough to detach this copy from
	# a prepared batch. Do not inherit groups or signal connections.
	south_tv=c.map.get_node("Buildings/A02/TV_04").duplicate(Node.DUPLICATE_SCRIPTS)
	south_tv.name="TV_FiveDaySouth"; w.root.add_child(south_tv)
	south_tv.global_transform=c.map.get_node("Buildings/A02/TV_04").global_transform
	south_tv.global_basis=Basis(Vector3.UP,PI)*south_tv.global_basis
	var support=c.map.get_node("Buildings/A02/Chest_drawers_05_017")
	var shelf=support.global_transform*support.mesh.get_aabb()
	var television_bounds=south_tv.global_transform*south_tv.mesh.get_aabb()
	south_tv.global_position+=Vector3(shelf.get_center().x,shelf.end.y+.006,shelf.get_center().z)-Vector3(television_bounds.get_center().x,television_bounds.position.y,television_bounds.get_center().z)
	trace.mark("physical_set")
	viewport=SubViewport.new(); viewport.name="EmergencyTelevision"; viewport.size=Vector2i(1024,768); viewport.disable_3d=true
	viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED; w.root.add_child(viewport)
	film=Screen.new(); film.size=Vector2(1024,768); viewport.add_child(film)
	trace.mark("programme_ui")
	if Media.matches(c.public.five_day.codes):
		ready_video=VideoStreamPlayer.new(); ready_video.name="ApprovedBroadcastV19"
		ready_video.stream=load(Media.path("main")); ready_video.expand=true; ready_video.size=Vector2(1024,768)
		# The shared narration is routed once by five_day_media, not by the decoder.
		ready_video.volume_db=-80; viewport.add_child(ready_video)
	trace.mark("video_decoder")
	for node in c.map.get_node("Buildings/A02").get_children()+[south_tv]:
		if not str(node.name).begins_with("TV_") or not node is MeshInstance3D: continue
		for surface in screen_surfaces(node):
			var i=int(surface.surface); var old=node.get_active_material(i); var box: AABB=surface.box
			var front=(node.global_basis*surface.normal).normalized()
			var bezel=Fascia.fit(node,box,front)
			var shader=preload("res://shaders/tv_cover.gdshader")
			var material=ShaderMaterial.new(); material.shader=shader; material.set_shader_parameter("programme",viewport.get_texture()); material.set_shader_parameter("origin",Vector2(box.position.x,box.position.z)); material.set_shader_parameter("extent",Vector2(box.size.x,box.size.z))
			bindings.append({"node":node,"surface":i,"original":old,"material":material,"bezel":bezel}); node.set_surface_override_material(i,material)
			var key=SETS.find_key(str(node.name))
			if key in BEDROOMS: fit_receiver(key,bezel,front)
			screens.append({"node":node,"point":box.get_center(),"name":str(node.name),"front":front,"key":key})
	trace.mark("screen_materials")
	cinema.setup(self)

func fit_receiver(key: String,bezel: MeshInstance3D,front: Vector3):
	# The casing is already in metres, unlike the scaled source mesh. The
	# selectable face sits just ahead of its solid, including the rotated set.
	var at=w.root.to_local(bezel.global_position+front*.04)
	# The foot of the north bed is closer to its chest of drawers.
	var approach=at+front*(1.05 if key=="five_tv_north" else 1.35)
	approach.y=3.86
	w.anchor(key,"卧室电视",at,approach)
	var target=c.targets[key]
	target.global_basis=bezel.global_basis
	var span=bezel.get_aabb().size
	target.get_child(0).shape.size=Vector3(span.x,span.y,.14)
	target.collision_layer=0

func nearest_set(eye: Vector3) -> Vector3:
	var best=c.targets.television.global_position
	var distance=INF
	for screen in screens:
		var point=screen.node.to_global(screen.point)
		var d=eye.distance_squared_to(point)
		if d<distance:
			best=point
			distance=d
	return best

# The game's solo clock stops on focus loss, but standalone Godot players
# keep running. Freeze them in the window callback, before another frame
# can pass. In co-op only this receiver pauses; the host stays on air.
func suspend():
	focus_lost=true
	hold_playback()

# The director skips visuals entirely during pause, failure and loading.
# Suspend only once: a second transport.suspend() would lose the user's
# distinction between a running replay and one deliberately left paused.
func hold_playback():
	if suspended: return
	suspended=true
	if is_instance_valid(ready_video): ready_video.paused=true
	if cinema.active and is_instance_valid(cinema.skip_hold): cinema.skip_hold.reset()
	if is_instance_valid(tuner): tuner.suspend()
	if is_instance_valid(transport): transport.suspend()
	if w: w.media.hold_playback()

func resume():
	if not focus_lost: return
	focus_lost=false
	if cinema.active and not c.game.practice: cinema.rejoin=true
	# Wait for a real presentation tick. Alt-Tab back to a pause menu
	# must not resume the programme behind it.

func restore():
	if is_instance_valid(window):
		window.focus_exited.disconnect(suspend)
		window.focus_entered.disconnect(resume)
	window=null; suspended=false; focus_lost=false
	if c: cinema.finish()
	if is_instance_valid(ready_video): ready_video.stop()
	for binding in bindings:
		if is_instance_valid(binding.node): binding.node.set_surface_override_material(binding.surface,binding.original)
		if is_instance_valid(binding.get("bezel")): binding.bezel.queue_free()
	last_signal=""
	bindings=[]; screens=[]; sessions={}; cinema_sessions={}; viewport=null; film=null; ready_video=null; reading=false; transport=null; from_tuner=false; tuner=null; record_next=null; record_finish=null; record_complete_view=false; south_tv=null

func duration() -> float: return Film.duration((c.model.data if c.game.authority else c.public).five_day.codes)
func rate() -> float:
	return Media.MAIN_RATE if Media.matches((c.model.data if c.game.authority else c.public).five_day.codes) else 1.

func remaining(s: Dictionary,until: float=-1.) -> float:
	var at=maxf(0.,float(s.get("elapsed",LEAD))-LEAD)
	return maxf(0.,(duration() if until<0. else until)-at)/rate()

func programme_shots() -> Array: return Film.shots(c.model.data.five_day.codes)

func initialize(event: String):
	if event!="D5-01": return
	sessions.clear()
	consenting_party.clear()
	c.model.tv_lamps=[]
	c.model.data.five_day.world["broadcast"]={"elapsed":LEAD,"receipts":{},"finished":false}
	c.model.data.power=100.0

func state() -> Dictionary: return c.model.data.five_day.world.get("broadcast",{})

func receipt(id: int) -> Dictionary:
	var s=state(); var token=str(c.member_tokens.get(id,""))
	if s.is_empty() or token.is_empty(): return {}
	if not s.receipts.has(token): s.receipts[token]={"seen":[],"reading":{},"seconds":{}}
	return s.receipts[token]

func qualified(id: int) -> bool:
	return receipt(id).get("seen",[]).size()==programme_shots().size()

func watching_tv(id: int) -> bool:
	var player=c.game.players.get(id)
	if not is_instance_valid(player) or player.downed or player.hidden or player.traversing: return false
	for screen in screens:
		var at=screen.node.to_global(screen.point)
		var eye=player.global_position+Vector3.UP*1.55
		if eye.distance_to(at)<3.2 and c.game.clear_line(eye,at+screen.front*.035):
			var forward=Vector3.FORWARD.rotated(Vector3.RIGHT,player.pitch).rotated(Vector3.UP,player.yaw)
			if forward.dot((at-eye).normalized())>.75: return true
	return false

# Consenting to sign off lives on a current reading session, never on
# the saved recording. A new viewer inherits neither a lamp nor a vote.
func live_reader(id: int) -> bool:
	var session=sessions.get(id,{})
	var p=c.game.players.get(id)
	if session.is_empty() or not is_instance_valid(p) or p.downed or p.hidden or p.traversing: return false
	if session.token!=c.member_tokens.get(id,"!") or session.token.is_empty(): return false
	return float(c.model.data.total_time)-float(session.at)<=.65

func panel_lights() -> Array:
	var on=[]
	for id in c.game.players:
		if sessions.get(id,{}).get("signoff",false) and live_reader(id) and qualified(id): on.append(int(id))
	return on

# The numbers printed on a set of remotes must agree. A change of
# audience never promotes an earlier minority vote into a unanimous one.
func refresh_lamps():
	if consenting_party.is_empty(): return
	var changed=consenting_party.size()!=c.game.players.size()
	for id in consenting_party:
		if not c.game.players.has(id) or c.member_tokens.get(id,"")!=consenting_party[id]:
			changed=true
			break
	if changed or state().get("finished",true) or c.model.data.five_day.event!="D5-01":
		for seat in sessions.values(): seat.erase("signoff")
		c.model.tv_lamps=[]
	else:
		c.model.tv_lamps=panel_lights()
	if c.model.tv_lamps.is_empty(): consenting_party.clear()

func agree(id: int,on: bool):
	# An early cut is distinct from solo playback. Do not end a shared
	# screening on a disconnect, a timeout, or a single viewer's last cue.
	var s=state()
	if c.model.data.five_day.event!="D5-01" or s.finished or c.model.data.five_day.done.has("broadcast"): return
	refresh_lamps()
	if not live_reader(id) or c.game.players.size()<2 or not qualified(id): return
	if bool(sessions[id].get("signoff",false))==on: return
	if on and consenting_party.is_empty():
		for peer in c.game.players: consenting_party[peer]=c.member_tokens.get(peer,"")
	sessions[id].signoff=on
	refresh_lamps()
	if on and c.model.tv_lamps.size()==c.game.players.size(): sign_off(id)

func sign_off(id: int):
	state().elapsed=LEAD+duration()
	state().finished=true
	refresh_lamps()
	request(id,"confirm","")

func request(id: int,action: String,value: String):
	if state().is_empty(): return
	var p=c.game.players.get(id)
	if not is_instance_valid(p) or p.downed or p.hidden or p.traversing: return
	if action=="signoff":
		if value in ["yes","no"]: agree(id,value=="yes")
		return
	if action=="end_reading":
		# Only a local solo reader with all twelve genuine receipts can
		# dismiss the remaining film. A private page never advances a lobby.
		if id!=1 or not solo_reading() or not qualified(id) or state().finished: return
		if c.model.data.five_day.event!="D5-01" or c.model.data.five_day.done.has("broadcast"): return
		sign_off(id)
		return
	if action=="cinema_stop": cinema_sessions.erase(id); return
	if action=="cinema":
		if c.model.data.five_day.event!="D5-01" or float(state().elapsed)>=LEAD+duration()+TAIL: return
		var mobile=value=="phone"
		if mobile:
			if state().finished or not can_receive(id): return
		elif not c.residential_space.inside_home(c,p.global_position): return
		cinema_sessions[id]={"token":c.member_tokens.get(id,""),"at":float(c.model.data.total_time),"origin":p.global_position,"phone":mobile}
		return
	if action=="cinema_pulse":
		if not receiving(id): return
		var lens=cinema_sessions[id]
		lens.at=float(c.model.data.total_time)
		var time=float(state().elapsed)-LEAD
		# A player already at the port need not leave it during the final cut.
		var held=time<duration() or lens.get("window",false)
		lens.window=value=="window" and time>=0 and held and not sessions.has(id)
		return
	if action=="stop":
		sessions.erase(id)
		refresh_lamps()
		return
	if action=="pulse" and live_reader(id):
		sessions[id].at=float(c.model.data.total_time)
		return
	if action=="read" or action=="pulse":
		# A stalled client can resume the current panel on its next heartbeat.
		# Waiting time and earlier consent never count towards that fresh read.
		if not value.is_valid_int() or int(value)<0 or int(value)>=programme_shots().size(): return
		sessions[id]={"token":c.member_tokens.get(id,""),"page":int(value),"at":float(c.model.data.total_time)}
		refresh_lamps()
	elif action=="confirm":
		if c.model.data.five_day.event!="D5-01" or c.model.data.five_day.done.has("broadcast"): return
		var reason=guard()
		if not reason.is_empty(): c.send_message(id,reason); return
		# Only the authoritative full-programme/per-member guard supplies this
		# compatibility receipt to the narrative duration rule.
		c.model.data.five_day.holds["broadcast"]={"actor":id,"progress":DURATION,"station":"television"}
		w.finish_task("D5-01","broadcast",{"id":id,"online":c.game.players.keys(),"station":"television","token":c.member_tokens.get(id,""),"all_here":true})

func receiving(id: int) -> bool:
	# Direct SAFE-07 loads never set up the home television. Such a player
	# has no cinematic session and receives ordinary vitals processing.
	var session=cinema_sessions.get(id,{})
	if session.is_empty() or c==null: return false
	if c is Object and not is_instance_valid(c): return false
	if c.map_kind!="home": return false
	var p=c.game.players.get(id)
	if not is_instance_valid(p): return false
	if session.get("phone",false) and not can_receive(id):
		cinema_sessions.erase(id); return false
	if session.token!=c.member_tokens.get(id,"!") or float(c.model.data.total_time)-float(session.at)>.65 or p.global_position.distance_to(session.origin)>.8:
		cinema_sessions.erase(id); return false
	return not p.downed and not p.hidden and not p.traversing

func cinematic_viewer(id: int) -> bool:
	# A handset outside can receive the speech, not shelter from a pursuer
	# or credit for standing watch at the north window.
	return receiving(id) and (not cinema_sessions[id].get("phone",false) or c.residential_space.inside_home(c,c.game.players[id].global_position))

func observing_street(id: int) -> bool:
	if not cinematic_viewer(id) or sessions.has(id) or c.model.data.five_day.event!="D5-01": return false
	var time=float(state().elapsed)-LEAD
	var end=duration()
	if time<0 or time>=end+TAIL: return false
	return cinema_sessions[id].get("window",false) or time>=end+3.

func guard() -> String:
	if state().is_empty() or not state().get("finished",false): return "电视还在播。个人回放不会快进全队的节目。"
	for id in c.game.players:
		if not qualified(int(id)): return "有人漏听了。去电视回放里看一眼，没亮绿灯的就是漏段。"
	return ""

func tick(delta: float):
	var s=state()
	if s.is_empty(): return
	var airing=c.model.data.five_day.event=="D5-01" and not s.finished
	var start=maxf(0.,float(s.elapsed)-LEAD)
	var end=start
	if airing:
		end=minf(duration(),start+delta*rate())
		s.elapsed=LEAD+end
		s.finished=end>=duration()
		if not s.finished: c.model.data.power=maxf(2,float(c.model.data.power))
	elif c.model.data.five_day.event=="D5-01":
		# Preserve the real-time window observation at sign-off.
		s.elapsed=minf(LEAD+duration()+TAIL,float(s.elapsed)+delta)
	if not sessions.is_empty():
		for peer in sessions.keys():
			if not live_reader(peer): sessions.erase(peer)
	for id in c.game.players:
		var p=c.game.players[id]
		if p.downed or p.hidden or p.traversing: continue
		var r=receipt(int(id))
		if r.is_empty(): continue
		var session=sessions.get(id,{})
		if not session.is_empty():
			var key=str(session.page); var shot=programme_shots()[int(session.page)]
			r.reading[key]=minf(60,float(r.reading.get(key,0))+clampf(delta,0,.25))
			if float(r.reading[key])>=read_time(shot) and int(shot.id) not in r.seen: r.seen.append(int(shot.id)); w.commit()
			# A tuner covers the live set. Credit only the displayed preset.
			continue
		if not airing or not (receiving(int(id)) or watching_tv(int(id))): continue
		# Split boundary frames between the sections actually shown. A stalled
		# rendering frame cannot grant several seconds of unobserved material.
		var observed_start=maxf(start,end-.25*rate())
		for shot in programme_shots():
			var overlap=maxf(0,minf(end,float(shot.end))-maxf(observed_start,float(shot.start)))
			if overlap<=0: continue
			var key=str(int(shot.id)); r.seconds[key]=float(r.seconds.get(key,0))+overlap
			if float(r.seconds[key])>=float(shot.end)-float(shot.start)-.3 and int(shot.id) not in r.seen: r.seen.append(int(shot.id)); w.commit()
	refresh_lamps()
	# The programme and each real viewing/reading receipt are the evidence.
	# Once everyone has received it, the existing guarded submission finishes
	# the narrative task without asking players to register the same fact.
	if c.model.data.five_day.event=="D5-01" and not c.model.data.five_day.done.has("broadcast") and guard().is_empty():
		for id in c.game.players:
			var p=c.game.players[id]
			if not p.downed and not p.hidden and not p.traversing:
				request(int(id),"confirm",""); break

func aired_record_pages(s: Dictionary,shots: Array) -> int:
	if s.get("finished",false): return shots.size()
	var elapsed=float(s.get("elapsed",0))-LEAD
	var pages=0
	for shot in shots:
		if float(shot.end)>elapsed: break
		pages+=1
	return pages

func missed_record_pages(r: Dictionary,shots: Array,aired: int) -> Array:
	var result=[]
	for i in aired:
		if int(shots[i].id) not in r.get("seen",[]): result.append(i)
	return result

func local_record(s: Dictionary) -> Dictionary:
	return s.get("receipts",{}).get(c.game.reconnect_token.sha256_text(),{})

static func read_time(shot: Dictionary) -> float:
	return maxf(4,str(shot.narration).length()/12.0)

func next_record_gap(gaps: Array) -> int:
	for index in gaps:
		if int(index)>record_page: return int(index)
	for index in gaps:
		if int(index)<record_page: return int(index)
	return -1

func show_record_page(index: int):
	cinema.finish()
	record_page=index
	if is_instance_valid(tuner) and tuner.is_inside_tree() and c.modal_key=="five_broadcast_record":
		update_record_controls(c.public.five_day.world.broadcast,Film.shots(c.public.five_day.codes))
	else: c.open_panel("five_broadcast_record")

func live() -> bool:
	var f=c.public.five_day
	return f.event=="D5-01" and f.world.has("broadcast") and not f.world.broadcast.finished

func available(key: String) -> bool:
	return SETS.has(key) and c!=null and c.public.five_day.world.has("broadcast")

func can_receive(id: int=0) -> bool:
	# Civil emergency reception follows the cellular alert channel, not
	# the apartment router or a paid data bundle.
	return c.phone_power.carried(id) and c.phone_power.voice_online(id)

func watch_phone():
	if not live(): open_record(); return
	if not can_receive():
		c.message("收不到应急信号，检查手机电量和飞行模式，或去电视旁收看。")
		return
	cinema.start("phone")

func open_record():
	record_complete_view=false
	var s=c.public.five_day.world.get("broadcast",{})
	var shots=Film.shots(c.public.five_day.codes)
	var aired=aired_record_pages(s,shots)
	var gaps=missed_record_pages(local_record(s),shots,aired)
	show_record_page(int(gaps[0]) if not gaps.is_empty() else clampi(record_page,0,maxi(0,aired-1)))

func solo_reading() -> bool:
	return c.game.authority and c.game.practice and c.game.players.size()==1 and c.game.multiplayer.multiplayer_peer is OfflineMultiplayerPeer

func read_instead():
	var s=c.public.five_day.world.broadcast
	var shots=Film.shots(c.public.five_day.codes)
	var gaps=missed_record_pages(local_record(s),shots,shots.size())
	record_complete_view=true
	show_record_page(int(gaps[0]) if not gaps.is_empty() else shots.size()-1)

func read_headlines():
	# Unlike the original uninterrupted programme these are local presets.
	# Older protocols retain their own exact session codes and soundtrack.
	if not Media.matches(c.public.five_day.codes): return
	read_instead()
	if is_instance_valid(tuner) and tuner.is_inside_tree(): tuner.play_digest()

func finish_reading():
	var party=c.game.players.size()>=2
	if not party:
		c.request("five_broadcast","end_reading","")
		if c.public.five_day.done.has("broadcast") and c.modal_key=="five_broadcast_record": c.close_panel()
		return
	if not is_instance_valid(tuner) or not tuner.finish.visible or c.modal_key!="five_broadcast_record": return
	tuner.closing=not tuner.agreed
	c.request("five_broadcast","signoff","yes" if tuner.closing else "no")

func browse_complete_record():
	record_complete_view=true
	show_record_page(0)

func open_next_record_gap():
	var s=c.public.five_day.world.get("broadcast",{})
	var shots=Film.shots(c.public.five_day.codes)
	var target=next_record_gap(missed_record_pages(local_record(s),shots,shots.size() if record_complete_view else aired_record_pages(s,shots)))
	if target>=0: show_record_page(target)

func update_record_controls(s: Dictionary,shots: Array):
	if not is_instance_valid(tuner) or not tuner.is_inside_tree(): return
	var available=shots.size() if record_complete_view else aired_record_pages(s,shots)
	var r=local_record(s)
	tuner.refresh(s,r,available,missed_record_pages(r,shots,available))

func panel(key: String) -> bool:
	if key=="five_broadcast_master":
		var ready=Media.matches(c.public.five_day.codes)
		var title={"main":"国家应急广播 · 防范通告","night":"有线端 · 提前撤离通知","correction":"正式频道 · 更正通告","morning":"国家应急广播 · 清晨撤离通知"}[replay_kind] if ready else "先前存档成片（示例编号）"
		var video=VideoStreamPlayer.new()
		video.stream=load(Media.path(replay_kind) if ready else "res://assets/five-day/authored/broadcast-master.ogv")
		video.expand=true; video.bus="Voice"; video.custom_minimum_size=Vector2(924,693)
		video.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
		transport=preload("res://scripts/campaign/broadcast_transport.gd").new()
		transport.setup(self,video,title); c.panel_body.add_child(video); video.play()
		return true
	if key!="five_broadcast_record": return false
	tuner=preload("res://scripts/campaign/broadcast_tuner.gd").new()
	tuner.setup(self)
	return true

func local_action(action: String,value: String="") -> bool:
	if action=="master":
		from_tuner=c.modal_key=="five_broadcast_record"
		replay_kind="main"; c.open_panel("five_broadcast_master"); return true
	if action=="video" and Media.matches(c.public.five_day.codes) and value in ["main","night","correction","morning"]:
		if value=="night" and not c.public.five_day.world.has("refuge_radio"): return true
		if value=="correction" and not c.public.five_day.correction_published: return true
		if value=="morning" and c.public.five_day.event not in ["E-01","E-02"] and c.public.stage not in ["intake","safe_night"]: return true
		from_tuner=false; replay_kind=value; c.open_panel("five_broadcast_master"); return true
	if action not in ["next","previous"]: return false
	var shots=Film.shots(c.public.five_day.codes)
	var aired=aired_record_pages(c.public.five_day.world.get("broadcast",{}),shots)
	var target=record_page+(1 if action=="next" else -1)
	if target>=0 and target<(shots.size() if record_complete_view else aired): show_record_page(target)
	return true

func set_signal(powered: bool,finished: bool):
	var signal_mode="off" if not powered else "closed" if finished else "live"
	if signal_mode==last_signal: return
	last_signal=signal_mode
	for screen in screens:
		if screen.key in BEDROOMS:
			c.targets[screen.key].collision_layer=4 if powered or finished else 0
	# A closed station transmits the same card in every room. Bind it
	# directly, including on a late join, without rendering the old decoder.
	var live_image=signal_mode=="live"
	viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS if live_image else SubViewport.UPDATE_DISABLED
	if not live_image and is_instance_valid(ready_video): ready_video.stop()
	var source=viewport.get_texture() if live_image else SIGNOFF
	for binding in bindings:
		if binding.has("bezel"): Fascia.pilot(binding.bezel,powered)
		binding.material.set_shader_parameter("powered",powered)
		binding.material.set_shader_parameter("programme",source)

func visuals():
	if focus_lost or c.paused or c.failure:
		hold_playback()
		return
	if suspended:
		suspended=false
		if is_instance_valid(tuner): tuner.resume()
		if is_instance_valid(transport): transport.resume()
	cinema.visuals()
	var s=c.public.five_day.world.get("broadcast",{})
	set_signal(not s.is_empty() and float(c.public.power)>0,s.get("finished",false))
	if last_signal=="off": silver.sync(c.home_lighting,bindings)
	if s.is_empty(): return
	if last_signal=="live":
		var elapsed=maxf(0.,float(s.elapsed)-LEAD)
		film.visible=not is_instance_valid(ready_video)
		if film.visible: film.present(maxf(0,elapsed),c.public.five_day.codes)
		if is_instance_valid(ready_video):
			var position=elapsed/Media.MAIN_RATE
			var hold=elapsed>=duration()
			if not hold:
				if not ready_video.is_playing():
					# A final video frame may finish just before the host's sign-off.
					if duration()-elapsed>=.15:
						ready_video.play()
						if position>.04: ready_video.stream_position=position
				elif absf(ready_video.stream_position-position)>.4:
					ready_video.stream_position=position
			ready_video.paused=hold
	if c.modal_key=="five_broadcast_record" and c.panel.visible:
		if is_instance_valid(tuner) and tuner.closing and s.get("finished",false) and c.public.five_day.done.has("broadcast"):
			c.close_panel()
			return
		if reading and float(c.public.total_time)>=pulse: pulse=float(c.public.total_time)+.2; c.request("five_broadcast","pulse",str(record_page))
		update_record_controls(s,Film.shots(c.public.five_day.codes))
	elif reading: reading=false; c.request("five_broadcast","stop","")

static func valid(s: Variant) -> bool:
	if not s is Dictionary or not s.get("finished") is bool or not s.get("receipts") is Dictionary or s.receipts.size()>128: return false
	var elapsed=s.get("elapsed")
	if not (elapsed is float or elapsed is int) or not is_finite(float(elapsed)) or elapsed<0 or elapsed>LEAD+Media.MAIN_DURATION+TAIL: return false
	for token in s.receipts:
		if not token is String or token.is_empty() or token.length()>64: return false
		var r=s.receipts[token]
		if not r is Dictionary or not r.get("seen") is Array or r.seen.size()>12: return false
		var seen=[]
		for id in r.seen:
			if not (id is float or id is int) or id!=floor(id) or id<1 or id>12 or id in seen: return false
			seen.append(id)
		for field in ["reading","seconds"]:
			if not r.get(field) is Dictionary or r[field].size()>12: return false
			for key in r[field]:
				if not key is String or not key.is_valid_int() or int(key)<(0 if field=="reading" else 1) or int(key)>(11 if field=="reading" else 12): return false
				var n=r[field][key]
				if not (n is float or n is int) or not is_finite(float(n)) or n<0 or n>200: return false
	return true
