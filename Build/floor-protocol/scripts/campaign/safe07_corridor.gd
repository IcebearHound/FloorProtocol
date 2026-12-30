extends SubViewport
## The spare head has the kitchen reel's framing marks, never its evidence.
## A bare hallway uses one still; the other exposure adds one isolated rig.
const Tape=preload("res://scripts/campaign/safe07_echo_tape.gd")
const Eye=preload("res://scripts/campaign/safe07_afterimage.gd")
const Actor=preload("res://scripts/staff_avatar.gd")
const STILL=preload("res://assets/afterimage/corridor.png")
const FONT=preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
const OUT=1.12
const RATE=Tape.RATE
const LAST=Tape.LAST
var frame=-1
var rolling=false
var time=0.
var subject
var shoulders
var shade: MeshInstance3D
var mark: Label
var serial=""
var personal=false
var foot: AudioStreamPlayer3D

func caption(at: Vector2,copy: String,tint: Color) -> Label:
	var label=Label.new(); add_child(label)
	label.position=at; label.text=copy
	label.add_theme_font_override("font",FONT)
	label.add_theme_font_size_override("font_size",23)
	label.add_theme_constant_override("outline_size",5)
	label.add_theme_color_override("font_outline_color",Color("14142a"))
	label.modulate=tint
	return label

func prepare(view: Dictionary,peer: int,point: AudioStreamPlayer3D):
	name="CorridorNegative"
	size=Vector2i(540,324)
	own_world_3d=true
	render_target_update_mode=SubViewport.UPDATE_DISABLED
	foot=point
	var world=Node3D.new(); add_child(world)
	var eye=Camera3D.new(); world.add_child(eye)
	eye.position=Vector3(0,1.59,0); eye.rotation.x=-.19; eye.fov=57
	eye.current=true
	var sky=Environment.new()
	sky.background_mode=Environment.BG_COLOR; sky.background_color=Color("17192b")
	sky.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	sky.ambient_light_color=Color("ffdead"); sky.ambient_light_energy=.44
	eye.environment=sky
	var negative=MeshInstance3D.new()
	var quad=QuadMesh.new()
	# Match the photograph's vanishing point. Crop the same small strip
	# off the top and bottom rather than changing the shape of the doors.
	var span=2.*tan(deg_to_rad(eye.fov*.5))*11.*size.x/size.y
	quad.size=Vector2(span,span*2./3.)
	var m=StandardMaterial3D.new()
	m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED; m.albedo_texture=STILL
	quad.material=m; negative.mesh=quad
	eye.add_child(negative); negative.position.z=-11.
	mark=caption(Vector2(18,9),"",Color("fff6e3"))
	caption(Vector2(363,9),"02    寝室外廊",Color("ffe4a9"))
	personal=Eye.personal(view,peer)
	serial=view.get("replacement",{}).get("serial","")
	if personal: cast_member(world,view)
	restart()

func cast_member(world: Node3D,view: Dictionary):
	var light=OmniLight3D.new()
	world.add_child(light)
	light.position=Vector3(-.72,2.36,-.86); light.omni_range=4.9
	light.light_color=Color("ffdcaf"); light.light_energy=1.47
	var rim=OmniLight3D.new()
	world.add_child(rim)
	rim.position=Vector3(.72,2.12,-4.5); rim.omni_range=4.2
	rim.light_color=Color("a6cdff"); rim.light_energy=1.4
	shade=MeshInstance3D.new()
	var patch=PlaneMesh.new(); patch.size=Vector2(1.14,.82); shade.mesh=patch
	var film=ShaderMaterial.new(); film.shader=Shader.new()
	film.shader.code="""shader_type spatial;
render_mode unshaded, depth_draw_never;
void fragment(){
	vec2 r=UV-.5;
	ALBEDO=vec3(.022,.009,.008);
	ALPHA=.71*exp(-dot(r,r)*15.);
}"""
	shade.material_override=film; world.add_child(shade)
	subject=Actor.new()
	world.add_child(subject); subject.remove_from_group("dialogue_actors")
	subject.build(false,0,Eye.Book.likeness(view,""))
	Tape.Band.wear(subject,serial)
	subject.set_process(false)
	subject.animation.play("motion/walk"); subject.animation.pause()
	if is_instance_valid(subject.skeleton):
		shoulders=Tape.Counter.CounterPose.new()
		shoulders.bind(subject,subject.skeleton)

func restart():
	rolling=true
	seek(0)

func seek(target: int):
	time=float(clampi(target,0,LAST))/RATE
	if target>=LAST: rolling=false
	expose()

func _process(delta):
	if not rolling: return
	time=minf(time+delta,float(LAST)/RATE)
	if int(time*RATE)>=LAST: rolling=false
	if int(time*RATE)!=frame: expose()

func expose():
	var prior=frame
	frame=int(time*RATE)
	mark.text="08:20:%02d  /  %02d"%[frame/RATE,frame%RATE]
	# The steps are on both tracks. Only the person who hears the voice
	# at the wicket sees the source. No sound on a seek or a paused frame.
	if rolling and frame-prior==1 and frame in [3,7,11,15,19,23,27] and is_instance_valid(foot):
		foot.volume_db=-24.+frame*.36; foot.pitch_scale=.86 if frame%8==3 else .98
		foot.play()
	if personal: pose()
	render_target_update_mode=SubViewport.UPDATE_ONCE

func pose():
	var t=frame/float(RATE)
	var tail=clampf((t-3.)/OUT,0.,1.)
	var stride=(minf(t,3.)+OUT*tail*(1.-.5*tail))/(3.+OUT*.5)
	var up=smoothstep(28.,38.,frame)
	var listen=smoothstep(36.,44.,frame)
	subject.position=Vector3(lerpf(-1.26,.143,stride),0.,lerpf(-6.05,-1.86,stride))
	subject.rotation.y=lerpf(.34,-.065,smoothstep(19.,34.,frame))
	shade.position=subject.position+Vector3(.06,.01,-.05)
	subject.animation.seek(fmod(stride*3.935+.068,1.)*subject.animation.get_animation("motion/walk").length,true)
	if is_instance_valid(shoulders):
		var hand=Vector3(-.319,1.08+.50*up,.33-.238*up)
		shoulders.show_hands({"right":subject.to_global(hand)},.08-.22*up,.43*listen)
		shoulders.approach=up
		shoulders.lean=.11*listen
	if is_instance_valid(subject.detailed_face):
		subject.detailed_face.set_instance_shader_parameter("blink",1. if frame in [12,32] else 0.)
