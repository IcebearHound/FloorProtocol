extends VBoxContainer
## The desk is local and read-only. Its two positions refer to actual
## evidence keys or individual logged lines, never unissued quest data.
const Index=preload("res://scripts/campaign/record_index.gd")
const Trace=preload("res://scripts/campaign/return_signal.gd")
const Art=preload("res://scripts/campaign/record_media.gd")
const Exchange=preload("res://scripts/campaign/night_recordings.gd")
var recorder: AudioStreamPlayer
const Voice=preload("res://scripts/dialogue/qwen_voice.gd")
const Ink=preload("res://scripts/registry_skin.gd")
const Horror=preload("res://scripts/horror_typography.gd")
const AMBER=Color("f7b47d")
const GREEN=Color("95d6c3")
const PAGE=6
var apps
var c
var state: Dictionary
var book=Index.new()
var mode=""
var selected=""
var fixed=""
var zoom=""
var samples={}
var track=""
var voice
var captures={}
var voice_art: Control
var voice_key: Button
var on_air=false
var developed=false

func setup(owner_apps,history: bool):
	name="RecordDesk"
	apps=owner_apps; c=apps.c
	size_flags_horizontal=SIZE_EXPAND_FILL
	add_theme_constant_override("separation",16)
	book.collect(c)
	# The photo and the pink slip were both at counter 204. Never show
	# either for a skipped clue or the later photo before Lin sends it.
	if book.rows.has("fact:five_factory_window"):
		var originals=preload("res://scripts/campaign/visit_view.gd")
		book.rows["fact:five_factory_window"].frame=originals.Memo
		if book.rows.has("fact:five_visit_line"):
			book.rows["fact:five_visit_line"].frame=originals.Picture
	# After a physical handoff use the actual frame from the transfer
	# desk. Keep the observer's original discovery photo on F.
	if not c.active and book.rows.has("fact:morning_return") and is_instance_valid(c.facility_story):
		var photo=c.facility_story.manifest_frame()
		if photo:
			var record=book.rows["fact:morning_return"]
			record.frame=photo
			record.source="转运名单  ·  配餐口定格"
			record.reel.kind="转运照"
	state=apps.record_state
	mode="facts" if not history else "activity" if state.get("activity",false) else "speech"
	if history and book.reels[mode].is_empty(): mode="speech" if mode=="activity" else "activity"
	var compare=apps.record_target.begins_with(Index.COMPARE)
	var target=Index.normalize(apps.record_target.trim_prefix(Index.COMPARE))
	apps.record_target=""
	# An explicit notification, zoom or pinned comparison always wins.
	if target.is_empty() and not history and not c.active and not state.has(mode) and is_instance_valid(c.game.local_player) and c.game.world.depth:
		var zone=c.game.world.depth.enclosure(c.game.state,c.game.local_player)
		if not zone.is_empty():
			target="fact:measure:print:"+zone if book.rows.has("fact:measure:print:"+zone) else "fact:measure:"+zone
	if book.rows.has(target) and history==(book.rows[target].reel.mode!="facts"):
		mode=book.rows[target].reel.mode
		state[mode]=target
		state.erase("zoom")
		state.activity=mode=="activity"
		if compare and not history:
			state.pin=book.counterpart(target)
	select_mode()
	render()

func select_mode():
	var list=book.reels[mode]
	selected=state.get(mode,"")
	if not book.rows.has(selected) or book.rows[selected].reel.mode!=mode:
		selected="" if list.is_empty() else list[0]
	fixed=state.get("pin","")
	if not book.rows.has(fixed): fixed=""
	if selected==fixed and not selected.is_empty():
		if list.size()>1: selected=list[1] if list[0]==fixed else list[0]
		else: fixed=""
	zoom=state.get("zoom","") if state.get("zoom","") in [selected,fixed] else ""

