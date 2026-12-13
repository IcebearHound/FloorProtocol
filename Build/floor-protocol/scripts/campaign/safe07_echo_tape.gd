extends SubViewport
## An impossible, per-observer insert. This is the story's forged camera
## record, not a camera into the live map. No peer or actor enters that map.
const Counter=preload("res://scripts/campaign/safe07_counter_service.gd")
const FONT=preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
const LAST=47
const RATE=8
const REVEAL=35
var double
var hands
var item: Node3D
var code: Label
var state: Label
var time=0.0
var frame=-1
var rolling=false
var left=false
var cursor: ColorRect

func write(at: Vector2,copy: String,px: int) -> Label:
	var text=Label.new(); text.position=at; text.text=copy
	text.add_theme_font_override("font",FONT)
	text.add_theme_font_size_override("font_size",px)
	text.add_theme_constant_override("outline_size",3)
	text.add_theme_color_override("font_outline_color",Color("0b1818"))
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
static func impostor(c,f,scene: Node3D,left: bool) -> Dictionary:
	var hands
	var item: Node3D
	var double=preload("res://scripts/staff_avatar.gd").new()
	scene.add_child(double); double.remove_from_group("dialogue_actors")
	double.build(false,0,c.game.local_player.avatar.appearance)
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
		f.slab(item,Vector3(0,.054,.004),Vector3(.265,.012,.003),"584038")
		f.ink(item,Vector3(0,-.019,.006),"13   S-"+str(c.public.code),.053,"241508")
		for i in 8: f.slab(item,Vector3(.157,i*.018-.066,.001),Vector3(.007,.009,.006),"2e2824")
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
	render_target_update_mode=SubViewport.UPDATE_DISABLED
	var scene=Node3D.new(); add_child(scene)
	left=c.public.evidence.has("morning_bowl")
	# Only rebuild the slice seen by the ceiling lens.
	f.slab(scene,Vector3(0,-.09,0),Vector3(12,.18,14),"998d76")
	f.slab(scene,Vector3(0,1.6,-3),Vector3(10,3.2,.1),"526365")
	f.slab(scene,Vector3(0,1.14,-2.93),Vector3(10,.12,.04),"222926")
	f.slab(scene,Vector3(0,2.17,-2.92),Vector3(4,.97,.06),"172928")
	f.ink(scene,Vector3(0,2.24,-2.862),"03    /    集 中 配 餐",.238)
	f.ink(scene,Vector3(0,1.94,-2.86),"早餐    13 份",.16)
	f.slab(scene,Vector3(0,.45,-1.7),Vector3(3.12,.9,.84),"425758")
	f.slab(scene,Vector3(0,.934,-1.7),Vector3(3.19,.068,.92),"d5ceb8")
	for i in 2:
		var x=3.44 if i else -3.44
		f.slab(scene,Vector3(x,1.57,.12),Vector3(3,3.14,.22),"788986")
		f.slab(scene,Vector3(x,.84,.24),Vector3(3,.082,.19),"355656")
	var lens=Camera3D.new(); scene.add_child(lens); lens.fov=48; lens.near=.035
	lens.position=Vector3(0,2.15,3.51); lens.look_at(Vector3(0,1.033,1.22))
	var env=Environment.new()
	env.background_mode=Environment.BG_COLOR; env.background_color=Color("132d31")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color=Color("e6eeeb"); env.ambient_light_energy=.35
	lens.environment=env; lens.current=true
	var top=OmniLight3D.new(); scene.add_child(top); top.position=Vector3(-1.34,2.59,1.54)
	top.omni_range=5; top.light_energy=1.81
	var rim=OmniLight3D.new(); scene.add_child(rim); rim.position=Vector3(.64,2.82,-1.35)
	rim.light_energy=2.32; rim.omni_range=3.24
	var subject=impostor(c,f,scene,left)
	double=subject.body; hands=subject.hands; item=subject.item
	code=write(Vector2(23,12),"",27)
	state=write(Vector2(539,12),"",24)
	var rail=ColorRect.new(); add_child(rail); rail.position=Vector2(28,397); rail.size=Vector2(664,4); rail.color=Color("aab9af")
	cursor=ColorRect.new(); add_child(cursor); cursor.size=Vector2(10,21); cursor.color=Color("ffffff")
	write(Vector2(25,347),"03   /   配餐口",22)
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
	state.text="回放   ×1" if rolling else "定格  %02d"%frame
	code.text="08:20:%02d  /  %02d"%[int(time),frame%RATE]
	cursor.position=Vector2(23+664*frame/float(LAST),388)
	var u=clampf(time/4.,0.,1.)
	# Same eight samples per second and identical poses in either direction.
	# A missed frame cannot advance the record in the live world.
	double.position=Vector3(-.89*(1-u),0,lerpf(-1.04,2.16,u))
	double.rotation.y=.21*(1-u)
	double.animation.seek(minf(time,4.)*.85,true)
	var show_item=smoothstep(2.95,4.31,time)
	var look=smoothstep(4.42,4.88,time)
	present_item(double,hands,item,left,show_item,look)
	render_target_update_mode=SubViewport.UPDATE_ONCE
