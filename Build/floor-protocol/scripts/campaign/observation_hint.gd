extends Control
## Local reminders only. Never advance an inspection, record a clue or open a choice.
const COPY={
	"repair":"对照报修短信，看工单尾号是否一致。",
	"flower":"看张阿姨的领口，白花别在哪边？",
	"call":"通讯录里有她原来的号码。",
	"answer":"再想想刚才电话里的那句话。",
	"cup":"站在门外，看看茶桌，再听听声音。",
	"return":"贴近看，白花还别在原来那边吗？",
	"torch":"他说手电坏了，照照他手里的袋子。",
	"parcel":"看面单上的品名，和你订的一样吗？",
	"linen":"记下领条编号，打给护士站核对。",
	"group":"先别开门。用通讯录里的号码回拨社区。"
}
const DWELL=.18
const LIFETIME=4.6
const GOLD=Color("ffcf91")
var c
var stage=""
var cue=""
var age=0.
var delay=DWELL
var heard={}
var read={}
var backing=StyleBoxFlat.new()

func _init(chapter):
	c=chapter
	name="ObservationHint"
	mouse_filter=MOUSE_FILTER_IGNORE
	backing.bg_color=Color("141718df")
	backing.set_corner_radius_all(6)
	hide()

func _ready():
	set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	offset_bottom=40.

func _process(delta):
	var event=""
	if c.active and c.game.phase=="playing" and c.State.FiveDay.active(c.public):
		event=c.public.five_day.event
	if stage!=event:
		stage=event; cue=""; age=0.; heard.clear(); read.clear(); hide()
	if stage not in ["D1-01","D1-02","D1-03","D1-05","D2-01","D3-01","D4-01"]: return
	present(focus_hint(c.public.five_day),delta)

func focus_hint(f: Dictionary) -> String:
	var game=c.game
	if c.paused or c.failure or game.campaign_loading.busy or not game.pointer.focused: return ""
	if c.panel.visible or not game.hud.modal.is_empty() or not get_parent().is_visible_in_tree(): return ""
	var p=game.local_player
	if not is_instance_valid(p) or p.downed or p.captured or p.hidden or p.traversing or p.monitor: return ""
	var talk=c.actions.talking
	var eye=p.camera if talk.is_empty() else c.actions.camera
	if not is_instance_valid(eye) or not eye.current: return ""
	if talk=="visitor" and c.actions.lens.visible:
		return through_lens(f,c.actions.lens)
	if talk not in ["","five_aunt"] or (talk.is_empty() and game.ui_block): return ""
	if stage=="D1-02": return invitation(f,p,eye)
	if stage=="D1-05" and not read.has("torch") and not f.done.has("bag"):
		var customer=f.world.get("actors",{}).get("shop_customer",{})
		if customer.get("phase","")!="trading" or customer.get("shop_line",0)<1: return ""
		var shop=c.five_day.visitors.shop_sequence
		var bag=shop.evidence_bag()
		if shop.inside(p) and c.five_day.interaction.looking(p,c.targets.get("five_shop_window"),true,bag) and shop.across_glass(p,bag):
			return "torch"
	return ""

func invitation(f: Dictionary,p,eye: Camera3D) -> String:
	var meeting=c.five_day.invitation
	if not f.done.has("parcel") or f.branches.has("invitation") or f.done.has("threshold"): return ""
	if c.actions.talking=="five_aunt" and (f.done.has("question") or f.done.has("pressure")):
		return "answer" if f.done.has("private_call") else "call"
	if meeting.offered(f):
		if read.has("cup") or not is_instance_valid(meeting.unit) or not is_instance_valid(meeting.cup): return ""
		var at=meeting.local_at(p)
		if at.x<0. or at.x>4. or absf(at.z)>1.6 or absf(at.y)>.6 or not meeting.door_open(): return ""
		if eye.is_position_in_frustum(meeting.cup.global_position) and meeting.cup_unobstructed(p): return "cup"
		return ""
	if read.has("flower"): return ""
	var body=c.five_day.actors.get("aunt")
	if not meeting.roadside(f,body) or not body.is_visible_in_tree(): return ""
	var lapel=body.global_position+Vector3.UP*1.42
	var look=lapel-eye.global_position
	if look.length_squared()>=36. or -eye.global_basis.z.dot(look.normalized())<=.85: return ""
	if eye.is_position_in_frustum(lapel) and c.game.clear_line(eye.global_position,lapel): return "flower"
	return ""

