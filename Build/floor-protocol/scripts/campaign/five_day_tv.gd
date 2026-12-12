extends RefCounted
## Shared wall-clock programme; each identity retains its own information receipt.
const Film=preload("res://scripts/campaign/five_day_broadcast.gd")
const Screen=preload("res://scripts/campaign/five_day_broadcast_screen.gd")
const DURATION=191.0
const LEAD=8.0
const TAIL=7.0
const Media=preload("res://scripts/campaign/five_day_broadcast_media.gd")
var _world: WeakRef
var w:
	get: return _world.get_ref() if _world else null
	set(value): _world=weakref(value)
var c
var viewport: SubViewport
var film: Control
var ready_video: VideoStreamPlayer
var replay_kind="main"
var bindings=[]
var screens=[]
var sessions={}
var pulse=0.0
var record_page=0
var reading=false
var record_status: Label
var record_segments: Array[ColorRect]=[]
var record_overview: Label
var record_finish: Button
var record_next: Button
var record_gap: Button
var record_available: Button
var record_complete_view=false
var cinema=preload("res://scripts/campaign/five_day_tv_camera.gd").new()
var cinema_sessions={}
var south_tv: MeshInstance3D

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
	# Reuse the indexed A02 television mesh; the third bedroom lacked a set.
	south_tv=c.map.get_node("Buildings/A02/TV_04").duplicate(0)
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
		# The same supplied PCM plays at the television through a 3D source.
		ready_video.volume_db=-80; viewport.add_child(ready_video)
	trace.mark("video_decoder")
	for node in c.map.get_node("Buildings/A02").get_children()+[south_tv]:
		if not str(node.name).begins_with("TV_") or not node is MeshInstance3D: continue
		for surface in screen_surfaces(node):
			var i=int(surface.surface); var old=node.get_active_material(i); var box: AABB=surface.box
			var shader=Shader.new()
			shader.code="shader_type spatial; render_mode unshaded, cull_disabled; uniform sampler2D programme: source_color, filter_linear; uniform vec2 origin; uniform vec2 extent; uniform bool powered=false; varying vec2 screen_uv; void vertex(){screen_uv=vec2(1.0)-(VERTEX.xz-origin)/extent;} void fragment(){vec2 p=screen_uv; p.x=(p.x-0.5)*1.75/(4.0/3.0)+0.5; ALBEDO=(!powered || p.x<0.0 || p.x>1.0)?vec3(0.006):texture(programme,p).rgb;}"
			var material=ShaderMaterial.new(); material.shader=shader; material.set_shader_parameter("programme",viewport.get_texture()); material.set_shader_parameter("origin",Vector2(box.position.x,box.position.z)); material.set_shader_parameter("extent",Vector2(box.size.x,box.size.z))
			bindings.append({"node":node,"surface":i,"original":old,"material":material}); node.set_surface_override_material(i,material)
			screens.append({"node":node,"point":box.get_center(),"name":str(node.name),"front":(node.global_basis*surface.normal).normalized()})
	trace.mark("screen_materials")
	cinema.setup(self)

func restore():
	if c: cinema.finish()
	if is_instance_valid(ready_video): ready_video.stop()
	for binding in bindings:
		if is_instance_valid(binding.node): binding.node.set_surface_override_material(binding.surface,binding.original)
	bindings=[]; screens=[]; sessions={}; cinema_sessions={}; viewport=null; film=null; ready_video=null; reading=false; record_segments.clear(); record_status=null; record_overview=null; record_next=null; record_gap=null; record_available=null; record_finish=null; record_complete_view=false; south_tv=null

func duration() -> float: return Film.duration((c.model.data if c.game.authority else c.public).five_day.codes)
func programme_shots() -> Array: return Film.shots(c.model.data.five_day.codes)

func initialize(event: String):
	if event!="D5-01": return
	c.model.data.five_day.world["broadcast"]={"elapsed":0.0,"receipts":{},"finished":false}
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

