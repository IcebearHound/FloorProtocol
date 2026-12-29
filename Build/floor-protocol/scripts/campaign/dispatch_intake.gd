extends "res://scripts/campaign/field_hardware.gd"
## The intake is still the original exit target. The convex screen is
## a live, outward-facing camera in the same lobby, never a threat list.
const Folder=preload("res://scripts/facility_dossier.gd")
const Prompt=preload("res://scripts/field_prompt.gd")
const Press=preload("res://scripts/campaign/safe07_print.gd")
const Digits=preload("res://scripts/campaign/safe07_digits.gd")
const Car=preload("res://scripts/campaign/dispatch_car.gd")
const LEGENDS={
	"保管柜":Rect2i(14,691,365,143),"交档口":Rect2i(391,691,364,143),
	"后视":Rect2i(14,849,365,143),"已入柜":Rect2i(391,849,364,143)
}
const NORMAL=Color("8ee7c6")
const DANGER=Color("ff734c")
var sheet=Folder.new()
var screen: MeshInstance3D
var film: ShaderMaterial
var feed: SubViewport
var watch: Camera3D
var lens: Camera3D
var prior: Camera3D
var heading: Label3D
var legend: MeshInstance3D
var serial: Digits
var led: StandardMaterial3D
var light_on: OmniLight3D
var clips=[]
var live=false
var pressure=0.

func install(panel,landing):
	panel.add_child(self)
	name="Reader07"
	# The CRT occupies the same recess as the floor display; change
	# sources only for a carrier within reach of the original contact.
	var cradle=mount(self,Vector3(0,.277,.076))
	screen=MeshInstance3D.new(); cradle.add_child(screen)
	screen.mesh=QuadMesh.new(); screen.mesh.size=Vector2(.798,.418)
	screen.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	film=ShaderMaterial.new()
	film.shader=preload("res://shaders/claim_glass.gdshader")
	screen.material_override=film
	screen.hide()
	plate(self,Vector3(0,-.05,.066),Vector3(.814,.084,.028),INK)
	led=lit(plate(self,Vector3(-.354,-.05,.083),Vector3(.026,.026,.009),TRIM),NORMAL)
	# Keep the reader's actual status as the key to the selected insert.
	heading=print_on(self,Vector3(-.19,-.05,.083),"保管柜",.045,PAPER)
	preload("res://scripts/render_layers.gd").set_mask(heading,0)
	legend=Press.face(heading,Vector3.ZERO,Vector2(.223,.08),Car.READER,LEGENDS[heading.text],Basis.IDENTITY,.35)
	Press.face(self,Vector3(.172,-.05,.083),Vector2(.45,.08),Car.PANELS,Car.GLASS,Basis.IDENTITY,.3)
	serial=Digits.put(self,Vector3(.172,-.05,.087),"07",.043,PAPER)
	Press.face(self,Vector3(-.184,-.474,.05),Vector2(.34,.149),Car.READER,Rect2i(781,686,742,321))
	# Steel tray, two raised rails, a pair of spring-loaded brass dogs.
	plate(self,Vector3(-.18,-.306,.276),Vector3(.35,.021,.251),CAST)
	plate(self,Vector3(-.18,-.294,.275),Vector3(.27,.006,.213),INK)
	for side in [-1,1]:
		var x=-.18+side*.147
		plate(self,Vector3(x,-.288,.273),Vector3(.039,.034,.226),TRIM)
		plate(self,Vector3(x,-.27,.276),Vector3(.011,.004,.184),INK)
		var arm=mount(self,Vector3(x,-.255,.238))
		plate(arm,Vector3(0,.008,.016),Vector3(.029,.02,.13),CAST)
		plate(arm,Vector3(-.023*side,.008,.068),Vector3(.062,.022,.032),GOLD)
		clips.append(arm)
	for i in 5:
		plate(self,Vector3(.206,-.471-i*.018,.049),Vector3(.301,.008,.016),INK)
	add_child(sheet); sheet.build(); sheet.hide()
	sheet.rotation.x=-PI*.5
	light_on=light(self,Vector3(.11,.132,.678),Color("ffdfac"),.43,1.55)
	light_on.light_specular=.2
	light_on.hide()
	lens=Camera3D.new(); add_child(lens)
	lens.position=Vector3(0,.519,1.43); lens.fov=50.
	lens.look_at(to_global(Vector3(0,-.015,.11)))
	lens.near=.84; lens.far=10.
	lens.cull_mask=HARDWARE
	include_station_layers(landing,landing.chapter.game.world.targets.exit.area,landing.global_transform*AABB(Vector3(-7,-2,-9),Vector3(14,6,11)))

