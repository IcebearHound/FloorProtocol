extends RefCounted
## Shared programme clock; nearby listening and deliberate review are identity-bound.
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
func length(kind: String) -> float:
	if Film.Media.matches((c.model.data if c.game.authority else c.public).five_day.codes) and kind in ["wire","correction"]:
		return Film.Media.duration("night" if kind=="wire" else "correction")
	return LENGTH[kind]
var sessions={}
var page="wire"
var pulse=0.0
var status: Label
var progress: ProgressBar
var timing: Label
var update_button: Button
var subtitle: Label

func state() -> Dictionary: return c.model.data.five_day.world.get("refuge_radio",{})
func setup(world):
	_world=weakref(world); c=w.c; sessions={}
	var machine=c.map.get_node("Buildings/A02/Washing_machine_d_02")
	var shelf=machine.global_transform*machine.mesh.get_aabb()
	var at=Vector3(shelf.end.x-.07,shelf.end.y+.105,shelf.get_center().z)-c.ORIGIN
	w.anchor("five_wired_speaker","卫生间有线扩音端",at,w.approach("pipe")-c.ORIGIN)
	c.targets.five_wired_speaker.get_child(0).shape.size=Vector3(.14,.22,.15)
	speaker=w.Assets.instantiate("wired_speaker"); w.root.add_child(speaker)
	var bounds=preload("res://scripts/asset_library.gd").new().bounds(speaker)
	speaker.scale=Vector3.ONE*(.20/maxf(.01,bounds.size.y)); speaker.position=at-bounds.get_center()*speaker.scale
	var layer=CanvasLayer.new(); layer.layer=6; w.root.add_child(layer)
	subtitle=Label.new(); layer.add_child(subtitle); subtitle.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	subtitle.offset_left=170; subtitle.offset_right=-170; subtitle.offset_top=85; subtitle.offset_bottom=195
	subtitle.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; subtitle.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_override("font",load("res://assets/fonts/NotoSansCJKsc-Regular.otf")); subtitle.add_theme_font_size_override("font_size",20)
	subtitle.add_theme_color_override("font_shadow_color",Color.BLACK); subtitle.add_theme_constant_override("shadow_outline_size",5); subtitle.mouse_filter=Control.MOUSE_FILTER_IGNORE

func initialize():
	var f=c.model.data.five_day
	if f.event!="D5-05" or not state().is_empty(): return
	# A legacy save keeps the original deadline; a fresh entry starts one programme.
	f.world.refuge_radio={"started":float(f.elapsed) if float(f.wire_finished_at)<0 else maxf(0,float(f.wire_finished_at)-length("wire")),"receipts":{},"announced":false}
	c.model.record_activity("卫生间设备","有线扩音端恢复。电池收音机仍在原正式频率上独立工作。",0)

func powered(view: Dictionary) -> bool:
	return c.Domestic.radio_location(view)=="bathroom" and view.five_day.world.get("reserve",{}).get("radio_cell",false)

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
	var dial=-1; var watch=false
	if action=="pulse" and kind.begins_with("radio:"):
		var position=kind.trim_prefix("radio:")
		if position=="watch": watch=true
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
			session["dial"]=dial; session["watch"]=watch and Band.can_watch(c.model.data.five_day)
		return
	if action!="confirm": return
	var reason=guard(kind,id)
	if not reason.is_empty(): c.send_message(id,reason); return
	if kind in ["wire","correction"]: c.model.data.five_day.holds[kind]={"actor":id,"station":STATION[kind],"progress":LENGTH[kind]}
	w.finish_task("D5-05",kind,w.request_context(id,STATION[kind]))

func guard(task: String,id: int) -> String:
	if task not in LENGTH: return ""
	if not permitted(id,task): return "请到实际设备前检查电源、频道和可用记录。"
	var f=c.model.data.five_day
	if task=="wire" and float(f.wire_finished_at)<0: return "有线通知尚未播完。可以随时离开，节目按全队时间继续。"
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

func input(event: InputEvent) -> bool:
	if c.public.five_day.event!="D5-05" or not event is InputEventKey or not event.pressed or event.echo: return false
	var code=event.physical_keycode if event.physical_keycode else event.keycode
	if code not in [KEY_E,KEY_F,KEY_Q]: return false
	if c.aim()=="five_wired_speaker": open("archive" if code==KEY_Q else "wire"); return true
	if c.aim()=="pipe": open("correction" if c.public.five_day.correction_published else "radio"); return true
	return false

func open(kind: String):
	page=kind; pulse=0; c.open_panel("five_refuge_radio")

