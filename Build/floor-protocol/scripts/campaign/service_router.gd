extends Node3D
## Coordinates relative to the original shelf: +Z is out of the cabinet.
## Keep the three fixed runs in NetworkShelves; only the loose WAN lead moves.
const Cast=preload("res://scripts/campaign/casting_surface.gd")
const Crimper=preload("res://scripts/campaign/service_crimper.gd")
const PORT=Vector3(-.103,.024,.086)
const REST=Vector3(-.121,.016,.146)
const FREE=Basis(Vector3.RIGHT,-.14)*Basis(Vector3.UP,.16)
const FEED=Vector3(-.205,.117,-.108)
const GOLD=Color("efb457")
const INK=Color("1c2326")
const BLUE=Color("3691ba")
const COVER=Color("dddccf")
const CORAL=Color("ff1205")
const LINK=Color("11fa52")
const FACES=Basis(Vector3.RIGHT,-PI*.5)
var tool: Node3D
var tray=Transform3D.IDENTITY
var plug: Node3D
var broken: MeshInstance3D
var fresh: MeshInstance3D
var pairs: MeshInstance3D
var cord: MeshInstance3D
var cable_skin: StandardMaterial3D
var lead=Vector3.INF
var fault: MeshInstance3D
var activity: MeshInstance3D
var lamp: MeshInstance3D
var online=false
var seated=false
var click: AudioStreamPlayer3D
var clack: AudioStreamPlayer3D

func build(cabinet,source: Vector3):
	name="RouterInsideCabinet"
	cabinet.add_child(self)
	position=Vector3(0,.65,-cabinet.size.z*.6)
	chassis()
	plug=Node3D.new(); plug.name="ReplaceableRJ45"; add_child(plug)
	connector()
	tool=Crimper.new(); tool.name="RepairPliers"; add_child(tool); tool.build()
	tray=Transform3D(Basis(Vector3.UP,PI)*FACES,to_local(source)+Vector3.UP*.020)
	tool.transform=tray
	cord=MeshInstance3D.new(); cord.name="ServiceLoop"
	cord.mesh=ImmediateMesh.new()
	cord.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cable_skin=StandardMaterial3D.new(); cable_skin.albedo_color=BLUE; cable_skin.roughness=.51
	cable_skin.cull_mode=BaseMaterial3D.CULL_DISABLED
	add_child(cord)
	shelve(false)
	fault=status("Loss",PORT.x,CORAL,3.1)
	lamp=status("Uplink",PORT.x,LINK,2.8)
	activity=status("Traffic",-.066,LINK,2.1)
	status("Power",.104,Color("ffe5a0"),1.18)
	signal_state(false,false,0.)
	click=sound(preload("res://assets/audio/switch.wav"),-21.)
	clack=sound(preload("res://assets/five-day/authored/laundry-bolt.wav"),-24.)

func sound(clip: AudioStream,level: float):
	var player=AudioStreamPlayer3D.new()
	player.stream=clip; player.volume_db=level; player.bus="SFX"
	player.unit_size=1.6; player.max_distance=9.
	add_child(player)
	return player

