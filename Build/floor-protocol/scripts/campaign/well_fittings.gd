extends "res://scripts/campaign/field_hardware.gd"
## The operator can judge the lie using a moving witness and a physical latch,
## even while the voice is playing and before the optical buffer catches up.
const CONTACT=preload("res://assets/five-day/authored/forecourt-contact.wav")
const FOLD=preload("res://assets/five-day/authored/linen-fold.wav")
const Switchboard=preload("res://scripts/campaign/return_bank.gd")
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
	var bank=Switchboard.new()
	bank.station()
	bank.attach(self,"InstrumentBank")
	var grip_shell=Switchboard.new()
	grip_shell.handle()
	grip_shell.attach(r.lever,"BakeliteGrip")
	var gauge=mount(self,Vector3(.05,1.12,-.22),PI)
	lit(plate(gauge,Vector3(-.065,.115,.035),Vector3(.068,.009,.003),GREEN),GREEN)
	pointer=mount(gauge,Vector3(-.065,-.054,.046))
	var slide=Castings.new()
	slide.casting(Vector3(-.032,0,-.004),Vector3(.018,.024,.015),.005,slide.ZINC)
	slide.attach(pointer,"Guide")
	lit(plate(pointer,Vector3.ZERO,Vector3(.078,.009,.007),WIRE),WIRE)
	flag=print_on(gauge,Vector3(.075,.038,.032),"复\n位",.036)
	return_tick=source(gauge,CONTACT,-15.,1.05)
	var base=mount(self,Vector3(.67,1.02,-.39),PI)
	base.rotation.x=-.58
	r.wheel=mount(base,Vector3.ZERO)
	grip=preload("res://scripts/campaign/well_drive.gd").build(base,r.wheel,126.,Color("c43e26"))
	wheel_tick=source(r.wheel,CONTACT,-20.,.78)
	# The dispensing animation and foley share the bench's local frame,
	# not map Y (the same ordinate would otherwise be upstairs).
	ticket=r.paper; ticket.reparent(self,true)
	plate(ticket,Vector3.ZERO,Vector3(.212,.151,.004),PAPER)
	plate(ticket,Vector3(0,.043,.004),Vector3(.18,.006,.002),TEAL)
	plate(ticket,Vector3(0,-.04,.004),Vector3(.18,.002,.002),TEAL)
	plate(ticket,Vector3(.067,-.056,.004),Vector3(.033,.013,.002),WIRE)
	fold=source(self,FOLD,-13.,1.1); fold.position=ticket.position
	# The observation target is the face of the receiver under the tray.
	var screen=mount(self,Vector3(-.47,1.06,-.278),PI)
	station=print_on(screen,Vector3(-.039,0,.021),"",.043,GREEN)
	station_light=lit(plate(screen,Vector3(.212,.101,.01),Vector3(.032,.021,.008),WIRE),WIRE)
	var bezel=print_on(screen,Vector3(-.039,.091,.02),"●   01    /    CCTV",.011,TRIM)
	bezel.shaded=true

func sync(s,enabled,has_paper):
	if enabled!=initialized: lamp.light_energy=.96 if enabled else 0.
	var level=clampf(float(s.get("return_age",0.))/3.,0.,1.)
	var arrived=level>=1.
	var at=pointer.position; at.y=lerpf(-.063,.115,level)
	if pointer.position!=at: pointer.position=at
	flag.text="到\n位" if arrived else "回\n位"
	flag.modulate=GREEN if arrived else GOLD
	var powered=s.get("inserted",false)
	station.text="井 口\n延 时 ≥ 2 秒" if powered else "井 口\n离 线"
	station.modulate=GREEN if powered else GOLD
	var color=GREEN if powered else WIRE
	if station_light.emission!=color:
		station_light.emission=color
		station_light.albedo_color=color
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