func control(parent: Control,id: String,label: String,fn: Callable,width=0) -> Button:
	var b=apps.action(parent,label,fn)
	b.name=id; b.clip_text=true; b.autowrap_mode=TextServer.AUTOWRAP_OFF
	if width>0:
		b.custom_minimum_size.x=width; b.size_flags_horizontal=SIZE_FILL
	b.custom_minimum_size.y=48
	return b

func hint(parent: Control,label: String,px: int,color: Color=Ink.MUTED) -> Label:
	var node=apps.text(parent,label,px,color)
	node.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	return node

func change(id: String):
	if id==fixed: fixed=""
	selected=id; zoom=""
	render()

func wind(dir: int):
	var list=book.reels[mode]
	if list.size()<2: return
	var index=list.find(book.rows[selected].reel.ids[0])
	for i in range(1,list.size()+1):
		var other=list[posmod(index+i*dir,list.size())]
		if other!=fixed:
			change(other); return

func line_step(dir: int):
	if book.rows[selected].reel.ids.size()<=1: wind(dir)
	else: change(book.neighbor(selected,dir))

func pin():
	if not fixed.is_empty():
		fixed=""; zoom=""; render(); return
	if book.rows[selected].has("insert"):
		fixed=book.rows[selected].insert; zoom=""; render(); return
	var list=book.reels[mode]
	if list.size()<2: return
	fixed=selected
	var partner=Index.Negative.partner(book,fixed)
	if not partner.is_empty():
		change(partner)
		return
	var source=book.counterpart(selected)
	if not source.is_empty(): change(source)
	else: wind(1)

func toggle_zoom(id: String):
	zoom="" if zoom==id else id
	render()

func filter():
	mode="speech" if mode=="activity" else "activity"
	state.activity=mode=="activity"; state.erase("zoom")
	select_mode(); render()

func _input(event):
	if not is_visible_in_tree() or c.paused or c.failure or not c.game.pointer.owns_focus() or c.modal_key!="handbook" or c.handbook.page!="records": return
	if not event is InputEventKey or not event.pressed or event.echo or event.alt_pressed or event.is_command_or_control_pressed(): return
	if selected.is_empty(): return
	var key=event.physical_keycode if event.physical_keycode else event.keycode
	if not zoom.is_empty():
		if key not in [KEY_F,KEY_ESCAPE]: return
		toggle_zoom(zoom)
	else:
		match key:
			KEY_Q: pin()
			KEY_LEFT: line_step(-1)
			KEY_RIGHT: line_step(1)
			KEY_A: wind(-1)
			KEY_D: wind(1)
			KEY_R:
				if not samples.has(selected): return
				samples[selected].button.pressed.emit()
			KEY_F:
				if not captures.get(selected): return
				toggle_zoom(selected)
			_: return
	get_viewport().set_input_as_handled()