func request(id: int,action: String,value: String):
	if state().is_empty(): return
	var p=c.game.players.get(id)
	if not is_instance_valid(p) or p.downed or p.hidden or p.traversing: return
	if action=="end_reading":
		# Only a local solo reader with all twelve genuine receipts can
		# dismiss the remaining film. A private page never advances a lobby.
		if id!=1 or not solo_reading() or not qualified(id) or state().finished: return
		if c.model.data.five_day.event!="D5-01" or c.model.data.five_day.done.has("broadcast"): return
		state().elapsed=LEAD+duration()
		state().finished=true
		request(id,"confirm","")
		return
	if action=="cinema_stop": cinema_sessions.erase(id); return
	if action=="cinema":
		if c.model.data.five_day.event!="D5-01" or float(state().elapsed)>=LEAD+duration()+TAIL or not c.residential_space.inside_home(c,p.global_position): return
		cinema_sessions[id]={"token":c.member_tokens.get(id,""),"at":float(c.model.data.total_time),"origin":p.global_position}
		return
	if action=="cinema_pulse":
		if cinema_sessions.has(id) and cinema_sessions[id].token==c.member_tokens.get(id,"!"): cinema_sessions[id].at=float(c.model.data.total_time)
		return
	if action=="stop": sessions.erase(id); return
	if action=="read":
		if not value.is_valid_int() or int(value)<0 or int(value)>=programme_shots().size(): return
		sessions[id]={"token":c.member_tokens.get(id,""),"page":int(value),"at":float(c.model.data.total_time)}
	elif action=="pulse" and sessions.has(id) and sessions[id].token==c.member_tokens.get(id,"!"): sessions[id].at=float(c.model.data.total_time)
	elif action=="confirm":
		if c.model.data.five_day.event!="D5-01" or c.model.data.five_day.done.has("broadcast"): return
		var reason=guard()
		if not reason.is_empty(): c.send_message(id,reason); return
		# Only the authoritative full-programme/per-member guard supplies this
		# compatibility receipt to the narrative duration rule.
		c.model.data.five_day.holds["broadcast"]={"actor":id,"progress":DURATION,"station":"television"}
		w.finish_task("D5-01","broadcast",{"id":id,"online":c.game.players.keys(),"station":"television","token":c.member_tokens.get(id,""),"all_here":true})

func cinematic_viewer(id: int) -> bool:
	# Direct SAFE-07 loads never set up the home television. Such a player
	# has no cinematic session and receives ordinary vitals processing.
	var session=cinema_sessions.get(id,{})
	if session.is_empty() or c==null: return false
	if c is Object and not is_instance_valid(c): return false
	if c.map_kind!="home": return false
	var p=c.game.players.get(id)
	if not is_instance_valid(p): return false
	if session.token!=c.member_tokens.get(id,"!") or float(c.model.data.total_time)-float(session.at)>.65 or p.global_position.distance_to(session.origin)>.8:
		cinema_sessions.erase(id); return false
	return not p.downed and not p.hidden and not p.traversing

func guard() -> String:
	if state().is_empty() or not state().get("finished",false): return "请先看完完整电视通告；个人查阅不会快进全队节目。"
	for id in c.game.players:
		if not qualified(int(id)): return "还有队员未收到完整通告，可继续在电视前观看或在通告记录中逐页补看。"
	return ""

