extends Node
## Local presentation reads public state only; it never changes gameplay truth.
const VHS = preload("res://addons/retro_horror_fx/components/retro_vhs_fx.tscn")
const WORN_TAPE = preload("res://addons/retro_horror_fx/presets/vhs_worn_tape.tres")
const CCTV = preload("res://addons/retro_horror_fx/components/retro_security_camera_fx.tscn")
const CCTV_PRESET = preload("res://addons/retro_horror_fx/presets/cctv_abandoned_facility.tres")
const Household = preload("res://scripts/campaign/household_tasks.gd")
const Experience = preload("res://scripts/campaign/five_day_experience.gd")
var game
var vhs
var tension := 0.0
var burst := 0.0
var last_cue := ""
var optical_enabled := true
var last_signal := Vector3.ZERO

func _ready():
	vhs = VHS.instantiate()
	vhs.name = "RetroHorrorVHS"
	vhs.layer = 2 # Above film (1), below HUD (4) and campaign UI (8).
	switch_layer(vhs, false)
	add_child(vhs)
	vhs.apply_preset(WORN_TAPE)
	vhs.set_parameter(&"intensity", 0.0)
	vhs.set_parameter(&"flicker_amount", 0.0)

# Both addon scenes already put a viewport copy immediately before their effect.
# Their own switch hides the rectangle, but not the copy. Park the whole layer.
static func switch_layer(fx, enabled: bool):
	if fx.effect_enabled != enabled: fx.set_effect_enabled(enabled)
	if fx.visible != enabled: fx.visible = enabled

## Never consult impostor identities, train truth or enemies through walls.
static func profile(home_active: bool, view: Dictionary, state: Dictionary) -> Dictionary:
	if home_active:
		var stage := str(view.get("stage", "home"))
		if stage == "home":
			var story=Experience.pacing(view)
			if not story.is_empty(): return story
			var day := clampi(int(view.get("day", 1)), 1, 5)
			return {"tension": .26 if Household.evening(view) else (.08 if day == 1 else .16 + (day - 2) * .055), "cue": "home"}
		var levels := {"intake": .10, "safe_night": .06, "morning": .24, "facility": .62}
		return {"tension": levels.get(stage, .08), "cue": stage}
	var metro := str(state.get("metro", {}).get("stage", "floor"))
	if metro != "floor":
		var levels := {"arriving": .38, "docked": .30, "departing": .12, "ambush": 1.0}
		return {"tension": levels.get(metro, .20), "cue": metro}
	var night := str(state.get("night_phase", "calm"))
	var level := float({"calm": .22, "omen": .50, "hunt": .82, "recovery": .16}.get(night, .22))
	var blackout := bool(state.get("blackout", false))
	return {"tension": maxf(level, .68) if blackout else level, "cue": "blackout" if blackout else night}

func _process(delta: float):
	if not is_instance_valid(game): return
	if optical_enabled != game.horror_fx:
		optical_enabled = game.horror_fx
		for fx in get_tree().get_nodes_in_group("retro_optical_fx"):
			switch_layer(fx, optical_enabled)
	var c = game.campaign
	var quality := 0 if game.graphics_quality == 0 else 1
	if vhs.quality != quality: vhs.quality = quality
	var active: bool = game.horror_fx and game.phase == "playing" and not c.paused
	if not active:
		tension = 0.0
		burst = 0.0
		last_cue = ""
		switch_layer(vhs, false)
		return
	var target := profile(c.active, c.public, game.state)
	var cue := str(target.cue)
	if last_cue != "" and cue != last_cue and cue in ["blackout", "hunt", "ambush", "story_danger"]:
		burst = 1.0
	last_cue = cue
	burst = move_toward(burst, 0.0, delta / 1.25)
	tension = lerpf(tension, float(target.tension), 1.0 - exp(-delta * 1.5))
	# Let the picture settle between threats. The tape tears on the cue,
	# not on every glance at a label or a distant silhouette.
	var strength := .025 * smoothstep(.24,.40,tension) + smoothstep(.24,.94,tension)*.35 + burst*.28
	if game.ui_block: strength *= .30
	# Keep tracking danger behind an opaque view without processing a blank world.
	switch_layer(vhs, strength >= .001 and not get_viewport().disable_3d)
	if not vhs.visible: return
	# The shader animates independently once the envelope has settled.
	var envelope := Vector3(tension, burst, strength)
	if last_signal.is_equal_approx(envelope): return
	last_signal = envelope
	vhs.set_parameter(&"intensity", strength)
	vhs.set_parameter(&"noise_amount", .012 + tension * .035 + burst * .055)
	vhs.set_parameter(&"scanline_amount", .045 + tension * .075)
	vhs.set_parameter(&"tracking_amount", .0002 + tension * .0012 + burst * .006)
	vhs.set_parameter(&"color_bleed", .0001 + tension * .0008)
	vhs.set_parameter(&"vignette_amount", .08 + tension * .20)
	vhs.set_parameter(&"signal_speed", .65 + tension * .5)

static func camera_fx(view: SubViewport, enabled: bool = true):
	if view.has_node("RetroSecurityCamera"): return
	var fx = CCTV.instantiate()
	fx.name = "RetroSecurityCamera"
	fx.layer = 2
	switch_layer(fx, enabled)
	fx.hud_visible = false
	view.add_child(fx)
	fx.set_process(false) # Only updates the hidden timestamp, not the signal.
	fx.apply_preset(CCTV_PRESET)
	fx.quality = 0
	fx.add_to_group("retro_optical_fx")
	fx.set_parameter(&"intensity", .58)
	fx.set_parameter(&"monochrome_amount", .66)
	fx.set_parameter(&"noise_amount", .055)
	fx.set_parameter(&"interference_amount", .075)
	fx.set_parameter(&"lens_distortion", .012)
	fx.set_parameter(&"zoom_amount", 0.0)
	fx.set_parameter(&"vignette_amount", .18)
