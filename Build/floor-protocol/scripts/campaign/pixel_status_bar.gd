extends RefCounted
## Preserve the Range contract for all four survival readouts.
const Strip = preload("res://scripts/campaign/snoblin_status_strip.gd")

static func create(kind: String) -> TextureProgressBar:
	var bar=Strip.new()
	bar.kind=kind
	bar.name=kind.capitalize()+"PixelBar"
	bar.mouse_filter=Control.MOUSE_FILTER_IGNORE
	bar.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	bar.size=Vector2(242,27)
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
	bar.set_low_stance(p.crouching and p.free_look_presented)
	bar.set_rhythm(0 if bar.low else 2 if p.pace.locked else 1 if p.view_running and (p.pace.latched or p.pace.settled>0) else 0)
	bar.tooltip_text=("蹲行 · " if bar.low else "")+"体力 %d / %d · 完整上限 %d · 灰色斜纹部分暂不可用"%[p.stamina,p.stamina_limit(),p.max_stamina()]
