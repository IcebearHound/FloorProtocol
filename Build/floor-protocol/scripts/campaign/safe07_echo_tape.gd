extends SubViewport
## Everyone receives the same recording. Never substitute the operator's
## face for the resident on the admission roll, even when they're offline.
const Replacement=preload("res://scripts/campaign/replacement.gd")
const Band=preload("res://scripts/campaign/ward_band.gd")
const Counter=preload("res://scripts/campaign/safe07_counter_service.gd")
const Press=preload("res://scripts/campaign/safe07_print.gd")
const Prompts=preload("res://scripts/campaign/safe07_actions.gd")
const Digits=preload("res://scripts/campaign/safe07_digits.gd")
const Print=preload("res://scripts/campaign/safe07_reception_print.gd")
const FONT=preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
const LAST=47
const RATE=8
const REVEAL=35
var double
var hands
var item: Node3D
var code: Label
var state: Sprite2D
var counter: Label
var time=0.0
var frame=-1
var rolling=false
var left=false
var kitchen=preload("res://scripts/campaign/canteen_negative.gd").new()

func write(at: Vector2,copy: String,px: int) -> Label:
	var text=Label.new(); text.position=at; text.text=copy
	text.add_theme_font_override("font",FONT)
	text.add_theme_font_size_override("font_size",px)
	text.add_theme_constant_override("outline_size",3)
	text.add_theme_color_override("font_outline_color",Color("0e192c"))
	add_child(text)
	return text

static func ink_circle(dish: Node3D,writing: bool=false) -> MeshInstance3D:
	var mark=MeshInstance3D.new(); var ink=TorusMesh.new()
	ink.inner_radius=.037; ink.outer_radius=.045; mark.mesh=ink
	if writing:
		var stroke=ShaderMaterial.new(); stroke.shader=Shader.new()
		stroke.shader.code="""shader_type spatial;
varying vec2 local;
uniform float amount = 0.0;
void vertex() { local = VERTEX.xz; }
void fragment(){
	if (atan(local.x, local.y) / 6.283185 + 0.5 > amount) { discard; }
	ALBEDO=vec3(.007,.01,.01);
}"""
		mark.material_override=stroke
	else:
		var mat=StandardMaterial3D.new(); mat.albedo_color=Color("141919"); mark.material_override=mat
	dish.add_child(mark); mark.position.y=-.039
	return mark

# The tape and the lift use the same face, evidence and hand contact.
static func appearance(c) -> String:
	if c.public.has("replacement"): return Replacement.likeness(c.public,"")
	return c.game.local_player.avatar.appearance

static func impostor(c,f,scene: Node3D,left: bool) -> Dictionary:
	var hands
	var item: Node3D
	var double=preload("res://scripts/staff_avatar.gd").new()
	scene.add_child(double); double.remove_from_group("dialogue_actors")
	double.build(false,0,appearance(c))
	var serial=Replacement.public_card(c.public).serial
	Band.wear(double,serial)
	double.set_process(false)
	double.animation.play("motion/carry"); double.animation.pause()
	if is_instance_valid(double.skeleton):
		hands=Counter.CounterPose.new(); hands.bind(double,double.skeleton)
	if left:
		item=c.safe07.bowl(); double.add_child(item)
		ink_circle(item)
	else:
		item=Node3D.new(); double.add_child(item)
		f.slab(item,Vector3.ZERO,Vector3(.333,.152,.005),"f2e4bd")
		Press.face(item,Vector3(0,0,.004),Vector2(.332,.151),Print.STOCK,Print.BREAKFAST,Basis.IDENTITY,.53)
		Digits.put(item,Vector3(.049,-.037,.006),serial,.035,Color("241508"))
		Print.refund(item,Vector3(.047,.003,.007),.031)
	return {"body":double,"hands":hands,"item":item}

static func present_item(double,hands,item,left: bool,show_item: float,look: float):
	var grip=Vector3(.04,1.12+.303*show_item,.359)
	item.position=grip
	item.rotation.x=-1.47*show_item if left else -.36
	item.rotation.z=-.052 if left else .093
	if is_instance_valid(hands):
		# Grip the back corners, not the registration number or the ink mark.
		var offset=Vector3(.152,-.028,-.045) if left else Vector3(.177,-.024,-.065)
		hands.show_hands({
			"left":double.to_global(grip+offset),
			"right":double.to_global(grip+Vector3(-offset.x,offset.y,offset.z))
		},lerpf(.18,-.38,look),.34*(1-look))

