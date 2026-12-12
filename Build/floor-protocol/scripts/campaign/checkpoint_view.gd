extends RefCounted

const Rules=preload("res://scripts/campaign/five_day_rules.gd")

static func lesson(c) -> String:
	var visitor=c.vitals.last_contact
	if visitor.is_empty(): return ""
	match c.public.five_day.event:
		"D1-02":
			if visitor=="aunt": return "她抬手时往后退。绕过墙角后按住 Ctrl 蹲行，别让脚步暴露你。"
		"D1-03","D2-01","D4-01": return "别把它关在屋里。从另一扇门绕出去，等它跟出来，再回屋关门。"
		"D2-02": return "后间太窄。听见动静就往柜台退，别停在门框里。"
		"D2-04": return "灯一亮就往便利店的大路跑，把巷门留在身后。"
		"D4-03": return "拍门声停了也别开门。先通过房内的监控确认走廊。"
		"D4-04": return "退回房间，关门隔断视线。院子里的警报能把它们引开。"
		"D5-03": return "井口的动静会招来访客。先让警报在别处响起来。"
	return "听见近处吸气就侧身让开。绕过墙角，再蹲下放轻脚步。"

static func show_in(c):
	var story=Rules.active(c.public)
	var bg=StyleBoxFlat.new()
	bg.bg_color=Color("16171af7"); bg.border_color=Color("bd7157"); bg.border_width_left=3
	bg.shadow_color=Color(0,0,0,.36); bg.shadow_size=20
	c.panel.add_theme_stylebox_override("panel",bg)
	c.panel.size=Vector2(700,284)
	c.panel.position=(c.panel.get_parent().size-c.panel.size)*.5
	var strip=HBoxContainer.new()
	c.panel_body.add_child(strip)
	var section=c.label(("DAY  %02d     /     "%c.public.get("day",1))+Rules.field_title(c.public) if story else "本 层 须 知",18)
	section.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	section.add_theme_color_override("font_color",Color("dbad91"))
	strip.add_child(section)
	var mark=c.label("记录中断",17); mark.autowrap_mode=TextServer.AUTOWRAP_OFF
	mark.add_theme_color_override("font_color",Color("cda792"))
	strip.add_child(mark)
	var outcome=str(c.public.get("outcome",""))
	if outcome.is_empty(): outcome="内门外的脚步逼近了。"
	var title=c.label(outcome,30 if outcome.length()<22 else 23)
	preload("res://scripts/horror_typography.gd").apply(title)
	c.panel_body.add_child(title)
	var hint=lesson(c) if story and c.game.authority else ""
	if not hint.is_empty(): c.panel_body.add_child(c.label(hint,20))
	var note="等待房主恢复检查点"
	if c.game.authority:
		var checkpoint=c.model.data.get("checkpoint",{})
		note="上次检查点"
		if Rules.active(checkpoint):
			note+="   /   "+Rules.field_title(checkpoint)
			if checkpoint.five_day.event=="D1-02" and checkpoint.five_day.done.has("parcel"): note+="  ·  已领取包裹"
		note+="      [ Enter ]  重试"
	var resume=c.label(note,17); resume.add_theme_color_override("font_color",Color("c8c3ba"))
	c.panel_body.add_child(resume)
	if not c.game.authority: return
	var retry=Button.new(); retry.text="从本阶段检查点恢复"; retry.custom_minimum_size=Vector2(0,48)
	retry.pressed.connect(func(): c.request("retry"))
	c.panel_body.add_child(retry)
