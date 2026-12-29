extends RefCounted
## Both plungers travel with the screen doors. The wet one answers from
## inside. Only the host's actual aim at the shared interaction area counts.
const Items=preload("res://scripts/campaign/physical_items.gd")
const PALM=preload("res://assets/ui/registry/rain/palm.png")
const OCCUPIED="里面也有一只手按了下来。换另一边！"
const AMBER=Color("ffb252")
const STOP=Color("ff482e")
const CLEAR=Color("82ffcd")
var switches={}
var print_node: MeshInstance3D
var spill: OmniLight3D
var next_knock=-1.
var previous_miss=-1.
var released=false

static func wet_side(s: Dictionary) -> int:
	var batch=str(s.batch)
	var left=batch.unicode_at(batch.length()-1)%2==0
	if s.get("line",{}).get("invited",false): left=not left
	return -1 if left else 1

func install(host,panels):
	for side in [-1,1]:
		var pane=panels.left if side<0 else panels.right
		var seat=host.mount(pane,Vector3(.46*side,1.015,.119))
		host.plate(seat,Vector3.ZERO,Vector3(.345,.181,.05),host.INK)
		var key=host.plate(seat,Vector3(0,0,.031),Vector3(.313,.15,.026),host.CAST)
		var lamp=host.lit(key,AMBER)
		var words=host.print_on(seat,Vector3(0,0,.05),"开 门",.084,host.INK)
		words.shaded=false
		switches[side]={"seat":seat,"lamp":lamp,"words":words}
	print_node=MeshInstance3D.new()
	print_node.name="WetPalm"
	print_node.mesh=QuadMesh.new()
	print_node.mesh.size=Vector2(.33,.495)
	var film=StandardMaterial3D.new()
	film.albedo_texture=PALM
	film.cull_mode=BaseMaterial3D.CULL_DISABLED
	film.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	film.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
	film.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	film.render_priority=10
	print_node.material_override=film
	print_node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	print_node.hide()
	panels.left.get_parent().add_child(print_node)
	spill=host.light(print_node,Vector3(0,0,.22),STOP,0.,2.4)
	spill.light_specular=.21

# Project onto the same front plane as the selector, not the camera
# centre or the player's feet. A seam hit never guesses a side.
static func side_at(e,p) -> int:
	var eye=p.global_position+Vector3.UP*(1.04 if p.crouching else 1.64)
	var ray=Vector3.FORWARD.rotated(Vector3.RIGHT,p.pitch).rotated(Vector3.UP,p.yaw)
	if ray.z>=-.01: return 0
	var dist=(e.Station.Screens.EDGE+.19+e.c.ORIGIN.z-eye.z)/ray.z
	var x=eye.x-e.c.ORIGIN.x-e.entry.x+ray.x*dist
	return 0 if absf(x)<.055 else int(signf(x))

static func check(e,id: int) -> String:
	var p=e.c.game.players.get(id)
	if not Items.aimed(p,e.c.targets.get("five_evac_train"),4.6): return "靠近车门，对准开门键。"
	if e.Space.active(e.c): return ""
	var side=side_at(e,p)
	if side==0: return "对准左边或右边的开门键。"
	if side==wet_side(e.state()): return OCCUPIED
	return ""

func sync(e,f: Dictionary,s: Dictionary,t: float):
	if switches.is_empty(): return
	var ready=f.event=="E-02" and f.done.has("terminal")
	var done=f.done.has("train")
	var side=wet_side(s)
	var miss=float(s.get("knock_at",-1.))
	var struck=miss>=0. and t-miss<1.25
	var at=switches[side].seat
	var echo=e.c.game.sound
	var near=is_instance_valid(e.c.game.local_player) and e.c.game.local_player.global_position.distance_squared_to(at.global_position)<49.
	if ready and not done and near and not e.c.paused:
		if struck and previous_miss!=miss:
			echo.spatial("door_pound",at.global_position,-4)
			next_knock=t+4.
		elif t>=next_knock:
			echo.spatial("door_knock",at.global_position,-10)
			next_knock=t+5.6
	if ready and done and not released:
		if near: echo.spatial("lift_seal",at.global_position,-9)
		if e.c.notice.text==OCCUPIED:
			e.c.notice_time=0.
			e.c.notice.text=""
			e.c.notice_kind=""
	released=done
	previous_miss=miss
	# Once answered, the print travels outwards with its own leaf.
	print_node.visible=ready and (not done or (miss>=0. and not s.get("boarded",false)))
	if print_node.visible:
		var recoil=exp(-7.*maxf(0.,t-miss)) if struck else 0.
		print_node.global_position=at.global_position+Vector3(0,.602-.067*recoil,.012)
		print_node.rotation.z=-.17*side
		print_node.scale=Vector3(side,1.,1.)*(1.+.33*recoil)
		print_node.material_override.albedo_color=Color(2.8,.47,.28) if struck else Color(.88,.34,.22) if done else Color(1.3,1.65,1.53)
		spill.light_energy=.27+1.65*recoil
	for key in switches:
		var unit=switches[key]
		var reject=key==side and struck and not done
		unit.seat.visible=ready
		unit.lamp.emission=CLEAR if done else STOP if reject else AMBER
		unit.lamp.emission_energy_multiplier=1.06
		unit.words.text="解 锁" if done else "有 人" if reject else "开 门"
