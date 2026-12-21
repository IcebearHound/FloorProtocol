extends RefCounted
## Local reenactment: a private World3D never alters the live neighbourhood.
const Ink=preload("res://scripts/registry_skin.gd")
const Repair=preload("res://scripts/campaign/five_day_repair_tool.gd")
const START_LINE=2
const EMPTY_LINE=4
const END_LINE=8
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
var hint: Label
var camera: Camera3D
var performer
var lever: Node3D
var light_band: Node3D
var inside=[]
var tried_latch=false

static func repair_entry(entry: Dictionary) -> bool:
	return str(entry.get("station",""))==Repair.WORKER and str(entry.get("voice_source","")) in ["actor","player"]

func on_line(entry: Dictionary,audible: bool):
	if not repair_entry(entry): return
	var text=str(entry.get("text",""))
	if text==Repair.REQUEST: dismissed=false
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
	overlay=Control.new(); layer.add_child(overlay); overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); overlay.mouse_filter=Control.MOUSE_FILTER_IGNORE; overlay.modulate.a=0; overlay.theme=c.game.hud.theme
	var black=ColorRect.new(); black.color=Color.BLACK; overlay.add_child(black); black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); black.mouse_filter=Control.MOUSE_FILTER_IGNORE
	view=SubViewport.new(); view.size=Vector2i(960,540); view.own_world_3d=true; view.transparent_bg=false; view.render_target_update_mode=SubViewport.UPDATE_ALWAYS; preload("res://scripts/render_quality.gd").closeup(view,Viewport.MSAA_2X); layer.add_child(view)
	build_scene()
	var image=TextureRect.new(); overlay.add_child(image); image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); image.texture=view.get_texture(); image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE; image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED; image.mouse_filter=Control.MOUSE_FILTER_IGNORE
	material=ShaderMaterial.new(); material.shader=preload("res://shaders/repair_surveillance.gdshader"); image.material=material
	# Optics fill the screen. Keep the timecode on the tape when the hall
	# jumps forward four minutes, and the spoken line on its own layer.
	var channel=caption("CAM  01",32,Ink.INDEX)
	channel.position=Vector2(66,42)
	var address=caption("101  门前    /    昨夜",19,Ink.BODY)
	address.position=Vector2(66,91)
	stamp=caption("",36,Ink.INDEX)
	stamp.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	stamp.offset_left=-340; stamp.offset_right=-66; stamp.offset_top=42; stamp.offset_bottom=92
	stamp.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	hint=caption("Esc    返回现场",19,Ink.BODY)
	hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	hint.offset_left=-286; hint.offset_right=-66; hint.offset_top=-96; hint.offset_bottom=-52
	hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	box=preload("res://scripts/dialogue/ev_textbox.gd").new()
	box.voiced=false; box.silent=true; box.field_subtitles=true; overlay.add_child(box)
	box.listen_to(c.game)
	box.grow_vertical=Control.GROW_DIRECTION_BEGIN
	box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	box.offset_left=206; box.offset_right=-206; box.offset_top=-155; box.offset_bottom=-55
	var frame=Control.new(); overlay.add_child(frame); frame.mouse_filter=Control.MOUSE_FILTER_IGNORE
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.draw.connect(frame_marks.bind(frame))

func caption(text: String,px: int,face: Font) -> Label:
	var label=c.label(text,px)
	overlay.add_child(label); label.autowrap_mode=TextServer.AUTOWRAP_OFF
	Ink.type(label,face,px,Color("e2f2e9"))
	return label

func frame_marks(image: Control):
	for corner in [Vector2.ZERO,Vector2.RIGHT,Vector2.DOWN,Vector2.ONE]:
		var dir=Vector2.ONE-corner*2
		var edge=corner*image.size+dir*32
		image.draw_line(edge,edge+Vector2(42*dir.x,0),Color("d8eee4b0"),2)
		image.draw_line(edge,edge+Vector2(0,26*dir.y),Color("d8eee4b0"),2)

func block(at: Vector3,size: Vector3,color: Color,parent: Node3D) -> MeshInstance3D:
	var mesh=MeshInstance3D.new(); var shape=BoxMesh.new(); shape.size=size; mesh.mesh=shape
	var skin=StandardMaterial3D.new(); skin.albedo_color=color; skin.roughness=1.0; mesh.material_override=skin; parent.add_child(mesh); mesh.position=at; return mesh

func luminous(mesh: MeshInstance3D):
	var surface=mesh.material_override
	surface.emission_enabled=true; surface.emission=Color("bacfbe"); surface.emission_energy_multiplier=1.25

