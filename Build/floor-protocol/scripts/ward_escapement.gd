extends Node3D
## The registrar's original timer is a single 30-minute revolution. A red
## carry flag shows any extra half-hour awarded through the intercom.
const Cast=preload("res://scripts/campaign/casting_surface.gd")
const Press=preload("res://scripts/campaign/safe07_print.gd")
const DIAL="lift/countdown"
# Minute hand and pins are at the actual axis of the spun metal dial.
const CLOCK=Vector3(0.,0.,.026)
var bell: Node3D
const INK=Color("292e2b")
const RED=Color("b32c18")
var game
var minutes: MeshInstance3D
var seconds: MeshInstance3D
var carry: MeshInstance3D
var button: MeshInstance3D
var stroke=0.
var engaged=false
var last=-1

func hand(long: bool) -> MeshInstance3D:
	var cast=Cast.new()
	if long:
		cast.box(Vector3(0,.096,0),Vector3(.008,.331,.005),RED,Cast.ZINC)
		cast.rod(Vector3(0,-.069,-.003),Vector3(0,-.069,.005),.014,RED,Cast.ZINC,18)
		cast.rod(Vector3.FORWARD*.014,Vector3.BACK*.009,.014,Color.WHITE,Cast.COPPER,20)
	else:
		cast.box(Vector3(0,.089,0),Vector3(.021,.234,.005),INK,Cast.ZINC)
		cast.box(Vector3(0,.213,0),Vector3(.011,.049,.004),INK,Cast.ZINC)
		cast.rod(Vector3.FORWARD*.009,Vector3.BACK*.004,.021,INK,Cast.ZINC,24)
	var part=cast.attach(self,"Seconds" if long else "Minutes")
	part.position=CLOCK+Vector3.BACK*(.094 if long else .083)
	part.visibility_range_end=20.
	return part

func dial():
	# Preserve the sixty physical ticks. Cover only the raised type under
	# the hands: z .0685 is the old ink, z .0805 the nearest moving blade.
	var seats=Cast.new()
	for i in 6:
		var mark=CLOCK+Basis(Vector3.BACK,-i*TAU/6.).y*.197
		seats.box(mark+Vector3.BACK*.066,Vector3(.067,.053,.008),Color.WHITE,Cast.COPPER)
		var digits=Press.tile([0,418,836,1254],[0,444,886],i)
		Press.face(self,mark+Vector3.BACK*.0715,Vector2(.067,.053),DIAL,digits,Basis.IDENTITY,.32).visibility_range_end=20.
	var label=CLOCK+Vector3.DOWN*.093
	seats.box(label+Vector3.BACK*.066,Vector3(.202,.067,.008),Color.WHITE,Cast.COPPER)
	seats.attach(self,"DialSeats").visibility_range_end=20.
	Press.face(self,label+Vector3.BACK*.0715,Vector2(.202,.067),DIAL,Rect2i(3,889,819,361),Basis.IDENTITY,.32).visibility_range_end=20.
	carry=Press.face(self,CLOCK+Vector3(0,.105,.072),Vector2(.085,.058),DIAL,Rect2i(828,889,423,361),Basis.IDENTITY,.34)
	carry.visibility_range_end=18.
	carry.hide()

func fit(owner_game):
	game=owner_game
	global_transform=game.world.layout.floors[0].get_node("Details/closing_bell").global_transform
	bell=game.world.layout.frames.bell_pin
	dial()
	minutes=hand(false)
	seconds=hand(true)
	var cast=Cast.new()
	cast.rod(Vector3.UP*.081,Vector3.UP*.152,.009,Color.WHITE,Cast.COPPER,18)
	cast.turn(Vector3.UP*.152,[Vector2(.028,0),Vector2(.032,.003),Vector2(.03,.008),Vector2(.022,.011),Vector2(0,.012)],Color.WHITE,Cast.COPPER,32)
	button=cast.attach(bell,"Plunger")
	button.visibility_range_end=17.
	var lamp=OmniLight3D.new()
	lamp.name="InspectionLight"
	lamp.position=Vector3(0,.368,.284)
	lamp.light_color=Color("ffe5bd")
	lamp.light_energy=.264 if RenderingServer.get_current_rendering_method()=="gl_compatibility" else .563
	lamp.light_volumetric_fog_energy=.06
	lamp.omni_range=2.41; lamp.omni_attenuation=1.16
	lamp.distance_fade_enabled=true
	lamp.distance_fade_begin=14.
	lamp.distance_fade_length=5.
	bell.add_child(lamp)

func _process(delta: float):
	if not is_instance_valid(game) or game.phase!="playing": return
	var left=ceili(maxf(0.,game.state.get("remaining",0.)))
	if left!=last:
		minutes.rotation.z=-TAU*(left%1800)/1800.
		seconds.rotation.z=-TAU*(left%60)/60.
		carry.visible=left>1800
		last=left
	var down=is_instance_valid(game.reception) and game.reception.talking
	if down and not engaged:
		# Not the warning bell. Keep the short brass click at the counter.
		stroke=.23
		game.sound.spatial("case_clasp",button.global_position,-18.)
	engaged=down
	if stroke>0.:
		stroke=maxf(0.,stroke-delta)
		button.position.y=-.018*smoothstep(0.,.18,stroke)
