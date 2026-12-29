extends ColorRect
## On the phone, two developed negatives bend at the same time. Only the
## comparison glass is haunted: enlarging either still gives the real photo.
const FILM=preload("res://shaders/negative_seam.gdshader")
const Pair=preload("res://scripts/campaign/contact_pair.gd")
const FRAMES={
	"five_box_guest":"第二联","five_extension":"分机 101","five_exposure":"重曝",
	"five_highway":"三号位","five_hitcher":"衣领","five_hungry_table":"加座单",
	"five_pane_guest":"夹层","five_carbon":"第四位","five_hatch":"负极",
	"five_upstairs":"上铺","five_scale_room":"一比十","five_load":"超载","five_coat":"湿靴",
	"five_earshot":"反向广播","five_tram":"临时停靠","five_returned":"拒收",
}
const Ink=preload("res://scripts/registry_skin.gd")
var c
var age=0.
var left=false
var words=""
var grain=0.

# Q on a marked print offers the next such print that is actually filed.
# A / D can still bring *any* record alongside it.
static func partner(book,id: String) -> String:
	if not book.rows.has(id) or book.rows[id].fact not in FRAMES: return ""
	var list=book.reels.facts
	var start=list.find(id)
	for n in range(1,list.size()):
		var other=list[(n+start)%list.size()]
		if book.rows[other].fact in FRAMES: return other
	return ""

static func inscription(a: String,b: String,who: String) -> Array:
	var pair=[a,b]
	if "five_returned" in pair:
		return ["退件地址　槐荫里 101","收件人　"+who]
	if "five_carbon" in pair:
		return ["屋内证人　"+who,"门外来人　"+who]
	if "five_scale_room" in pair:
		return ["走廊长一米。","走到底，你正好到家。"]
	if "five_hungry_table" in pair and "five_box_guest" in pair:
		return ["随行壹人　不另收费","餐费已含在运费里"]
	if "five_load" in pair or "five_tram" in pair:
		return ["下去的时候算上我。","上来的时候，少算你。"]
	if "five_earshot" in pair or "five_extension" in pair:
		return ["头两声是我敲的。","最后一下，是你回的。"]
	if "five_upstairs" in pair or "five_hitcher" in pair:
		return ["你睡不着的时候，","我就数你的呼吸。"]
	if "five_coat" in pair or "five_exposure" in pair:
		return ["你往前走。","我替你回头。"]
	if "five_hatch" in pair or "five_pane_guest" in pair:
		return ["别把灯打开。","缝里刚好够挤进来。"]
	return ["把两张照片挨近一点。","门就能打开。"]

static func develop(desk,media: Control,first: bool):
	var a=desk.book.rows[desk.fixed].fact
	var b=desk.book.rows[desk.selected].fact
	if a not in FRAMES or b not in FRAMES or a==b: return
	var pane=new()
	pane.name="NegativeSeam"
	pane.left=first
	pane.c=desk.c
	var player=desk.c.game.local_player
	var who=str(player.name_tag).strip_edges().replace("\n"," ").left(8) if is_instance_valid(player) else ""
	var reply=inscription(a,b,"本人" if who.is_empty() else who)
	pane.words=reply[0 if first else 1]
	pane.mouse_filter=Control.MOUSE_FILTER_IGNORE
	media.add_child(pane)
	pane.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pane.material=ShaderMaterial.new()
	pane.material.shader=FILM
	pane.material.set_shader_parameter("side",-1. if first else 1.)
	pane.grain=FRAMES.keys().find(a)*.53+FRAMES.keys().find(b)*.17
	# Returning from zoom, or a live journal refresh, leaves the same pair
	# developed; turning the page or unpinning is the deliberate reset.
	var pair=a+"|"+b
	if first:
		desk.developed=desk.state.get("negative","")==pair
		desk.state.negative=pair
	if desk.developed: pane.age=5.
	pane.expose()
	# Both halves now belong to this particular comparison. Removing the
	# right half (unpin / zoom / turn the page) also removes the darkroom.
	if not first and not desk.developed and desk.c.active and desk.c.game.players.size()>1 and is_instance_valid(desk.c.social):
		var pinned=desk.find_child("NegativeSeam",true,false)
		if pinned and pinned!=pane and pinned.left: Pair.new().mount(desk.c,pinned,pane)

func _process(delta: float):
	if not is_visible_in_tree() or c.paused or c.failure: return
	var last=age
	age+=minf(delta,.1)
	if left:
		if last<.32 and age>=.32: c.game.sound.effect("other_inside",-24.)
		if last<1.57 and age>=1.57: c.game.sound.effect("other_peel",-23.,.84)
		if last<3.72 and age>=3.72: c.game.sound.effect("other_stamp",-25.,.93)
	expose()

func expose():
	var pointer=(get_local_mouse_position()/size.max(Vector2.ONE)-Vector2(1. if left else 0.,.5)).clamp(-Vector2.ONE,Vector2.ONE)
	material.set_shader_parameter("shot",Vector4(age,pointer.x,pointer.y,grain))
	material.set_shader_parameter("scale_xy",size)
	if age<3.83: return
	var label=Label.new()
	label.name="Reply"
	add_child(label)
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font",Ink.BODY)
	label.add_theme_font_size_override("font_size",20)
	label.add_theme_color_override("font_color",Color("4c201e"))
	label.text=words
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT if left else Control.PRESET_CENTER_LEFT)
	var width=maxf(234.,label.get_minimum_size().x+46)
	label.offset_left=-width if left else -2.
	label.offset_right=2. if left else width
	label.offset_top=24.
	label.offset_bottom=66.
	label.pivot_offset=Vector2(width if left else 0.,21.)
	label.rotation=.031 if left else -.025
	var stock=StyleBoxFlat.new()
	stock.bg_color=Color("e6d8b6")
	stock.border_color=Color("913b2e")
	stock.border_width_top=2
	stock.border_width_bottom=2
	stock.shadow_size=5
	stock.shadow_color=Color("070608a0")
	label.add_theme_stylebox_override("normal",stock)
	if age<4.:
		label.modulate.a=0.
		label.create_tween().tween_property(label,"modulate:a",1.,.21)
	set_process(false)