func tick(delta: float):
	var s=state()
	if s.is_empty(): return
	if c.model.data.five_day.event=="D5-01":
		s.elapsed=minf(LEAD+duration()+TAIL,float(s.elapsed)+delta); s.finished=float(s.elapsed)>=LEAD+duration()
		if not s.finished: c.model.data.power=maxf(2,float(c.model.data.power))
	for id in c.game.players:
		var p=c.game.players[id]
		if p.downed or p.hidden or p.traversing: sessions.erase(id); continue
		var r=receipt(int(id))
		if r.is_empty(): continue
		var session=sessions.get(id,{})
		if not session.is_empty():
			if session.token!=c.member_tokens.get(id,"!") or float(c.model.data.total_time)-float(session.at)>.65: sessions.erase(id)
			else:
				var key=str(session.page); var shot=programme_shots()[int(session.page)]
				r.reading[key]=minf(60,float(r.reading.get(key,0))+clampf(delta,0,.25))
				if float(r.reading[key])>=maxf(4,str(shot.narration).length()/12.0) and int(shot.id) not in r.seen: r.seen.append(int(shot.id)); w.commit()
		if c.model.data.five_day.event!="D5-01" or float(s.elapsed)<LEAD or float(s.elapsed)>LEAD+duration() or not (watching_tv(int(id)) or cinematic_viewer(int(id))): continue
		# Split boundary frames between the sections actually shown. A stalled
		# rendering frame cannot grant several seconds of unobserved material.
		var end=float(s.elapsed)-LEAD; var start=end-clampf(delta,0,.25)
		for shot in programme_shots():
			var overlap=maxf(0,minf(end,float(shot.end))-maxf(start,float(shot.start)))
			if overlap<=0: continue
			var key=str(int(shot.id)); r.seconds[key]=float(r.seconds.get(key,0))+overlap
			if float(r.seconds[key])>=float(shot.end)-float(shot.start)-.3 and int(shot.id) not in r.seen: r.seen.append(int(shot.id)); w.commit()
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

func record_page_status(r: Dictionary,shot: Dictionary,index: int) -> String:
	var id=int(shot.id)
	if id not in r.get("seen",[]):
		var remaining=maxf(4,str(shot.narration).length()/12.0)-float(r.get("reading",{}).get(str(index),0))
		return "正在阅读    ·    还需 %d 秒"%maxi(1,ceili(remaining))
	if float(r.get("seconds",{}).get(str(id),0))>=float(shot.end)-float(shot.start)-.3: return "已收看"
	if float(r.get("reading",{}).get(str(index),0))>=maxf(4,str(shot.narration).length()/12.0): return "已补读"
	return "已确认"

func next_record_gap(gaps: Array) -> int:
	for index in gaps:
		if int(index)>record_page: return int(index)
	for index in gaps:
		if int(index)<record_page: return int(index)
	return -1

func show_record_page(index: int):
	cinema.finish()
	record_page=index
	c.open_panel("five_broadcast_record")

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

func finish_reading():
	c.request("five_broadcast","end_reading","")
	if c.public.five_day.done.has("broadcast") and c.modal_key=="five_broadcast_record": c.close_panel()

func browse_complete_record():
	record_complete_view=true
	show_record_page(0)

func open_next_record_gap():
	var s=c.public.five_day.world.get("broadcast",{})
	var shots=Film.shots(c.public.five_day.codes)
	var target=next_record_gap(missed_record_pages(local_record(s),shots,shots.size() if record_complete_view else aired_record_pages(s,shots)))
	if target>=0: show_record_page(target)

func update_record_controls(s: Dictionary,shots: Array):
	var aired=aired_record_pages(s,shots)
	var r=local_record(s)
	var gaps=missed_record_pages(r,shots,shots.size() if record_complete_view else aired)
	if is_instance_valid(record_finish): record_finish.visible=gaps.is_empty() and not s.get("finished",false) and solo_reading()
	if is_instance_valid(record_overview):
		var confirmed="%d / %d 段已确认"%[r.get("seen",[]).size(),shots.size()]
		var pending=" · %d 段待补看"%gaps.size() if not gaps.is_empty() else ""
		var live=" · 节目仍在播出" if not s.get("finished",false) else ""
		if record_complete_view and live!="":
			live=(" · 读完所有段落后可结束收看" if not gaps.is_empty() else " · 通告已收齐") if solo_reading() else " · 联机通告同步播放"
		record_overview.text=confirmed+pending+live
		for index in record_segments.size():
			var marker=record_segments[index]
			if not is_instance_valid(marker): continue
			marker.color=Color("f2ba88") if index==record_page else Color("9dd4c0") if int(shots[index].id) in r.get("seen",[]) else Color("3c4346")
	if is_instance_valid(record_available): record_available.disabled=aired==0
	if is_instance_valid(record_next): record_next.visible=record_page+1<(shots.size() if record_complete_view else aired)
	if is_instance_valid(record_gap):
		var gap=next_record_gap(gaps)
		record_gap.visible=gap>=0 and gap!=record_page+1
	if is_instance_valid(record_status): record_status.text=record_page_status(r,shots[record_page],record_page)

