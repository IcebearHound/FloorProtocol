extends "res://scripts/campaign/field_hardware.gd"
## The operator can judge the lie using a moving witness and a physical latch,
## even while the voice is playing and before the optical buffer catches up.
const CONTACT=preload("res://assets/five-day/authored/forecourt-contact.wav")
const FOLD=preload("res://assets/five-day/authored/linen-fold.wav")
var lamp: OmniLight3D
var pointer: Node3D
var flag: Label3D
var station: Label3D
var station_light: StandardMaterial3D
var grip: Marker3D
var wheel_tick: AudioStreamPlayer3D
var return_tick: AudioStreamPlayer3D
var fold: AudioStreamPlayer3D
var ticket: Node3D
var progress=-1
var home=false
var printed=false
var initialized=false

func source(parent,clip,db,pitch):
	var s=AudioStreamPlayer3D.new()
	parent.add_child(s)
	s.stream=clip; s.unit_size=.96; s.max_distance=7.; s.bus="SFX"
	s.volume_db=db; s.pitch_scale=pitch
	return s

func build(r):
	position=r.BENCH
	lamp=light(self,Vector3(.08,1.79,-.81),Color("ffe3ba"),0.,2.)
	# The original lever has a tiny edge-on black handle. A fixed, backlit
	# scale shows its travel; the cap is on the actual moving mesh.
	var gauge=mount(self,Vector3(.05,1.12,-.22),PI)
	plate(gauge,Vector3(0,-.068,-.044),Vector3(.25,.47,.073),CAST)
	plate(gauge,Vector3(0,.035,0),Vector3(.235,.27,.028),INK)
	plate(gauge,Vector3(-.065,.025,.021),Vector3(.084,.218,.02),PAPER)
	for n in 9:
		plate(gauge,Vector3(-.05,.107-.021*n,.034),Vector3(.034 if n%2==0 else .019,.005,.004),TEAL)
	lit(plate(gauge,Vector3(-.065,.115,.036),Vector3(.082,.011,.005),GREEN),GREEN)
	pointer=mount(gauge,Vector3(-.065,-.054,.046))
	lit(plate(pointer,Vector3.ZERO,Vector3(.098,.014,.013),WIRE),WIRE)
	plate(gauge,Vector3(.083,.042,.018),Vector3(.069,.18,.012),TEAL)
	flag=print_on(gauge,Vector3(.086,.038,.028),"复\n位",.037)
	plate(gauge,Vector3(0,-.116,.05),Vector3(.085,.11,.105),TRIM)
	plate(r.lever,Vector3(0,.095,0),Vector3(.078,.046,.057),GOLD)
	plate(r.lever,Vector3(0,.095,-.029),Vector3(.056,.009,.004),INK)
	return_tick=source(gauge,CONTACT,-15.,1.05)
	plate(self,Vector3(.67,.91,-.239),Vector3(.22,.18,.165),CAST)
	var base=mount(self,Vector3(.67,1.02,-.39),PI)
	base.rotation.x=-.58
	plate(base,Vector3(0,0,-.138),Vector3(.212,.2,.128),INK)
	r.wheel=mount(base,Vector3.ZERO)
	grip=preload("res://scripts/campaign/well_drive.gd").build(base,r.wheel,126.,Color("c43e26"))
	wheel_tick=source(r.wheel,CONTACT,-20.,.78)
	# The dispensing animation and foley share the bench's local frame,
	# not map Y (the same ordinate would otherwise be upstairs).
	ticket=r.paper; ticket.reparent(self,true)
	plate(self,Vector3(.397,1.135,-.269),Vector3(.24,.032,.088),INK)
	plate(self,Vector3(.397,1.147,-.315),Vector3(.214,.007,.005),TRIM)
	plate(ticket,Vector3.ZERO,Vector3(.212,.151,.004),PAPER)
	plate(ticket,Vector3(0,.043,.004),Vector3(.18,.006,.002),TEAL)
	plate(ticket,Vector3(0,-.04,.004),Vector3(.18,.002,.002),TEAL)
	plate(ticket,Vector3(.067,-.056,.004),Vector3(.033,.013,.002),WIRE)
	fold=source(self,FOLD,-13.,1.1); fold.position=ticket.position
	# The observation target is the face of the receiver under the tray.
	var screen=mount(self,Vector3(-.47,1.06,-.278),PI)
	plate(screen,Vector3(0,-.19,-.092),Vector3(.36,.087,.178),INK)
	plate(screen,Vector3(0,0,-.085),Vector3(.518,.323,.16),TEAL)
	plate(screen,Vector3(-.039,0,.002),Vector3(.401,.263,.019),CAST)
	plate(screen,Vector3(-.039,0,.014),Vector3(.376,.237,.015),INK)
	station=print_on(screen,Vector3(-.039,0,.025),"",.043,GREEN)
	station_light=lit(plate(screen,Vector3(.21,.102,.009),Vector3(.032,.021,.022),WIRE),WIRE)
	for y in [-.088,-.025]:
		plate(screen,Vector3(.21,y,.011),Vector3(.049,.044,.036),TRIM)
		plate(screen,Vector3(.21,y,.03),Vector3(.006,.035,.006),INK)

func sync(s,enabled,has_paper):
	lamp.light_energy=.96 if enabled else 0.
	var level=clampf(float(s.get("return_age",0.))/3.,0.,1.)
	var arrived=level>=1.
	pointer.position.y=lerpf(-.063,.115,level)
	flag.text="到\n位" if arrived else "回\n位"
	flag.modulate=GREEN if arrived else GOLD
	var powered=s.get("inserted",false)
	station.text="井 口\n延 时 ≥ 2 秒" if powered else "井 口\n离 线"
	station.modulate=GREEN if powered else GOLD
	station_light.emission=GREEN if powered else WIRE
	station_light.albedo_color=station_light.emission
	var step=floori(float(s.get("turn",0.))*8.)
	if initialized and enabled:
		if step>progress: wheel_tick.play()
		if arrived and not home: return_tick.play()
		if not printed and has_paper:
			ticket.scale.y=.03; ticket.position.y=1.122
			var printout=create_tween().set_parallel()
			printout.tween_property(ticket,"scale:y",1.,.3)
			printout.tween_property(ticket,"position:y",1.052,.3)
			fold.play()
	initialized=enabled; progress=step; home=arrived; printed=has_paper
