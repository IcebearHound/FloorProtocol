extends "res://scripts/campaign/field_hardware.gd"
## The console and its optics read the shared round. No secondary
## combination, personal inventory or local success timer grants power.
const Supply=preload("res://scripts/campaign/custody_tray.gd")
const Fault=preload("res://scripts/campaign/safe07_fault.gd")
const Glass=preload("res://shaders/phase_window.gdshader")
const Paint=preload("res://shaders/worn_enamel.gdshader")
const Press=preload("res://scripts/campaign/safe07_print.gd")
const Vfd=preload("res://scripts/campaign/safe07_display.gd")
const SWITCHGEAR="lift/switchgear"
const BEDS=[
	Rect2i(230,265,209,234),Rect2i(448,265,209,234),Rect2i(664,265,210,234),
	Rect2i(881,265,209,234),Rect2i(1098,265,211,234),Rect2i(1316,265,212,234),
	Rect2i(8,519,214,235),Rect2i(230,519,209,235),Rect2i(448,519,209,235),
	Rect2i(664,519,210,235),Rect2i(881,519,209,235),Rect2i(1098,519,211,235),
	Rect2i(1316,519,212,235)
]
const BREAKERS=[Rect2i(623,773,292,241),Rect2i(924,773,295,241),Rect2i(1227,773,301,241)]
const AMBER=Color("ffac45")
const STEEL=Color("647490")
const ALERT=Color("ff5430")
const BONE=Color("ddd1ad")
const ON=Color("8dffca")
const DARK=Color("111723")
var status: Vfd
var fires=[]
var windows=[]
var needles=[]
var levers=[]
var gauges=[]
var chute=[]
var clips=[]
var sockets=[]
var borders=[]
var bank=[]
var charge=[]
var load_lamp: StandardMaterial3D
var spill: OmniLight3D
var bench_light: OmniLight3D
var inspection=preload("res://scripts/campaign/power_inspection.gd").new()
var ghost: MeshInstance3D
var meter=0
var glitch=false
var powered_at=-1.
var prior_done=false
var started=false
var cooling=false
var hover=-1

func enamel(at: Vector3,extent: Vector3,color: Color):
	var panel=plate(self,at,extent,color)
	var mat=ShaderMaterial.new()
	mat.shader=Paint; mat.set_shader_parameter("paint",color)
	panel.material_override=mat

func disk(parent,at: Vector3,r: float,h: float,color: Color):
	var body=MeshInstance3D.new()
	var mesh=CylinderMesh.new()
	mesh.top_radius=r; mesh.bottom_radius=r; mesh.height=h; mesh.radial_segments=18
	body.mesh=mesh
	if not palette.has(color):
		var mat=StandardMaterial3D.new(); mat.albedo_color=color; mat.roughness=.38
		palette[color]=mat
	body.material_override=palette[color]
	body.rotation.x=PI*.5; body.position=at
	body.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(body)
	return body

func screw(at: Vector3):
	disk(self,at,.014,.009,TRIM)
	plate(self,at+Vector3(0,0,.005),Vector3(.02,.003,.002),DARK).rotation.z=at.x*3.+at.y

func pane(at: Vector3,size: float,digit: int) -> ShaderMaterial:
	var glass=MeshInstance3D.new()
	var mesh=QuadMesh.new(); mesh.size=Vector2.ONE*size
	glass.mesh=mesh; glass.position=at
	var shader=ShaderMaterial.new(); shader.shader=Glass
	glass.material_override=shader; glass.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shader.set_shader_parameter("symbol",digit)
	add_child(glass)
	return shader

func lamp(mat: StandardMaterial3D,color: Color,energy: float):
	mat.emission=color
	mat.emission_energy_multiplier=energy
	mat.albedo_color=color.darkened(.33) if energy>.22 else CAST

