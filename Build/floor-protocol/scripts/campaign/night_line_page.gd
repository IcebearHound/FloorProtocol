extends RefCounted
const Tape=preload("res://scripts/campaign/night_line.gd")
const TAB="07 回线"
var selected=""
var confirm=""
var campaign_seed=-1

class SignalStrip extends Control:
	var phase=0
	var ink=Color("ecb59b")
	func _draw():
		var y=size.y*.5
		draw_line(Vector2(0,y),Vector2(size.x,y),Color(ink,.35))
		for x in range(2,int(size.x),5):
			var t=float(x)/size.x
			var h=1.0+(y-3.0)*pow(absf(sin(14.0*t+phase)),3)*(.3+.7*absf(sin(101.0*t+phase)))
			draw_line(Vector2(x,y-h),Vector2(x,y+h),Color(ink,.84),2)
		for x in range(0,int(size.x),50):
			draw_line(Vector2(x,0),Vector2(x,4),Color(ink,.45))

func choose(apps,key: String,track: String=""):
	campaign_seed=int(apps.c.public.seed); selected=key; confirm=track
	if track!="": apps.c.game.sound.effect("recorder_arm",-17,1.02 if track=="A" else .94)
	apps.records_tab=TAB
	apps.phone.open("records",false)

func shortcut(apps):
	var data=apps.c.public
	if not Tape.live(data.five_day): return
	var pending=Tape.available(data).filter(func(k): return not data.five_day.get("night_line",{}).has(k))
	if pending.is_empty(): return
	var key=pending.back()
	var link=apps.action(apps.c.panel_body,"07 回线  /  "+Tape.ROLLS[key][1]+"    ·    比对录音",choose.bind(apps,key),"records")
	link.name="LineShortcut"

func render(apps,keys: Array):
	var c=apps.c; var data=c.public; var f=data.five_day
	if campaign_seed!=int(data.seed):
		campaign_seed=int(data.seed); selected=""; confirm=""
	if not selected in keys: selected=keys.back(); confirm=""
	var archive=f.get("night_line",{})
	var root=c.panel_body
	var index=apps.row(root)
	index.visible=keys.size()>1
	for key in keys:
		var info=Tape.ROLLS[key]
		var label=info[0]+"   "+info[1]+("  /  "+archive[key] if archive.has(key) else "")
		var button=apps.action(index,label,choose.bind(apps,key))
		if selected==key: button.add_theme_stylebox_override("normal",apps.box(Color.BLACK,apps.ACCENT,12))
	var roll=Tape.ROLLS[selected]
	var source=apps.card(root)
	apps.text(source,"原始记录    /    "+roll[1],17,apps.ACCENT)
	for id in roll[2]:
		var evidence=data.evidence[id]
		apps.text(source,evidence.source+"     "+evidence.text,19)
	if archive.has(selected):
		var track=archive[selected]
		var output=apps.card(root,"07   /   已封存    ·    "+track+" 轨",Tape.clip(f,selected,track))
		signal_strip(output,track)
		apps.text(output,data.evidence.get("line_"+selected,{}).get("text",""),23)
		for id in ["line_brake","line_receipt"]:
			if data.evidence.has(id): apps.text(output,data.evidence[id].text,18,apps.ACCENT)
		return
	if not Tape.live(f):
		apps.text(root,"制动杆已经落下。未保存的录音只剩下电流声。",19,apps.MUTED)
		return
	apps.text(root,"同一通电话，两份转写。哪一轨和原始记录对得上？",21)
	var choices=apps.row(root)
	for track in ["A","B"]:
		var box=apps.card(choices)
		signal_strip(box,track)
		var line=apps.text(box,Tape.clip(f,selected,track),21)
		line.size_flags_vertical=Control.SIZE_EXPAND_FILL
		var choice=apps.action(box,"保留 "+track+" 轨",choose.bind(apps,selected,track))
		choice.name="LineTrack"+track
		if confirm==track: choice.add_theme_stylebox_override("normal",apps.box(Color.BLACK,apps.ACCENT,12))
	apps.text(root,"本机耗电 3%    /    全队共用一份底带，另一轨会被抹去。",17,apps.MUTED)
	if confirm!="":
		var controls=apps.row(root)
		apps.action(controls,"重新比对",choose.bind(apps,selected))
		var save=apps.action(controls,"确认封存 "+confirm+" 轨",submit.bind(apps,selected,confirm))
		save.name="LineConfirm"

func submit(apps,key: String,track: String):
	confirm=""
	apps.c.request("five_line",key+":"+track,"phone")

func signal_strip(parent: Control,track: String):
	var strip=SignalStrip.new()
	strip.phase=1 if track=="A" else 3
	if track=="B": strip.ink=Color("aec5da")
	strip.mouse_filter=Control.MOUSE_FILTER_IGNORE
	strip.custom_minimum_size.y=43
	parent.add_child(strip)