func render():
	stop_audio()
	set_process(false)
	samples.clear()
	for child in get_children():
		if child==voice: continue
		remove_child(child); child.queue_free()
	state[mode]=selected; state.pin=fixed; state.zoom=zoom
	if fixed.is_empty() or selected.is_empty() or book.rows[selected].fact not in Index.Negative.FRAMES:
		state.erase("negative")
	if selected.is_empty():
		var center=VBoxContainer.new()
		center.custom_minimum_size.y=456
		center.alignment=BoxContainer.ALIGNMENT_CENTER
		center.add_theme_constant_override("separation",15)
		add_child(center)
		var icon=TextureRect.new()
		icon.texture=apps.Glass.glyph("records" if mode=="facts" else "talk")
		icon.modulate=apps.ACCENT
		icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size.y=68
		center.add_child(icon)
		var note=hint(center,"还没有留下线索" if mode=="facts" else "还没有对话记录",24,apps.INK)
		note.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		var tip="核验过的线索会收在这里，可以并排对照。" if mode=="facts" else "与邻居交谈或通话后，可以在这里回看原话。"
		hint(center,tip,17,apps.MUTED).horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		var next=apps.action(center,"查看"+apps.phone.app_title("tasks"),apps.phone.open.bind("tasks"),"tasks")
		next.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
		next.custom_minimum_size=Vector2(194,48); next.theme_type_variation=&"PhonePrimary"
		return
	for id in captures.keys():
		if id not in [selected,fixed]: captures.erase(id)
	if not zoom.is_empty() and picture(zoom):
		var large=Art.new(); add_child(large)
		large.prepare(c,book.rows[zoom],picture(zoom)); large.custom_minimum_size.y=570
		var bottom=apps.row(self)
		hint(bottom,book.rows[zoom].source,20,Ink.INK)
		control(bottom,"FoldPhoto","F    收起原件" if book.rows[zoom].entry.has("cutting") else "F    收起小票" if book.rows[zoom].fact.begins_with("carbon:") else "F    收起照片",toggle_zoom.bind(zoom),174)
		return
	var rack=selected in book.work_orders and fixed.is_empty()
	if rack: device_copies()
	else:
		var main=apps.row(self); main.add_theme_constant_override("separation",24)
		if not fixed.is_empty(): exhibit(main,fixed,true)
		exhibit(main,selected,false)
	var tools=apps.row(self)
	if rack and picture(selected): control(tools,"RightPhoto","F    查看现场",toggle_zoom.bind(selected),168)
	if mode!="facts" and not book.reels.activity.is_empty() and not book.reels.speech.is_empty():
		control(tools,"HistorySwitch","听对话" if mode=="activity" else "看行动记录",filter,150)
	var list=book.reels[mode]
	var i=list.find(book.rows[selected].reel.ids[0])
	var title={"facts":"线索","speech":"交谈","activity":"行动"}[mode]
	hint(tools,"A  /  D    选检修端    ·    "+book.rows[selected].source if rack else "%s    %02d / %02d"%[title,i+1,list.size()],18)
	var insert_id=book.rows[selected].get("insert","")
	if list.size()>1 or not fixed.is_empty() or not insert_id.is_empty():
		var action="结束对照" if not fixed.is_empty() else "并排对照"
		if fixed.is_empty():
			var row=book.rows[selected]
			var other=book.counterpart(selected)
			if insert_id==Index.WITNESS: action="对照甲片"
			elif insert_id==Index.REPAIR_LETTER: action="对照回信"
			elif not Index.Negative.partner(book,selected).is_empty(): action="对照夹影"
			elif other.begins_with("fact:five_"):
				var name_on_file=str(book.rows[other].reel.title)
				if name_on_file.length()<=5: action="对照"+name_on_file
			elif row.get("paired","")=="fact:morning_list": action="对照早餐名单"
			elif other.begins_with("fact:measure:print:"): action="对照规程"
			elif row.fact.begins_with("measure:print:") and not other.is_empty(): action="对照现场"
			elif other=="fact:measure:rollcall": action="对照复秤"
			elif other=="fact:measure:carbon": action="对照底联"
			elif row.entry.has("cutting"):
				match other:
					"fact:measure:stub": action="对照存根"
					"fact:measure:patchlog": action="对照转接单"
					"fact:measure:voucher": action="对照夜餐券"
					"fact:measure:meal": action="对照晚报"
					"fact:measure:pipe": action="对照标高"
					"fact:measure:personnel": action="对照人事科"
					"fact:measure:asbuilt": action="对照原图"
					"fact:measure:asbuilt_recall": action="对照复拍"
			elif row.has("frame"):
				match other:
					"fact:morning_bowl": action="对照碗底"
					"fact:morning_stub": action="对照餐票存根"
		var compare=control(tools,"PinRecord","Q    "+action,pin,184)
		compare.theme_type_variation=&"PhonePrimary"
	if not rack or list.size()!=book.work_orders.size(): rail(list,i)
	on_air=false
	if not samples.is_empty():
		sync_priority()
		set_process(true)