func install(g):
	name="Switches_power"
	g.world.add_child(self)
	global_transform=g.world.targets.power.area.global_transform
	# Recessed frame and cable glands behind the enamel door.
	enamel(Vector3(0,0,-.085),Vector3(1.12,1.381,.043),Color("242938"))
	for side in [-1,1]:
		for end in [-1,1]:
			for spec in [[.708,.048,.21,Color("733526")],[.667,.063,.045,TRIM],[.702,.056,.011,CAST]]:
				disk(self,Vector3(.31*side,spec[0]*end,-.05),spec[1],spec[2],spec[3]).rotation.x=0.
	enamel(Vector3(0,0,-.031),Vector3(1.079,1.28,.073),Color("384861"))
	enamel(Vector3(0,0,.014),Vector3(1.029,1.217,.029),STEEL)
	for x in [-.476,.476]:
		for y in [-.57,.57]: screw(Vector3(x,y,.034))
	for y in [-.38,.33]:
		plate(self,Vector3(-.531,y,0),Vector3(.043,.146,.083),CAST)
		plate(self,Vector3(-.531,y,.044),Vector3(.044,.062,.011),TRIM)
	plate(self,Vector3(0,.483,.032),Vector3(.882,.151,.024),DARK)
	Press.face(self,Vector3(-.051,.483,.046),Vector2(.771,.139),SWITCHGEAR,Rect2i(7,7,1522,241))
	status=Vfd.fit(self,Vector3(.207,.483,.05),Vector2(.213,.062),"缺相",AMBER)
	status.name="LivePowerReadout"
	disk(self,Vector3(.381,.482,.054),.037,.024,TRIM)
	load_lamp=lit(disk(self,Vector3(.381,.482,.071),.027,.021,PAINT),AMBER)
	# Three banks of four beds. The unnumbered last lens is outside
	# the factory bus, beyond the original twelve stamped positions.
	plate(self,Vector3(0,.322,.036),Vector3(.941,.122,.021),DARK)
	Press.face(self,Vector3(-.404,.322,.05),Vector2(.108,.103),SWITCHGEAR,Rect2i(8,265,214,234))
	for i in 13:
		var x=-.308+i*.056+.017*int(i/4)
		var bar=plate(self,Vector3(x,.339,.055),Vector3(.041,.036,.016),CAST)
		bank.append(lit(bar,ON))
		var tag=Press.face(self,Vector3(x,.292,.05),Vector2(.05,.051),SWITCHGEAR,BEDS[i],Basis.IDENTITY,1.12 if i==12 else .24)
		if i==12:
			ghost=tag; ghost.rotation.z=-.13; ghost.hide()
			plate(self,Vector3(x-.044,.319,.06),Vector3(.006,.09,.008),WIRE)
	plate(self,Vector3(0,-.076,.04),Vector3(.609,.622,.032),DARK)
	for side in [-1,1]: socket(side)
	for i in 3: breaker(i)
	plate(self,Vector3(0,-.494,.039),Vector3(.775,.07,.015),DARK)
	for i in 16:
		var step=plate(self,Vector3((i-7.5)*.046,-.494,.057),Vector3(.018,.053,.013),CAST)
		charge.append(lit(step,AMBER))
	bench_light=light(self,Vector3(-.26,.69,.81),Color("ffecce"),.78,1.72)
	bench_light.light_specular=.26
	spill=light(self,Vector3(.36,.4,.43),ON,0.,2.36)
	spill.light_specular=.08
	# Two narrow meter boxes bolt to the cheeks, inside the cable risers.
	# Their pins and inserts share the switchboard's actual wall transform.
	for side in [-1,1]:
		var x=.717*side
		enamel(Vector3(x,.174,-.188),Vector3(.287,.622,.349),Color("4b5368"))
		plate(self,Vector3(x,.174,-.008),Vector3(.27,.592,.026),TRIM)
		for row in 2:
			var center=Vector3(x,.315-.282*row,.013)
			plate(self,center,Vector3(.256,.256,.023),INK)
			var tile=Press.tile([0,627,1254],[0,627,1254],gauges.size())
			Press.face(self,center+Vector3.BACK*.012,Vector2.ONE*.227,"feeders03",tile,Basis.IDENTITY,.19)
			var pivot=mount(self,center+Vector3.BACK*.016)
			plate(pivot,Vector3(0,.024,0),Vector3(.004,.102,.003),INK)
			plate(pivot,Vector3(0,.068,.002),Vector3(.003,.026,.002),WIRE)
			disk(pivot,Vector3(0,0,.003),.009,.006,GOLD)
			disk(pivot,Vector3(0,0,.006),.004,.003,INK)
			gauges.append(pivot)
		for y in [-.106,.454]: screw(Vector3(x,y,.009))
	add_child(inspection)
	inspection.build(g,self)

