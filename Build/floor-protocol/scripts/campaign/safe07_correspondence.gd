extends RefCounted
## An ordinary evidence path, not a fifth lock. The same personnel file
## comes *out* of the exchange and goes *into* the unpowered typewriter.
const Cues=preload("res://scripts/campaign/safe07_imprints.gd")
const Mount=preload("res://scripts/campaign/safe07_mount.gd")
const SECONDS=8.35
# The continuous form falls off the tractor, runs along the linoleum,
# and climbs the facing desk before the clock issues its cancelled card.
# Machine-local metres. The label, feed and audio share this frame.
const CALL=Vector3(-.167,1.161,4.172)
const END=Vector3(.009,1.34,-.204)
const ROLL=[
	Vector3(-.167,1.161,4.361),Vector3(-.167,1.16,4.107),
	Vector3(-.167,1.127,4.058),Vector3(-.167,1.07,4.041),
	Vector3(-.167,.918,4.026),Vector3(-.167,.86,3.989),
	Vector3(-.167,.827,3.898),Vector3(-.167,.819,3.841),
	Vector3(-.167,.799,3.804),Vector3(-.167,.767,3.768),
	Vector3(-.167,.661,3.755),Vector3(-.167,.172,3.742),
	Vector3(-.167,.085,3.713),Vector3(-.167,.039,3.642),
	Vector3(-.167,.019,3.499),Vector3(-.174,.022,3.311),
	Vector3(-.189,.028,3.151),Vector3(-.174,.017,2.878),
	Vector3(-.154,.017,2.667),Vector3(-.117,.027,2.464),
	Vector3(-.094,.042,2.263),Vector3(-.075,.022,2.051),
	Vector3(-.055,.017,1.933),Vector3(-.042,.028,1.765),
	Vector3(-.022,.022,1.61),Vector3(-.019,.017,1.458),
	Vector3(-.007,.021,1.296),Vector3(-.001,.026,1.15),
	Vector3(0,.018,1.027),Vector3(0,.019,.89),
	Vector3(0,.041,.795),Vector3(0,.112,.721),
	Vector3(0,.265,.696),Vector3(0,.812,.684),
	Vector3(0,.867,.653),Vector3(0,.91,.585),
	Vector3(0,.923,.474),Vector3(0,.942,.218)]
var feed: MeshInstance3D
var paper: ShaderMaterial
var badge: Node3D
var roller: Node3D
var pilot: OmniLight3D
var lamp: OmniLight3D
var metres=0.
var finished_at=-INF

func desks(map: Node3D,world):
	var office=world.layout.frames.personnel
	var stock=world.checkpoint.stock
	var room=map.get_node("Areas/B1/Details")
	var clock=room.get_node("staff_punch")
	badge=stock.piece("check_absent",clock)
	badge.hide()
	world.display.practical(Mount.light(clock,Vector3(0,.77,.62),Color("ffe1bc"),1.891,.903))
	pilot=Mount.light(office,CALL,Color("ff823c"),.947,0.)
	roller=room.get_node("office_platen")
	lamp=Mount.light(room.get_node("office_machine"),Vector3(-.321,.457,-.147),Color("ffd195"),1.816,.926)
	thread_paper(office)

func thread_paper(office: Node3D):
	var points=PackedVector3Array()
	var normals=PackedVector3Array()
	var inks=PackedVector2Array()
	var triangles=PackedInt32Array()
	var across=Vector3.RIGHT
	metres=0.
	for i in ROLL.size():
		var here=ROLL[i]
		if i: metres+=here.distance_to(ROLL[i-1])
		var before=ROLL[maxi(0,i-1)]
		var after=ROLL[mini(ROLL.size()-1,i+1)]
		var along=before.direction_to(after)
		if absf(along.y)<.863: across=Vector3.UP.cross(along).normalized()
		var n=along.cross(across).normalized()
		for signum in [-1.,1.]:
			points.append(here+across*.1745*signum)
			normals.append(n)
			inks.append(Vector2(.5+.5*signum,metres))
		if i:
			var v=2*i
			triangles.append_array(PackedInt32Array([v-2,v-1,v,v,v-1,v+1]))
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=points
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_TEX_UV]=inks
	arrays[Mesh.ARRAY_INDEX]=triangles
	var strip=ArrayMesh.new()
	strip.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	paper=ShaderMaterial.new()
	paper.shader=preload("res://shaders/check_continuous.gdshader")
	paper.set_shader_parameter("file",preload("res://assets/last_service/check_personnel.png"))
	feed=MeshInstance3D.new()
	feed.name="PersonnelFile"
	feed.mesh=strip
	feed.material_override=paper
	feed.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	feed.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	office.add_child(feed)
	feed.hide()

func tick(game):
	var s=game.state
	var book=s.imprints
	if not s.get("facility_done",{}).get("facility_office",false) or book.has("payee"): return
	if not book.has("payroll"): book.payroll=s.elapsed
	if s.elapsed-book.payroll<SECONDS: return
	var page=feed.to_global(END)
	for p in game.players.values():
		if not Cues.awake(s,p) or p.position.distance_squared_to(page)>12.25: continue
		if game.director.observing(p,page-Vector3.UP*1.55):
			book.payee=s.elapsed
			return

func present(game,book: Dictionary):
	var work=.926*game.world.display.feed
	if not book.has("payroll"):
		lamp.light_energy=work
		if feed.visible:
			feed.hide()
			badge.hide()
			pilot.light_energy=0.
			roller.rotation.x=0.
		finished_at=-INF
		return
	var reel=book.payroll
	var t=game.state.elapsed-reel
	# Reading the typewriter (not the end of the paper animation)
	# wakes the punch clock. A late witness still sees the card come out.
	var seen=book.get("payee",INF)
	var wait=game.state.elapsed-seen
	if wait>2.1 and finished_at==seen: return
	finished_at=seen if wait>2.1 else -INF
	feed.show()
	var progress=clampf((t-.37)/(SECONDS-.37),.0,1.)
	var teeth=progress*223.
	var drawn=metres*(floorf(teeth)+smoothstep(.33,.975,fposmod(teeth,1.)))/223.
	paper.set_shader_parameter("paper_metres",drawn+.001)
	paper.set_shader_parameter("travel",drawn)
	badge.visible=wait>.653
	if badge.visible:
		# A cancelled night card comes out of a clock with no attendant.
		badge.scale.y=.013+.987*smoothstep(.65,1.36,wait)
		badge.position=Vector3(0,-.034-.33*badge.scale.y,.326+.024*badge.scale.y)
		badge.rotation.x=-.072
	roller.rotation.x=-drawn/.045
	pilot.light_energy=.794*float(fposmod(t,1.11)<.357 and t<6.)
	lamp.light_energy=work+.61*smoothstep(.814,1.,progress)
	var show=game.world.imprint
	show.play(game,reel+.12,"handset",feed.to_global(CALL),-10.)
	show.play(game,reel+.493,"spindle_return",feed.to_global(ROLL.front()),-6.)
	var edge=floori(t/.74)
	if edge>=1 and edge<=11:
		var point=feed.to_global(ROLL[mini(ROLL.size()-1,edge*3)])
		show.play(game,reel+edge*.74,"desk_paper",point,-6.)
		show.play(game,reel+edge*.74+.227,"desk_pen",point,-10.)
	show.play(game,reel+SECONDS,"drawer_catch",feed.to_global(END),-6.)
	if badge.visible: show.play(game,seen+.694,"foil_press",badge.global_position,-6.)