func content(kind: String,view: Dictionary) -> String:
	var codes=view.five_day.codes
	match kind:
		"wire": return "有线端 · "+Film.wire_time(codes)+"提前通知\n来源：楼内有线扩音线路\n\n"+Film.text("wire",codes)
		"archive": return "手机留存 · 白天通告 "+str(codes.notice)+"\n\n"+Film.card(codes)+"\n\n"+Film.format_text(str(Film.data().shots[10].narration),codes)+"\n\n"+Film.format_text(str(Film.data().shots[11].narration),codes)
		"radio": return "独立电池收音机 · 正式频道 "+str(codes.frequency)+"\n报时 "+Film.wire_time(codes)+" · 值守记录\n\n撤离尚未启动，请保持联络，继续待命。"
		"correction": return "独立电池收音机 · 正式频道 "+str(codes.frequency)+"\n报时 "+Film.correction_time(codes)+"。通告编号 "+str(codes.update)+"\n\n"+Film.text("correction",codes)
	return ""

func receiver_face():
	var source=content(page,c.public)
	var header=source.get_slice("\n\n",0)
	var accent=Color("ffc08e") if page=="wire" else Color("abdfca") if page!="archive" else Color("ccd6ed")
	var title=c.label(header.get_slice("\n",0),23)
	title.add_theme_color_override("font_color",accent)
	c.panel_body.add_child(title)
	if header.contains("\n"):
		var meta=c.label(header.get_slice("\n",1),18)
		meta.add_theme_color_override("font_color",Color("cec9be"))
		c.panel_body.add_child(meta)
	var paper=PanelContainer.new()
	var box=StyleBoxFlat.new(); box.bg_color=Color("23282b")
	box.border_color=accent; box.border_width_left=3
	box.content_margin_left=20; box.content_margin_right=20; box.content_margin_top=16; box.content_margin_bottom=16
	paper.add_theme_stylebox_override("panel",box); c.panel_body.add_child(paper)
	var script_text=c.label(source.trim_prefix(header+"\n\n"),22)
	script_text.add_theme_constant_override("line_spacing",5); paper.add_child(script_text)
	var row=HBoxContainer.new(); c.panel_body.add_child(row)
	status=c.label("",17); status.size_flags_horizontal=Control.SIZE_EXPAND_FILL; row.add_child(status)
	timing=c.label("",17); timing.autowrap_mode=TextServer.AUTOWRAP_OFF
	timing.add_theme_color_override("font_color",accent); row.add_child(timing)
	progress=ProgressBar.new(); progress.show_percentage=false; progress.custom_minimum_size.y=4
	progress.max_value=length(page); progress.step=.01
	for key in ["background","fill"]:
		var style=StyleBoxFlat.new(); style.bg_color=accent if key=="fill" else Color("42474a")
		progress.add_theme_stylebox_override(key,style)
	c.panel_body.add_child(progress)

func panel(key: String) -> bool:
	if key!="five_refuge_radio": return false
	if not c.actions.gathering: receiver_face()
	else: c.paragraph(content(page,c.public))
	if not c.actions.gathering:
		band=null
		if page=="radio":
			band=Band.new(); band.build(self)
	var start=c.panel_body.get_child_count()
	update_button=null
	if Film.Media.matches(c.public.five_day.codes) and page in ["wire","archive","correction"]:
		c.option("播放本段广播","five_broadcast","video",{"wire":"night","archive":"main","correction":"correction"}[page])
	if page in ["wire","archive"]:
		c.option("复查白天通告" if page=="wire" else "复查有线端通知","five_refuge_radio_page","archive" if page=="wire" else "wire","")
		c.option("逐页查看完整电视通告","five_refuge_radio_page","full","")
	elif page=="radio":
		c.option("收听新通告","five_refuge_radio_page","correction","")
		if not c.actions.gathering: update_button=c.panel_body.get_child(-1) as Button
	elif c.public.five_day.correction_published:
		c.option("复查先前待命记录","five_refuge_radio_page","radio","")
	if c.actions.gathering: return true
	for i in range(start,c.panel_body.get_child_count()):
		var button=c.panel_body.get_child(i) as Button
		if not button: continue
		var icon="play" if button.text.begins_with("播放") else "sound" if button==update_button else "look"
		button.icon=preload("res://scripts/icon_ui.gd").icon(icon)
		button.tooltip_text=""
		button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	update_record_status(c.public)
	c.request("five_refuge_radio","read",page); return true

