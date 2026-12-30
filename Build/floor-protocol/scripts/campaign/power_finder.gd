extends Control
## Low battery is a lead, not another message in the dialogue channel.
## It never claims a pad, spends a charge or changes the selected task.
const Bearing=preload("res://scripts/travel_bearing.gd")
const Art=preload("res://scripts/item_icons.gd")
const FACE=preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
const TYPE=preload("res://assets/fonts/Oswald-Variable.ttf")
const HOT=Color("ff916e")
const COLD=Color("8ad7cf")
const IVORY=Color("faead8")
const DURATION=6.
var shown=false
var empty=false
var remaining=0.
var locating=false
var target=""
var lead=""
var direction=0.
var distance=0
var value=0
var previous=[]
var panel=StyleBoxFlat.new()
var bank: Texture2D

func _ready():
	name="LowBattery"
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	size=Vector2(294,44)
	set_anchors_preset(Control.PRESET_TOP_RIGHT)
	position=Vector2(get_parent().size.x-size.x,-117)
	panel.bg_color=Color("0b1215ed")
	panel.set_corner_radius_all(6)
	panel.shadow_color=Color("090c0d44")
	panel.shadow_size=6
	set_process(false)
	visibility_changed.connect(sync)
	hide()

func sync():
	set_process(is_visible_in_tree())

func _process(delta: float):
	if remaining<=0.: return
	remaining=maxf(0.,remaining-delta)
	modulate.a=smoothstep(0.,.55,remaining)
	if remaining<=0.: hide()

func choose(power,p,uses: int):
	var c=power.c
	direction=0.
	distance=0
	if uses>0:
		target="powerbank"
		if not bank: bank=Art.field_texture("powerbank")
		lead="包内可充 %d 次"%uses
		return
	target=""
	if c.map_kind!="home":
		lead="手机已关机" if value==0 else "手机电量低"
		return
	if not power.chargers_powered(c.public):
		var prep=c.public.get("five_day",{}).get("world",{}).get("preparation",{})
		lead="带电池去厨房补电" if prep.get("backup_connected",false) else "停电，需充电宝"
		return
	var best=INF
	var occupied=[]
	for record in power.peers.values():
		occupied.append(record.get("source",""))
	if not is_instance_valid(power.world):
		lead="手机电量低"
		return
	for key in power.world.docks:
		var pad=c.targets.get(key)
		if key in occupied or not is_instance_valid(pad) or pad.is_queued_for_deletion() or not pad.is_inside_tree(): continue
		var delta=pad.global_position-p.global_position
		# Prefer this storey to a shorter line through a ceiling.
		var cost=delta.length()+(14. if absf(delta.y)>1.85 else 0.)
		if cost>=best: continue
		best=cost
		target=key
		distance=ceili(delta.length())
		direction=Bearing.turn(Bearing.planar(delta,p.yaw))
		lead=str(pad.get_meta("title","无线充电")).get_slice(" · ",0)
	if target.is_empty(): lead="暂无空闲底座"

# Tab can recall where the handset was last put down. The world record
# remains authoritative, even for a discharged phone or a rejoined guest.
func recall():
	locating=false

func locate(power,p,blocked: bool) -> bool:
	if blocked:
		hide()
		return false
	if locating and remaining<=0.: return false
	var c=power.c
	var ground=c.game.ground
	var owner=c.public.get("physical_items",{}).get("members",{}).get(str(p.peer_id),c.member_tokens.get(p.peer_id,""))
	for row in ground.ledger().get("ground",{}).values():
		if row.item!="phone" or row.region!=ground.region() or owner=="" or row.get("owner","")!=owner: continue
		var offset=ground.position(row)-p.global_position
		if not locating:
			locating=true
			remaining=DURATION
		target="handset"
		direction=Bearing.turn(Bearing.planar(offset,p.yaw))
		distance=ceili(offset.length())
		lead="楼上" if offset.y>1.85 else "楼下" if offset.y< -1.85 else "看脚下" if offset.length()<1.3 else "同层"
		modulate.a=smoothstep(0.,.55,remaining)
		show()
		var state=[target,lead,distance,snappedf(direction,.02)]
		if state!=previous:
			previous=state
			accessibility_name="手机落点，%s，%s，%d 米"%[lead,Bearing.instruction(direction),distance]
			queue_redraw()
		return true
	# A custody packet and the next world snapshot can arrive separately.
	hide()
	return false

func offer(power,p,expanded: bool,blocked: bool) -> bool:
	if power.dropped(): return locate(power,p,blocked)
	if locating or target=="handset":
		locating=false; target=""; remaining=0.; shown=false
	if not power.c.active:
		hide()
		return false
	var level=power.level()
	if level>25.:
		shown=false
		empty=false
		remaining=0.
	if blocked or level>20. or not str(power.state().get("source","")).is_empty():
		hide()
		return false
	if not shown or (level<=0. and not empty):
		remaining=DURATION
		shown=true
		empty=level<=0.
	if expanded: remaining=maxf(remaining,1.5)
	if remaining<=0.: return false
	value=power.shown_percent()
	choose(power,p,power.remaining_uses(p))
	modulate.a=smoothstep(0.,.55,remaining)
	show()
	var state=[value,lead,target,distance,snappedf(direction,.02)]
	if state!=previous:
		previous=state
		accessibility_name="手机电量 %d%%，%s"%[value,lead]
		if distance>0: accessibility_name+="，%s，距充电座 %d 米"%[Bearing.instruction(direction),distance]
		queue_redraw()
	return true

func _draw():
	var pad=target.begins_with("charger_") or target=="handset"
	var x=0. if pad else 42.
	draw_style_box(panel,Rect2(x,0,size.x-x,size.y))
	if target=="handset":
		draw_rect(Rect2(19,10,14,24),COLD,false,1.8)
		draw_line(Vector2(23,30),Vector2(29,30),COLD,1.6)
		draw_string(FACE,Vector2(44,28),"手机",HORIZONTAL_ALIGNMENT_LEFT,-1,17,IVORY)
	else:
		draw_rect(Rect2(x+13,14,28,16),HOT,false,1.7)
		draw_rect(Rect2(x+43,19,3,6),HOT)
		if value>0: draw_rect(Rect2(x+16,17,maxf(2.,value*.22),10),HOT)
		else: draw_line(Vector2(x+20,33),Vector2(x+34,11),HOT,2.,true)
		draw_string(TYPE,Vector2(x+51,29),str(value)+"%",HORIZONTAL_ALIGNMENT_CENTER,38,19,HOT)
	draw_line(Vector2(x+98,9),Vector2(x+98,35),Color("d4e6d642"),1.)
	var start=x+107
	if pad:
		var center=Vector2(start+14,22)
		draw_arc(center,13,0.,TAU,32,Color("59857d"),1.4,true)
		var vertices=PackedVector2Array()
		for pt in [Vector2(0,-10),Vector2(7,6),Vector2(0,2),Vector2(-7,6)]:
			vertices.append(center+pt.rotated(direction))
		draw_colored_polygon(vertices,COLD)
		start+=37
		draw_string(TYPE,Vector2(236,28),"%d m"%distance,HORIZONTAL_ALIGNMENT_RIGHT,46,18,COLD)
	elif target=="powerbank":
		draw_texture_rect(bank,Rect2(start-4,4,35,35),false)
		start+=34
	draw_string(FACE,Vector2(start,28),lead,HORIZONTAL_ALIGNMENT_LEFT,-1,16,IVORY)
