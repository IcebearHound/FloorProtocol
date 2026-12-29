extends CanvasLayer
## Read-only projection of the local player's survival stats, below both HUDs.
const Nutrition = preload("res://scripts/campaign/nutrition_rules.gd")
const WARNING_RATIOS = Vector4(0.30, 0.30, 0.30, 0.40)
const ATTACK_SPEED = 5.0
const RELEASE_SPEED = 2.5

var game: Node
var screen: ColorRect
var effect_material: ShaderMaterial
var strengths = Vector4.ZERO
var effect_time = 0.0
var player_instance_id = 0

func _ready() -> void:
	name = "SurvivalOverlay"
	layer = 3 # After DisplayBrightness (created first), before HUD layer 4 and campaign 8.
	screen = ColorRect.new()
	screen.name = "ScreenEdges"
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.focus_mode = Control.FOCUS_NONE
	effect_material = ShaderMaterial.new()
	effect_material.shader = preload("res://shaders/survival_overlay.gdshader")
	screen.material = effect_material
	add_child(screen)
	screen.hide()

static func severity(ratio: float, threshold: float) -> float:
	if ratio >= threshold or is_equal_approx(ratio, threshold):
		return 0.0
	return smoothstep(0.0, 1.0, clampf(1.0 - ratio / threshold, 0.0, 1.0))

func target_strengths() -> Vector4:
	var p = game.local_player
	var result = Vector4(
		severity(p.stamina / maxf(1.0, p.max_stamina()), WARNING_RATIOS.x),
		0.0, 0.0,
		severity(p.health / maxf(1.0, p.max_health()), WARNING_RATIOS.w)
	)
	var campaign = game.campaign
	if is_instance_valid(campaign) and campaign.enabled and campaign.active:
		var needs = Nutrition.state(campaign.public, p.peer_id)
		result.y = severity(float(needs.get("hydration", 100.0)) / 100.0, WARNING_RATIOS.y)
		result.z = severity(float(needs.get("hunger", 100.0)) / 100.0, WARNING_RATIOS.z)
	return result

func reset() -> void:
	strengths = Vector4.ZERO
	effect_time = 0.0
	player_instance_id = 0
	effect_material.set_shader_parameter("strengths", strengths)
	screen.hide()

func _process(delta: float) -> void:
	var p = game.local_player
	if game.phase != "playing" or not is_instance_valid(p):
		reset()
		return
	if p.captured or (is_instance_valid(game.spectator) and game.spectator.active) or p.death_until > float(game.state.get("elapsed", 0.0)):
		reset() # Execution and spectator views own their effects.
		return
	if is_instance_valid(game.campaign_loading) and game.campaign_loading.busy:
		reset()
		return
	if player_instance_id != p.get_instance_id():
		reset()
		player_instance_id = p.get_instance_id()
	var targets = target_strengths()
	for index in range(4):
		var speed = ATTACK_SPEED if targets[index] > strengths[index] else RELEASE_SPEED
		strengths[index] = lerpf(strengths[index], targets[index], 1.0 - exp(-speed * delta))
		if targets[index] == 0.0 and strengths[index] < 0.001:
			strengths[index] = 0.0
	effect_time = fmod(effect_time + delta, 3600.0)
	effect_material.set_shader_parameter("strengths", strengths)
	effect_material.set_shader_parameter("effect_time", effect_time)
	screen.visible = strengths != Vector4.ZERO