func picture(id: String) -> Texture2D:
	if id==Index.REPAIR_LETTER: return null
	if not captures.has(id):
		var key=book.rows[id].fact
		if book.rows[id].entry.has("cutting"):
			captures[id]=Art.cutting(book.rows[id].entry.cutting)
		elif book.rows[id].has("plate"):
			captures[id]=load("res://assets/cast_detail/registry/"+book.rows[id].plate+".res")
		elif key.begins_with("carbon:"):
			var carbon=preload("res://scripts/campaign/carbon_ticket.gd")
			var site=key.trim_prefix(carbon.NAME)
			captures[id]=carbon.print_for(site) if carbon.SITES.has(site) else null
		elif key=="five_group_camera":
			captures[id]=null # Reopen the archived clip, never the monitor owner's desktop.
		elif book.rows[id].entry.has("registration"):
			captures[id]=c.game.field_devices.seal.projection.source.texture
		else:
			captures[id]=c.services.photo(key)
			if not captures[id]: captures[id]=book.rows[id].get("frame")
	return captures[id]

func exhibit(host: Control,id: String,held: bool):
	var row=book.rows[id]
	var reel=row.reel
	var pair=not fixed.is_empty()
	var sheet=VBoxContainer.new() if pair else HBoxContainer.new()
	sheet.name="PinnedRecord" if held else "CurrentRecord"
	sheet.size_flags_horizontal=SIZE_EXPAND_FILL
	sheet.add_theme_constant_override("separation",12 if pair else 34)
	host.add_child(sheet)
	var media=Trace.new() if has_trace(row) else Art.new()
	sheet.add_child(media)
	var original=reel.kind=="底带" or row.fact in Index.ORIGINALS or row.fact in Index.MARKS or row.has("frame")
	if media is Trace:
		media.setup(c,row.entry)
	else:
		media.prepare(c,row,null if original and not row.has("plate") else picture(id))
	media.custom_minimum_size.y=264 if pair else 456
	media.size_flags_stretch_ratio=1.48
	if pair: Index.Negative.develop(self,media,held)
	var lines=VBoxContainer.new()
	lines.add_theme_constant_override("separation",10 if pair else 16)
	lines.size_flags_horizontal=SIZE_EXPAND_FILL
	sheet.add_child(lines)
	var head=apps.row(lines)
	var day="DAY %02d"%reel.day if reel.day else "SAFE-07"
	var mark="    /    ".join([day,reel.kind])
	if held: mark="已固定    /    "+mark
	var band=hint(head,mark,17,GREEN if held else AMBER)
	band.name="SourceMark"
	if reel.ids.size()>1:
		var position=hint(head,"%02d  /  %02d"%[reel.ids.find(id)+1,reel.ids.size()],17)
		position.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	var title=hint(lines,"自称"+row.source if reel.kind=="来电" and row.source=="社区值班员" else row.source,24 if pair else 29,Ink.INK)
	title.name="Speaker"
	if row.fact.begins_with("resident_") or int(row.entry.get("person",-1)) in range(6): title.text=reel.title+"   /   "+title.text
	var text=hint(lines,str(row.entry.text),21 if pair else 24,Ink.INK)
	text.name="Words"; text.size_flags_vertical=SIZE_EXPAND_FILL
	if pair: text.vertical_alignment=VERTICAL_ALIGNMENT_TOP
	text.custom_minimum_size.y=84 if pair else 140
	text.add_theme_constant_override("line_spacing",5)
	if row.fact.begins_with("rule:"): Horror.apply(text); Horror.apply(title)
	var buttons=apps.row(lines)
	var prefix="Left" if held else "Right"
	if picture(id):
		var photo_text="放大底片" if row.has("plate") else "放大小票" if row.fact.begins_with("carbon:") else "查看现场" if original or media is Trace else "放大照片"
		if row.entry.has("cutting"): photo_text="放大原件"
		elif row.has("frame") and picture(id)==row.frame:
			photo_text={"five_factory_window":"放大留言","five_visit_line":"放大合照"}.get(row.fact,"放大定格")
		control(buttons,prefix+"Photo",photo_text if held else "F    "+photo_text,toggle_zoom.bind(id))
	if not held and book.quotes.has(row.fact):
		control(buttons,"FindQuote","找到原话",open_quote.bind(book.quotes[row.fact]))
	if c.active and c.five_day.enabled():
		var f=c.public.five_day
		if row.fact=="five_tv_baseline" and f.world.has("broadcast"):
			control(buttons,prefix+"Original","查看通告",c.five_day.tv.open_record)
		elif row.fact=="five_group_camera" and not f.world.get("group_visit",{}).get("frames",[]).is_empty():
			control(buttons,prefix+"Original","回看录像",c.five_day.group_visit.open_replay.bind("phone"))
		elif row.fact=="five_blueprint" and f.items.get("blueprint",false):
			control(buttons,prefix+"Original","展开图纸",c.five_day.underground.open_archive)
	if reel.ids.size()>1 and not held:
		control(buttons,"PrevLine","←  上一句" if mode=="speech" else "←  上一条",line_step.bind(-1))
		control(buttons,"NextLine","下一句  →" if mode=="speech" else "下一条  →",line_step.bind(1))
	if (media is Art and media.broadcast!="") or replayable(id):
		var b=control(buttons,prefix+"Play","听原声" if held else "R    听原声",play.bind(id))
		b.add_theme_color_override("font_color",GREEN)
		samples[id]={"button":b,"media":media,"label":b.text}
	if buttons.get_child_count()==0: buttons.hide()

