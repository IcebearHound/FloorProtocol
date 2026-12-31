extends "res://scripts/campaign/field_hardware.gd"
## One car runs from intake to B1. The host samples bodies, never an E press
## or a client occupancy bit. Both door motors follow the same shift clock.
const FILE_TIME=1.0
const TRAVEL=10.
const OPEN=.95
const DWELL=1.15
const CLOSE=.86
const AFTER=1.62
const RUST=Color("ff6743")
const SILL=20.04
const DEST=Vector3(0,1.12,21.4)
const Clearance=preload("res://scripts/campaign/clearance_relief.gd")
const CHROME=Color("bcc4d6")
const IVORY=Color("e0cda9")
const COPPER=Color("bf8746")
const DARK=Color("151529")
const Press=preload("res://scripts/campaign/safe07_print.gd")
const Vfd=preload("res://scripts/campaign/safe07_display.gd")
const Digits=preload("res://scripts/campaign/safe07_digits.gd")
const PLATES="lift/plates"
const PANELS="lift/panels"
const READER="lift/reader"
const GLASS=Rect2i(2,897,1250,166)
const ANNUNCIATOR=Rect2i(5,351,759,319)
const PLATFORM=2
const FACILITY=1
const TICKETS=[Rect2i(5,5,759,339),Rect2i(772,5,759,339)]

# Advance the latch by its recorded roller run-in, not by a frame count.
# Use the shift clock: no timers to outlive recovery or pending passengers.
const CONTACT=.3434
const LANDING=Vector3(0,0,19.32)
const THRESHOLD=LANDING+Vector3.UP*1.19

static func travel_sound(sound,previous: float,now: float,start: float,closing_time: float):
	if now<=previous or now-previous>.4 or now<start: return
	if previous<start:
		sound.spatial("lift_drive",THRESHOLD,-13.)
	if closing_time<=0.: return
	var strike=start+closing_time-CONTACT
	if previous<strike and now>=strike: sound.spatial("lift_seal",THRESHOLD,-6.)

static func called_sound(sound,s: Dictionary,previous: float):
	if not called(s): return
	travel_sound(sound,previous,s.elapsed,s.elevator_ready_at-OPEN,0.)
	if s.has("lift_full_at"): travel_sound(sound,previous,s.elapsed,s.lift_full_at+DWELL,CLOSE)

static func called(s: Dictionary) -> bool:
	return s.get("campaign_mode",false) and s.get("elevator_called",false) and s.get("case_delivered",false)

static func aboard(s: Dictionary,p) -> bool:
	if not called(s) or s.elapsed<s.elevator_ready_at or p.captured or p.downed or p.hidden or p.death_until>s.elapsed: return false
	var v=p.position
	return v.z>=SILL and v.z<22.64 and absf(v.x)<1.63 and v.y>-.3 and v.y<2.5

static func passengers(g) -> Vector2i:
	var count=Vector2i.ZERO
	for p in g.players.values():
		if p.captured: continue
		count.y+=1
		if aboard(g.state,p) and not g.network_session.waiting_for_play(p.peer_id): count.x+=1
	return count

static func close_age(s: Dictionary) -> float:
	return s.elapsed-s.get("lift_full_at",INF)-DWELL

static func eta(s: Dictionary) -> int:
	return clampi(ceili(s.elevator_ready_at-s.elapsed),0,ceili(TRAVEL))

static func board(g):
	var s=g.state
	if s.elapsed<s.elevator_ready_at: return
	var n=passengers(g)
	if n.x==0 or n.x<n.y:
		s.erase("lift_full_at")
		return
	if not s.has("lift_full_at"):
		s.lift_full_at=s.elapsed
		g.broadcast_sound("switch",DEST)
	if close_age(s)>=CLOSE+AFTER and g.objectives_done():
		g.subway.begin()
		if g.subway.active():
			s.erase("lift_full_at")
			g.task_complete("乘电梯抵达站台")

var mirror=preload("res://scripts/campaign/safe07_silver.gd").new()
var shutter: Node3D
var glow: OmniLight3D
var destination: MeshInstance3D
var channel
var board_lights=[]
var count_text
var marker: Node3D
var car_body: StaticBody3D
var car_lights: StandardMaterial3D
var stamps=[]
var reflection=false
var last_display=""
var last_count=Vector2i(-1,-1)
var echo_light: OmniLight3D

