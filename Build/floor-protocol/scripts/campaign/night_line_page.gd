extends RefCounted
const Tape=preload("res://scripts/campaign/night_line.gd")
const TAB="07 回线"
var selected=""
var confirm=""
var campaign_seed=-1
var result=""
var request_time=0

func signature(data: Dictionary) -> int:
	var f=data.five_day
	return hash([data.seed,Tape.available(data),f.get("night_line",{}),Tape.live(f),
		data.evidence.has("line_receipt"),data.evidence.has("line_brake")])

func choose(apps,key: String):
	campaign_seed=int(apps.c.public.seed)
	selected=key; confirm=""; result=""
	apps.records_tab=TAB
	apps.phone.open("records",false)

func shortcut(apps):
	var data=apps.c.public
	if not Tape.live(data.five_day): return
	var pending=Tape.available(data).filter(func(k): return not data.five_day.get("night_line",{}).has(k))
	if pending.is_empty(): return
	var key=pending.back()
	var link=apps.action(apps.c.panel_body,"07 回线    ·    "+Tape.ROLLS[key][1],choose.bind(apps,key))
	link.name="LineShortcut"; link.alignment=HORIZONTAL_ALIGNMENT_LEFT
	link.icon=preload("res://assets/fieldwork/operator_deck.png")
	link.expand_icon=true; link.add_theme_constant_override("icon_max_width",42)
	link.custom_minimum_size.y=60
	link.add_theme_constant_override("h_separation",14)
	link.add_theme_font_size_override("font_size",19)
	link.add_theme_color_override("font_color",Color("f5dfc5"))
	link.add_theme_color_override("icon_normal_color",Color.WHITE)
	link.tooltip_text="听两轨录音，找出和记录相符的那一轨"
	var levels=preload("res://scripts/campaign/operator_controls.gd").Counter.new()
	levels.count=pending.size()
	link.add_child(levels)
	levels.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	levels.offset_left=-94; levels.offset_right=-10

func render(apps,keys: Array):
	var data=apps.c.public
	if campaign_seed!=int(data.seed):
		campaign_seed=int(data.seed); selected=""; confirm=""; result=""
	if selected not in keys: selected=keys.back(); confirm=""; result=""
	var desk=preload("res://scripts/campaign/operator_deck.gd").new()
	apps.c.panel_body.add_child(desk)
	desk.setup(apps,self,keys)