func open_quote(id: String):
	# Keep the actual still or footage in view while hearing a witness.
	if book.rows[selected].reel.kind in ["照片","录像"]: state.pin=selected
	apps.record_target=id
	apps.phone.open("dialogue",false)

func rail(list: Array,index: int):
	var strip=apps.row(self)
	strip.name="ReelStrip"; strip.add_theme_constant_override("separation",10)
	var first=clampi(index-2,0,maxi(0,list.size()-PAGE))
	for dir in [-1,1]:
		if list.size()>1:
			var key=control(strip,"PrevReel" if dir<0 else "NextReel","‹  A" if dir<0 else "D  ›",wind.bind(dir),68)
			key.accessibility_name="上一份" if dir<0 else "下一份"
		if dir>0: break
		for n in range(first,mini(list.size(),first+PAGE)):
			var id=list[n]
			var reel=book.rows[id].reel
			var hot=n==index
			var pinned=fixed in reel.ids
			var b=control(strip,"Reel"+str(n),"",change.bind(id))
			b.custom_minimum_size.y=102; b.set_meta("record_id",id)
			var tint=GREEN if pinned else AMBER if hot else Ink.MUTED
			b.add_theme_stylebox_override("normal",apps.Glass.style("selected" if hot else "panel",8))
			var box=VBoxContainer.new(); b.add_child(box)
			box.mouse_filter=MOUSE_FILTER_IGNORE
			box.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
			box.offset_left=14; box.offset_right=-9; box.offset_top=10
			var type="固定" if pinned else reel.kind
			var day="D%02d"%reel.day if reel.day else "07"
			var meta=hint(box,day+"   "+type+("   ×%d"%reel.ids.size() if reel.ids.size()>1 else ""),16,tint)
			meta.autowrap_mode=TextServer.AUTOWRAP_OFF; meta.clip_text=true
			var subtitle=str(book.rows[id].entry.text) if mode=="activity" else reel.title.get_slice(" · ",0)
			var label=hint(box,subtitle,19,Ink.INK)
			label.autowrap_mode=TextServer.AUTOWRAP_OFF; label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
			label.clip_text=true
			b.accessibility_name=day+"  "+reel.kind+"  "+reel.title
			b.tooltip_text=b.accessibility_name
			var scale=Control.new(); box.add_child(scale); scale.mouse_filter=MOUSE_FILTER_IGNORE
			scale.custom_minimum_size.y=21
			scale.draw.connect(draw_ticks.bind(scale,reel,tint))