func panel(key: String) -> bool:
	if key=="five_broadcast_master":
		var ready=Media.matches(c.public.five_day.codes)
		c.paragraph({"main":"国家应急广播 · 防范通告","night":"有线端 · 提前撤离通知","correction":"正式频道 · 更正通告","morning":"国家应急广播 · 清晨撤离通知"}[replay_kind] if ready else "国家应急广播 · 先前存档成片（示例编号）")
		var video=VideoStreamPlayer.new(); video.stream=load(Media.path(replay_kind) if ready else "res://assets/five-day/authored/broadcast-master.ogv"); video.expand=true; video.bus="Voice"; video.custom_minimum_size=Vector2(640,480); c.panel_body.add_child(video); video.play()
		return true
	if key!="five_broadcast_record": return false
	var codes=c.public.five_day.codes
	var s=c.public.five_day.world.get("broadcast",{})
	var shots=Film.shots(codes)
	var aired=aired_record_pages(s,shots)
	var apps=c.handbook.phone.apps
	record_status=null; record_next=null; record_gap=null; record_available=null; record_finish=null
	var replay_text="播放广播成片" if Media.matches(codes) else "播放先前成片（示例编号）"
	record_segments.clear()
	var station=c.label("国家应急广播    /    通告记录",22)
	station.add_theme_color_override("font_color",Color("abdfca")); c.panel_body.add_child(station)
	record_overview=c.label("",17); c.panel_body.add_child(record_overview)
	var available=shots.size() if record_complete_view else aired
	if available==0:
		if reading: c.request("five_broadcast","stop","")
		reading=false
		c.paragraph("已播完的段落会收录在这里。")
		var entry_actions=HBoxContainer.new(); entry_actions.add_theme_constant_override("separation",8); c.panel_body.add_child(entry_actions)
		record_available=apps.action(entry_actions,"查看已播段落",open_record)
		apps.action(entry_actions,"浏览完整通告",browse_complete_record)
		apps.action(entry_actions,replay_text,func(): local_action("master"))
		cinema.options()
		update_record_controls(s,shots)
		return true

	record_page=clampi(record_page,0,available-1)
	var shot=shots[record_page]
	var strip=HBoxContainer.new(); strip.add_theme_constant_override("separation",5); c.panel_body.add_child(strip)
	for index in shots.size():
		var marker=ColorRect.new(); marker.custom_minimum_size.y=5; marker.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		strip.add_child(marker); record_segments.append(marker)
	var info=HBoxContainer.new(); c.panel_body.add_child(info)
	var title=c.label("%02d    %s"%[record_page+1,shot.title],24); title.size_flags_horizontal=Control.SIZE_EXPAND_FILL; info.add_child(title)
	record_status=c.label("",17); record_status.autowrap_mode=TextServer.AUTOWRAP_OFF; record_status.add_theme_color_override("font_color",Color("f2ba88")); info.add_child(record_status)
	var paper=PanelContainer.new(); var box=StyleBoxFlat.new(); box.bg_color=Color("23282b")
	box.border_color=Color("abdfca"); box.border_width_left=3
	box.content_margin_left=18; box.content_margin_right=18; box.content_margin_top=14; box.content_margin_bottom=14
	paper.add_theme_stylebox_override("panel",box); c.panel_body.add_child(paper)
	var narration=c.label(Film.format_text(str(shot.narration),codes),22)
	narration.add_theme_constant_override("line_spacing",4); paper.add_child(narration)
	var row=HBoxContainer.new(); row.add_theme_constant_override("separation",8); c.panel_body.add_child(row)
	record_gap=apps.action(row,"补看下一处",open_next_record_gap)
	if not record_complete_view and not s.get("finished",false):
		apps.action(row,"浏览完整通告",browse_complete_record)
	elif record_page>0:
		apps.action(row,"从头浏览",show_record_page.bind(0))
	if record_page>0: apps.action(row,"上一页",show_record_page.bind(record_page-1))
	record_next=apps.action(row,"下一页",func(): local_action("next"))
	apps.action(row,replay_text,func(): local_action("master"))
	if solo_reading() and record_complete_view and not s.get("finished",false):
		record_finish=apps.action(c.panel_body,"已读完，结束收看",finish_reading)
		record_finish.name="FinishReading"; record_finish.theme_type_variation="PhonePrimary"
	if record_page==shots.size()-1:
		var summary=c.label(Film.format_text("槐荫片区　{notice}　/　预计次日 00:30 撤离，是否启动以正式更新为准\n指定入口 → 核验区 → 站台 → SAFE-07\n正式更新频道：{frequency}　请保持联络，等候撤离通知",codes),17)
		summary.add_theme_color_override("font_color",Color("abdfca")); c.panel_body.add_child(summary)
	cinema.options()
	reading=true
	c.request("five_broadcast","read",str(record_page))
	update_record_controls(s,shots)
	return true