func chassis():
	var b=Cast.new()
	var rim=Color("3f494a")
	for x in [-.101,.101]:
		for z in [-.062,.062]:
			b.rod(Vector3(x,0,z),Vector3(x,.009,z),.012,Color.WHITE,b.RUBBER)
	b.soft(Vector3(0,.021,-.004),Vector3(.282,.035,.17),.021,COVER,b.IRON)
	b.soft(Vector3(0,.037,-.004),Vector3(.278,.005,.165),.021,INK)
	b.soft(Vector3(0,.049,-.004),Vector3(.285,.021,.17),.019,COVER,b.IRON)
	b.casting(Vector3(0,.03,.081),Vector3(.254,.046,.011),.008,b.PAINT,rim)
	# The contacts are recessed between the two steel cheeks, not
	# rectangles on a decal. Keep the old harness plugged into LAN 1-3.
	for i in 4:
		var x=[PORT.x,-.052,-.017,.018][i]
		var trim=BLUE if i==0 else GOLD
		b.casting(Vector3(x,.024,.087),Vector3(.03,.023,.004),.003,b.PAINT,trim)
		b.box(Vector3(x,.024,.0892),Vector3(.022,.017,.001),INK)
		for j in 8:
			b.box(Vector3(x-.007+j*.002,.02,.0901),Vector3(.001,.006,.001),GOLD,b.METAL)
		if i>0:
			b.casting(Vector3(x,.024,.094),Vector3(.018,.014,.011),.003,b.ZINC)
			b.rod(Vector3(x,.024,.095),Vector3(x,.024,.106),.007,[INK,Color("ad6044"),COVER,rim][i],b.PAINT)
	b.stud(Vector3(.115,.024,.087),.46)
	b.casting(Vector3(.076,.024,.087),Vector3(.037,.017,.005),.007,b.RUBBER)
	b.casting(Vector3(.076,.024,.09),Vector3(.021,.013,.006),.006,b.PAINT,Color("be5e37"))
	for x in [PORT.x,-.066,.104]:
		b.casting(Vector3(x,.05,.081),Vector3(.023,.008,.006),.003,b.RUBBER)
		b.soft(Vector3(x,.059,.069),Vector3(.022,.003,.006),.003,INK)
	for s in [-1.,1.]:
		for i in 12:
			var x=s*(.04+i*.007)
			b.box(Vector3(x,.0596,-.009),Vector3(.0035,.001,.082),rim)
			b.box(Vector3(x+.002,.0601,-.009),Vector3(.001,.001,.082),COVER)
		b.pose=Transform3D(Basis(Vector3.BACK,-.138*s),Vector3(s*.113,.05,-.074))
		b.turn(Vector3.ZERO,[Vector2(.014,0),Vector2(.014,.02),Vector2(.009,.024),Vector2(.009,.048),Vector2(.007,.051),Vector2(.007,.16),Vector2(.005,.17),Vector2(0,.172)],COVER,b.IRON,12)
		for y in [.018,.026,.03,.045]:
			b.rod(Vector3(0,y,0),Vector3(0,y+.002,0),.01,rim,b.METAL)
		b.pose=Transform3D.IDENTITY
	# Raised concentric transmit mark, a tamper seal and a cable guide.
	for i in 3:
		var points=[]
		for j in 13:
			var a=(j-6)*.132
			points.append(Vector3(sin(a),0,-cos(a))*(.01+i*.008)+Vector3(0,.06,.006))
		b.sweep(PackedVector3Array(points),.0015,rim,b.PAINT,5)
	b.rod(Vector3(0,.06,.008),Vector3(0,.061,.008),.003,rim,b.PAINT)
	b.soft(Vector3(.076,.06,.054),Vector3(.078,.001,.019),.003,Color("efdcab"))
	for i in 18:
		b.box(Vector3(.05+i*.003,.0607,.054),Vector3(.001 if i%3 else .002,.0003,.012),INK)
	for i in 3:
		b.casting(Vector3(.134+i*.012,.067,-.085),Vector3(.007,.041,.02),.0018,b.PAINT,rim)
	b.casting(FEED,Vector3(.042,.057,.054),.006,b.ZINC)
	b.stud(FEED+Vector3(0,.019,.026),.36)
	b.rod(FEED,FEED+Vector3.BACK*.048,.011,Color.WHITE,b.RUBBER)
	dress(b)
	b.attach(self,"GatewayAndTermination")

func dress(b):
	# The baked patch harness on the shelf is one fused mesh. Saddle its
	# convergence in a split sleeve; do not route the live WAN lead here.
	b.pose=Transform3D(Basis(Vector3.UP,-.15),Vector3(.06,.024,.13))
	b.soft(Vector3.ZERO,Vector3(.163,.022,.037),.009,Color.WHITE,b.RUBBER)
	for i in 3:
		b.soft(Vector3(-.062+i*.06,0,0),Vector3(.006,.026,.041),.0025,Color("b69054"),b.PAINT)
		b.box(Vector3(-.062+i*.06,.011,.013),Vector3(.008,.007,.01),GOLD)
	b.pose=Transform3D.IDENTITY
	b.soft(Vector3(.144,.028,.124),Vector3(.037,.026,.071),.01,Color.WHITE,b.RUBBER,Basis(Vector3.UP,-.69))
	b.soft(Vector3(.164,.044,.004),Vector3(.038,.029,.04),.007,COVER,b.ZINC)
	# Raised rubber cradle, grooved near the edge for a gloved pinch.
	b.soft(Vector3(-.062,-.127,.122),Vector3(.304,.004,.157),.014,Color.WHITE,b.RUBBER)
	for z in [.059,.19]:
		b.box(Vector3(-.059,-.124,z),Vector3(.269,.002,.003),GOLD)
	for i in 7:
		b.box(Vector3(.045+i*.004,-.124,.127),Vector3(.002,.002,.094),Color("776448"))
	for x in [-.08,.006]:
		b.soft(Vector3(x,-.1225,.122),Vector3(.022,.005,.069),.005,Color.WHITE,b.RUBBER)
	# Moulded WAN plate beside the shared red/green light pipe.
	b.soft(Vector3(-.095,.06,.049),Vector3(.044,.0016,.017),.003,BLUE)
	for line in [[0,0,2,7,4,2,6,7,8,0],[10,7,13,0,16,7],[11,5,15,5],[19,7,19,0,25,7,25,0]]:
		for i in range(2,line.size(),2):
			var a=Vector3(line[i-2],0,line[i-1])*.0014
			var c=Vector3(line[i],0,line[i+1])*.0014
			var at=Vector3(-.112,.0609,.044)
			b.rod(at+a,at+c,.00086,COVER,b.PAINT,5)