func connect_monitor():
	feed=SubViewport.new(); add_child(feed)
	feed.size=Vector2i(480,252)
	feed.render_target_update_mode=SubViewport.UPDATE_DISABLED
	watch=Camera3D.new(); feed.add_child(watch)
	# Above the header on the corridor side of the leaves, looking back.
	watch.global_position=Vector3(0,2.56,18.88)
	watch.look_at(Vector3(0,1.1,13.))
	watch.fov=60; watch.cull_mask=1; watch.far=18.
	watch.current=true
	film.set_shader_parameter("camera_feed",feed.get_texture())
	film.set_shader_parameter("signal_level",1.)

func close_view():
	if is_instance_valid(prior) and lens.current and prior.is_inside_tree(): prior.make_current()
	prior=null

func standby():
	close_view()
	if not live: return
	live=false
	screen.hide(); light_on.hide()
	if is_instance_valid(feed): feed.render_target_update_mode=SubViewport.UPDATE_DISABLED

func framing() -> bool:
	return is_instance_valid(prior) and lens.current

func at_reader(g,p,owner) -> bool:
	if not is_instance_valid(p) or p!=owner or p.downed or p.inventory.bag_open or p.turn_phase<1.: return false
	if not (p.camera.current or framing()) or not g.field_devices.available(): return false
	return g._near(p,"exit") and p.aim_target()=="exit" and g.director.lift_step(p) in ["equip","file"]

func update(landing,s,owner,amount: float):
	var g=landing.chapter.game
	var p=g.local_player
	var active=is_instance_valid(owner) and amount>0. and not s.case_delivered
	if at_reader(g,p,owner):
		if not live:
			if not feed: connect_monitor()
			live=true
			feed.render_target_update_mode=SubViewport.UPDATE_ALWAYS
			screen.show(); light_on.show()
		film.set_shader_parameter("tick",floorf(s.elapsed*18.))
		if active and p.camera.current:
			prior=p.camera; lens.make_current()
		elif not active: close_view()
	else: standby()
	landing.sign.visible=not live
	landing.tag.visible=not live
	var stamp="S-"+str(landing.chapter.public.code)
	serial.text=stamp if live or active or s.case_delivered else "07"
	sheet.serial.text=stamp
	var next="已入柜" if s.case_delivered else "后视" if live else "交档口"
	if next!=heading.text:
		heading.text=next
		Press.change(legend,Car.READER,LEGENDS[heading.text],.35)
	led.emission=NORMAL if s.case_delivered or live else GOLD if landing.working else DANGER
	# The paper is never its own item. On interruption it goes straight
	# back to the holder, even if a different peer is watching the slot.
	sheet.visible=active
	sheet.position=Vector3(-.18,-.26,.372-.365*smoothstep(0.,1.,amount))
	pressure=smoothstep(.0,.2,amount)*(1.-smoothstep(.85,1.,amount))
	for arm in clips: arm.rotation.x=lerpf(-.57,0.,pressure)
	landing.shutter.position.y=-.263-.105*smoothstep(0.,.16,amount)*(1.-smoothstep(.88,1.,amount))

static func cue(h):
	Prompt.aim(h.canvas,"E","松开抽回",815.)
