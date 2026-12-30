extends RefCounted
## Coordinates in the exploration canvas. Captions, held interactions and
## the dashboard own their space first. Chips are laid out before map pins.
const GAP=10.
const DASH_HEIGHT=164.
var c
var hints
var feedback
var card_top=INF
var card_shift=0.
var layout=""

# The optional top-right slot follows the same floor as the director.
# The physical receiver and the dialogue skip key have their own priority.
static func hold_post(chapter) -> bool:
	if not chapter.active: return false
	if chapter.scene_has_floor() or chapter.vitals.view.busy(): return true
	if chapter.survival.close_call.visible or chapter.survival.hunt_warning.visible: return true
	if chapter.five_day.night.quiet_hud(chapter.public) or chapter.five_day.evacuation.ride.active(chapter.public): return true
	for control in [chapter.actions.textbox,chapter.actions.observation_hint,chapter.milestone_receipt]:
		if is_instance_valid(control) and control.is_visible_in_tree(): return true
	return chapter.interaction_indicator.visible and chapter.interaction_indicator.current.get("status","") in ["active","pending","blocked"]

func bind(chapter):
	c=chapter
	hints=c.icon_hints
	hints.lanes=self
	for node in hints.get_parent().get_children():
		if node.get_script()==hints.get_script() and node.is_notice:
			feedback=node
			feedback.lanes=self
			break

static func bounds(surface: Control,item: Control) -> Rect2:
	if not is_instance_valid(item) or not item.is_visible_in_tree() or item.modulate.a<=.01: return Rect2()
	var local=surface.get_global_transform_with_canvas().affine_inverse()*item.get_global_transform_with_canvas()
	return local*Rect2(Vector2.ZERO,item.size.max(item.get_combined_minimum_size()))

func occupied(surface: Control,include_prompt: bool,include_notice: bool) -> Array[Rect2]:
	var boxes: Array[Rect2]=[]
	for item in [c.actions.textbox,c.interaction_indicator,c.objective_hud,c.survival.close_call.caption,c.five_day.carbon.cue]:
		var area=bounds(surface,item)
		if area.has_area(): boxes.append(area.grow(GAP))
	if is_instance_valid(c.actions.observation_hint) and c.actions.observation_hint.is_visible_in_tree():
		boxes.append(c.actions.observation_hint.get_rect().grow(GAP))
	if c.survival.hunt_warning.visible:
		boxes.append(Rect2(surface.size*Vector2(.5,.126)-Vector2(225,40),Vector2(450,100)))
	if is_instance_valid(c.rides.gauge) and c.rides.gauge.is_visible_in_tree():
		boxes.append(Rect2(0,surface.size.y-DASH_HEIGHT,surface.size.x,DASH_HEIGHT))
	else:
		if c.survival.health_bar.is_visible_in_tree() and c.survival.health_bar.modulate.a>.01:
			boxes.append(Rect2(36,786,324,94))
		if c.campaign_inventory.slots.is_visible_in_tree() and c.campaign_inventory.slots.modulate.a>.01:
			boxes.append(c.campaign_inventory.slots.get_rect().grow(GAP))
			boxes.append(c.handbook.quickbar.get_rect().grow(GAP))
	if include_prompt and hints.is_visible_in_tree(): boxes.append(hints.ink_rect().grow(GAP))
	if include_notice and is_instance_valid(feedback) and feedback.is_visible_in_tree():
		boxes.append(feedback.ink_rect().grow(GAP))
	var toast=bounds(surface,c.services.notifications.toast)
	if toast.has_area(): boxes.append(toast.grow(GAP))
	var receipt=bounds(surface,c.game.hud.achievements.receipt)
	if receipt.has_area(): boxes.append(receipt.grow(GAP))
	return boxes

# A long, large-type walking subtitle can reach a held-action card even
# after its authored switch to a side layout. Keep the original offsets
# when the line clears, without moving or restarting the subtitle.
func fit_card(surface: Control):
	var card=c.interaction_indicator
	if not card.visible: return
	var box=card.get_rect()
	if layout==card.card_layout and is_equal_approx(card_top,card.offset_top):
		box.position.y-=card_shift
	var top=box.position.y
	var caption=bounds(surface,c.actions.textbox)
	if caption.has_area() and box.intersects(caption.grow(GAP)):
		var blocked: Array[Rect2]=[caption.grow(GAP)]
		var task=bounds(surface,c.objective_hud)
		if task.has_area(): blocked.append(task.grow(GAP))
		top=nearest(box,blocked,surface.size.y-16.)
	if not is_equal_approx(card.position.y,top): card.position.y=top
	card_shift=top-box.position.y
	card_top=card.offset_top
	layout=card.card_layout

# Jump over the entire obstructing rectangle, not just the last obstacle
# checked. This also handles a tall caption pushing a notice onto a key.
static func free_row(box: Rect2,obstacles: Array[Rect2],bottom: float,direction: int) -> float:
	for attempt in obstacles.size()+1:
		if box.position.y<12. or box.end.y>bottom: return INF
		var hit=false
		for other in obstacles:
			if not box.intersects(other): continue
			box.position.y=ceilf(other.end.y+3.) if direction>0 else floorf(other.position.y-box.size.y-3.)
			hit=true
			break
		if not hit: return box.position.y
	return INF

static func nearest(box: Rect2,obstacles: Array[Rect2],bottom: float) -> float:
	box.position.y=clampf(box.position.y,12.,maxf(12.,bottom-box.size.y))
	var down=free_row(box,obstacles,bottom,1)
	if down==box.position.y: return down
	var up=free_row(box,obstacles,bottom,-1)
	if not is_finite(down) and not is_finite(up): return box.position.y
	return up if box.position.y-up<=down-box.position.y else down
