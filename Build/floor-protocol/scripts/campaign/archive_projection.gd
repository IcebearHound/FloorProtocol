extends SubViewport
## One contact print for the wall and magnifier. Freeze two one-frame
## portraits; only the flat strip renderer wakes up when a wheel moves.
const Pair=preload("res://scripts/campaign/double_entry.gd")
const Actor=preload("res://scripts/staff_avatar.gd")
var film=ShaderMaterial.new()
var source: TextureRect
var faces=[]
var previous=Vector3.ZERO
var final=Vector3.ZERO
var motion=1.
var exposed=-1.
var warmup=0

func setup():
	name="ContactPrint"
	size=Vector2i(432,432)
	disable_3d=true
	render_target_update_mode=SubViewport.UPDATE_DISABLED
	film.shader=preload("res://shaders/archive_plate.gdshader")
	source=TextureRect.new(); add_child(source)
	source.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	source.size=size; source.material=film

func portrait(skin: String) -> SubViewport:
	var view=SubViewport.new()
	view.size=size; view.own_world_3d=true
	view.render_target_update_mode=SubViewport.UPDATE_ONCE
	add_child(view)
	var person=Actor.new(); view.add_child(person)
	person.remove_from_group("dialogue_actors")
	person.build(false,0,skin)
	person.process_mode=Node.PROCESS_MODE_DISABLED
	var lens=Camera3D.new(); view.add_child(lens)
	lens.projection=Camera3D.PROJECTION_ORTHOGONAL; lens.size=.308
	lens.position=Vector3(0,1.687,1.36)
	var room=Environment.new()
	room.background_mode=Environment.BG_COLOR; room.background_color=Color("405680")
	room.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; room.ambient_light_color=Color("ffe8cc")
	room.ambient_light_energy=.67; lens.environment=room
	for side in [-1,1]:
		var bulb=DirectionalLight3D.new(); view.add_child(bulb)
		bulb.rotation_degrees=Vector3(-22,37 if side<0 else -118,0)
		bulb.light_energy=1.63 if side<0 else 2.35
	return view

func clear():
	if faces.is_empty(): return
	faces.clear()
	source.texture=null; film.set_shader_parameter("second_print",null)
	for node in get_children():
		if node is SubViewport: node.queue_free()
	exposed=-1.
	motion=1.
	render_target_update_mode=SubViewport.UPDATE_DISABLED

func sync(g,job: Dictionary,delta: float):
	var s=g.state
	if not s.reception_done or not is_instance_valid(g.local_player) or DisplayServer.get_name()=="headless": return
	var shift=Pair.shifts(job)
	var skin=preload("res://scripts/campaign/replacement.gd").likeness(s,g.local_player.avatar.appearance)
	var ids=[s.double_entry.face,skin]
	if faces!=ids:
		clear()
		faces=ids
		source.texture=portrait(ids[0]).get_texture()
		film.set_shader_parameter("second_print",portrait(ids[1]).get_texture())
		previous=shift; final=shift
		film.set_shader_parameter("wash",1. if job.done else 0.)
		exposed=1. if job.done else -1.
		warmup=3
	if shift!=final:
		previous=final
		for i in 3:
			previous[i]=shift[i]+wrapf(previous[i]-shift[i],-.5,.5)
		final=shift
		motion=0.
	if job.done and exposed<0.: exposed=0.
	if warmup<=0 and motion>=1. and (exposed<0. or exposed>=1.): return
	warmup=maxi(warmup-1,0)
	motion=minf(1.,motion+delta/.155)
	film.set_shader_parameter("advance",previous.lerp(final,smoothstep(0.,1.,motion)))
	if exposed>=0.:
		exposed=minf(1.,exposed+delta/.58)
		film.set_shader_parameter("wash",exposed)
	render_target_update_mode=SubViewport.UPDATE_ONCE
