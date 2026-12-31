extends Button
## A contact print is still one native focusable action. Its cover uses the
## saved frame / original artwork, never a substitute or a new camera capture.
const Ink=preload("res://scripts/registry_skin.gd")
const Plan=preload("res://scripts/campaign/five_day_blueprint.gd")
const Screen=preload("res://scripts/campaign/five_day_broadcast_screen.gd")
const ICE=Color("9ad7cb")
const AMBER=Color("ffba82")
const BLACK=Color("0c1114")
var cover: Control
var still: Texture2D
var paired=false
var identified=false
var active=false
var stamp=""
var film: Control

func setup(id: String,title: String,height: int,priority: bool=false):
	name=id; text=title; active=priority
	mouse_default_cursor_shape=CURSOR_POINTING_HAND
	size_flags_horizontal=SIZE_EXPAND_FILL
	alignment=HORIZONTAL_ALIGNMENT_LEFT; clip_text=true
	custom_minimum_size=Vector2(0,height+54)
	add_theme_font_override("font",Ink.BODY)
	add_theme_font_size_override("font_size",18)
	for state in ["normal","pressed","hover","hover_pressed","focus"]:
		var style=StyleBoxFlat.new()
		var hot=state!="normal"
		style.bg_color=Color("392d26") if hot or active else Color("202327")
		style.border_color=AMBER if hot or active else Color("414443")
		style.set_border_width_all(2 if hot or active else 1)
		if state=="focus": style.draw_center=false
		style.content_margin_left=17; style.content_margin_top=height
		style.content_margin_bottom=0; style.content_margin_right=35
		add_theme_stylebox_override(state,style)
		add_theme_color_override("font_"+state+"_color",AMBER if hot or active else Ink.INK)
	cover=Control.new(); add_child(cover)
	cover.mouse_filter=MOUSE_FILTER_IGNORE; cover.clip_contents=true
	cover.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	cover.offset_left=3; cover.offset_right=-3; cover.offset_top=3; cover.offset_bottom=height
	cover.draw.connect(print_cover)
	cover.resized.connect(layout_cover)

func recording(saved: Dictionary,day: bool):
	stamp="早晨" if day else "深夜"
	paired=saved.get("pair",[]).size()==2
	identified=day and saved.get("scan",[]).size()==2
	still=recorded_frame(saved)

static func recorded_frame(saved: Dictionary) -> Texture2D:
	var frames=saved.get("frames",[])
	var take=preload("res://scripts/campaign/porch_motion.gd").selected(saved)
	var frame=preload("res://scripts/campaign/porch_motion.gd").exposure(frames,take)
	if not frame: return null
	return ImageTexture.create_from_image(frame)

func broadcast(codes: Dictionary):
	film=Screen.new()
	cover.add_child(film); film.size=Vector2(1024,768)
	film.present(0,codes,false)
	layout_cover()

func blueprint():
	still=plan_print()

static func plan_print() -> Texture2D:
	var svg='<svg xmlns="http://www.w3.org/2000/svg" width="570" height="396" viewBox="0 0 190 132"><g fill="none" stroke="#c5e2ef" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">'+Plan.HATCH_VIEW_MARKS+'</g></svg>'
	var page=Image.new()
	return ImageTexture.create_from_image(page) if page.load_svg_from_string(svg)==OK else null

func layout_cover():
	if is_instance_valid(film):
		# The original art occupies the top 550 px, above its subtitle band.
		var k=minf(cover.size.x/1024.,cover.size.y/550.)
		film.scale=Vector2.ONE*k
		film.position=(cover.size-Vector2(1024,550)*k)*.5
	cover.queue_redraw()

func label_at(where: Vector2,s: String,tint: Color):
	var width=Ink.BODY.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x+22
	cover.draw_rect(Rect2(where,Vector2(width,32)),Color(BLACK,.87))
	cover.draw_string(Ink.BODY,where+Vector2(11,22),s,HORIZONTAL_ALIGNMENT_LEFT,-1,16,tint)

func print_cover():
	var area=cover.size
	var mid=area*.5
	var rect=Rect2(Vector2.ZERO,area)
	cover.draw_rect(rect,BLACK)
	if name=="StoryArchiveBroadcast": return
	if name=="StoryArchiveMedical":
		var paper=Vector2(1.5,1)*minf(area.y*.88,area.x*.60)
		cover.draw_set_transform(mid,-.053)
		cover.draw_rect(Rect2(-paper*.5+Vector2(5,7),paper),Color("050709"))
		cover.draw_texture_rect(still,Rect2(-paper*.5,paper),false,Color("e7e3d7"))
		var seal=Vector2(-paper.x*.431,-paper.y*.425)
		for axis in [Vector2.RIGHT,Vector2.DOWN]:
			cover.draw_line(seal-axis*paper.y*.046,seal+axis*paper.y*.046,Color("ab4b3e"),paper.y*.032,true)
		cover.draw_set_transform(Vector2.ZERO,0)
		return
	if name=="StoryArchiveBlueprint":
		cover.draw_rect(rect,Color("1b3850"))
		for i in range(0,int(area.x),20): cover.draw_line(Vector2(i,0),Vector2(i,area.y),Color("a4c8f61d"))
		for i in range(0,int(area.y),20): cover.draw_line(Vector2(0,i),Vector2(area.x,i),Color("a4c8f61d"))
		if still:
			var page=Vector2(190,132)*(area.y*.94/132.)
			cover.draw_texture_rect(still,Rect2(mid-page*.5,page),false)
		return
	if not still:
		label_at(mid-Vector2(43,16),"等待画面",Ink.MUTED); return
	var frame=still.get_size()
	var extent=area/maxf(area.x/frame.x,area.y/frame.y)
	cover.draw_texture_rect_region(still,rect,Rect2((frame-extent)*.5,extent))
	for y in range(0,int(area.y),4): cover.draw_line(Vector2(0,y),Vector2(area.x,y),Color("07100d28"))
	label_at(Vector2(12,12),stamp,Ink.INK)
	if identified: label_at(Vector2(area.x-82,12),"已识别",Color("84dbff"))
	elif paired: label_at(Vector2(area.x-82,12),"已对照",ICE)
	elif active: label_at(Vector2(area.x-82,12),"待核对",AMBER)
	var at=Vector2(37,area.y-37)
	cover.draw_circle(at,22,Color(BLACK,.8),true,-1,true)
	cover.draw_colored_polygon(PackedVector2Array([at+Vector2(-5,-9),at+Vector2(10,0),at+Vector2(-5,9)]),Ink.INK)

func _draw():
	var at=size-Vector2(23,27)
	draw_polyline(PackedVector2Array([at+Vector2(-3,-6),at+Vector2(3,0),at+Vector2(-3,6)]),AMBER if active or is_hovered() or has_focus() else Ink.MUTED,2,true)