func update_record_status(view: Dictionary):
	var f=view.five_day
	var latest=f.correction_published and powered(view) if page=="radio" else false
	if is_instance_valid(update_button): update_button.visible=latest; update_button.disabled=not latest
	if not is_instance_valid(status): return
	# Count the host's credited listening, not time spent looking at a menu.
	var receipts=f.world.get("refuge_radio",{}).get("receipts",{})
	var token=c.member_tokens.get(c.game.multiplayer.get_unique_id(),"")
	var record=receipts.get(token,{})
	progress.visible=record.has(page)
	timing.visible=progress.visible
	if progress.visible:
		progress.value=float(record[page])
		timing.text="已收录" if progress.value>=progress.max_value-.01 else "%d / %d 秒"%[floori(progress.value),ceili(progress.max_value)]
	match page:
		"wire": status.text="有线扩音端 · 正在播出" if float(f.wire_finished_at)<0 else "有线扩音端 · 原通知记录"
		"archive": status.text="白天电视通告 · 留存记录"
		"radio":
			if not powered(view): status.text="电池收音机 · 供电中断"
			elif latest: status.text="电池收音机 · 收到新通告"
			elif is_instance_valid(band) and band.watching:
				status.text="守听中   /   距下次报时 %d 秒"%ceili(maxf(0,-Film.correction_offset(f)))
			else: status.text="正式频道仍在守听。关上面板也能在收音机旁听到新消息。"
		"correction": status.text="电池收音机 · 本次通告记录"

static func subtitle_sentence(kind: String,seconds: float,codes: Dictionary) -> String:
	if Film.Media.matches(codes) and kind in ["wire","correction"]:
		var clip="night" if kind=="wire" else "correction"
		# These are the original supplied speech boundaries. Captions never
		# change the shared programme clock or a member's listening receipt.
		for cue in Film.Media.manifest().clips[clip].cues:
			if seconds>=float(cue[0]) and seconds<float(cue[1]): return str(cue[2])
		return ""
	# Old saves retain their original wording and recording.
	if kind=="correction": return Film.text(kind,codes)
	var pieces=Film.text(kind,codes).split("。",false)
	if pieces.is_empty(): return ""
	return pieces[mini(pieces.size()-1,int(clampf(seconds/LENGTH.wire,0,1)*pieces.size()))]+"。"

func layout_subtitle():
	if not is_instance_valid(subtitle): return
	var view=subtitle.get_viewport_rect().size
	var margin=minf(170,maxf(24,view.x*.08))
	subtitle.offset_left=margin; subtitle.offset_right=-margin
	# Recalculate the content height after text/font/width changes. The original
	# fixed 110-pixel box can otherwise overlap or clip a larger wrapped caption.
	subtitle.offset_bottom=subtitle.offset_top+maxf(110,subtitle.get_minimum_size().y)

func visuals():
	var f=c.public.five_day; var s=f.world.get("refuge_radio",{}); var active=f.event=="D5-05" and not s.is_empty()
	if not active and c.modal_key=="five_refuge_radio": c.close_panel()
	speaker.visible=c.public.day>=5; c.targets.five_wired_speaker.collision_layer=4 if active else 0
	subtitle.visible=false
	if not active: return
	if c.modal_key=="five_refuge_radio" and c.panel.visible and not c.paused and not c.failure:
		if is_instance_valid(band): band.update_view()
		if float(c.public.total_time)>=pulse:
			pulse=float(c.public.total_time)+.2
			var reading=band.position_message() if is_instance_valid(band) and c.game.pointer.focused else page
			c.request("five_refuge_radio","pulse",reading)
		update_record_status(c.public)
	else:
		if pulse>0: c.request("five_refuge_radio","stop",""); pulse=0
		var local_id=c.game.multiplayer.get_unique_id(); var programme=float(f.elapsed)-float(s.started)
		var text=""
		if not f.correction_published and programme<length("wire") and nearby(local_id,"five_wired_speaker"):
			var sentence=subtitle_sentence("wire",programme,f.codes)
			if not sentence.is_empty(): text="有线扩音端："+sentence
		elif f.correction_published and powered(c.public) and nearby(local_id,"pipe"):
			var correction_at=Film.correction_offset(f)
			if correction_at<length("correction"):
				var sentence=subtitle_sentence("correction",correction_at,f.codes)
				if not sentence.is_empty(): text="正式频道 "+str(f.codes.frequency)+" · "+Film.correction_time(f.codes)+" · "+str(f.codes.update)+"\n"+sentence
			else: text="电池收音机 · 通告 "+str(f.codes.update)+"已播完，记录仍可复听。"
		elif powered(c.public) and nearby(local_id,"pipe"):
			text="电池收音机 · 正式频道 "+str(f.codes.frequency)+"：撤离尚未启动，请保持联络，继续待命。"
		if not c.panel.visible and not c.paused and not c.failure:
			subtitle.text=text; subtitle.visible=not text.is_empty(); layout_subtitle()

func restore(): sessions={}; band=null; speaker=null; subtitle=null; status=null; timing=null; progress=null; update_button=null; pulse=0

static func valid(s: Variant) -> bool:
	if not s is Dictionary or not s.get("announced") is bool or not s.get("receipts") is Dictionary or s.receipts.size()>128: return false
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
