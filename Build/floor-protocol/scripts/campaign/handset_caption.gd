extends "res://scripts/dialogue/ev_textbox.gd"
## A skin for the live campaign textbox, never a second transcript. Paragraph
## tags shape separate baselines but add zero characters to Ev's reveal clock.
const SPOKEN=preload("res://scripts/campaign/five_day_story_feedback.gd").SPOKEN
const ROUTE=SPOKEN["D4-02/route"][0][1]
# [source second, first character] at breaths in the original recordings.
# The last pair is the end of the take. No copied script, extra player or
# wall clock: changing playback speed, pausing or skipping moves one line.
const WALK_CUES={
	SPOKEN["D1-01/pliers_request"][0][1]:[[0.,0],[5.81,24],[10.47,41],[13.20,53]],
	SPOKEN["D2-04/call"][0][1]:[[0.,0],[4.30,17],[7.22,28],[11.68,45]],
	SPOKEN["D3-01/ask"][0][1]:[[0.,0],[2.75,12],[7.75,30],[12.373,49]],
	SPOKEN["D3-01/hospital"][0][1]:[[0.,0],[5.39,26],[9.31,44],[11.748,57]],
	SPOKEN["D3-02/trolley"][0][1]:[[0.,0],[4.49,17],[9.53,37],[12.16,48]],
	ROUTE:[[0.,0],[3.24,12],[9.40,37],[17.31,62],[21.12,78]],
	SPOKEN["D4-02/pickup"][0][1]:[[0.,0],[2.27,13],[4.08,23]],
	SPOKEN["E-02/train_pa"][0][1]:[[0.,0],[4.18,19],[7.61,33],[11.44,51]]
}
var walk_beat=-1
var receiver=PackedVector2Array([
	Vector2(1,3),Vector2(5,1),Vector2(8,7),Vector2(6,10),Vector2(9,14),
	Vector2(13,17),Vector2(16,15),Vector2(22,18),Vector2(20,22),
	Vector2(15,21),Vector2(9,17),Vector2(4,12),Vector2(1,6),Vector2(1,3)])
var on_line=false
var phrases=PackedStringArray()
var marks=PackedFloat32Array()
var paragraph_starts=PackedInt32Array()
var typeset_width=-1.
var focus_phrase=0
var progress=0.
var next_sample=0
var accent: Color
var footer: HBoxContainer
var track: Control
var walking=false
var walk_dx=0.
var walk_feather: GradientTexture2D

func _ready():
	super()
	# Only the fade changes. Keep the same dark centre under the first
	# and last glyphs even when the backing no longer has wide wings.
	walk_feather=feather.duplicate(true)
	walk_feather.gradient.offsets=PackedFloat32Array([0,.03,.5,.97,1])
	sort_children.connect(func():
		if walk_dx!=0.: align_rows())
	mast.resized.connect(queue_redraw)

# The shaped lines include the unrevealed part of the sentence. The cut,
# type size and advance stay fixed as it prints. Never resize the textbox:
# replies, optical views and calls borrow its unshifted layout.
func walk_rect() -> Rect2:
	var span=minf(size.x,maxf(body.get_content_width(),mast.get_combined_minimum_size().x)+56.)
	return Rect2(roundf((size.x-span)*.5)+walk_dx,0,span,size.y)

func align_rows():
	mast.get_parent().position.x=get_theme_stylebox("panel").get_margin(SIDE_LEFT)+walk_dx

func present(name_tag: String,value: String,token: String="",animate: bool=true,trusted_styles: bool=false):
	if token!=identity or value!=source_text: walk_beat=-1
	super(name_tag,value,token,animate,trusted_styles)

func reveal_length() -> int:
	# The first phrase can be shorter than the 60 cps reveal. A phone
	# raised mid-word must still inherit the original count and deadline.
	return source_text.length() if walk_beat>=0 else super()

func follow_walk(audio):
	if not WALK_CUES.has(source_text) or decorated or on_line: return
	var clip=audio.current_voice
	if str(audio.current.get("id",""))!=identity or not is_instance_valid(clip):
		clear_walk_beat()
		return
	var player=clip.player
	if not is_instance_valid(player):
		clear_walk_beat()
		return
	# Hold the opening phrase while a take loads. A missing recording
	# instead gets the full text, and a finished one retains its last cue.
	if not clip.active:
		if not player.stream: clear_walk_beat()
		return
	var cues=WALK_CUES[source_text]
	var at=0.
	if player.stream:
		if cues[-1][1]!=source_text.length() or absf(player.stream.get_length()-clip.in_point-cues[-1][0])>.08:
			clear_walk_beat()
			return
		at=player.get_playback_position()-clip.in_point
	var index=0
	while index+2<cues.size() and at>=cues[index+1][0]: index+=1
	if walk_beat==index: return
	walk_beat=index
	set_walk_copy(source_text.substr(cues[index][1],cues[index+1][1]-cues[index][1]))

