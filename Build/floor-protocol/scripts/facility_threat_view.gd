extends PanelContainer
## One readable view of existing, typed facility advisories. No gameplay owner.
const Timing=preload("res://scripts/night_director.gd")
const NAME="FacilityThreatWarning"
const ROOM_STABLE_MS=120
enum BellZone { OPEN, UNKNOWN, CORRIDOR, ROOM }
const QUIET_HINT="静默时段，勿启用有声设备。"
const LOW_MOVE="松开 Shift，按 Ctrl 低姿离开。"
const HOLD_CORRIDOR="走廊：松开 Shift，原地不动。"
const GAZER="facility_gazer"
const LISTENER="facility_listener"
const ISOLATED="facility_isolated"
const DURATIONS={GAZER:8000,LISTENER:4000,ISOLATED:4000}
const TITLES={GAZER:"凝视客",LISTENER:"听声追击",ISOLATED:"落单追猎"}
const GAZE_GUIDANCE="短暂直视可让它停步，勿久盯。\n有感应仪时，可用 Z 驱散。"
const CARD_X=1056.0
const CARD_Y=158.0
const CARD_WIDTH=328.0
const TOAST_GAP=12.0
var game
var phase_notice={}
var pursuit_notice={}
var player_id=0
var displayed_kind=""
var bell_zone=BellZone.OPEN
var room_entry_ms=-1
var title_line: Label
var action_line: Label

func _ready():
	name=NAME
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	focus_mode=Control.FOCUS_NONE
	position=Vector2(CARD_X,CARD_Y)
	custom_minimum_size.x=CARD_WIDTH
	size.x=CARD_WIDTH
	var panel=StyleBoxFlat.new()
	panel.bg_color=Color(.027,.024,.024,.93)
	panel.border_color=Color("b4816a")
	panel.border_width_left=2
	panel.content_margin_left=14; panel.content_margin_right=14
	panel.content_margin_top=8; panel.content_margin_bottom=8
	add_theme_stylebox_override("panel",panel)
	var stack=VBoxContainer.new()
	stack.mouse_filter=Control.MOUSE_FILTER_IGNORE
	stack.focus_mode=Control.FOCUS_NONE
	stack.add_theme_constant_override("separation",2)
	add_child(stack)
	title_line=label(stack,17,Color("efa386"))
	action_line=label(stack,16,Color("f1ede6"))
	hide()

static func label(parent: Control,pt: int,ink: Color) -> Label:
	var value=Label.new()
	value.mouse_filter=Control.MOUSE_FILTER_IGNORE
	value.focus_mode=Control.FOCUS_NONE
	value.add_theme_font_size_override("font_size",pt)
	value.add_theme_color_override("font_color",ink)
	parent.add_child(value)
	return value

static func accepts(kind: String) -> bool: return DURATIONS.has(kind)

static func show_from(chapter,kind: String) -> bool:
	# Reserved kinds are consumed even when a late packet arrives outside play.
	if not accepts(kind): return false
	var g=chapter.game
	if not g.guidance.campaign_facility() or not is_instance_valid(g.local_player) or g.local_player.downed or g.local_player.captured:
		return true
	var panel=g.hud.canvas.get_node_or_null(NAME)
	if panel==null:
		panel=chapter._facility_threat_script().new()
		panel.game=g
		g.hud.canvas.add_child(panel)
	panel.receive(kind,Time.get_ticks_msec())
	return true

func receive(kind: String,now_ms: int):
	if not accepts(kind): return
	var local=game.local_player
	if not is_instance_valid(local): clear(); return
	var key=local.get_instance_id()
	if player_id!=key: clear(); player_id=key
	var entry={"kind":kind,"until":now_ms+int(DURATIONS[kind])}
	if kind==GAZER: phase_notice=entry
	else: pursuit_notice=entry
	sync(now_ms)

func clear():
	phase_notice={}; pursuit_notice={}
	player_id=0
	bell_zone=BellZone.OPEN; room_entry_ms=-1
	displayed_kind=""
	hide()

func _process(_dt): sync(Time.get_ticks_msec())