func solid(at: Vector3,extent: Vector3):
	var hit=CollisionShape3D.new()
	hit.shape=BoxShape3D.new(); hit.shape.size=extent
	car_body.add_child(hit); hit.position=at

func install(world,badge_frames: Array[Node3D],chapter):
	# The recess and shaft are permanent. Exchange only the shift's
	# steel shutter for the moving stop and the car at the same datum.
	shutter=world.layout.booths.door_b1_39
	shutter.hide()
	for child in shutter.get_children():
		if child is CollisionObject3D: child.collision_layer=0
	# Only the morning witness recognizes the duplicated registration.
	# This is a bad *display*, never a spare place in the host manifest.
	if chapter.public.get("evidence",{}).has("morning_return"):
		var serial="S-"+str(chapter.public.code)
		for i in 2:
			var x=2*i-1
			stamp(badge_frames[i],Vector3(0,0,.029),serial,1-i)
			stamp(self,Vector3(x*.332,1.665,-3.106),serial,i)
		echo_light=light(self,Vector3(0,1.67,-1.91),RUST,0.,3.)
		echo_light.light_specular=.16

func stamp(parent,at: Vector3,serial: String,which: int):
	var root=mount(parent,at); root.hide()
	Press.face(root,Vector3(0,0,.004),Vector2(.596,.256),READER,TICKETS[which],Basis.IDENTITY,.85)
	Digits.put(root,Vector3(.003,.016,.008),serial,.085,INK)
	stamps.append([root,which])

func detach():
	if not is_instance_valid(shutter): return
	shutter.show()
	for child in shutter.get_children():
		if child is StaticBody3D: child.collision_layer=8
		elif child is Area3D: child.collision_layer=4
	car_body.collision_layer=0
	shutter=null

func build_car(stop_index: int):
	name="TransferCar"
	car_body=StaticBody3D.new(); add_child(car_body)
	car_body.collision_layer=1; car_body.collision_mask=2
	for side in [-1,1]:
		solid(Vector3(side*2.37,1.38,-.22),Vector3(1.128,2.76,.75))
		solid(Vector3(side*1.6,1.38,-.184),Vector3(.46,2.76,.74))
		solid(Vector3(side*1.665,1.45,-1.94),Vector3(.15,2.9,2.64))
	solid(Vector3(0,1.4,-3.257),Vector3(3.38,2.8,.16))
	solid(Vector3(0,-.098,-1.83),Vector3(3.34,.19,2.94))
	solid(Vector3(0,2.733,-1.78),Vector3(3.34,.18,3.))
	fit_well()
	fit_interior(stop_index)
	add_child(mirror); mirror.build()
	Clearance.fit(self,Vector3(1.165,1.687,-3.175),.446)

# A narrow wired inspection pane on either side. Passing floor lights
# move up the well, not across the player's camera.
var shaft_marks: Array[MeshInstance3D]=[]
var shaft_glow: OmniLight3D

func fit_well():
	for side in [-1,1]:
		var rim=mount(self,Vector3(1.498*side,1.805,-1.763),-side*PI*.5)
		plate(rim,Vector3.ZERO,Vector3(1.193,.83,.053),TRIM)
		plate(rim,Vector3(0,0,.029),Vector3(1.106,.731,.013),INK)
		var line=plate(rim,Vector3(0,0,.042),Vector3(1.071,.075,.009),PAPER)
		lit(line,Color("ffd7a2"))
		line.hide()
		shaft_marks.append(line)
		for j in 10:
			plate(rim,Vector3((j-4.5)*.103,0,.061),Vector3(.019,.728,.028),CAST)
		for y in [-.301,.301]:
			plate(rim,Vector3(0,y,.068),Vector3(1.126,.027,.041),TRIM)
	shaft_glow=light(self,Vector3(1.239,1.87,-1.77),Color("ffc785"),0.,2.9)

