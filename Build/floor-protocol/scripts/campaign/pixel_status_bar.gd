extends RefCounted
## Preserve the Range contract for all four survival readouts.
const Strip = preload("res://scripts/campaign/snoblin_status_strip.gd")

static func create(kind: String) -> TextureProgressBar:
	var bar=Strip.new()
	bar.kind=kind
	bar.name=kind.capitalize()+"PixelBar"
	bar.mouse_filter=Control.MOUSE_FILTER_IGNORE
	bar.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	bar.position=Strip.LAYOUT[kind].position
	bar.size=Strip.LAYOUT[kind].size
	bar.fill_mode=TextureProgressBar.FILL_LEFT_TO_RIGHT
	bar.step=0.0
	bar.configure()
	if kind=="stamina":
		var unavailable=preload("res://scripts/campaign/stamina_unavailable.gd").new()
		unavailable.name="UnavailableCapacity"
		unavailable.position=Strip.TRACK.position; unavailable.size=Strip.TRACK.size
		bar.add_child(unavailable)
	return bar

static func update_stamina(bar: TextureProgressBar,p):
	bar.max_value=p.max_stamina(); bar.value=p.stamina
	var capacity=p.stamina_limit()/maxf(1,p.max_stamina())
	bar.get_node("UnavailableCapacity").available=capacity
	bar.set_rearm(capacity*p.SPRINT_REARM if p.sprint_exhausted else 0.0)
	bar.set_reserve(capacity*preload("res://scripts/after_run.gd").WARNING if p.view_running and not p.sprint_exhausted else 0.)
	bar.set_low_stance(p.crouching and p.free_look_presented)
	bar.set_rhythm(0 if bar.low else 2 if p.pace.locked else 1 if p.view_running and (p.pace.latched or p.pace.settled>0) else 0)
	bar.set_run(p.view_running)
	var posture="蹲行" if bar.low else "保持跑步" if bar.rhythm==2 else "奔跑" if bar.running else ""
	var limit=p.stamina_limit()
	var state="体力 %d / %d"%[roundi(p.stamina),roundi(limit)]
	var c=p.game.campaign
	var seconds=c.Nutrition.energy_seconds(c.public,p.peer_id) if is_instance_valid(c) and c.active else 0
	bar.set_energy(seconds)
	if seconds>0: state+=" · 体力恢复加速还剩 %d 秒"%seconds
	if capacity<1.: state+=" · 完整上限 %d · 灰色斜纹部分暂不可用"%roundi(p.max_stamina())
	if p.sprint_exhausted and limit>0.: state+=" · 回气中，恢复到 %d 可跑"%ceili(limit*p.SPRINT_REARM)
	elif bar.reserve>0. and bar.ratio<=bar.reserve: state+=" · 体力将尽"
	if not posture.is_empty(): state=posture+" · "+state
	if bar.accessibility_name!=state:
		bar.tooltip_text=state
		bar.accessibility_name=state