func set_walk_copy(value: String):
	# A shorter run can clamp visible_characters. Count against the shared
	# Ev clock, not the number of characters that fit in the last phrase.
	var count=mini(source_text.length(),int(elapsed*Pace.TEXT_RATE)) if reveal else -1
	row_break=-1
	body.text=escaped(value)
	body.visible_characters=count
	queue_redraw()

func clear_walk_beat():
	if walk_beat<0: return
	walk_beat=-1
	set_walk_copy(source_text)
	measure_band()

func place_walk(active: bool,dx:=0.):
	if not active: clear_walk_beat()
	if walking==active and walk_dx==dx: return
	if walk_dx!=dx:
		walk_dx=dx
		align_rows()
	walking=active
	queue_redraw()

func beside(audio,until: int,left_edge: float) -> bool:
	clear_walk_beat()
	var entry: Dictionary=audio.current
	var reply=entry.get("voice_source","")=="player" and not str(entry.get("community_call","")).is_empty()
	if str(entry.get("id",""))!=identity or decorated or source_text.is_empty() or not (reply or audio.remote_call(entry)):
		leave_handset()
		return false
	var now=Time.get_ticks_msec()
	if not on_line:
		on_line=true
		accent=Color("ffbc85") if reply else Color("97ddc3")
		split_at_stops()
		if not footer:
			footer=HBoxContainer.new()
			footer.mouse_filter=MOUSE_FILTER_IGNORE
			footer.add_theme_constant_override("separation",20)
			mast.get_parent().add_child(footer)
			track=Control.new()
			track.mouse_filter=MOUSE_FILTER_IGNORE
			track.custom_minimum_size.y=14
			track.size_flags_horizontal=SIZE_EXPAND_FILL
			footer.add_child(track)
			track.draw.connect(draw_track)
		hints.reparent(footer,false)
		footer.show()
		progress=0.; focus_phrase=0
		# transcript() precedes audio binding on the very first frame.
		next_sample=now+80 if reveal and elapsed==0 else now
		style_call()
		track.queue_redraw()
	if now>=next_sample:
		next_sample=now+80
		update_progress(audio.current_voice,until,now)

	bottom_limit=0.
	var width=minf(left_edge-48.,610.)
	size=Vector2(width,get_combined_minimum_size().y)
	var height=get_parent().size.y
	var top=minf(height*.56-size.y*.5,height-size.y-34.)
	position=Vector2((left_edge-size.x)*.5,maxf(16.,top)).round()
	return true

func leave_handset():
	if not on_line: return
	on_line=false
	hints.reparent(mast,false)
	footer.hide()
	speaker.get_parent().add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	body.remove_theme_constant_override("paragraph_separation")
	body.add_theme_constant_override("outline_size",4)
	if not decorated:
		var count=body.visible_characters
		body.text=escaped(source_text)
		body.visible_characters=count
	subtitle_style(reply_height>0)
	measure_band()

func reflow():
	if walk_beat>=0: return
	if on_line:
		if source_text==ROUTE and typeset_width!=body.size.x: typeset()
		queue_redraw()
		return
	super()

func subtitle_style(live: bool):
	super(live)
	if on_line: style_call()

func style_call():
	var casing=StyleBoxFlat.new()
	casing.bg_color=Color("040606fa") if dark_backing else Color("111a1bf2")
	casing.set_corner_radius_all(18)
	casing.set_border_width_all(1)
	casing.border_color=Color("91b1ac55")
	casing.shadow_color=Color("02050655"); casing.shadow_size=12
	casing.content_margin_left=25; casing.content_margin_right=19
	casing.content_margin_top=13; casing.content_margin_bottom=12
	add_theme_stylebox_override("panel",casing)
	var name_inset=StyleBoxEmpty.new()
	name_inset.content_margin_left=34
	speaker.get_parent().add_theme_stylebox_override("panel",name_inset)
	speaker.add_theme_color_override("font_color",accent)
	speaker.add_theme_font_size_override("font_size",21+roundi((letter_size-25)*.6))
	hints.add_theme_font_size_override("font_size",16+roundi((letter_size-25)*.4))
	mast.size_flags_horizontal=SIZE_SHRINK_BEGIN
	mast.get_parent().add_theme_constant_override("separation",9)
	body.add_theme_constant_override("outline_size",0)
	body.add_theme_constant_override("paragraph_separation",5)
	body.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
	typeset()