func connector():
	var b=Cast.new()
	b.casting(Vector3(0,0,.009),Vector3(.019,.015,.023),.002,b.ZINC)
	for i in 8:
		b.box(Vector3(-.007+.002*i,.0079,.007),Vector3(.0012,.001,.012),GOLD,b.METAL)
	b.box(Vector3(0,.009,.016),Vector3(.007,.0015,.019),COVER,b.PAINT,Basis(Vector3.RIGHT,-.21))
	b.casting(Vector3(0,0,.027),Vector3(.019,.018,.021),.004,b.PAINT,BLUE)
	for z in [.038,.042,.046]:
		b.rod(Vector3(0,0,z),Vector3(0,0,z+.003),.0075,BLUE,b.PAINT)
	fresh=b.attach(plug,"LockingTab")
	var damaged=Cast.new()
	damaged.casting(Vector3(0,0,.01),Vector3(.018,.014,.025),.002,damaged.ZINC)
	damaged.casting(Vector3(0,0,.028),Vector3(.02,.019,.019),.004,damaged.PAINT,Color("82745e"))
	damaged.rod(Vector3(0,0,.036),Vector3(0,0,.049),.006,Color.WHITE,damaged.RUBBER)
	for i in 8:
		damaged.box(Vector3(-.007+.002*i,.0075,.007),Vector3(.001,.001,.012),GOLD,damaged.METAL)
	broken=damaged.attach(self,"BrokenClip")
	var copper=Cast.new()
	for i in 4:
		var p=Vector3((i-1.5)*.0019,0,.048)
		copper.rod(p,Vector3(p.x*1.98,.002,.021),.0012,[GOLD,BLUE,COVER,LINK][i],copper.PAINT,6)
	pairs=copper.attach(plug,"Pairs")

func replace_tip(age: float):
	# Old terminal drops onto the lip of the tray. Use the same pose on
	# loading halfway through the service, without a disposable rigid body.
	if age<0.:
		broken.transform=plug.transform
	else:
		var u=clampf(age/.248,0.,1.)
		var rest=Vector3(-.17,-.117,.237)
		var pos=Vector3(-.035,.166,.46).lerp(rest,u)
		pos.y+=.281*u*(1.-u)+.013*sin(PI*clampf((age-.248)/.102,0.,1.))
		broken.transform=Transform3D(Basis.from_euler(Vector3(-.24*(1.-u),u*2.61-.28,u*PI)),pos)
	pairs.visible=age>=0. and age<1.59
	fresh.visible=age>.81
	fresh.position.z=-.037*(1.-smoothstep(.81,1.59,age))

func status(label: String,x: float,tint: Color,energy: float) -> MeshInstance3D:
	var b=Cast.new()
	var width=.031 if x==PORT.x else .018
	b.casting(Vector3(x,.05,.086),Vector3(width,.007,.004),.002,b.PAINT,Color.WHITE)
	b.soft(Vector3(x,.0606,.069),Vector3(width,.0013,.008),.002,Color.WHITE)
	var mesh=b.attach(self,"Status"+label)
	var m=mesh.get_active_material(0)
	m.albedo_color=tint; m.emission_enabled=true; m.emission=tint
	m.emission_energy_multiplier=energy
	return mesh

func shelve(repaired: bool):
	# On restore, derive the stationary tableau without passing through
	# the catch or playing any of the four tool sounds.
	tool.transform=tray
	tool.squeeze(1.)
	patch(Transform3D(Basis.IDENTITY,PORT) if repaired else Transform3D(FREE,REST))
	replace_tip(2. if repaired else -1.)

func signal_state(repaired: bool,connected: bool,t: float):
	# A seated plug is not proof of service. Only the replicated task
	# result extinguishes LOSS and lights the two green indicators.
	online=repaired
	seated=connected
	fault.visible=not repaired and (not connected or fmod(t,1.)<.6)
	lamp.visible=repaired; activity.visible=repaired

func patch(pose: Transform3D):
	plug.transform=pose
	var tip=pose*Vector3(0,0,.048)
	if lead.is_equal_approx(tip): return
	lead=tip
	# Keep the run clear of both antennas, with a service loop beyond
	# the boot. Stream just 16 rings while it is being manipulated.
	var point=FEED+Vector3.BACK*.036
	var loop=Vector3(-.224,.157,.237)
	var end=tip+pose.basis.z*.113
	cord.mesh.clear_surfaces()
	cord.mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP,cable_skin)
	var previous=[]
	var tangent=Vector3.UP
	for i in 17:
		var t=i/16.
		var at=point.bezier_interpolate(loop,end,tip,t)
		var along=point.bezier_derivative(loop,end,tip,t).normalized()
		var u=along.cross(tangent).normalized()
		tangent=u.cross(along).normalized()
		var ring=[]
		for j in 9:
			var a=j*PI*.25
			var n=u*cos(a)+tangent*sin(a)
			ring.append([n,at+n*.0043])
			if i==0: continue
			if j==0 and i>1:
				cord.mesh.surface_set_normal(previous[0][0]); cord.mesh.surface_add_vertex(previous[0][1])
			cord.mesh.surface_set_normal(previous[j][0]); cord.mesh.surface_add_vertex(previous[j][1])
			cord.mesh.surface_set_normal(n); cord.mesh.surface_add_vertex(ring[j][1])
			if j==8 and i<16: cord.mesh.surface_add_vertex(ring[j][1])
		previous=ring
	cord.mesh.surface_end()
