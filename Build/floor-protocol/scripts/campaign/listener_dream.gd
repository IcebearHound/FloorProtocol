extends RefCounted
## Between fastening the last bolt and the real garage breach. This borrows
## the existing seven-second sleep shot, and never changes its host clock.
const Puppet=preload("res://scripts/campaign/listener_puppet.gd")
const Lids=preload("res://shaders/listener_lids.gdshader")
var c
var puppet: Puppet
var lens: Camera3D
var shade: ColorRect
var hint: Eyelid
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
	hint=Eyelid.new()
	hint.modulate.a=0.
	shade.add_sibling(hint)

func sound(at: float,name: String,side: Vector3,level: float,t: float):
	# Skip past cues on resume rather than firing them as a burst.
	if last>=0. and last<at and t>=at and t-at<.33:
		c.game.sound.spatial(name,lens.to_global(side),level)

func frame(t: float):
	var dt=clampf(t-last,0.,.14) if last>=0. else 0.
	var pad=c.game.field_pad
	var closed=c.game.pointer.focused and (Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) or (pad and pad.lids_down()))
	shut=move_toward(shut,1. if closed else 0.,dt*(7.5 if closed else 4.3))
	var opening=1.-smoothstep(1.84,2.67,t)+smoothstep(2.87,3.52,t)*(1.-smoothstep(5.63,5.99,t))+smoothstep(6.23,7.2,t)
	opening*=1.-shut*smoothstep(2.28,2.75,t)*(1.-smoothstep(5.99,6.22,t))
	shade.color=Color.WHITE
	shade.material.set_shader_parameter("opening",opening)
	shade.material.set_shader_parameter("warmth",smoothstep(2.2,3.,t)*(1.-smoothstep(5.9,6.6,t)))
	# Only a closed lid picks up the moving shadows, never the room or face.
	shade.material.set_shader_parameter("touch",smoothstep(3.13,4.28,t)*(1.-smoothstep(4.89,5.41,t))*shut)
	hint.pose(t,shut)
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

# Both marks live on the fade layer; no desktop pointer and no readable
# text remains once the player's lids meet. Match the actual grip to the lid.
class Eyelid extends Control:
	const Pad=preload("res://scripts/pad_caps.gd")
	const Ink=preload("res://scripts/registry_skin.gd")
	var travel=0.
	func _ready():
		mouse_filter=MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		offset_left=-103.; offset_right=103.
		offset_top=-127.; offset_bottom=-73.
		Pad.watch(queue_redraw)
	func pose(t: float,shut: float):
		modulate.a=smoothstep(1.42,2.02,t)*(1.-smoothstep(4.24,4.84,t))*(1.-shut*shut)
		if not is_equal_approx(shut,travel):
			travel=shut; queue_redraw()
	func mouse(at: Vector2):
		var rim=PackedVector2Array()
		for i in 33:
			var a=TAU*i/32.
			var v=Vector2(cos(a),sin(a))
			rim.append(at+Vector2(signf(v.x)*pow(absf(v.x),.76)*10.6,signf(v.y)*pow(absf(v.y),.84)*15.))
		draw_polyline(rim,Ink.INK,1.55,true)
		draw_line(at+Vector2(-10,-2),at+Vector2(10,-2),Ink.INK,1.25,true)
		draw_line(at+Vector2(0,-15),at+Vector2(0,-2),Ink.INK,1.25,true)
		# End before the arc crosses the horizontal divider. Sample 31 is
		# already below the inset edge and made the polygon self-intersect.
		var pressed=PackedVector2Array([at+Vector2(1.5,-3.6),at+Vector2(1.5,-12.46)])
		for i in range(25,31): pressed.append(at.lerp(rim[i],.85))
		pressed.append(at+Vector2(8.8,-3.6))
		draw_colored_polygon(pressed,Ink.RED)
	func _draw():
		# A dark centre only; fade each end into the shot.
		for x in range(0,206,2):
			var u=absf(x-102.)/103.
			draw_rect(Rect2(x,3,2,48),Color(.035,.039,.047,.83*(1.-smoothstep(.72,1.,u))))
		var warm=Ink.WARM.lerp(Ink.RED,travel)
		if Pad.active: Pad.glyph(self,Rect2(24,11,32,32),"LT",warm,travel>.15)
		else: mouse(Vector2(40,27))
		draw_string(Ink.BODY,Vector2(64,34),"按住",HORIZONTAL_ALIGNMENT_LEFT,-1,17,Ink.MUTED)
		draw_string(Ink.BODY,Vector2(104,35),"闭眼",HORIZONTAL_ALIGNMENT_LEFT,-1,20,Ink.INK)
		var upper=PackedVector2Array()
		var lower=PackedVector2Array()
		for i in 21:
			var x=i*.1-1.
			var h=1.-x*x
			upper.append(Vector2(166.+13.*x,27.+lerpf(-7.,4.,travel)*h))
			lower.append(Vector2(166.+13.*x,27.+lerpf(7.,4.,travel)*h))
		draw_polyline(lower,warm,1.45,true)
		if travel<.7: draw_circle(Vector2(166,27+travel*4.),4.*(1.-travel),Ink.WARM,true,-1.,true)
		draw_polyline(upper,warm,2.,true)
