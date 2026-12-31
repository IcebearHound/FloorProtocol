extends RefCounted

const Rules=preload("res://scripts/campaign/five_day_rules.gd")
const Loss=preload("res://scripts/campaign/lost_departure.gd")

static func lesson(c) -> String:
	var visitor=c.vitals.last_contact
	if visitor.is_empty(): return ""
	match c.public.five_day.event:
		"D1-02":
			if visitor=="aunt": return "她抬手时往后退。绕过墙角后用 Ctrl 蹲行，别让脚步暴露你。"
		"D1-03","D2-01","D4-01": return "先拐弯甩开视线，再躲满十秒。当着它的面进柜，会被拖出来。"
		"D2-02": return "后间太窄。听见动静就往柜台退，别停在门框里。"
		"D2-04": return "她冲近时立刻转身，穿过铁门，一直跑回家。"
		"D4-03": return "拍门声停了也别开门。先通过房内的监控确认走廊。"
		"D4-04": return "退回房间，关门隔断视线。院子里的警报能把它们引开。"
		"D5-03": return "从卫生间下梯。闸门右侧先合闸，再转手轮。"
	return "听见近处吸气就侧身让开。绕过墙角，再蹲下放轻脚步。"

static func refused(c,reason: String):
	var note=c.panel_body.find_child("CheckpointUnavailable",true,false)
	if not is_instance_valid(note):
		c.message(reason)
		return
	note.text=reason+"按 Esc 返回值班室，原存档不变。"
	note.show()
	c.game.sound.ui("error")

static func can_leave(c) -> bool:
	var note=c.panel_body.find_child("CheckpointUnavailable",true,false)
	return is_instance_valid(note) and note.is_visible_in_tree()

static func show_in(c):
	var story=Rules.active(c.public)
	var extent=c.panel.get_parent().size
	var shadow=GradientTexture2D.new()
	shadow.gradient=Gradient.new()
	shadow.gradient.colors=PackedColorArray([Color("08090bff"),Color("08090b04")])
	shadow.fill_from=Vector2(.07,.86); shadow.fill_to=Vector2(.76,.27)
	var bg=StyleBoxTexture.new(); bg.texture=shadow
	c.panel.add_theme_stylebox_override("panel",bg)
	c.panel.position=Vector2.ZERO; c.panel.size=extent
	var inset=MarginContainer.new(); c.panel_body.add_child(inset)
	inset.add_theme_constant_override("margin_left",roundi(extent.x*.061))
	inset.add_theme_constant_override("margin_right",roundi(extent.x*.39))
	var passenger=story and c.public.five_day.failure in ["false_platform","false_platform_local"]
	inset.add_theme_constant_override("margin_top",maxi(0,mini(roundi(extent.y*.51),roundi(extent.y)-(435 if passenger else 384))))
	var stack=VBoxContainer.new(); inset.add_child(stack)
	stack.add_theme_constant_override("separation",15)
	var stamp="本 层 须 知"
	if story:
		stamp="DAY  %02d      /      "%c.public.get("day",1)+preload("res://scripts/campaign/phone_clock.gd").text(c.public)
	var time=c.label(stamp,19)
	time.add_theme_color_override("font_color",Color("ff9979"))
	stack.add_child(time)
	var outcome=str(c.public.get("outcome",""))
	if outcome.is_empty(): outcome="内门外的脚步逼近了。"
	var hint=lesson(c) if story and c.game.authority else ""
	if story:
		var f=c.public.five_day
		match f.failure:
			"camp":
				outcome="东门失守"
				hint="小车卡在门轨上。握住黄把手，推到底。"
				if f.done.has("track"): hint="一个人收门太慢。扶起路边的女人，她能帮上忙。"
				if f.done.has("survivor") and f.done.has("track"): hint="转动绞盘，别松手。她赶到时会握住另一边。"
				if f.done.has("close"): hint="他们从侧门进来了。等最后一个人进门，拉下插销。"
			"hatch":
				outcome="盖板被顶开了"
				hint=""
			"hatch_drag":
				outcome="被拖进了活板门下"
				var pad=preload("res://scripts/pad_caps.gd")
				hint="指针进入金色弧段时点按%s。命中三次挣脱，累计失误两次就会丧命。"%(" A" if pad.active else "空格")
			"false_platform":
				outcome="提前到站"
				hint=""
			"false_platform_local":
				outcome="回到广播之前"
				hint="全队同意回去，找回没能走出站台的人。"
	var title=c.label(outcome,58 if outcome.length()<12 else 35 if outcome.length()<23 else 26)
	preload("res://scripts/horror_typography.gd").apply(title)
	stack.add_child(title)
	if passenger:
		stack.add_child(preload("res://scripts/campaign/no_departure.gd").new(c.public.five_day,c.five_day.tv.cinema.reduced))
	if story and c.vitals.team_downed() and c.public.five_day.failure.is_empty():
		var line=preload("res://scripts/campaign/last_ring.gd").new()
		line.chapter=c
		stack.add_child(line)
	if story and c.public.five_day.failure=="hatch":
		var roles=preload("res://scripts/campaign/hatch_meter.gd").new()
		stack.add_child(roles)
		roles.show_lesson(c)
		var h=c.five_day.hatch_struggle
		if is_instance_valid(h.fittings): h.fittings.break_free(h)
	var checkpoint=c.model.data.get("checkpoint",{}) if c.game.authority else {}
	if not checkpoint is Dictionary or not checkpoint.get("five_day") is Dictionary or not checkpoint.five_day.get("done") is Dictionary or not checkpoint.five_day.get("branches") is Dictionary:
		checkpoint={}
	var retry_at=checkpoint.get("five_day",{})
	if story and c.public.five_day.event=="D4-01" and c.vitals.last_contact.begins_with("group_") and retry_at.get("event")=="D4-01" and not retry_at.branches.has("visitors"):
		stack.add_child(preload("res://scripts/campaign/porch_lesson.gd").new(retry_at.done))
	elif not hint.is_empty(): stack.add_child(c.label(hint,21))
	stack.add_spacer(false).custom_minimum_size.y=9
	var actions=HBoxContainer.new()
	actions.add_theme_constant_override("separation",24)
	stack.add_child(actions)
	if not c.game.authority: stack.add_child(c.label("等房主重试",19))
	if story and c.public.five_day.failure=="false_platform":
		var film=Loss.new()
		actions.add_child(Loss.replay_button(film.play))
		var ticket=Loss.Closeout.loss(c.public)
		# The whole group missed the lift. No SAFE-07 wristbands exist yet.
		if is_instance_valid(c.game.local_player): ticket.subject=c.game.local_player.name_tag
		c.game.hud.file_ticket(ticket)
		film.install(c.game.hud,c.panel.get_parent(),ticket,[inset])
		film.chapter_lease(c.panel,inset)
	if not c.game.authority: return
	var unavailable=c.label("",19)
	unavailable.name="CheckpointUnavailable"
	unavailable.hide()
	stack.add_child(unavailable)
	var action="从检查点重试"
	if Rules.active(checkpoint):
		action="重试　"+Rules.field_title(checkpoint)
		if checkpoint.five_day.event=="D1-02" and checkpoint.five_day.done.has("parcel"): action+="  ·  已领取包裹"
		if preload("res://scripts/campaign/platform_release.gd").cleared(c.public): action="回到 07 号门等车"
	var retry=preload("res://scripts/field_key.gd").new()
	retry.configure("Enter",action,func(): c.request("retry"))
	retry.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	actions.add_child(retry)
	actions.move_child(retry,0)