func draw_ticks(canvas: Control,reel: Dictionary,tint: Color):
	var count=reel.ids.size()
	var stride=canvas.size.x/count
	for i in count:
		var active=reel.ids[i] in [selected,fixed]
		canvas.draw_rect(Rect2(i*stride,5,maxf(1,stride-3),6 if active else 3),tint if active else Color(tint,.42))

func device_copies():
	# The panel mirrors installed knobs and acquired codes. Only a key
	# pressed at the physical console can send a digit or change a setting.
	var copies=GridContainer.new(); add_child(copies)
	copies.columns=mini(3,book.work_orders.size())
	copies.add_theme_constant_override("h_separation",16)
	copies.add_theme_constant_override("v_separation",16)
	for id in book.work_orders:
		var row=book.rows[id]
		var number=int(row.fact.get_slice(":",1))
		var job=c.game.state.orders[number]
		var b=control(copies,"ConsoleCopy"+str(number),"",change.bind(id))
		b.custom_minimum_size.y=232
		b.accessibility_name=row.source+"  "+row.entry.text
		var selected_copy=id==selected
		var tint=GREEN if job.done else AMBER
		var surface=StyleBoxFlat.new()
		surface.bg_color=Color("252b2c"); surface.set_corner_radius_all(8)
		surface.set_border_width_all(2 if selected_copy else 1)
		surface.border_color=AMBER if selected_copy else Color("454849")
		b.add_theme_stylebox_override("normal",surface)
		var copy=VBoxContainer.new()
		b.add_child(copy); copy.mouse_filter=MOUSE_FILTER_IGNORE
		copy.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		copy.offset_top=16; copy.offset_bottom=-14; copy.offset_left=20; copy.offset_right=-20
		copy.add_theme_constant_override("separation",10)
		var top=apps.row(copy); top.mouse_filter=MOUSE_FILTER_IGNORE
		hint(top,"%02d   %s"%[number+1,row.source],22,Ink.INK)
		var room=hint(top,c.game.orders.ROOMS[number],18,tint)
		room.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		var value=hint(copy,str(row.entry.text).get_slice("\n",0),23 if number%2 else 29,tint)
		value.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; value.custom_minimum_size.y=56
		value.add_theme_stylebox_override("normal",apps.Glass.style("field",3))
		var knobs=Control.new(); copy.add_child(knobs); knobs.custom_minimum_size.y=86
		knobs.mouse_filter=MOUSE_FILTER_IGNORE
		knobs.draw.connect(draw_knobs.bind(knobs,job,number%2==1))

func draw_knobs(face: Control,job: Dictionary,rotary: bool):
	for n in 3:
		var at=Vector2(face.size.x*(n+.5)/3.,33)
		var done=job.done or job.step>n
		var value=int(job.values[n]) if rotary else int(done)
		face.draw_circle(at+Vector2(0,4),26,Color("111519"),true,-1,true)
		var tint=Color("79ad92") if done else Color("535e58")
		for tick in 4:
			var normal=Vector2.UP.rotated(tick*PI*.5)
			face.draw_line(at+normal*28,at+normal*31,Ink.MUTED,2,true)
		face.draw_circle(at,23,tint.darkened(.3),true,-1,true)
		face.draw_circle(at-Vector2(0,2),21,tint,true,-1,true)
		face.draw_arc(at-Vector2(0,2),20,PI*1.11,PI*1.62,16,tint.lightened(.44),1.5,true)
		var axis=Vector2.UP.rotated(value*PI*.5)
		face.draw_line(at+axis*6,at+axis*20,Color("dcd7ad"),4,true)
		var caption="%s  %d"%["ABC"[n],value] if rotary else str(n+1)
		face.draw_string(Ink.BODY,at+Vector2(-40,51),caption,HORIZONTAL_ALIGNMENT_CENTER,80,17,Ink.INK)