func split_at_stops():
	phrases.clear()
	# Raising a phone mid-call keeps the same beat, now highlighted amid
	# the complete transcript. Only the presentation changes.
	var cues=WALK_CUES.get(source_text,[])
	if not cues.is_empty() and cues[-1][1]==source_text.length():
		marks=PackedFloat32Array([0.])
		for i in cues.size()-1:
			phrases.append(source_text.substr(cues[i][1],cues[i+1][1]-cues[i][1]))
			marks.append(cues[i+1][0]/cues[-1][0])
		return
	var start=0
	for i in source_text.length():
		if i+1<source_text.length() and (source_text[i] not in "。；！？" or source_text[i+1] in "」』”’！？…"): continue
		var sentence=source_text.substr(start,i-start+1)
		if not phrases.is_empty() and phrases[-1].length()+sentence.length()<=24:
			phrases[-1]+=sentence
		else:
			phrases.append(sentence)
		start=i+1
	marks=PackedFloat32Array([0.])
	var used=0
	for phrase in phrases:
		used+=phrase.length()
		marks.append(float(used)/source_text.length())

func route_take() -> bool:
	return source_text==ROUTE and source_text.length()==78 and phrases.size()==4

# Soft wraps in the four sentences of the patrol notice. The natural 11-cell
# setting stranded “开。” and “收回。”; at 13 cells “才到。” sat on its own.
# Keep the characters and the four transport cues independent of these rows.
func route_rows() -> Array:
	if not route_take(): return []
	var columns=floori(typeset_width/letter_size)
	if columns>=25 or columns<9: return []
	if columns>=13: return [[],[13],[12],[7] if columns<16 else []]
	if columns>=11: return [[7],[9,19],[9,20],[7]]
	return [[7],[9,16],[9,16],[7]]

func typeset():
	typeset_width=body.size.x
	var rows=route_rows()
	paragraph_starts=PackedInt32Array([0])
	var count=body.visible_characters
	if row_break>0 and count>row_break: count-=1
	row_break=-1
	var markup=""
	for i in phrases.size():
		var tint="#fffdf5" if i==focus_phrase else ("#c8d1d0" if dark_backing else "#a3b3b1")
		var ends=rows[i] if not rows.is_empty() else []
		ends.append(phrases[i].length())
		var start=0
		for end in ends:
			markup+="[p][color="+tint+"]"+escaped(phrases[i].substr(start,end-start))+"[/color][/p]"
			start=end
		paragraph_starts.append(paragraph_starts[-1]+ends.size())
	body.text=markup
	body.visible_characters=count
	queue_redraw()

func update_progress(clip,until: int,now: int):
	# Missing recordings use the text-only reading window. A pending load
	# stays at its start; neither case starts or seeks any audio.
	var amount=1.-float(until-now)/Pace.caption_ms(source_text.length())
	if is_instance_valid(clip):
		var player=clip.player
		if is_instance_valid(player) and player.stream:
			var duration=player.stream.get_length()-clip.in_point
			if not clip.active: amount=1.
			elif duration>0.: amount=(player.get_playback_position()-clip.in_point)/duration
		elif clip.active: amount=0.
	amount=clampf(amount,0.,1.)
	if is_equal_approx(amount,progress): return
	progress=amount
	var index=0
	while index+1<phrases.size() and progress>=marks[index+1]: index+=1
	if index!=focus_phrase:
		focus_phrase=index
		typeset()
	track.queue_redraw()

func draw_track():
	var y=roundf(track.size.y*.5)
	for i in phrases.size():
		var x0=marks[i]*track.size.x
		var x1=marks[i+1]*track.size.x-(5. if i+1<phrases.size() else 0.)
		if x1<=x0: continue
		var end=lerpf(x0,x1,clampf(inverse_lerp(marks[i],marks[i+1],progress),0.,1.))
		track.draw_line(Vector2(x0,y),Vector2(x1,y),Color("475755"),3.)
		if end>x0: track.draw_line(Vector2(x0,y),Vector2(end,y),accent,3.)

func _draw():
	if walking and not on_line and bottom_limit>0. and reply_height<=0.:
		if dark_backing: draw_rect(walk_rect(),Color("040606f7"))
		else: draw_texture_rect(walk_feather,walk_rect(),false)
		return
	if not on_line:
		super()
		return
	var origin=mast.get_parent().position
	var handset=Transform2D(0.,origin+Vector2(0,roundf((mast.size.y-23)*.5)))
	draw_polyline(handset*receiver,accent,2.6,true)
	if phrases.size()<2 or body.get_paragraph_count()!=paragraph_starts[-1]: return
	var y=origin.y+body.position.y
	var span=focus_span()
	draw_line(Vector2(12,y+span.x+6),Vector2(12,y+span.y-8),accent,3.)

func focus_span() -> Vector2:
	var first=paragraph_starts[focus_phrase]
	var after=paragraph_starts[focus_phrase+1]
	return Vector2(body.get_paragraph_offset(first),body.get_paragraph_offset(after) if after<body.get_paragraph_count() else body.get_content_height())