func coat(block_mesh: MeshInstance3D,swatch: Texture2D,repeat: Vector2):
	var paint: StandardMaterial3D=block_mesh.material_override
	paint.albedo_texture=swatch
	paint.uv1_scale=Vector3(repeat.x,repeat.y,1.)
	paint.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func latch(scene: Node3D,side: float,z: float):
	var axis=Node3D.new()
	scene.add_child(axis); axis.position=Vector3(side*1.615,1.02,z+.34)
	var bright=Color("d5d5be")
	block(axis.position+Vector3(side*.035,-.03,0),Vector3(.042,.22,.072),Color("242722"),scene)
	block(Vector3.ZERO,Vector3(.068,.059,.059),bright,axis)
	block(Vector3(-side*.033,0,-.083),Vector3(.036,.037,.199),bright,axis)
	block(Vector3(-side*.013,0,-.17),Vector3(.044,.037,.025),bright,axis)
	if side>0 or z!=0.: return
	lever=axis
	tried_latch=false
	# A sliver under the door, interrupted from inside the flat.
	# Cast into the pile of the existing mat; no change to the playable door.
	light_band=Node3D.new()
	light_band.name="Unit101"; scene.add_child(light_band)
	light_band.position=Vector3(-1.633,.027,0)
	var beam=block(Vector3(0,.014,0),Vector3(.009,.031,.925),Color("ede8cf"),light_band)
	luminous(beam)
	inside.clear()
	for i in 3:
		var patch=block(Vector3.ZERO,Vector3(.41,.001,1.),Color("ffe9af"),light_band)
		patch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		patch.material_override.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		patch.material_override.albedo_color=Color("c1b598")
		inside.append(patch)
	for i in 2:
		var occlusion=block(Vector3.ZERO,Vector3(.014,.04,1.),Color("171a16"),light_band)
		occlusion.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		inside.append(occlusion)
	light_band.hide()

func behind_door(age: float):
	light_band.visible=age>=0.
	if age<0.: return
	var left=.003+.088*smoothstep(.08,.48,age)
	var right=.003+.092*smoothstep(.55,.95,age)
	var cuts=[-.46,-.14-left,-.14+left,.16-right,.16+right,.46]
	for i in 3:
		var low=cuts[i*2]
		var high=cuts[i*2+1]
		inside[i].position=Vector3(.203,0,(low+high)*.5)
		inside[i].scale.z=high-low
	for i in 2:
		inside[i+3].position=Vector3(.006,.012,[-.14,.16][i])
		inside[i+3].scale.z=2.*[left,right][i]
	lever.rotation.x=-.49*(smoothstep(1.1,1.43,age)-smoothstep(1.90,2.04,age))
	if not tried_latch and age>=1.98:
		tried_latch=true
		c.game.sound.effect("locker_tap",-27,.68)

func landing(scene: Node3D,side: float):
	# Two-tone plaster, conduit, and the cable clips that catch the tube light.
	var skirt=block(Vector3(side*1.90,.64,-3),Vector3(.04,1.28,12),Color("bedbce"),scene)
	coat(skirt,preload("res://assets/fieldwork/foyer_oil.png"),Vector2(8.,1.))
	for y in [.08,1.29,2.69,2.76]:
		block(Vector3(side*1.86,y,-3),Vector3(.05,.14 if y<1 else .035,12),Color("323934"),scene)
	for z in [1.5,-1.2,-3.3,-5.7,-8.4]:
		block(Vector3(side*1.826,2.72,z),Vector3(.03,.16,.052),Color("676c64"),scene)
	for z in [0.0,-4.5]:
		var jamb=Vector3(side*1.81,1.12,z)
		block(jamb,Vector3(.16,2.24,1.18),Color("262824"),scene)
		block(jamb+Vector3(-side*.09,-.046,0),Vector3(.04,2.12,1.02),Color("594f44"),scene)
		for y in [.53,1.53]:
			block(Vector3(side*1.685,y,z),Vector3(.04,.72,.79),Color("443f38"),scene)
			block(Vector3(side*1.66,y,z),Vector3(.02,.64,.70),Color("584e43"),scene)
		latch(scene,side,z)
		block(Vector3(side*1.637,1.54,z),Vector3(.03,.047,.047),Color("111813"),scene)
		block(Vector3(side*1.78,2.44,z),Vector3(.18,.24,.48),Color("242b26"),scene)
		var plate=Label3D.new(); scene.add_child(plate)
		plate.text="101" if side<0 and z==0 else "102" if z==0 else "103" if side<0 else "104"
		plate.position=Vector3(side*1.68,2.44,z); plate.rotation.y=-side*PI/2
		plate.font=Ink.INDEX; plate.font_size=60; plate.pixel_size=.0028
		block(Vector3(side*1.30,.015,z),Vector3(.67,.02,1.08),Color("262a24"),scene)
		# Fuse box and call key, just outside the door.
		var meter=block(Vector3(side*1.82,1.61,z-.96),Vector3(.18,.52,.37),Color("aaa998"),scene)
		coat(meter,preload("res://assets/fieldwork/old_zinc.png"),Vector2.ONE)
		block(Vector3(side*1.72,1.67,z-.96),Vector3(.03,.092,.18),Color("111612"),scene)
		block(Vector3(side*1.84,2.27,z-.96),Vector3(.06,.81,.04),Color("666963"),scene)
		block(Vector3(side*1.83,1.23,z+.74),Vector3(.13,.19,.11),Color("21251f"),scene)