func socket(side: int):
	var root=mount(self,Vector3(.393*side,-.067,.034))
	sockets.append(root)
	plate(root,Vector3.ZERO,Vector3(.146,.6,.022),CAST)
	plate(root,Vector3(0,.007,.018),Vector3(.124,.382,.019),DARK)
	var tag=Rect2i(9,773,301,241) if side<0 else Rect2i(318,773,295,241)
	Press.face(root,Vector3(0,.241,.014),Vector2(.114,.081),SWITCHGEAR,tag)
	var pair=[]
	for end in [-1,1]:
		plate(root,Vector3(0,end*.103,.045),Vector3(.094,.091,.034),STEEL)
		plate(root,Vector3(0,end*.103,.064),Vector3(.056,.077,.013),INK)
		plate(root,Vector3(0,end*.068,.081),Vector3(.051,.021,.022),GOLD)
		var clamp_arm=mount(root,Vector3(-.024,end*.068,.086))
		plate(root,Vector3(-.024,end*.068,.081),Vector3(.008,.021,.037),CAST)
		plate(clamp_arm,Vector3(.024,0,.008),Vector3(.048,.014,.008),TRIM)
		pair.append(clamp_arm)
	clips.append(pair)
	fires.append(lit(plate(root,Vector3(0,-.245,.026),Vector3(.074,.024,.012),CAST),ON))
	var unit=Supply.new(); root.add_child(unit)
	unit.cartridge()
	unit.rotation.z=PI*.5
	unit.position.x=.0195
	chute.append(unit)

func breaker(i: int):
	var x=(i-1)*.188
	plate(self,Vector3(x,.124,.066),Vector3(.155,.148,.021),TRIM)
	windows.append(pane(Vector3(x,.124,.078),.137,0))
	if i!=2:
		for side in [-1,1]:
			plate(self,Vector3(x+.09,.124+.011*side,.071),Vector3(.03,.008,.006),GOLD).rotation.z=-.84*side
	plate(self,Vector3(x,-.102,.068),Vector3(.154,.248,.036),Color("343b50"))
	plate(self,Vector3(x,-.118,.087),Vector3(.075,.166,.011),INK)
	var lever=mount(self,Vector3(x,-.108,.109))
	levers.append(lever)
	plate(lever,Vector3(0,0,.044),Vector3(.037,.026,.094),TRIM)
	plate(lever,Vector3(0,0,.103),Vector3(.13,.052,.043),BONE)
	plate(lever,Vector3(0,0,.126),Vector3(.096,.012,.003),WIRE)
	var edge=plate(self,Vector3(x,-.006,.094),Vector3(.107,.018,.007),CAST)
	borders.append(lit(edge,ON))
	# The three hard-wired symbols never change places. Their order
	# is shown only on the upper, electrically interlocked windows.
	needles.append(pane(Vector3(x-.032,-.3,.068),.104,i+1))
	Press.face(self,Vector3(x+.054,-.3,.069),Vector2(.065,.068),SWITCHGEAR,BREAKERS[i])