func local_action(action: String,value: String="") -> bool:
	if action=="master": replay_kind="main"; c.open_panel("five_broadcast_master"); return true
	if action=="video" and Media.matches(c.public.five_day.codes) and value in ["main","night","correction","morning"]:
		if value=="night" and not c.public.five_day.world.has("refuge_radio"): return true
		if value=="correction" and not c.public.five_day.correction_published: return true
		if value=="morning" and c.public.five_day.event not in ["E-01","E-02"] and c.public.stage not in ["intake","safe_night"]: return true
		replay_kind=value; c.open_panel("five_broadcast_master"); return true
	if action not in ["next","previous"]: return false
	var shots=Film.shots(c.public.five_day.codes)
	var aired=aired_record_pages(c.public.five_day.world.get("broadcast",{}),shots)
	var target=record_page+(1 if action=="next" else -1)
	if target>=0 and target<(shots.size() if record_complete_view else aired): show_record_page(target)
	return true

func visuals():
	cinema.visuals()
	var s=c.public.five_day.world.get("broadcast",{}); var playing=not s.is_empty()
	for binding in bindings: binding.material.set_shader_parameter("powered",playing and float(c.public.power)>0)
	if not playing: return
	viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	var elapsed=float(s.elapsed)-LEAD
	film.visible=not is_instance_valid(ready_video) or elapsed<0
	if film.visible: film.present(maxf(0,elapsed),c.public.five_day.codes)
	if is_instance_valid(ready_video):
		ready_video.visible=elapsed>=0
		if elapsed>=0 and elapsed<duration():
			if not ready_video.is_playing(): ready_video.play(); ready_video.stream_position=elapsed
			elif absf(ready_video.stream_position-elapsed)>.4: ready_video.stream_position=elapsed
		ready_video.paused=c.paused or c.failure or elapsed<0 or elapsed>=duration()
	if c.modal_key=="five_broadcast_record" and c.panel.visible:
		if reading and float(c.public.total_time)>=pulse: pulse=float(c.public.total_time)+.2; c.request("five_broadcast","pulse","")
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