func build_scene():
	var scene=Node3D.new(); scene.name="LastNight101"; view.add_child(scene)
	var room=WorldEnvironment.new(); var env=Environment.new(); room.environment=env; scene.add_child(room)
	env.background_mode=Environment.BG_COLOR; env.background_color=Color("101613")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color=Color("849389"); env.ambient_light_energy=.32
	block(Vector3(0,-.1,-3),Vector3(4,.2,12),Color("626762"),scene)
	for side in [-1.,1.]:
		var plaster=block(Vector3(2*side,1.5,-3),Vector3(.18,3,12),Color("ebead6"),scene)
		coat(plaster,preload("res://assets/fieldwork/rain_limewash.png"),Vector2(3.,1.))
		landing(scene,side)
	block(Vector3(0,3,-3),Vector3(4,.16,12),Color("727868"),scene)
	block(Vector3(0,1.5,-9),Vector3(4,3,.16),Color("687168"),scene)
	block(Vector3(0,1.1,-8.85),Vector3(1.76,2.2,.15),Color("212523"),scene)
	for x in [-.38,.38]:
		block(Vector3(x,1.6,-8.76),Vector3(.44,.63,.04),Color("100f0e"),scene)
		block(Vector3(x,.93,-8.73),Vector3(.73,.06,.1),Color("7c8177"),scene)
	luminous(block(Vector3(0,2.43,-8.79),Vector3(.55,.14,.18),Color("72ab84"),scene))
	for z in [.3,-5.1]:
		block(Vector3(0,2.88,z),Vector3(.34,.08,1.28),Color("343933"),scene)
		for x in [-.085,.085]:
			luminous(block(Vector3(x,2.825,z),Vector3(.06,.05,1.18),Color("d7dfcf"),scene))
		var light=OmniLight3D.new(); scene.add_child(light)
		light.position=Vector3(-.34,2.53,z); light.light_color=Color("c5ddcf")
		light.light_energy=1.65 if z>0 else .82; light.omni_range=4.0; light.shadow_enabled=z>0
	for x in range(-2,3):
		block(Vector3(x*.72,.003,-3),Vector3(.011,.006,12),Color("343c36"),scene)
	for z in range(-12,5):
		block(Vector3(0,.003,z*.72),Vector3(3.8,.006,.011),Color("343c36"),scene)
	visitor=preload("res://scripts/staff_avatar.gd").new(); visitor.name="UnknownMeterReader"; scene.add_child(visitor); visitor.build(false,3,"characters/employee")
	camera=Camera3D.new(); scene.add_child(camera); camera.position=Vector3(1.62,2.7,3.0); camera.fov=62; camera.near=.025; camera.look_at(Vector3(-.65,1.0,-2.25)); camera.current=true
	# A short-range IR reflection from the housing catches the eyes
	# only when the face crosses the lens, never lighting the corridor.
	var ir=OmniLight3D.new(); camera.add_child(ir)
	ir.position=Vector3(-.06,.055,0); ir.omni_range=.45; ir.light_energy=.007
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
	behind_door(clock-empty_clock if empty else -1.)
	material.set_shader_parameter("clock",clock)
	material.set_shader_parameter("dropout",.75 if empty and clock-empty_clock<.1 else flash)
	stamp.text="23:17:%02d"%int(24+clock) if not empty else "23:21:%02d"%int(13+clock-empty_clock)
	hint.modulate.a=1.-smoothstep(2.4,3.3,clock)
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
	layer=null; overlay=null; view=null; visitor=null; box=null; material=null; stamp=null; hint=null; camera=null; performer=null
	inside.clear(); lever=null; light_band=null
	if c!=null:
		if is_instance_valid(c.ui): c.ui.visible=saved_ui
		c.game.ui_block=c.paused or c.failure or c.panel.visible or c.life_view.sleeping or not c.actions.talking.is_empty()
		if not c.game.ui_block: c.game.pointer.resume_from_ui()
