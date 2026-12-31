extends HFlowContainer
## Shortcut chips are display-only. Never abbreviate away a condition or a
## second meaning (e.g. "反向操作 · 请让开门板滑动路径").
const Prompt=preload("res://scripts/field_prompt.gd")
const DoorKey=preload("res://scripts/campaign/door_keycap.gd")
var leaf: Node3D
var requested_open=false
var leaf_id=0
var door_chip: DoorKey
var interlock={}
const FieldInfo=preload("res://scripts/campaign/field_context.gd")
var source: Label
var caption: Control
var modal: Control
var signature=""
var matcher=RegEx.new()
var use_chips=false
var indicator: Control
var work={}
var is_notice=false
var pad=null
var meter: Control
var sites=[]
var drawn_sites=[]
var cell={}
var drawn_cell={}
var tap={}
var drawn_tap={}
var handle: Node3D
var drive_axis=null
var above_hands=false
var resting=false
var grip={}
var wrist: Control
var take_receipt: Control
var pair: Control
var lanes
var row_width=0.

func _ready():
	# Run after the subtitle has reflowed, before the route projects.
	process_priority=3 if is_notice else 2
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	alignment=FlowContainer.ALIGNMENT_CENTER
	add_theme_constant_override("h_separation",8)
	add_theme_constant_override("v_separation",4)
	matcher.compile("\\[\\s*([^]\\n]+?)\\s*\\]\\s*([^\\[\\n]+)")
	source.mouse_filter=Control.MOUSE_FILTER_IGNORE
	size.x=clampf(get_parent().size.x-48.,120.,840.)
	if is_notice: source.self_modulate.a=0.

# A normal hold uses the existing command chip from aim through release.
# Skill checks, bandaging and the slat diagram have their own controls.
func inline_work(data: Dictionary) -> bool:
	if data.get("source","")!="five_day" or data.get("kind","") not in ["hold","push_route"]: return false
	if data.has("wrap") or data.has("pressure") or data.has("deadline") or (data.event=="D1-03" and data.id=="board"): return false
	var command="[ 按住 "+str(data.key)+" ] "
	if command not in source.text:
		# A different action (e.g. giving an item) already owns this key.
		return ("[ "+str(data.key)+" ] ") in source.text
	# The outlet's side dial keeps the plug, lead and pack meter in view.
	if data.event=="D2-03" and data.id=="charge": return false
	work=data
	# Update just this verb. Leave adjacent handles and secondary commands intact.
	if data.status=="active" and (data.kind=="push_route" or data.get("stage_label",false)):
		for part in matcher.search_all(source.text):
			if part.get_string(1).strip_edges()=="按住 "+str(data.key):
				var verb=part.get_string(2).strip_edges()
				source.text=source.text.replace(command+verb,command+str(data.title))
				break
	var note=""
	match data.status:
		"waiting": note=data.get("status_text","同伴正在操作")
		"blocked": note=data.tip if not data.tip.is_empty() else data.get("status_text","暂时无法操作")
		"pending": note=data.get("status_text","等待确认")
		"active","idle","paused": note=data.get("status_text","")
	if not note.is_empty(): source.text+="\n"+note
	return true

