extends Node3D
## Convex security mirror. The campaign already puts the observer's own
## body on 4, the actual world and other occupants on 1, and hands on 2.
## Look back into this car. Never hide, clone or reassign an avatar.
const Eye=preload("res://scripts/campaign/safe07_afterimage.gd")
const Cast=preload("res://scripts/campaign/casting_surface.gd")
const ANCHOR=Vector3(-1.095,1.783,-3.135)
const WORLD=1
const BODY=4
const SILVER=8
const HZ=14
var pane: MeshInstance3D
var film: ShaderMaterial
var feed: SubViewport
var camera: Camera3D
var sample_at=-1
var missing=false

static func layers(view: Dictionary,peer: int,relay: bool) -> int:
	return WORLD if relay and Eye.personal(view,peer) else (WORLD|BODY)

func build():
	name="ConductorMirror"
	position=ANCHOR
	var rim=Cast.new()
	rim.turn(Vector3.ZERO,[Vector2(.288,-.05),Vector2(.331,-.017),Vector2(.337,.01),Vector2(.333,.042),Vector2(.322,.055),Vector2(.309,.049)],Cast.LIGHT,Cast.ZINC,64,Cast.FACE)
	rim.turn(Vector3.ZERO,[Vector2(.32,.049),Vector2(.31,.056),Vector2(.303,.052),Vector2(.302,.041),Vector2(0.,.041)],Cast.LIGHT,Cast.RUBBER,64,Cast.FACE)
	for n in 6:
		var a=n*TAU/6.
		rim.stud(Vector3(.325*sin(a),.325*cos(a),.053),.64)
	for side in [-1.,1.]:
		var p=Vector3(.18*side,.263,0)
		rim.rod(p+Vector3(0,.092,-.044),p,.024,Cast.LIGHT,Cast.ZINC,16)
		rim.stud(p+Vector3(0,.086,-.032),.93)
	rim.attach(self,"SpunRim")
	var surface=QuadMesh.new(); surface.size=Vector2(.615,.615)
	pane=MeshInstance3D.new()
	pane.layers=SILVER
	pane.mesh=surface; pane.position.z=.049
	pane.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pane)
	film=ShaderMaterial.new(); film.shader=Shader.new()
	film.shader.code="""shader_type spatial;
render_mode unshaded, fog_disabled;
uniform sampler2D reflected : source_color, filter_linear;
uniform sampler2D age : source_color, filter_linear_mipmap;
uniform bool wired = false;
uniform float exposure = 1.;
void fragment(){
	vec2 p=UV*2.-1.;
	float r=dot(p,p);
	if(r>1.){discard;}
	vec2 at=.5+p*vec2(-.5,.5)*(.68+.32*r);
	vec3 plate=texture(age,UV).rgb;
	vec3 car=wired ? texture(reflected,at).rgb : plate*.18;
	float glint=1.-smoothstep(.016,.038,abs(p.y+.64-.19*p.x+.29*r));
	float speck=smoothstep(.46,.88,r);
	car*=vec3(.87,.94,1.)*(1.11-.36*r);
	ALBEDO=car+exposure*(plate*(.027+speck*.17)+glint*vec3(.11,.095,.064));
}"""
	film.set_shader_parameter("age",preload("res://assets/fieldwork/old_zinc.png"))
	pane.material_override=film

func wire():
	# A single low-frequency, short-range camera. It cannot see this
	# silvered surface, or the separate first-person hand and phone layer.
	feed=SubViewport.new()
	feed.size=Vector2i(320,320)
	feed.world_3d=get_world_3d()
	feed.gui_disable_input=true
	feed.positional_shadow_atlas_size=512
	feed.render_target_update_mode=SubViewport.UPDATE_DISABLED
	add_child(feed)
	camera=Camera3D.new()
	camera.near=.065; camera.far=4.34; camera.fov=83.
	camera.cull_mask=WORLD
	feed.add_child(camera); camera.current=true
	film.set_shader_parameter("reflected",feed.get_texture())
	film.set_shader_parameter("wired",true)

func reflect_car(c,clock: float,passed: bool,light_level: float) -> bool:
	var p=c.game.local_player
	if not is_instance_valid(p) or not p.camera.current or DisplayServer.get_name()=="headless": return false
	var at=p.camera.global_position
	var to_lens=global_position-at
	if to_lens.length_squared()>18. or global_basis.z.dot(to_lens)>-.1 or -p.camera.global_basis.z.dot(to_lens.normalized())<.31: return false
	var frame=floori(clock*HZ)
	var mask=layers(c.public,c.game.multiplayer.get_unique_id(),passed)
	if not is_instance_valid(feed): wire()
	if frame==sample_at and camera.cull_mask==mask: return true
	sample_at=frame
	if mask==WORLD and not missing and c.active:
		c.game.sound.spatial("other_glass",pane.global_position,-14.)
	missing=mask==WORLD
	# Keep the doors and a neighbour in view beside the reflected face.
	# Moving across the cab changes the angle, not the boarding ledger.
	var centre=get_parent().to_global(Vector3(0,1.28,-1.53))
	var focus=centre.lerp(at-Vector3.UP*.18,.59)
	# The SubViewport does not inherit the car's transform across stops.
	camera.look_at_from_position(to_global(Vector3(0,0,.112)),focus)
	camera.cull_mask=mask
	film.set_shader_parameter("exposure",light_level)
	feed.render_target_update_mode=SubViewport.UPDATE_ONCE
	return true
