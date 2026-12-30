extends Control
## The emulsion is the actual close-up, never an illustration or a UI screenshot.
const Ink=preload("res://scripts/registry_skin.gd")
const REAR="five_rear_detail"
const GARAGE="five_release_detail"
const LABELS={REAR:"后门锁扣",GARAGE:"卷帘锁罩"}
var still: Texture2D
var site: String
var stamp: String
var warning: String
var developing=false
var owner_view: WeakRef
var session: int

# Both anchor points face +Z. Use an optical insert of the actual hardware
# on every live peer. A teammate may be looking at a different door.
static func frame(c,camera: Camera3D,key: String):
	var back=key==REAR
	var anchor=c.targets.five_frame_back if back else c.targets.five_garage_release
	var subject=anchor.global_position+(Vector3(.058,-.063,-.033) if back else Vector3(0,.046,.03))
	camera.global_position=subject+(Vector3(.102,.077,.51) if back else Vector3(-.061,.053,.425))
	camera.near=.014
	camera.fov=34. if back else 31.
	camera.look_at(subject)
	var flash=SpotLight3D.new()
	camera.add_child(flash); flash.position=Vector3(-.135,.114,.03)
	flash.look_at(subject); flash.spot_angle=39.; flash.spot_range=1.05
	flash.shadow_enabled=true; flash.shadow_bias=.012
	flash.light_color=Color("e3f3ff"); flash.light_energy=.41
	flash.light_cull_mask=1|c.home_lighting.LAYER

func develop(c,key: String,picture: Image,problem: String):
	name="InspectionPrint"
	owner_view=weakref(c)
	session=c.boot_generation
	site=LABELS[key]
	stamp=c.handbook.phone.story_time()
	warning=problem
	developing=problem.is_empty()
	still=ImageTexture.create_from_image(picture) if picture and not picture.is_empty() else null
	mouse_filter=MOUSE_FILTER_IGNORE
	c.panel.get_parent().add_child(self)
	set_anchors_preset(PRESET_TOP_RIGHT)
	size=Vector2(314,221)
	var end=Vector2(get_parent().size.x-size.x-33.,31.)
	position=end+Vector2(0,15)
	pivot_offset=size*.5
	scale=Vector2.ONE*1.14
	rotation=-.043
	c.game.sound.effect("click",-12,1.34)
	var show_print=create_tween()
	show_print.tween_property(self,"position",end,.23).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	show_print.parallel().tween_property(self,"scale",Vector2.ONE,.23)
	show_print.parallel().tween_property(self,"rotation",.018,.23)
	show_print.tween_interval(2.55 if warning.is_empty() else 3.25)
	show_print.tween_property(self,"modulate:a",0.,.26)
	show_print.parallel().tween_property(self,"position",end+Vector2(17,-8),.26)
	show_print.tween_callback(queue_free)

func finish(problem: String):
	developing=false
	warning=problem
	queue_redraw()

func _process(_delta):
	var c=owner_view.get_ref()
	if not c or session!=c.boot_generation or c.game.ui_block or c.failure or c.panel.visible: queue_free()

func _draw():
	var paper=Rect2(Vector2.ZERO,size)
	draw_rect(Rect2(Vector2(4,7),size),Color("06070977"))
	draw_rect(paper,Color("e2ddcb"))
	var aperture=Rect2(9,9,296,166.5)
	draw_rect(aperture,Color("182121"))
	if still: draw_texture_rect(still,aperture,false)
	if warning.is_empty():
		draw_rect(Rect2(13,142,55,29),Color("131616d4"))
		draw_string(Ink.INDEX,Vector2(20,164),stamp,HORIZONTAL_ALIGNMENT_LEFT,70,18,Color("ffcc90"))
		draw_string(Ink.BODY,Vector2(12,206),site,HORIZONTAL_ALIGNMENT_LEFT,134,20,Color("252729"))
		if developing:
			draw_string(Ink.BODY,Vector2(181,205),"正在冲印…",HORIZONTAL_ALIGNMENT_RIGHT,115,17,Color("4a514e"))
			return
		draw_string(Ink.BODY,Vector2(181,205),"已存入相册",HORIZONTAL_ALIGNMENT_RIGHT,96,17,Color("245d52"))
		draw_polyline(PackedVector2Array([Vector2(284,198),Vector2(289,203),Vector2(300,191)]),Color("245d52"),2.4,true)
	else:
		draw_string(Ink.BODY,Vector2(12,205),warning,HORIZONTAL_ALIGNMENT_CENTER,290,17,Color("833d25"))