func rebuild(value: String):
	row_width=size.x
	drawn_cell=cell; drawn_tap=tap
	signature=value; use_chips=false; drawn_sites=[]; meter=null; door_chip=null; wrist=null; pair=null
	for child in get_children(): remove_child(child); child.queue_free()
	if value.is_empty(): return
	if is_instance_valid(take_receipt) and take_receipt.docked:
		pair=take_receipt.counter_keys()
		add_child(pair); use_chips=true
		return
	if not grip.is_empty():
		wrist=preload("res://scripts/campaign/wrist_cue.gd").new()
		add_child(wrist)
		wrist.present(grip)
		use_chips=true
		return
	if pad:
		meter=preload("res://scripts/campaign/charge_dial.gd").new()
		meter.bind_pad(pad)
		add_child(meter)
		use_chips=true
		return
	drawn_sites=sites.duplicate(true)
	if not tap.is_empty() and tap.hint in value:
		var gauge=preload("res://scripts/campaign/dispenser_meter.gd").new()
		gauge.bind(tap); add_child(gauge)
		use_chips=true
		value=value.replace(tap.hint,"")
	if not cell.is_empty() and cell.hint in value:
		var gauge=preload("res://scripts/campaign/cell_meter.gd").new()
		gauge.bind(cell)
		add_child(gauge)
		use_chips=true
		value=value.replace(cell.hint,"")
	var commands=[]
	var end=0
	for part in matcher.search_all(value):
		append_status(value.substr(end,part.get_start()-end))
		var hint=part.get_string(2).strip_edges().trim_suffix("·").strip_edges()
		var key=part.get_string(1).strip_edges()
		end=part.get_end()
		if not sites.is_empty():
			commands.append([key,hint])
		elif (key=="E" and hint in ["开关门","开门","关门","试门"] and leaf_id) or (key=="左键" and hint=="看猫眼"):
			var cap=DoorKey.new()
			cap.configure(key,hint,not use_chips)
			if key=="E": door_chip=cap
			cap.watch(leaf,requested_open)
			add_child(cap); use_chips=true
		elif Prompt.width(key,hint)<=size.x:
			var chip=Prompt.new()
			chip.configure(key,hint,not use_chips and not resting)
			add_child(chip); use_chips=true
		else:
			var full=FieldInfo.new()
			full.configure(hint,size.x,key); add_child(full)
	append_status(value.substr(end))
	if not sites.is_empty():
		var board=preload("res://scripts/campaign/camera_strip.gd").new()
		board.configure(sites,commands); add_child(board)
	use_chips=get_child_count()>0

func append_status(fragment: String):
	for line in fragment.split("\n",false):
		var words=line.strip_edges().trim_suffix("·").strip_edges()
		if words.is_empty(): continue
		if not interlock.is_empty() and interlock.hint==words:
			door_chip=DoorKey.new(); door_chip.seal(interlock); add_child(door_chip)
			continue
		var info=FieldInfo.new()
		info.configure(words,size.x); add_child(info)

func rattle():
	if is_instance_valid(door_chip) and door_chip.motion in ["bolt","sealed"]: door_chip.rattle()

# The fitted hand is the feedback for this toggle. Keep the controls live
# underneath: releasing the grip or changing target restores them this frame.
func yields_to_contact() -> bool:
	if is_notice or not lanes: return false
	var c=lanes.c
	var player=c.game.local_player
	if not is_instance_valid(player): return false
	var reach=player.arm_motion.contact
	if reach.age<0. or not is_instance_valid(reach.part) or not reach.loose_id.is_empty(): return false
	if is_instance_valid(door_chip):
		if door_chip.binding!="E" or not is_instance_valid(leaf): return false
		# Only the plain latch and optional peephole. Never fold a warning,
		# interlock, held action or another verb sharing the row.
		for chip in get_children():
			if not chip is DoorKey: return false
		return leaf==reach.part or leaf.is_ancestor_of(reach.part)
	if source.text not in ["[ E ] 检修柜","[ E ] 储物"]: return false
	var cabinet=c.wardrobe.cabinets.rig(c.aim_key)
	return is_instance_valid(cabinet) and cabinet.is_ancestor_of(reach.part)

func ink_rect() -> Rect2:
	# HFlow is centred. Reserve the keys themselves, not all 840 pixels
	# of an otherwise empty row. Multiple rows use the whole column.
	var span=0.
	for child in get_children():
		if not child.visible: continue
		if span>0.: span+=get_theme_constant("h_separation")
		span+=child.get_combined_minimum_size().x
	span=minf(size.x,span)
	return Rect2(position+Vector2((size.x-span)*.5,0),Vector2(span,size.y))

