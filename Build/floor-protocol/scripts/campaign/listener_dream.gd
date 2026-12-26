extends RefCounted
## Between fastening the last bolt and the real garage breach. This borrows
## the existing seven-second sleep shot, and never changes its host clock.
const Puppet=preload("res://scripts/campaign/listener_puppet.gd")
const Lids=preload("res://shaders/listener_lids.gdshader")
var c
var puppet: Puppet
var lens: Camera3D
var shade: ColorRect
var hint: Label
var shut=0.
var last=-1.
var missed=false
var caught=false
var covered=false

static func first_sleep(view: Dictionary,scene: Dictionary) -> bool:
	var story=view.get("five_day",{})
	return scene.get("station","")=="bed" and not scene.get("nightmare",false) \
		and story.get("event","")=="D3-06" and not story.get("world",{}).get("night",{}).get("resting",true)

func begin(chapter,camera: Camera3D,fade: ColorRect):
	c=chapter; lens=camera; shade=fade
	puppet=Puppet.new()
	lens.add_child(puppet)
	shade.material=ShaderMaterial.new()
	shade.material.shader=Lids
	hint=Label.new()
	hint.text="按住右键　闭眼"
	hint.mouse_filter=Control.MOUSE_FILTER_IGNORE
	hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	hint.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size",22)
	hint.add_theme_color_override("font_color",Color("e2d9c6"))
	hint.add_theme_color_override("font_outline_color",Color("0c1011"))
	hint.add_theme_constant_override("outline_size",5)
	hint.modulate.a=0.
	shade.add_sibling(hint)
	hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	hint.offset_top=-132.
	hint.offset_bottom=-62.

func sound(at: float,name: String,side: Vector3,level: float,t: float):
	# Skip past cues on resume rather than firing them as a burst.
	if last>=0. and last<at and t>=at and t-at<.33:
		c.game.sound.spatial(name,lens.to_global(side),level)

func frame(t: float):
	var dt=clampf(t-last,0.,.14) if last>=0. else 0.
	var closed=c.game.pointer.focused and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	shut=move_toward(shut,1. if closed else 0.,dt*(7.5 if closed else 4.3))
	var opening=1.-smoothstep(1.84,2.67,t)+smoothstep(2.87,3.52,t)*(1.-smoothstep(5.63,5.99,t))+smoothstep(6.23,7.2,t)
	opening*=1.-shut*smoothstep(2.28,2.75,t)*(1.-smoothstep(5.99,6.22,t))
	shade.color=Color.WHITE
	shade.material.set_shader_parameter("opening",opening)
	shade.material.set_shader_parameter("warmth",smoothstep(2.2,3.,t)*(1.-smoothstep(5.9,6.6,t)))
	# Only a closed lid picks up the moving shadows, never the room or face.
	shade.material.set_shader_parameter("touch",smoothstep(3.13,4.28,t)*(1.-smoothstep(4.89,5.41,t))*shut)
	hint.modulate.a=smoothstep(1.6,2.16,t)*(1.-smoothstep(4.10,4.65,t))*(1.-shut)
	sound(1.81,"bed_drip",Vector3(-.55,.25,-1.04),-17.,t)
	sound(2.62,"rain_tap",Vector3(.39,.17,-.71),-12.,t)
	sound(2.92,"rain_tap",Vector3(-.26,.19,-.55),-17.,t)
	sound(3.56,"five_reverse_breath",Vector3(.14,.0,-.63),-19.,t)
	if t>=5.13 and not covered and not caught:
		covered=shut>.78
		caught=not covered
	if covered:
		puppet.hide()
		sound(5.19,"cloth",Vector3(-.33,-.11,-.35),-19.,t)
		sound(5.62,"step_wet",Vector3(.62,.8,-1.64),-17.,t)
		sound(6.04,"step_wet",Vector3(1.54,1.3,-2.03),-21.,t)
	elif t>2.72 and t<6.09:
		if t>3.44 and shut>.94: missed=true
		# There is no catch-up on reopening: what moved in the dark is
		# already at the pillow. Keeping the eyes shut leaves only a sound.
		var recoil=smoothstep(4.36,4.95,t)
		var snap=smoothstep(5.13,5.32 if c.game.head_bob else 5.57,t)
		var look=smoothstep(3.04,4.24,t)
		var length=lerpf(1.12,.54,look)+recoil*.18
		if missed: length=minf(length,.404)
		length=lerpf(length,.345 if c.game.head_bob else .46,snap)
		var tilt=-.56+look*.41+.36*recoil-.29*snap
		var at=Vector3(-.26*(1.-look)+.046*sin(t*3.6),.18*(1.-look)+.026-.037*snap,-length)
		puppet.hang(lens.global_transform*Transform3D(Basis.IDENTITY,at),lens.global_position,t,tilt,smoothstep(3.54,4.27,t),.17*look+.80*snap,0.,-snap,.32)
		for i in 2:
			var s=-1. if i==0 else 1.
			var finger=smoothstep(2.9+i*.21,4.13,t)
			puppet.grasp(i,Vector3(s*(.47-.21*finger-.092*snap),.20-.16*finger+.078*s,.042),
				.46+.29*sin(7.*t+i),.27*s,.07)
		sound(5.19,"alien_071",Vector3(.07,.06,-.38),-15.,t)
		sound(5.29,"attack_grab",Vector3(-.33,-.11,-.35),-17.,t)
	else: puppet.hide()
	last=t