func prepare(c,f):
	size=Vector2i(720,432)
	own_world_3d=true; transparent_bg=false
	msaa_3d=Viewport.MSAA_2X
	positional_shadow_atlas_size=1024
	positional_shadow_atlas_quad_0=Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_1
	positional_shadow_atlas_quad_1=Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_1
	render_target_update_mode=SubViewport.UPDATE_DISABLED
	var scene=Node3D.new(); add_child(scene)
	left=c.public.evidence.has("morning_bowl")
	var receipt=Replacement.public_card(c.public)
	kitchen.prepare(scene,f,left,str(c.public.code),receipt.name)
	var subject=impostor(c,f,scene,left)
	double=subject.body; hands=subject.hands; item=subject.item
	code=write(Vector2(23,12),"",27)
	state=Sprite2D.new()
	state.texture=Prompts.STOCK; state.region_enabled=true
	state.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	state.region_filter_clip_enabled=true
	state.position=Vector2(621,32); state.scale=Vector2(.211,.2)
	add_child(state)
	counter=write(Vector2(642,14),"",24)
	counter.modulate=Color("ffeaba")
	var channel=Sprite2D.new()
	channel.texture=load(Press.STOCK%Print.PLATES)
	channel.region_enabled=true; channel.region_rect=Rect2(Print.CHANNEL)
	channel.region_filter_clip_enabled=true
	channel.position=Vector2(114,388); channel.scale=Vector2(.236,.236)
	add_child(channel)
	var stamp=write(Vector2(235,370),receipt.serial+"   "+receipt.name,24)
	stamp.modulate=Color("fff0ca")
	stamp.clip_text=true; stamp.size=Vector2(465,48)
	stamp.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	restart()

func restart():
	rolling=true; seek(0)

func seek(target: int):
	time=clampi(target,0,LAST)/float(RATE)
	if target>=LAST: rolling=false
	draw_frame()

func _process(delta):
	if not rolling: return
	time=minf(time+delta,LAST/float(RATE))
	if int(time*RATE)>=LAST: rolling=false
	if int(time*RATE)!=frame: draw_frame()

func draw_frame():
	frame=int(time*RATE)
	state.region_rect=Rect2(Prompts.plate(Prompts.PLAY if rolling else Prompts.STILL))
	counter.text="" if rolling else "%02d"%frame
	code.text="08:20:%02d  /  %02d"%[int(time),frame%RATE]
	# Fractional transport time selects the frame; it cannot alter the pose.
	kitchen.expose(frame)
	var u=frame/30. if frame<28 else 1.-pow(clampf(32.-frame,0.,4.),2.)/240.
	var cycle=.355+u*2.398
	var walking=1.-smoothstep(26.,32.,frame)
	var sway=sin(TAU*cycle)*walking
	var bob=cos(TAU*2.*cycle)*walking
	double.position=Vector3(lerpf(-.751,.203,u)+.024*sway,0,lerpf(-4.104,-1.02,u))
	double.rotation.y=.303-.108*smoothstep(24.,34.,frame)+.043*sway
	double.animation.seek(fmod(cycle,1.),true)
	var show_item=smoothstep(23.6,34.48,frame)
	var look=smoothstep(35.36,39.04,frame)
	present_item(double,hands,item,left,show_item,look)
	var catch=smoothstep(31.,35.,frame)*(1.-smoothstep(35.,39.,frame))
	var breath=.006*sin(frame*.43)
	var delta=Vector3(-.025*sway,.012*bob+.021*catch+breath,-.016*walking)
	var roll=.032*sway+.044*catch
	if is_instance_valid(hands):
		for side in hands.targets:
			var grip=double.to_local(hands.targets[side])-item.position
			if left:
				# Keep both thumbs on the rim, not through the porcelain.
				grip=Vector3(.159 if side=="left" else -.157,-.026-.007*show_item,-.029+.019*show_item)
			hands.targets[side]=double.to_global(item.position+delta+grip.rotated(Vector3.BACK,roll))
		hands.lean=.044*walking+.019*catch
		hands.head_yaw=lerpf(-.467,.104,smoothstep(2.,11.,frame))*(1.-look)
		hands.head_pitch=lerpf(.136+.112*show_item,-.276,look)+.016*bob
	item.position+=delta
	item.rotation.z+=roll
	if is_instance_valid(double.detailed_face):
		var eyes=smoothstep(33.,36.,frame)
		var blink=1. if frame in [8,29] else 0.
		var smile=.63*smoothstep(42.,47.,frame)
		double.detailed_face.set_instance_shader_parameter("blink",blink)
		double.detailed_face.set_instance_shader_parameter("offer",Vector4(-.59*(1.-eyes),lerpf(-1.48,.45,eyes),smile,1.-eyes))
	render_target_update_mode=SubViewport.UPDATE_ONCE
