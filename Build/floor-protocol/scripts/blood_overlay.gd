extends Control
## One short spray per hit. No redraws or scene reads between impacts.
const HEIGHT=preload("res://assets/fieldwork/dew_height.png")
const GLAZE=preload("res://shaders/impact_spray.gdshader")
const LIFE=2.6
var stains=[]
var elapsed=0.0
var serial=0

func _ready():
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	set_process(false)

func impact(point: Vector2,index: int):
	var rng=RandomNumberGenerator.new()
	rng.seed=7919+index*217+serial*43
	serial+=1
	var canvas=get_viewport_rect().size
	var shift=(point/canvas-Vector2(.5,.5)).clamp(Vector2(-.34,-.34),Vector2(.34,.34))*.44
	var side=1. if (index+serial)%2==0 else -1.
	# Asymmetric deposits: a coarse side, a faint opposite mist and a splash
	# across a corner. Protect the aim point and subtitles at any aspect.
	for k in 3:
		var pos=Vector2([.34,-.38,.26][k]*side,[.014,-.03,-.38][k])
		pos+=Vector2(rng.randf_range(-.035,.035),rng.randf_range(-.088,.088))+shift
		var radius=Vector2([.24,.17,.26][k],[.48,.43,.23][k])
		var drop=TextureRect.new()
		drop.texture=HEIGHT
		drop.mouse_filter=Control.MOUSE_FILTER_IGNORE
		drop.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		add_child(drop)
		drop.anchor_left=.5+pos.x-radius.x; drop.anchor_top=.5+pos.y-radius.y
		drop.anchor_right=.5+pos.x+radius.x; drop.anchor_bottom=.5+pos.y+radius.y
		var tint=ShaderMaterial.new()
		tint.shader=GLAZE
		tint.set_shader_parameter("dew",HEIGHT)
		tint.set_shader_parameter("offset",Vector2(rng.randf(),rng.randf()))
		tint.set_shader_parameter("scale_factor",rng.randf_range(.23,.39)+(.15 if k==1 else 0.))
		tint.set_shader_parameter("fall",rng.randf_range(.044,.097))
		tint.set_shader_parameter("centre",pos)
		tint.set_shader_parameter("radius",radius)
		tint.set_shader_parameter("handed",signf(pos.x))
		tint.set_shader_parameter("opacity",[.96,.7,.82][k])
		drop.material=tint
		stains.append({"node":drop,"born":elapsed})
	while stains.size()>12: stains.pop_front().node.queue_free()
	set_process(true)

func clear():
	for s in stains: s.node.hide(); s.node.queue_free()
	stains.clear()
	set_process(false)

func _process(delta):
	elapsed+=delta
	while not stains.is_empty() and elapsed-stains.front().born>=LIFE: stains.pop_front().node.queue_free()
	if stains.is_empty(): set_process(false)
	for s in stains: s.node.material.set_shader_parameter("age",(elapsed-s.born)/LIFE)