func has_trace(row: Dictionary) -> bool:
	return row.fact==Trace.KEY and Trace.valid_offsets(row.entry.get("offsets"))

func voice_row(id: String) -> Dictionary:
	var row=book.rows[id]
	if row.reel.kind=="电话" and book.quotes.has(row.fact):
		return book.rows[book.quotes[row.fact]]
	return row

func replayable(id: String) -> bool:
	if has_trace(book.rows[id]): return true
	var row=voice_row(id)
	if Exchange.has_fact(c.public.get("five_day",{}),row.fact): return true
	if row.reel.mode!="speech" or id.begins_with("facility:"): return false
	if int(row.entry.get("actor",0)) not in [0,c.game.multiplayer.get_unique_id()]: return false
	var clip=Voice.lookup(str(row.entry.speaker),str(row.entry.text))
	return Voice.playable(clip)

func local_priority() -> bool:
	if not c.active or c.public.get("five_day",{}).get("event","") not in ["D5-05","D5-06","D5-07","E-01"]: return false
	var output=c.five_day.media
	return output.section in ["wire","correction","dawn"] and is_instance_valid(output.speech) and output.speech.playing

func sync_priority():
	var priority=local_priority()
	if priority==on_air: return
	on_air=priority
	if priority and not track.is_empty(): stop_audio()
	for sample in samples.values():
		sample.button.disabled=priority
		sample.button.text="现场播出中" if priority else sample.label

func play(id: String):
	if local_priority(): return
	var same=track==id
	stop_audio()
	if same or not is_visible_in_tree() or c.paused or c.failure: return
	var entry=voice_row(id).entry
	var art=samples[id].media
	if has_trace(book.rows[id]):
		samples[id].media.begin()
	elif art.broadcast!="" or Exchange.has_fact(c.public.get("five_day",{}),book.rows[id].fact):
		if not is_instance_valid(recorder):
			recorder=AudioStreamPlayer.new(); recorder.bus="Voice"; add_child(recorder)
		if art.broadcast!="":
			# Local playback never seeks the shared programme or earns a receipt.
			recorder.stream=load(Art.Film.audio(art.broadcast))
		else:
			recorder.stream=Exchange.replay(c.public.five_day,book.rows[id].fact)
		recorder.play()
	else:
		if not is_instance_valid(voice):
			voice=Voice.new(); add_child(voice)
		if not voice.play_line(str(entry.speaker),str(entry.text)): return
	track=id; voice_key=samples[id].button; voice_art=samples[id].media
	voice_key.text="停止"
	set_process(true)

func _exit_tree():
	stop_audio()

func stop_audio():
	if is_instance_valid(recorder): recorder.stop()
	if is_instance_valid(voice_art) and voice_art is Art and voice_art.broadcast!="":
		voice_art.listen(-1.)
	if is_instance_valid(voice_art) and voice_art is Trace: voice_art.stop()
	elif is_instance_valid(voice): voice.stop()
	if is_instance_valid(voice_key) and samples.has(track): voice_key.text=samples[track].label
	voice_key=null; voice_art=null; track=""

func _process(delta):
	if not is_visible_in_tree() or c.paused or c.failure or not c.game.pointer.focused:
		if not track.is_empty(): stop_audio()
		return
	sync_priority()
	if track.is_empty(): return
	if voice_art is Trace:
		if not voice_art.active: stop_audio()
		return
	if is_instance_valid(recorder) and (voice_art.broadcast!="" or Exchange.has_fact(c.public.get("five_day",{}),book.rows[track].fact)):
		if not recorder.playing: stop_audio()
		elif voice_art.broadcast!="": voice_art.listen(recorder.get_playback_position())
		return
	if not voice.active:
		stop_audio(); return
	if voice.player.playing:
		voice_art.rotation_phase+=delta*2.3