func pass_level(level: float):
	var position_y=fposmod(level,1.)-.5
	var energy=1.-smoothstep(.218,.306,absf(position_y))
	shaft_glow.light_energy=.38*energy
	for bar in shaft_marks:
		bar.visible=energy>.001
		bar.position.y=position_y
		bar.material_override.emission_energy_multiplier=energy*1.17

static func tread(host: Node3D,at: Vector3,width: float,yaw: float) -> StandardMaterial3D:
	# The point faces +Z when flat; the doors of the car are at its +Z end.
	var axes=Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,-PI*.5)
	var arrow=Press.face(host,at,Vector2(width,width*.43),READER,Rect2i(772,351,759,319),axes,.28)
	return arrow.material_override as StandardMaterial3D

func fit_interior(stop_index: int):
	var b=preload("res://scripts/campaign/residential_mesh.gd").new()
	# A recessed light well over enamel panels, kick plates and a continuous
	# safety rail. The light is off behind the shutter during the first echo.
	b.box(Vector3(0,2.695,-1.75),Vector3(3.36,.14,3.18),DARK)
	b.box(Vector3(0,-.059,-1.74),Vector3(3.36,.103,3.14),DARK)
	for i in 9:
		b.box(Vector3(0,.004,-.242-i*.041),Vector3(2.78,.008,.027),CHROME,b.METAL)
	for i in 13:
		for j in 11:
			b.box(Vector3((6-i)*.245,-.006,-.718-j*.233),Vector3(.24,.014,.228),Color("29263a") if (i+j)%2 else Color("383d58"))
	for side in [-1,1]:
		b.box(Vector3(side*1.478,1.3,-.424),Vector3(.231,2.64,.967),DARK)
		b.box(Vector3(side*1.39,1.3,-.484),Vector3(.08,2.634,.82),CHROME,b.METAL)
		b.box(Vector3(side*1.645,1.3,-1.856),Vector3(.19,2.7,2.895),INK)
		b.box(Vector3(side*1.187,2.60,-1.856),Vector3(.726,.104,2.81),IVORY,b.METAL)
		b.box(Vector3(side*.826,2.555,-1.856),Vector3(.054,.113,2.81),COPPER,b.METAL)
		for i in 5:
			var z=-.939-i*.51
			for part in [[1.87,1.315,IVORY],[.81,.762,Clearance.BLUE],[.224,.37,DARK]]:
				b.box(Vector3(side*1.548,part[0],z),Vector3(.051,part[1],.502),part[2],b.METAL)
			for j in 5:
				b.box(Vector3(side*1.511,.162+j*.029,z),Vector3(.026,.012,.29),DARK)
		for y in [.398,1.203,2.442]:
			b.box(Vector3(side*1.513,y,-1.948),Vector3(.042,.038,2.58),COPPER,b.METAL)
		for z in [-1.18,-2.67]:
			b.rod(Vector3(side*1.53,.98,z),Vector3(side*1.397,.98,z),.026,CHROME)
		b.rod(Vector3(side*1.398,.98,-.994),Vector3(side*1.398,.98,-2.937),.038,CHROME)
		b.rod(Vector3(side*1.398,.98,-2.937),Vector3(side*1.25,.98,-3.059),.038,CHROME)
		b.box(Vector3(side*1.197,1.29,-3.205),Vector3(.634,2.576,.058),IVORY,b.METAL)
		b.box(Vector3(side*.884,1.29,-3.183),Vector3(.045,2.576,.072),COPPER,b.METAL)
		b.box(Vector3(side*1.455,1.29,-3.142),Vector3(.099,2.576,.192),CAST,b.METAL)
	for i in 3:
		tread(self,Vector3(0,.011,-1.06-.61*i),.768,PI).albedo_color=Color("efc681")
	b.rod(Vector3(-1.25,.98,-3.059),Vector3(1.25,.98,-3.059),.038,CHROME)
	b.box(Vector3(0,1.285,-3.233),Vector3(3.18,2.63,.065),DARK)
	b.box(Vector3(0,1.311,-3.186),Vector3(1.704,2.53,.052),Clearance.BLUE,b.METAL)
	for i in 29: b.box(Vector3((i-14)*.058,.45,-3.15),Vector3(.014,.802,.026),CAST,b.METAL)
	for y in [1.135,2.285]: b.box(Vector3(0,y,-3.154),Vector3(1.72,.022,.03),COPPER,b.METAL)
	b.box(Vector3(0,1.776,-3.149),Vector3(1.446,.664,.061),DARK)
	for i in 3: b.box(Vector3(0,2.587,-.824-i*.974),Vector3(1.625,.072,.086),CAST,b.METAL)
	b.mount(self,"Carriage",1,24.)
	car_lights=lit(plate(self,Vector3(0,2.61,-1.8),Vector3(1.622,.046,2.795),PAPER),Color("fff0cd"))
	glow=light(self,Vector3(0,2.084,-1.85),Color("ffe7be"),0.,4.)
	glow.light_specular=.28
	destination=Press.face(self,Vector3(0,1.958,-3.115),Vector2(.851,.268),"service03",Press.office(stop_index),Basis.IDENTITY,.29)
	Press.face(self,Vector3(0,1.633,-3.115),Vector2(1.423,.36),PANELS,GLASS,Basis.IDENTITY,.24)
	channel=Vfd.fit(self,Vector3(0,1.633,-3.108),Vector2(1.015,.216),"",Clearance.VFD)
	Press.face(self,Vector3(0,2.402,-3.148),Vector2(1.277,.19),PANELS,Rect2i(2,1070,1250,181),Basis.IDENTITY,.33)
	count_text=Vfd.fit(self,Vector3(-.102,2.402,-3.139),Vector2(.35,.098),"",PAPER)
	marker=mount(self,Vector3(0,1.306,-3.125))
	for i in 9:
		var lamp=plate(marker,Vector3.ZERO,Vector3(.115,.039,.023),Clearance.VFD)
		board_lights.append(lit(lamp,Clearance.VFD))