func sync(g,delta: float):
	var s=g.state
	var installed=2 if s.fuses_installed else int(s.get("fuses_inserted",0))
	var now=float(s.elapsed)
	var grid=Fault.on_grid(s)
	# A small battery work light keeps the physical fuse sockets legible.
	bench_light.light_energy=.78 if grid or s.power_done else .132
	if s.power_done and (not prior_done or not started or powered_at>now):
		powered_at=now if started else now-3.
	if not s.power_done: powered_at=-1.
	prior_done=s.power_done
	var age=now-powered_at if s.power_done else -1.
	var active=s.fuses_installed and not s.power_done and not grid
	cooling=active and now<s.repair_next
	var trip=cooling and s.repair_step==0
	var wave=.5+.5*sin(now*5.4)
	hover=inspection.hover if inspection.active else -1
	var tint=ALERT if trip else ON if s.power_done or grid else AMBER
	status.text="市电" if grid else "跳闸" if trip else "供电" if s.power_done else "蓄能" if cooling else "合闸" if active else "缺相"
	var level=1.-clampf((s.repair_next-now)/maxf(.01,s.get("breaker_delay",.95)),0.,1.)
	for i in charge.size():
		lamp(charge[i],ALERT if trip else AMBER,1.2 if cooling and i<level*charge.size() else 0.)
	status.modulate=tint
	lamp(load_lamp,tint,1.12 if s.power_done or grid else .72+wave)
	# The arcs span 244 degrees. Never paint a live 380 V bus on the
	# load side of an open breaker. A third relay changes only the amps.
	var bus_live=grid or s.power_done
	var loads=s.get("wing_relays",{}).values().count(true)
	for i in gauges.size():
		var reading=.76 if bus_live or (i<2 and i<installed) else 0.
		if i==3: reading=.31+.125*loads if bus_live else 0.
		if reading>0.: reading+=.0035*sin(now*8.4+i)
		var target=2.13-reading*4.26
		gauges[i].rotation.z=lerpf(gauges[i].rotation.z,target,1.-exp(-delta*9.)) if started else target
	for i in 2:
		var fitted=i<installed
		var unit=chute[i]
		unit.visible=fitted
		var z=.071 if fitted else .285
		unit.position.z=move_toward(unit.position.z,z,delta*.83) if started else z
		var angle=0. if fitted and unit.position.z<.093 else -1.4
		for dog in clips[i]: dog.rotation.y=move_toward(dog.rotation.y,angle,delta*7.) if started else angle
		var eligible=not grid and i==installed and is_instance_valid(g.local_player) and g.local_player.inventory.amount("fuse",g.local_player)>0
		lamp(fires[i],ON if fitted else AMBER,1.16 if fitted else 2.1 if hover==i+3 and eligible else .69+wave if eligible else 0.)
	for i in 3:
		var code=int(s.sequence[i])
		var live=i<s.repair_step or s.power_done
		windows[i].set_shader_parameter("symbol",code if s.fuses_installed else 0)
		windows[i].set_shader_parameter("glow",ALERT if trip else ON if live else AMBER)
		windows[i].set_shader_parameter("level",1.12 if live else .53+.6*wave if i==s.repair_step and not cooling else .48)
		var up=s.power_done or s.sequence.slice(0,s.repair_step).has(i+1)
		var hit=trip and s.get("breaker_trip",0)==i+1
		var angle=-.81 if up else -.33 if hit and s.repair_next-now>.37 else .81
		levers[i].rotation.x=move_toward(levers[i].rotation.x,angle,delta*10.) if started else angle
		needles[i].set_shader_parameter("glow",ON if up else ALERT if hit else PAPER)
		needles[i].set_shader_parameter("level",1.3 if hover==i and not cooling and not up else .66 if (active and not cooling) or up else .19)
		lamp(borders[i],ALERT if hit else ON if up else AMBER,1.12 if hit or up or (hover==i and active and not cooling) else 0.)
	meter=12 if s.power_done or grid else int(s.repair_step)*4
	if age>=.84:
		meter=13
		if not glitch and age<1.5:
			g.sound.spatial("locker_tap",global_position,-9.)
	glitch=meter==13
	ghost.visible=glitch
	for i in bank.size():
		lamp(bank[i],ALERT if i==12 else ON,1.26 if i<meter else 0.)
	spill.light_color=tint
	spill.light_energy=.86 if trip else .25+.44*(1.-smoothstep(.84,1.02,age)) if s.power_done else .095*int(s.repair_step)
	started=true
	inspection.sync(age)
