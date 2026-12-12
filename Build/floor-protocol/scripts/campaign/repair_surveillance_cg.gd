extends RefCounted
## Local reenactment: a private World3D never alters the live neighbourhood.
const Repair=preload("res://scripts/campaign/five_day_repair_tool.gd")
const START_LINE=2
const EMPTY_LINE=4
const END_LINE=5
var c
var layer: CanvasLayer
var overlay: Control
var view: SubViewport
var visitor: Node3D
var material: ShaderMaterial
var box
var active=false
var finishing=false
var dismissed=false
var saved_ui=true
var clock=0.0
var fade=0.0
var last_tick=0
var empty=false
var empty_clock=-1.0
var stamp: Label
var camera: Camera3D
var performer

static func repair_entry(entry: Dictionary) -> bool:
	return str(entry.get("station",""))==Repair.WORKER and str(entry.get("voice_source","")) in ["actor","player"]

func on_line(entry: Dictionary,audible: bool):
	if not repair_entry(entry): return
	var text=str(entry.get("text",""))
	if text==str(Repair.WORK_LINES[0][2]): dismissed=false
	if text==str(Repair.WORK_LINES[END_LINE][2]):
		if active: finishing=true; fade=0
		return
	if not active and text==str(Repair.WORK_LINES[START_LINE][2]) and audible and not dismissed: start()
	if not active: return
	if text==str(Repair.WORK_LINES[EMPTY_LINE][2]): empty=true; empty_clock=clock
	box.present(str(entry.speaker),text,str(entry.id))

func start():
	if c==null or not c.active or c.paused or c.failure or c.panel.visible or not c.actions.talking.is_empty() or c.life_view.sleeping: return
	var p=c.game.local_player
	if not is_instance_valid(p) or p.hidden or p.downed or p.traversing: return
	active=true; finishing=false; empty=false; empty_clock=-1; clock=0; fade=0; last_tick=Time.get_ticks_msec()
	saved_ui=c.ui.visible; c.ui.hide(); c.game.ui_block=true; c.game.pointer.suspend()
	layer=CanvasLayer.new(); layer.name="RepairSurveillanceCG"; layer.layer=121; c.add_child(layer)
	overlay=Control.new(); layer.add_child(overlay); overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); overlay.mouse_filter=Control.MOUSE_FILTER_IGNORE; overlay.modulate.a=0
	var black=ColorRect.new(); black.color=Color.BLACK; overlay.add_child(black); black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); black.mouse_filter=Control.MOUSE_FILTER_IGNORE
	view=SubViewport.new(); view.size=Vector2i(960,540); view.own_world_3d=true; view.transparent_bg=false; view.render_target_update_mode=SubViewport.UPDATE_ALWAYS; view.msaa_3d=Viewport.MSAA_2X; layer.add_child(view)
	build_scene()
	var image=TextureRect.new(); overlay.add_child(image); image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); image.offset_top=42; image.offset_bottom=-172; image.texture=view.get_texture(); image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE; image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED; image.mouse_filter=Control.MOUSE_FILTER_IGNORE
	material=ShaderMaterial.new(); material.shader=preload("res://shaders/repair_surveillance.gdshader"); image.material=material
	var title=c.label("昨夜 · 楼道监控回放",22); overlay.add_child(title); title.position=Vector2(44,12); title.size=Vector2(640,30)
	stamp=c.label("",19); overlay.add_child(stamp); stamp.position=Vector2(140,64); stamp.size=Vector2(800,30)
	var hint=c.label("Esc · 返回现场",18); overlay.add_child(hint); hint.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT); hint.offset_left=-220; hint.offset_top=12; hint.offset_right=-30; hint.offset_bottom=40
	box=preload("res://scripts/dialogue/ev_textbox.gd").new(); box.voiced=false; box.silent=true; overlay.add_child(box)
	box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE); box.offset_left=150; box.offset_right=-150; box.offset_top=-158; box.offset_bottom=-22

func block(at: Vector3,size: Vector3,color: Color,parent: Node3D) -> MeshInstance3D:
	var mesh=MeshInstance3D.new(); var shape=BoxMesh.new(); shape.size=size; mesh.mesh=shape
	var skin=StandardMaterial3D.new(); skin.albedo_color=color; skin.roughness=1.0; mesh.material_override=skin; parent.add_child(mesh); mesh.position=at; return mesh

