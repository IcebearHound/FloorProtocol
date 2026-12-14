extends RefCounted
## Keep the annotated close-up, the work sites and the overnight break-in
## in the same physical space, including the original pane and lock body.
const Trim=preload("res://scripts/campaign/route_objects.gd")
var mark: MeshInstance3D
var cover: MeshInstance3D
var original: Material
var worn: ShaderMaterial

static func fastener(m,at: Vector3,angle: float):
	m.turn(at,[Vector2(.007,0),Vector2(.007,.003),Vector2(.005,.004),Vector2(0,.004)],m.STEEL,m.METAL,12,m.FACE)
	m.box(at+Vector3(0,0,.0041),Vector3(.008,.0016,.0005),m.INK,m.PAINT,Basis(Vector3.BACK,angle))

func install(w):
	var c=w.c
	var assembly=w.Assets.instantiate("garage_lock_cover")
	w.root.add_child(assembly)
	assembly.position=c.targets.five_garage_release.position
	var legend=assembly.get_node("ReleaseLabel")
	legend.outline_size=3; legend.modulate=Color("efe7d0")
	legend.font_size=34; legend.pixel_size=.00038
	cover=assembly.get_node("LockShroud")
	original=cover.material_override
	worn=ShaderMaterial.new(); worn.shader=preload("res://shaders/shroud_enamel.gdshader")
	cover.material_override=worn
	var m=Trim.new()
	m.soft(Vector3(0,.05,-.032),Vector3(.203,.024,.151),.014,m.RUBBER,m.PAINT,m.FACE)
	m.soft(Vector3(0,.05,-.019),Vector3(.191,.013,.144),.011,Color("536068"),m.METAL,m.FACE)
	for x in [-1.,1.]:
		for y in [-1.,1.]: fastener(m,Vector3(x*.067,.05+y*.034,.038),.43+x*.4+y*.72)
	m.soft(Vector3(0,.088,.038),Vector3(.071,.003,.019),.003,m.INK,m.PAINT,m.FACE)
	m.rod(Vector3(-.071,.105,.018),Vector3(.071,.105,.018),.008,m.INK)
	for x in [-.06,-.023,.014,.051]:
		m.rod(Vector3(x-.011,.105,.018),Vector3(x+.011,.105,.018),.01,m.STEEL)
	m.turn(Vector3(0,.05,.038),[Vector2(.014,0),Vector2(.023,.002),Vector2(.022,.008),Vector2(.019,.01),Vector2(.012,.009),Vector2(.012,0)],m.BRASS,m.METAL,28,m.FACE)
	m.turn(Vector3(0,.05,.044),[Vector2(.011,0),Vector2(.010,.004),Vector2(0,.004)],m.STEEL,m.METAL,28,m.FACE)
	m.box(Vector3(0,.05,.0481),Vector3(.0035,.013,.001),m.INK)
	for side in [-1.,1.]:
		for n in 4:
			m.box(Vector3(side*(.031+.008*n),.05,.038),Vector3(.004,.016,.002),m.SAFFRON,m.PAINT,Basis(Vector3.BACK,-side*.39))
	m.mount(assembly,"WeatherSeal")
	var frame=c.targets.five_frame_back
	var back=Trim.new()
	back.soft(Vector3(0,.024,-.048),Vector3(.21,.085,.118),.009,Color("293234"),back.METAL,back.FACE)
	back.soft(Vector3(-.124,.025,-.022),Vector3(.058,.116,.101),.006,back.RUBBER,back.PAINT,back.FACE)
	back.soft(Vector3(-.113,.025,.035),Vector3(.034,.079,.064),.004,back.STEEL,back.METAL,back.FACE)
	for x in [-.082,.082]:
		for y in [-.007,.057]: fastener(back,Vector3(x,y,.012),.86+x*10-y*7)
	back.turn(Vector3(.028,.07,.075),[Vector2(.009,-.012),Vector2(.014,-.011),Vector2(.014,.002),Vector2(.011,.005),Vector2(0,.005)],back.SAFFRON,back.PAINT,16,Basis(Vector3.RIGHT,.23))
	back.mount(w.root,"InsideLatchKeeper").position=frame.position+Vector3(0,-.1,-.05)
	mark=MeshInstance3D.new()
	mark.name="OutsidePalm"; mark.mesh=QuadMesh.new()
	mark.mesh.size=Vector2(.224,.263)
	var grease=ShaderMaterial.new(); grease.shader=preload("res://shaders/patio_print.gdshader")
	mark.material_override=grease
	mark.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mark.position=frame.position+Vector3(.207,-.035,-.167)
	mark.hide(); w.root.add_child(mark)

class Focus extends Control:
	func _draw():
		var h=size*.5
		var mint=Color("93e0cb")
		for x in [-1.,1.]:
			for y in [-1.,1.]:
				var a=h+Vector2(x*h.x,y*h.y)
				var corners=PackedVector2Array([a-Vector2(x*13.,0),a,a-Vector2(0,y*11.)])
				draw_polyline(corners,Color("000000ac"),4.)
				draw_polyline(corners,mint,2.)
		var center=Vector2(h.x,0)
		draw_rect(Rect2(center-Vector2(15,10),Vector2(30,20)),Color("101615dd"))
		draw_rect(Rect2(center-Vector2(9,5),Vector2(18,11)),Color.WHITE,false,1.6)
		draw_rect(Rect2(center-Vector2(4,8),Vector2(8,3)),Color.WHITE)
		draw_arc(center,3.2,0,TAU,20,mint,1.5,true)

var focus: Control
func clear():
	if is_instance_valid(focus): focus.queue_free()
	focus=null

func sync(c,f: Dictionary,closed: bool,light: SpotLight3D):
	if is_instance_valid(focus): focus.hide()
	mark.visible=f.event=="D3-05" and closed
	var finish=original if f.world.get("preparation",{}).get("boarding",{}).get("release",false) else worn
	if cover.material_override!=finish: cover.material_override=finish
	if f.event!="D3-05" or not f.done.has("back") or f.done.has("release"): return
	var back=not f.done.has("weakness")
	if back and (not closed or f.world.reinforcement.get("rear_photo_pending",false) or not f.world.reinforcement.doors.back.locked): return
	var player=c.game.local_player
	if not is_instance_valid(player) or not player.camera.current or c.game.ui_block or c.failure: return
	var camera=player.camera
	var site="five_frame_back" if back else "five_garage_release"
	var target=c.targets[site]
	if target.global_position.distance_to(camera.global_position)>4.6 or c.presentation_aim()!=site: return
	var at=target.global_position+(Vector3(.037,-.073,-.015) if back else Vector3(0,.05,.038))
	if not camera.is_position_in_frustum(at): return
	if not is_instance_valid(focus):
		focus=Focus.new(); focus.name="InspectionFocus"
		focus.mouse_filter=Control.MOUSE_FILTER_IGNORE
		c.panel.get_parent().add_child(focus)
	var span=clampf(164./camera.global_position.distance_to(at),92.,198.)
	focus.size=Vector2(span,span*.65)
	focus.position=(camera.unproject_position(at)-focus.size*.5).round()
	focus.show(); focus.queue_redraw()
	light.global_position=camera.global_position+camera.global_basis*Vector3(.09,-.10,-.16)
	light.look_at(at); light.visible=true