func through_lens(f: Dictionary,lens) -> String:
	if preload("res://scripts/campaign/door_conversation.gd").parcel_at_eye(f) or f.done.has("open"): return ""
	var actors=f.world.get("actors",{})
	var ticket_visible=is_instance_valid(lens.ticket) and lens.ticket.is_visible_in_tree()
	match stage:
		"D1-01":
			if ticket_visible and not lens.counterfoil.is_empty() and not f.done.has("callback"): return "repair"
		"D1-03":
			if actors.get("aunt",{}).get("phase","")!="waiting" or not is_instance_valid(lens.caller): return ""
			if lens.still>.72: read["return"]=true # The lens now shows the player's own recollection.
			if lens.caller.is_visible_in_tree() and lens.camera.is_position_in_frustum(lens.caller.global_position+Vector3.UP*1.42): return "return"
		"D2-01":
			if ticket_visible and not f.branches.has("courier") and actors.get("fake_courier",{}).get("phase","")=="waiting": return "parcel"
		"D3-01":
			if ticket_visible and f.done.has("ask") and not f.done.has("hospital") and actors.get("hospital_logistics",{}).get("phase","")=="waiting": return "linen"
		"D4-01":
			if not f.done.has("callback") and not f.branches.has("visitors") and is_instance_valid(lens.register) and lens.register.is_visible_in_tree(): return "group"
	return ""

func present(next: String,delta: float):
	if cue!=next:
		if visible and age-delay>2.: read[cue]=true
		cue=next; age=0.; delay=DWELL; hide()
		if cue not in ["flower","return","repair"] and c.inquiry.level==0:
			delay=4.5
	if cue.is_empty() or read.has(cue):
		hide(); return
	age+=minf(.1,delta)
	# Brief sightings and the first repair lesson keep their own cues.
	# Elsewhere let the player look first. In a lens or conversation the
	# task clock is paused, so a sustained look can still request a nudge.
	if age<delay: return
	var t=age-delay
	if t>=LIFETIME:
		read[cue]=true; hide(); return
	if not visible:
		show(); queue_redraw()
		# A glance interrupted by the phone may resume, but only silently.
		if not heard.has(cue):
			heard[cue]=true
			c.game.sound.ui("notify",&"observation")
	var rise=smoothstep(0.,.2,t)
	modulate.a=rise*(1.-smoothstep(LIFETIME-.38,LIFETIME,t))
	position.y=roundf(60.+6.*(1.-rise))

func _draw():
	if cue.is_empty(): return
	var font=get_theme_default_font()
	var words=COPY[cue]
	var width=ceilf(font.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x)+58.
	var left=floorf((size.x-width)*.5)
	draw_style_box(backing,Rect2(left,0,width,40))
	# Draw the small i directly; its ring shouldn't depend on a fallback glyph.
	var at=Vector2(left+23,20)
	draw_arc(at,9.,0.,TAU,32,GOLD,1.6,true)
	draw_circle(at+Vector2.UP*4.,1.35,GOLD,true,-1.,true)
	draw_line(at+Vector2.UP,at+Vector2.DOWN*5.,GOLD,2.1,true)
	draw_string(font,Vector2(left+42,27),words,HORIZONTAL_ALIGNMENT_LEFT,-1,19,Color("f5efe3"))
