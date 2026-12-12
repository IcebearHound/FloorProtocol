extends Control
## Phone-local coach mark. All decoration passes input to the original UI.
const ACCENT=Color("#efb695")
const HAND_SVG='<svg xmlns="http://www.w3.org/2000/svg" width="44" height="52" viewBox="0 0 44 52"><path d="M14 29V8c0-6 8-6 8 0v14c0-5 7-5 7 0v2c0-4 7-4 7 1v3c0-3 6-3 6 2v9c0 7-5 11-12 11h-7c-5 0-8-3-11-7L3 31c-3-5 2-9 6-5l5 5" fill="#f8f4ec" stroke="#252b38" stroke-width="2.5" stroke-linecap="round" stroke-linejoin="round"/></svg>'
var target: Control
var card: PanelContainer
var hand: TextureRect
var shade: ColorRect
var focus_rect=Rect2()
var elapsed=0.0
var entering: Tween
var border: StyleBoxFlat
var title_label: Label
var detail_label: Label

func setup(control: Control,title: String,detail: String,index: int,verification: bool=false):
	name="PhoneIntroGuidance"; z_index=20; mouse_filter=MOUSE_FILTER_IGNORE
	process_mode=Node.PROCESS_MODE_ALWAYS
	target=control
	shade=ColorRect.new(); shade.name="FocusScrim"; shade.mouse_filter=MOUSE_FILTER_IGNORE
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT); add_child(shade)
	var shader=Shader.new()
	shader.code="""shader_type canvas_item;
uniform vec4 aperture=vec4(0.0);
uniform vec2 surface_size=vec2(1.0);
void fragment(){
 vec2 p=UV*surface_size;
 vec2 half_size=max(aperture.zw*0.5,vec2(1.0));
 float radius=min(14.0,min(half_size.x,half_size.y));
 vec2 q=abs(p-(aperture.xy+half_size))-half_size+vec2(radius);
 float d=length(max(q,vec2(0.0)))+min(max(q.x,q.y),0.0)-radius;
 COLOR=vec4(0.025,0.032,0.05,0.64*smoothstep(-1.0,3.0,d));
}"""
	var material=ShaderMaterial.new(); material.shader=shader; shade.material=material
	card=PanelContainer.new(); card.name="GuideCard"; card.mouse_filter=MOUSE_FILTER_IGNORE; add_child(card)
	var glass=StyleBoxFlat.new(); glass.bg_color=Color("262427",.98)
	glass.border_color=Color(ACCENT,.38); glass.set_border_width_all(1); glass.set_corner_radius_all(8)
	glass.shadow_color=Color("080c14",.5); glass.shadow_size=16; glass.shadow_offset=Vector2(0,8)
	glass.content_margin_left=22; glass.content_margin_right=22; glass.content_margin_top=18; glass.content_margin_bottom=18
	card.add_theme_stylebox_override("panel",glass)
	var content=VBoxContainer.new(); content.add_theme_constant_override("separation",12); card.add_child(content)
	var heading=HBoxContainer.new(); heading.add_theme_constant_override("separation",8); content.add_child(heading)
	var eyebrow=label(heading,"网络修复核查" if verification else "入住指引",12,ACCENT)
	eyebrow.size_flags_horizontal=SIZE_EXPAND_FILL; eyebrow.autowrap_mode=TextServer.AUTOWRAP_OFF
	var count=label(heading,"CHECK" if verification else "%02d / 03"%(index+1),11,Color("#c0b7af"))
	count.autowrap_mode=TextServer.AUTOWRAP_OFF; count.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	var progress=HBoxContainer.new(); progress.add_theme_constant_override("separation",5); content.add_child(progress)
	for step in 3:
		var segment=ColorRect.new(); segment.custom_minimum_size=Vector2(0,2); segment.size_flags_horizontal=SIZE_EXPAND_FILL
		segment.color=ACCENT if verification or step<=index else Color("#514a4b"); progress.add_child(segment)
	title_label=label(content,title,23,Color("faf4e9"))
	detail_label=label(content,detail,16,Color("c7ceda"))
	label(content,"查看高亮区域" if not target is BaseButton else "轻触高亮位置继续",12,Color("#c0b7af"))
	hand=TextureRect.new(); hand.name="GuideTapGesture"; hand.mouse_filter=MOUSE_FILTER_IGNORE
	var picture=Image.new(); picture.load_svg_from_string(HAND_SVG)
	hand.texture=ImageTexture.create_from_image(picture); hand.size=Vector2(33,39); hand.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	add_child(hand); hand.visible=target is BaseButton
	border=StyleBoxFlat.new(); border.bg_color=Color.TRANSPARENT; border.border_color=Color(ACCENT,.85)
	border.set_border_width_all(1); border.set_corner_radius_all(14); border.anti_aliasing=true
	for node in find_children("*","Control",true,false): node.mouse_filter=MOUSE_FILTER_IGNORE
	modulate.a=0
	entering=create_tween().set_ignore_time_scale(true).set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	entering.tween_property(self,"modulate:a",1.0,.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	reveal_target()

func label(parent: Control,text: String,font_size: int,color: Color) -> Label:
	var item=Label.new(); item.text=text; item.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	item.add_theme_font_size_override("font_size",font_size); item.add_theme_color_override("font_color",color)
	parent.add_child(item); return item

func reveal_target():
	# Phone.open restores its saved scroll deferred; reveal after that layout.
	for frame in 2: await get_tree().process_frame
	if not is_instance_valid(target): return
	var ancestor=target.get_parent()
	while ancestor!=null and not ancestor is ScrollContainer: ancestor=ancestor.get_parent()
	if ancestor is ScrollContainer: ancestor.ensure_control_visible(target)

func local_bounds(control: Control) -> Rect2:
	return get_global_transform().affine_inverse()*control.get_global_transform()*Rect2(Vector2.ZERO,control.size)

func _process(delta: float):
	if not is_instance_valid(target) or not target.is_visible_in_tree():
		hide(); set_process(false); return
	elapsed+=delta
	focus_rect=local_bounds(target).grow(7).intersection(Rect2(Vector2.ZERO,size))
	if not focus_rect.has_area(): card.hide(); hand.hide(); shade.hide(); queue_redraw(); return
	# Native primary buttons already say what happens. A second tutorial
	# over a purchase or message would hide the price or the actual text.
	if title_label.text.is_empty() or target.name in [&"SendRepairSMS",&"BuyDataPack_2",&"OpenRepairChat"]:
		card.hide(); shade.hide(); hand.hide(); queue_redraw(); return
	card.show(); shade.show(); hand.visible=target is BaseButton
	shade.material.set_shader_parameter("aperture",Vector4(focus_rect.position.x,focus_rect.position.y,focus_rect.size.x,focus_rect.size.y))
	shade.material.set_shader_parameter("surface_size",size)
	card.size.x=maxf(180,size.x-32)
	card.size.y=card.get_combined_minimum_size().y
	# Prefer the side with room; keep the instruction card clear of the target.
	var above=focus_rect.position.y-26
	var below=size.y-focus_rect.end.y-26
	var y=focus_rect.end.y+26 if below>=above else focus_rect.position.y-card.size.y-26
	card.position=Vector2(16,clampf(y,12,maxf(12,size.y-card.size.y-12)))
	var tip=Vector2(focus_rect.end.x-24,focus_rect.end.y-9)
	hand.position=tip-Vector2(13,4)+Vector2(0,4+sin(elapsed*TAU/1.5)*4)
	queue_redraw()

func _draw():
	if border==null or not focus_rect.has_area(): return
	border.border_color=Color(ACCENT,.62+.18*sin(elapsed*TAU/1.5))
	draw_style_box(border,focus_rect)
	if not card.visible: return
	var below=card.position.y>focus_rect.get_center().y
	var x=clampf(focus_rect.get_center().x,card.position.x+28,card.position.x+card.size.x-28)
	var edge=Vector2(x,card.position.y-1 if below else card.position.y+card.size.y+1)
	draw_colored_polygon(PackedVector2Array([edge+Vector2(-8,0),edge+Vector2(8,0),edge+Vector2(0,-9 if below else 9)]),Color("262427",.98))
	if hand.visible:
		var tip=hand.position+Vector2(13,4)
		for wave in 2:
			var t=fmod(elapsed/1.5+wave*.5,1.0)
			draw_arc(tip,6+t*16,0,TAU,40,Color(ACCENT,(1-t)*.6),1.4,true)

func _exit_tree():
	if entering and entering.is_valid(): entering.kill()