func sync(now_ms: int):
	var p=game.local_player
	if not game.guidance.campaign_facility() or not is_instance_valid(p) or p.get_instance_id()!=player_id or p.downed or p.captured:
		clear(); return
	if not phase_notice.is_empty() and now_ms>=int(phase_notice.until): phase_notice={}
	if not pursuit_notice.is_empty() and now_ms>=int(pursuit_notice.until): pursuit_notice={}
	var selected=pursuit_notice if not pursuit_notice.is_empty() else phase_notice
	# Phone/map/journal/storage retain focus. Their temporary covers never
	# pause or extend the original wall-clock advisory.
	if selected.is_empty() or game.ui_block or game.hud.modal!="" or game.hud.rules_visible or p.inventory.bag_open or p.monitor or p.hidden or game.reception.talking:
		displayed_kind=""; hide(); return
	var kind: String=selected.kind
	if displayed_kind!=kind:
		title_line.text=TITLES[kind]
		displayed_kind=kind
	var action=guidance_for(kind,p,now_ms)
	if action_line.text!=action: action_line.text=action
	position=Vector2(CARD_X,CARD_Y)+preload("res://scripts/field_frame.gd").offset(get_parent(),Vector2(1,-1))
	position.y=below_phone()
	show()

## Presentation uses only the seeded/snapshotted public rules and clock plus
## this locally controlled player. Same area predicate as Game._tick_players.
func current_bell_zone(p,now_ms: int) -> BellZone:
	if not Timing.second_bell_active(game.state):
		bell_zone=BellZone.OPEN; room_entry_ms=-1
		return BellZone.OPEN
	var layout=game.world.layout if is_instance_valid(game.world) else null
	if not is_instance_valid(layout):
		room_entry_ms=-1
		return BellZone.UNKNOWN
	var area: Dictionary=layout.at(p.position)
	if area.ch==0 and area.id!="elevator":
		# Entering the corridor always removes the move instruction now.
		bell_zone=BellZone.CORRIDOR; room_entry_ms=-1
	elif bell_zone==BellZone.CORRIDOR:
		# Keep the explicitly corridor-scoped instruction while the local
		# player settles across a polygon border. Never delay the bell end.
		if room_entry_ms<0: room_entry_ms=now_ms
		if now_ms-room_entry_ms>=ROOM_STABLE_MS: bell_zone=BellZone.ROOM
	else:
		bell_zone=BellZone.ROOM
	return bell_zone

func guidance_for(kind: String,p,now_ms: int) -> String:
	var zone=current_bell_zone(p,now_ms)
	if kind==GAZER: return GAZE_GUIDANCE
	# Same public time window as Expedition.noise; no audio can make this
	# recommendation legal. Inventory and device availability are read only.
	var s=game.state
	var quiet=s.rules.has("quiet") and fmod(float(s.elapsed),72.0)>=52.0
	var hands_ready=not p.inventory.busy(p) or p.inventory.action=="bag"
	if kind==LISTENER:
		match zone:
			BellZone.CORRIDOR: return HOLD_CORRIDOR+"\n静止时段结束，再低姿离开。"
			BellZone.ROOM: return "房间内可按 Ctrl 低姿离开。\n等静止时段结束再进走廊。"
			BellZone.UNKNOWN: return HOLD_CORRIDOR+"\n房间内可低姿离开。"
		if quiet: return LOW_MOVE+"\n"+QUIET_HINT
		if hands_ready and p.supplies.get("lure",0)>0 and not s.get("noise_active",false) and float(s.get("noise_at",0))<=0:
			return LOW_MOVE+"\n有诱饵时，可按 X 转移它。"
		return LOW_MOVE+"\n保持安静，别冲刺。"
	var can_pulse=hands_ready and p.detector and p.battery>=5 and p.emf_until<=0
	var pulse="可按 Z 使用感应仪。" if can_pulse else ""
	match zone:
		BellZone.CORRIDOR: return HOLD_CORRIDOR+"\n"+(pulse if can_pulse else "静止时段结束，再与同伴会合。")
		BellZone.ROOM: return "房间内可会合；静止时段别进走廊。\n"+(pulse if can_pulse else "留意掩护。")
		BellZone.UNKNOWN: return HOLD_CORRIDOR+"\n房间内可与同伴会合。"
	return "与同伴会合，别独自行动。\n"+(pulse if can_pulse else "尽量待在有掩护的位置。")
func below_phone() -> float:
	var notifications=game.campaign.services.notifications
	var toast=notifications.toast
	if not is_instance_valid(toast) or not toast.is_visible_in_tree(): return position.y
	# Phone and HUD canvases can scale independently. Convert the actual
	# animated toast rect to this HUD's 1440-based coordinates.
	var holder=get_parent() as Control
	var relative=holder.get_global_transform_with_canvas().affine_inverse()*toast.get_global_transform_with_canvas()
	var origin=relative*Vector2.ZERO
	var bottom=relative*toast.size
	return maxf(position.y,bottom.y+TOAST_GAP) if origin.x<position.x+CARD_WIDTH and bottom.x>position.x else position.y