func motor(g,stop,back,leaves):
	var s=g.state
	if not called(s) or g.subway.active(): return
	var remaining=s.elevator_ready_at-s.elapsed
	var closing=close_age(s)
	var gap=smoothstep(OPEN,0.,remaining)*(1.-smoothstep(0.,CLOSE,closing))
	leaves[0].position.x=-.69-1.403*gap
	leaves[1].position.x=.69+1.403*gap
	stop.collision_layer=0 if remaining<=0. and closing<0. else 1
	back.visible=remaining>=OPEN
	var dim=1.-smoothstep(CLOSE-.18,CLOSE+.27,closing)
	glow.light_energy=smoothstep(OPEN+.4,OPEN,remaining)*1.12*dim
	car_lights.emission_energy_multiplier=1.5*dim
	car_lights.albedo_color=INK.lerp(PAPER,dim)
	if remaining>OPEN: return
	var n=passengers(g)
	var look=closing-CLOSE
	var echo=not stamps.is_empty() and look>=.04
	var extra=echo and look>=.43
	if not stamps.is_empty():
		if extra and not reflection: g.sound.spatial("step_metal",Vector3(-.8,.12,20.6),-5)
		reflection=extra
		echo_light.light_energy=(.33+.15*sin((look-.43)*6.)) if extra else 0.
		for tag in stamps: tag[0].visible=echo and (extra or tag[1]==0)
	var shown=n.x+int(extra)
	var display="下   行" if closing>=0. else "即将关门" if s.has("lift_full_at") else "等候同伴" if n.x>0 else "请  进"
	var count=Vector2i(shown,n.y)
	if last_display!=display or count!=last_count:
		last_display=display
		last_count=count
		count_text.text="乘 员    %02d  /  %02d"%[shown,n.y]
		count_text.modulate=RUST if extra else PAPER
		channel.text=display
	channel.visible=not echo
	for i in board_lights.size():
		var lamp=board_lights[i]
		lamp.emission=Clearance.VFD if i<n.x else RUST if extra else GOLD
		lamp.albedo_color=lamp.emission
		lamp.emission_energy_multiplier=1.2 if i<shown else .5+.41*sin(s.elapsed*6.)
		var led=marker.get_child(i)
		led.visible=i<n.y+int(extra); led.position.x=(i-(n.y-1)*.5)*.168
