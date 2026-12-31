extends "res://scripts/campaign/terminal_display.gd"
## Same recessed service terminal and CCTV artwork as the 07 facility.
## The console reports physical installations, never a count of live feeds.
const Case=preload("res://scripts/campaign/terminal_enclosure.gd")
const Desk=preload("res://scripts/campaign/camera_desk.gd")
const Space=preload("res://scripts/campaign/campaign_space.gd")
const WALL=Vector3(-11.025,5.35,-26.1503)
const APPROACH=Vector3(-11.025,3.85,-25.25)
const FACE=Vector3(.762,.922,Case.BOND)
var preview: MeshInstance3D
var image=StandardMaterial3D.new()

static func place(world):
	# A02/Home_004: centre of the solid bay left of the south bedroom.
	# The return and the door jamb are 1.81 m apart. +Z faces the landing.
	var wall=Space.point(world.c,"A02",WALL)
	world.anchor("five_camera_console","联防监控屏",wall+Vector3.BACK*Case.BOND*.5,Space.point(world.c,"A02",APPROACH))
	var area: Area3D=world.c.targets.five_camera_console
	area.get_child(0).shape.size=FACE

func mount_on(area: Area3D):
	name="CoverageMonitor"
	position.z=-Case.BOND*.5
	area.add_child(self)
	var shell=Case.new()
	shell.frame(false)
	shell.attach(self,"Recess")
	build_display(["联防监控","HOME / CCTV",11],Case.CENTER,Case.FULL)

	# Cover the hologram with the recorder's original 16:9 image, leaving
	# the header, count, progress rail and action plate on the same glass.
	preview=MeshInstance3D.new()
	preview.name="GaragePreview"
	preview.mesh=QuadMesh.new()
	preview.mesh.size=Vector2(.410,.410*9./16.)
	preview.position=Case.CENTER+Vector3(-.095,.051,.001)
	preview.layers=2 # Player only: no CCTV lens can sample its own viewport.
	preview.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	image.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	preview.material_override=image
	preview.hide()
	add_child(preview)

func show_channels(rows: Array,installing: bool,texture: Texture2D):
	var fitted=0
	var marked=""
	for row in rows:
		if row[2]: fitted+=1
		elif row[3]: marked=row[1]
	var locate=installing and fitted<rows.size()
	var sub="机位已装齐" if fitted==rows.size() else "已安装机位"
	if locate and not marked.is_empty(): sub="已标记："+marked
	if texture: sub="车库预览"
	set_binding("左键" if locate else "R")
	present("%d / %d"%[fitted,rows.size()],sub,"标记下一处" if locate else "查看监控",
		AMBER if locate and not marked.is_empty() else ICE,Plate.KEY,float(fitted)/rows.size())
	set_picture(texture)

static func garage_sample(c) -> Texture2D:
	# Borrow an existing sample, never start a stream or register a viewing.
	# Desk blanks disconnected lenses and private shared-watch channels.
	if not c.public.flags.get("terminal_unlocked",false): return null
	return Desk.sample(c,"garage")

func picture() -> Texture2D:
	return image.albedo_texture

func set_picture(texture: Texture2D):
	if texture==picture(): return
	image.albedo_texture=texture
	preview.visible=texture!=null
	status.position.x=Case.FULL.x*(.31 if texture else -.045)
	detail.position.x=Case.FULL.x*(.31 if texture else -.041)
	for label in [status,detail]:
		label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER if texture else HORIZONTAL_ALIGNMENT_LEFT
		label.scale=Vector3.ONE*(.85 if texture else 1.)
