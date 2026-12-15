extends VBoxContainer
## Buttons belong to the actual landings (including basement / legacy maps).
## The readout and illuminated stops always come from the shared lift state.
const Ink=preload("res://scripts/registry_skin.gd")
const LIT=Color("#ffb166")
const DARK=Color("#121516")
var lift
var names=[]
var keys={}
var stops=[]
var display: Label
var status: Label
var last=""
var requested=-1

func build(elevator):
	lift=elevator
	var c=lift.c
	names=lift.labels()
	preload("res://scripts/campaign/field_panel.gd").casing(c,426,540)
	c.panel_body.add_child(self)
	add_theme_constant_override("separation",17)
	var strip=PanelContainer.new()
	var glass=StyleBoxFlat.new(); glass.bg_color=Color("#060b0b")
	glass.set_content_margin_all(16)
	strip.add_theme_stylebox_override("panel",glass)
	add_child(strip)
	var row=HBoxContainer.new(); strip.add_child(row)
	display=Label.new(); Ink.type(display,Ink.INDEX,51,LIT); row.add_child(display)
	status=Label.new(); Ink.type(status,Ink.BODY,18,Ink.INK); status.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	status.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT; row.add_child(status)
	var grid=GridContainer.new(); grid.columns=2; grid.add_theme_constant_override("h_separation",14)
	grid.add_theme_constant_override("v_separation",11); add_child(grid)
	stops.resize(names.size())
	# Arrange in physical pairs, lower levels at the bottom.
	for pair in range(ceili(names.size()/2.)-1,-1,-1):
		for i in [pair*2,pair*2+1]:
			if i>=names.size(): grid.add_child(Control.new()); continue
			var button=Button.new()
			var number=str(names[i]).get_slice(" ",0)
			var floor_no=number.trim_suffix("F")
			if floor_no.is_valid_int() and int(floor_no) in range(1,10): keys[KEY_1+int(floor_no)-1]=button
			button.custom_minimum_size=Vector2(0,66)
			button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
			button.accessibility_name=names[i]; button.tooltip_text=names[i]
			for mode in ["normal","pressed","focus","hover"]:
				var bg=StyleBoxFlat.new()
				bg.set_corner_radius_all(4)
				bg.bg_color=Color("#353736") if mode=="hover" else Color("#232625") if mode!="focus" else Color.TRANSPARENT
				bg.set_border_width_all(1)
				bg.border_color=LIT if mode=="focus" else Color("#515353")
				bg.border_width_bottom=2
				button.add_theme_stylebox_override(mode,bg)
			button.draw.connect(draw_cap.bind(button,i,number))
			button.pressed.connect(choose.bind(i))
			stops[i]=button; grid.add_child(button)
	var back=preload("res://scripts/field_key.gd").new()
	back.configure("Esc","收起",c.close_panel); add_child(back)
	back.size_flags_horizontal=Control.SIZE_SHRINK_END
	refresh()

func draw_cap(b: Button,index: int,number: String):
	var s=lift.c.public.elevator
	var lit=index in s.queue or s.phase!="idle" and index==int(s.target)
	var at=Vector2(33,33)
	var tint=LIT if lit else Ink.INK
	b.draw_circle(at,24,Color("#0d1010"),true,-1,true)
	b.draw_arc(at,24,0,TAU,60,LIT if lit else Color("898880"),2 if lit else 1,true)
	b.draw_string(Ink.INDEX,Vector2(10,41),number,HORIZONTAL_ALIGNMENT_CENTER,46,22,tint)
	var text=str(names[index]).trim_prefix(number).strip_edges().replace(" · ","\n")
	b.draw_multiline_string(Ink.BODY,Vector2(65,27 if text.contains("\n") else 39),text,HORIZONTAL_ALIGNMENT_LEFT,b.size.x-67,15,-1,tint)

func _process(_delta):
	if is_visible_in_tree(): refresh()

func choose(stop: int):
	requested=stop
	lift.c.request("lift",str(stop),"lift_control")
	if is_visible_in_tree(): refresh()

func refresh():
	var s=lift.c.public.elevator
	# Release the pointer only after the host accepts this particular floor.
	# Calling a stopped car or being turned away leaves the controls in reach.
	if requested>=0 and (requested in s.queue or s.phase!="idle" and requested==int(s.target)):
		requested=-1
		lift.c.close_panel()
		return
	var token=str([s.floor,s.phase,s.target,s.queue])
	if token==last: return
	last=token
	display.text=str(names[int(s.floor)]).get_slice(" ",0)
	var phase={"idle":"停靠","closing":"关门","opening":"开门","moving":"上行" if int(s.target)>int(s.floor) else "下行"}
	status.text=str(phase.get(s.phase,"候梯"))+"    /    "+str(names[int(s.target)]).get_slice(" ",0)
	for b in stops: b.queue_redraw()

func key_input(event: InputEvent) -> bool:
	if not event is InputEventKey or not event.pressed or event.alt_pressed or event.is_command_or_control_pressed(): return false
	var code=event.physical_keycode if event.physical_keycode else event.keycode
	if not keys.has(code): return false
	if not event.echo:
		keys[code].grab_focus()
		lift.c.game.sound.ui("confirm")
		keys[code].pressed.emit()
	return true
