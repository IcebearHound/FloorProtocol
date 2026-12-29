extends RefCounted
## An ordinary evidence path, not a fifth lock. The same personnel file
## comes *out* of the exchange and goes *into* the unpowered typewriter.
const Cues=preload("res://scripts/campaign/safe07_imprints.gd")
const Mount=preload("res://scripts/campaign/safe07_mount.gd")
const L=preload("res://scripts/campaign/safe07_levels.gd")
const SECONDS=8.35
const CALL=Vector3(-11.596,1.219,-33.98)
const END=Vector3(-18.,1.336,-35.146)
# Left/right are relative to the travel of the form, not the desk. The
# selected corners lie on each side of the personnel doorway, never in it.
const ROLL=[
	Vector3(-12.422,1.245,-34.09),Vector3(-12.422,1.244,-33.836),
	Vector3(-12.422,1.211,-33.787),Vector3(-12.422,1.154,-33.77),
	Vector3(-12.422,1.002,-33.755),Vector3(-12.422,.944,-33.718),
	Vector3(-12.422,.911,-33.627),Vector3(-12.422,.904,-33.446),
	Vector3(-12.422,.889,-33.387),Vector3(-12.422,.856,-33.347),
	Vector3(-12.422,.76,-33.323),Vector3(-12.422,.172,-33.315),
	Vector3(-12.422,.085,-33.281),Vector3(-12.422,.039,-33.21),
	Vector3(-12.422,.019,-33.067),Vector3(-12.426,.022,-32.778),
	Vector3(-12.543,.028,-32.439),Vector3(-12.808,.017,-32.171),
	Vector3(-13.13,.017,-32.02),Vector3(-13.572,.027,-31.938),
	Vector3(-14.12,.042,-31.918),Vector3(-14.72,.022,-31.958),
	Vector3(-15.76,.017,-31.92),Vector3(-16.84,.028,-31.984),
	Vector3(-17.351,.022,-32.061),Vector3(-17.686,.017,-32.249),
	Vector3(-17.891,.021,-32.584),Vector3(-17.965,.026,-32.939),
	Vector3(-18.,.018,-33.589),Vector3(-18.,.019,-33.999),
	Vector3(-18.,.041,-34.148),Vector3(-18.,.112,-34.24),
	Vector3(-18.,.265,-34.286),Vector3(-18.,.812,-34.316),
	Vector3(-18.,.867,-34.347),Vector3(-18.,.91,-34.415),
	Vector3(-18.,.923,-34.526),Vector3(-18.,.942,-34.782)]
var feed: MeshInstance3D
var paper: ShaderMaterial
var badge: Node3D
var roller: Node3D
var pilot: OmniLight3D
var lamp: OmniLight3D
var metres=0.
var finished_at=-INF

func desks(map: Node3D,world):
	var stock=world.checkpoint.stock
	for zone in ["archive","security","office","supply"]:
		Mount.retire(map,zone,["haunted/workbench","haunted/chair","haunted/phone","haunted/monitor"])
	Mount.retire(map,"office",["haunted/blackboard"])
	var root=map.get_node("FacilityJoinery")
	var guard=root.get_node("Guard")
	stock.piece("check_bureau",guard,Vector3(9.,0,2.5))
	stock.piece("check_guard",guard,Vector3(9.,1.35,2.4))
	stock.piece("check_seat",guard,Vector3(9.47,0,3.742)).rotation.y=PI+.429
	stock.piece("check_directory",guard,Vector3(7.921,1.786,.777))
	var file_desk=stock.piece("check_bureau",root.get_node("Archive"),Vector3(-17.5,0,-10.))
	stock.piece("check_seat",file_desk,Vector3(.526,0,1.108)).rotation.y=PI+.331
	var bench=stock.piece("check_bureau",root.get_node("Stores"),Vector3(21.74,0,8.7))
	bench.rotation.y=PI
	bench.scale=Vector3(.794,1.045,1.045)
	var office=root.get_node("Offices")
	stock.piece("check_tractor",office,Vector3(-12.422,.887,-34.))
	var clock=stock.piece("check_timeclock",office,Vector3(-18.91,1.56,-37.842))
	badge=stock.piece("check_absent",clock)
	badge.hide()
	Mount.light(clock,Vector3(0,.77,.62),Color("ffe1bc"),1.891,.903)
	var phone=stock.piece("check_bureau",office,Vector3(-11.,0,-34.))
	stock.piece("check_seat",phone,Vector3(.464,0,1.087)).rotation.y=PI+.547
	stock.piece("check_switchboard",phone,Vector3(-.675,.881,.048))
	stock.piece("check_directory",office,Vector3(-10.927,1.692,-37.805))
	pilot=Mount.light(office,CALL,Color("ff823c"),.947,.0)
	var desk=stock.piece("check_bureau",office,Vector3(-18.,0,-35.))
	stock.piece("check_seat",desk,Vector3(.681,0,1.009)).rotation.y=PI+.612
	var machine=stock.piece("check_teleprinter",desk,Vector3(0,.881,0))
	roller=stock.piece("check_platen",machine,Vector3(0,.318,-.162))
	lamp=Mount.light(machine,Vector3(-.321,.457,-.147),Color("ffd195"),1.816,.926)
	Mount.light(office,Vector3(-17.784,2.506,-34.389),Color("ffe5c8"),3.635,.613)
	Mount.light(office,Vector3(-10.686,2.445,-36.889),Color("ffe4c2"),2.424,.734)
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
	var page=L.place(END)
	for p in game.players.values():
		if not Cues.awake(s,p) or p.position.distance_squared_to(page)>12.25: continue
		if game.director.observing(p,page-Vector3.UP*1.55):
			book.payee=s.elapsed
			return

func present(game,book: Dictionary):
	if not book.has("payroll"):
		if feed.visible:
			feed.hide()
			badge.hide()
			pilot.light_energy=0.
			roller.rotation.x=0.
			lamp.light_energy=.926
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
	lamp.light_energy=.926+.61*smoothstep(.814,1.,progress)
	var show=game.world.imprint
	show.play(game,reel+.12,"handset",L.place(CALL),-10.)
	show.play(game,reel+.493,"spindle_return",feed.to_global(ROLL.front()),-6.)
	var edge=floori(t/.74)
	if edge>=1 and edge<=11:
		var point=feed.to_global(ROLL[mini(ROLL.size()-1,edge*3)])
		show.play(game,reel+edge*.74,"desk_paper",point,-6.)
		show.play(game,reel+edge*.74+.227,"desk_pen",point,-10.)
	show.play(game,reel+SECONDS,"drawer_catch",L.place(END),-6.)
	if badge.visible: show.play(game,seen+.694,"foil_press",badge.global_position,-6.)