func build_scene():
	var scene=Node3D.new(); scene.name="LastNight101"; view.add_child(scene)
	var env=WorldEnvironment.new(); env.environment=Environment.new(); env.environment.background_mode=Environment.BG_COLOR; env.environment.background_color=Color("101613"); env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color=Color("849389"); env.environment.ambient_light_energy=.65; scene.add_child(env)
	block(Vector3(0,-.1,-3),Vector3(4,.2,12),Color("4a514e"),scene)
	block(Vector3(-2,1.5,-3),Vector3(.18,3,12),Color("7a8279"),scene)
	block(Vector3(2,1.5,-3),Vector3(.18,3,12),Color("7a8279"),scene)
	block(Vector3(0,3,-3),Vector3(4,.16,12),Color("5c665d"),scene)
	block(Vector3(0,1.5,-9),Vector3(4,3,.16),Color("687168"),scene)
	for z in [0.0,-4.5]:
		for x in [-1.89,1.89]:
			block(Vector3(x,1.12,z),Vector3(.05,2.24,1.14),Color("242a26"),scene)
			block(Vector3(x*.984,1.06,z),Vector3(.07,2.10,1.0),Color("51483e"),scene)
			block(Vector3(x*.955,1.02,z+.34),Vector3(.12,.04,.17),Color("abb3a6"),scene)
			var plate=Label3D.new(); scene.add_child(plate); plate.text="101" if x<0 and z==0 else "102" if z==0 else "103" if x<0 else "104"; plate.position=Vector3(x*.96,2.48,z); plate.rotation.y=PI/2 if x<0 else -PI/2; plate.font_size=60; plate.pixel_size=.0035; plate.no_depth_test=false
	for z in [1.0,-4.0,-8.0]:
		block(Vector3(0,2.89,z),Vector3(.18,.05,.9),Color("d7dfcf"),scene)
		var light=OmniLight3D.new(); scene.add_child(light); light.position=Vector3(0,2.65,z); light.light_color=Color("b8d1bb"); light.light_energy=.65; light.omni_range=5
	for z in range(-9,4): block(Vector3(0,.003,z),Vector3(3.8,.006,.016),Color("343c36"),scene)
	visitor=preload("res://scripts/staff_avatar.gd").new(); visitor.name="UnknownMeterReader"; scene.add_child(visitor); visitor.build(false,3,"characters/employee")
	camera=Camera3D.new(); scene.add_child(camera); camera.position=Vector3(1.62,2.7,3.0); camera.fov=66; camera.near=.025; camera.look_at(Vector3(-.65,1.0,-2.25)); camera.current=true
	performer=preload("res://scripts/campaign/surveillance_impostor.gd").new(); performer.setup(visitor,camera)

func tick():
	if not active: return
	var now=Time.get_ticks_msec(); var delta=clampf(float(now-last_tick)/1000.0,0,.1); last_tick=now; clock+=delta
	var f=c.public.get("five_day",{})
	if not c.active or c.paused or c.failure or f.get("event","")!="D1-01" or c.map_kind!="home": close(); return
	var p=c.game.local_player
	if not is_instance_valid(p) or p.downed or p.hidden: close(); return
	c.ui.hide(); c.game.ui_block=true
	if finishing:
		fade+=delta; overlay.modulate.a=1.0-clampf(fade/.3,0,1)
		if fade>=.3: close(); return
	else: overlay.modulate.a=clampf(clock/.28,0,1)
	var flash=performer.advance(clock,empty,c.game.sound)
	material.set_shader_parameter("clock",clock)
	material.set_shader_parameter("dropout",.75 if empty and clock-empty_clock<.1 else flash)
	stamp.text=("CAM 01  ·  101门前      23:17:%02d"%int(24+clock))+"    ● REC" if not empty else "CAM 01  ·  101门前      23:21:%02d"%int(6+clock)
	# Bound the presentation if a missing/disconnected speaker suppresses the next line.
	if clock>18 and not finishing: finishing=true; fade=0

func input(event: InputEvent) -> bool:
	if not active: return false
	if event.is_action_pressed("fullscreen"): return false
	if event is InputEventKey and event.pressed and not event.echo:
		var key=event.physical_keycode if event.physical_keycode else event.keycode
		if key in [KEY_ESCAPE,KEY_BACKSPACE]: dismissed=true; close()
	return true

func close():
	if not active: return
	active=false; finishing=false
	if is_instance_valid(layer): layer.queue_free()
	layer=null; overlay=null; view=null; visitor=null; box=null; material=null; stamp=null; camera=null; performer=null
	if c!=null:
		if is_instance_valid(c.ui): c.ui.visible=saved_ui
		c.game.ui_block=c.paused or c.failure or c.panel.visible or c.life_view.sleeping or not c.actions.talking.is_empty()
		if not c.game.ui_block: c.game.pointer.resume_from_ui()