func _process(_delta):
	if not is_instance_valid(source): return
	if lanes and not is_notice: lanes.fit_card(source.get_parent())
	var screen=source.get_parent().size
	var limit=clampf(screen.x-48.,120.,840.)
	if size.x!=limit: size.x=limit
	if is_notice and lanes: lanes.c.actions.refresh_latch_notice()
	var value=source.text
	var combined=is_instance_valid(take_receipt) and take_receipt.join_offer(value)
	# A room can disappear one frame before its prompt on a network exit.
	if not is_instance_valid(leaf): leaf=null
	var current=leaf.get_instance_id() if leaf!=null else 0
	var switched=leaf_id!=current
	leaf_id=current
	if is_instance_valid(wrist) and not grip.is_empty() and value==grip.hint:
		signature=value
		wrist.present(grip)
	elif is_instance_valid(wrist) or (not grip.is_empty() and value==grip.hint): rebuild(value)
	elif is_instance_valid(meter) and pad and not value.is_empty():
		meter.update_dial()
	elif combined!=is_instance_valid(pair) or switched or is_instance_valid(meter) or pad or value!=signature or sites!=drawn_sites or cell!=drawn_cell or tap!=drawn_tap or row_width!=limit: rebuild(value)
	elif is_instance_valid(door_chip): door_chip.watch(leaf,requested_open)
	if is_instance_valid(pair): pair.queue_redraw()
	for chip in get_children():
		if chip is Prompt and chip.binding.begins_with("按住 "):
			var linked=not work.is_empty() and chip.binding=="按住 "+str(work.key)
			chip.show_work(float(work.progress) if linked else 0.,linked and work.status=="active")
	if not is_notice: source.visible=false
	visible=use_chips and (not is_notice or source.visible) and not (is_instance_valid(modal) and modal.visible) and not yields_to_contact()
	if not visible: return
	var surface: Control=self
	var height=get_minimum_size().y
	size.y=height
	var x=(source.get_parent().size.x-surface.size.x)*.5
	var occupied=is_instance_valid(indicator) and indicator.is_visible_in_tree()
	var top=minf(screen.y-206. if occupied or drive_axis!=null else screen.y*.5+75.,screen.y-158.-height)
	if above_hands: top=source.get_parent().size.y*.5-height-56.
	if not is_notice and lanes and lanes.pickup.has_area():
		# Stay on one side of the reticle as a page unfolds or a hand
		# moves. Use the normal upper lane unless the prop reaches it.
		var over=minf(screen.y*.5-56.,lanes.pickup.position.y-3.)-height
		if over>=12.: top=over
	if drive_axis!=null and get_child_count()==2:
		# The direction keys never trade places. Show which side is
		# engaged, and release both highlights when the brake is set.
		for chip in get_children():
			if not chip is Prompt or chip.binding not in ["按住 S","按住 W"]: continue
			var active=drive_axis==(-1 if chip.binding=="按住 S" else 1)
			if active!=chip.primary: chip.primary=active; chip.queue_redraw()
	# Leave the television, sight lines and centre of the screen clear.
	# A seated player needs an exit key, not an aim reticle.
	if resting: top=minf(source.get_parent().size.y-80.,816.)-height
	if is_notice: top=minf(screen.y-148.,screen.y-73.-height)
	if is_instance_valid(handle) and not occupied:
		var eye=get_viewport().get_camera_3d()
		if eye and not eye.is_position_behind(handle.global_position):
			var at=eye.unproject_position(handle.global_position)
			x=clampf(at.x,104.,source.get_parent().size.x-104.)-surface.size.x*.5
			top=clampf(at.y+46.,144.,710.-height)
	var box=ink_rect()
	x=clampf(x,18.-(size.x-box.size.x)*.5,screen.x-18.-(size.x+box.size.x)*.5)
	box.position=Vector2(x+(size.x-box.size.x)*.5,top)
	if lanes:
		var dx=lanes.beside_hand(box,screen.x)
		box.position.x+=dx
		x+=dx
		var obstacles=lanes.occupied(source.get_parent(),is_notice,false)
		if not is_notice: box.position.y=lanes.clinic_top(source.get_parent(),box,obstacles)
		top=lanes.nearest(box,obstacles,screen.y-16.)
	else:
		if is_instance_valid(caption) and caption.is_visible_in_tree() and box.intersects(caption.get_rect()):
			top=caption.position.y-height-12
		if occupied and box.intersects(indicator.get_rect()): top=indicator.position.y-height-12
	surface.position=Vector2(x,maxf(8,top)).round()
