extends "res://scripts/campaign/field_hardware.gd"
## Table lamps, last order and the shop's landline. All state changes
## follow the shared meal; loading a save never replays the exchange.
const Album=preload("res://scripts/campaign/booth_album.gd")
var counter_print: MeshInstance3D
var booth_print: MeshInstance3D
const RED=Color("962d1c")
const CREAM=Color("e8c997")
const KRAFT=Color("cc965c")
const WARM=Color("ffbd7d")
const BELL=preload("res://assets/five-day/authored/supper-bell.wav")
const FOLD=preload("res://assets/five-day/authored/supper-fold.wav")
const RING=preload("res://assets/five-day/authored/supper-ring.wav")
var lamps=[]
var spill: OmniLight3D
var rim: OmniLight3D
var lenses=[]
var host: Node3D
var box: Node3D
var counter: StaticBody3D
var call_led: StandardMaterial3D
var bell: AudioStreamPlayer3D
var rustle: AudioStreamPlayer3D
var ring: AudioStreamPlayer3D
var receiver=preload("res://scripts/campaign/last_call.gd").new()
var last=-1
var elapsed=0.
var cue=-1

func disc(parent: Node3D,at: Vector3,top: float,base: float,height: float,color: Color):
	var node=plate(parent,at,Vector3.ONE,color)
	var cylinder=CylinderMesh.new()
	cylinder.radial_segments=20; cylinder.rings=1
	cylinder.height=height; cylinder.top_radius=top; cylinder.bottom_radius=base
	node.mesh=cylinder
	return node

func sound(parent: Node3D,clip: AudioStreamWAV,at: Vector3,level: float):
	var s=AudioStreamPlayer3D.new(); parent.add_child(s)
	s.position=at; s.stream=clip; s.volume_db=level; s.bus="SFX"
	s.unit_size=1.8; s.max_distance=15.
	return s

func pendant(parent: Node3D,at: Vector3,energy: float):
	# Compatibility already receives the late sunlight across the front
	# tables. Protect the rim of the white cup and the serving paper.
	if RenderingServer.get_current_rendering_method()=="gl_compatibility" and energy<1.: energy*=.61
	var stem=mount(parent,at)
	plate(stem,Vector3(0,.5,0),Vector3(.012,.92,.012),INK)
	disc(stem,Vector3(0,.135,0),.04,.046,.106,TRIM)
	disc(stem,Vector3(0,.072,0),.058,.187,.134,RED)
	disc(stem,Vector3(0,.018,0),.176,.18,.009,CREAM)
	lenses.append(lit(disc(stem,Vector3.ZERO,.171,.164,.016,PAPER),WARM))
	lamps.append([light(stem,Vector3(0,-.082,0),WARM,energy,2.26),energy])

func build(meal):
	host=meal.props.get_node("PizzaHost")
	for food in meal.food:
		var tray=mount(self,food.position)
		disc(tray,Vector3(0,-.016,0),.215,.198,.023,RED)
		disc(tray,Vector3(0,-.004,0),.211,.211,.004,CREAM)
		disc(tray,Vector3(0,-.002,0),.201,.201,.002,PAPER)
		pendant(tray,Vector3(0,1.18,0),.85)
	# Warm spill through the glass meets the cold street at the runners.
	var window=meal.c.targets.five_pizza_window.position
	spill=light(self,window+Vector3(-.32,.64,.43),WARM,0.,4.35)
	rim=light(self,window+Vector3(.83,1.39,4.34),Color("8bbaff"),0.,5.7)
	var ledge=mount(self,meal.radio.position)
	plate(ledge,Vector3(0,-.02,0),Vector3(.53,.04,.29),CAST)
	for x in [-.19,.19]: plate(ledge,Vector3(x,-.1,.118),Vector3(.025,.14,.04),TRIM)
	var stand=mount(self,meal.c.targets.five_pizza_counter.position-Vector3.UP*.17)
	counter=StaticBody3D.new(); stand.add_child(counter); counter.collision_layer=0
	var shape=CollisionShape3D.new(); counter.add_child(shape)
	shape.shape=BoxShape3D.new(); shape.shape.size=Vector3(1.18,1.01,.55)
	shape.position=Vector3(0,-.51,0)
	plate(stand,Vector3(0,-.515,0),Vector3(1.18,.98,.55),RED)
	plate(stand,Vector3(0,-.022,0),Vector3(1.23,.044,.602),CREAM)
	plate(stand,Vector3(0,-.06,0),Vector3(1.22,.027,.59),TRIM)
	for y in [-.14,-.16,-.86]: plate(stand,Vector3(0,y,.279),Vector3(1.18,.009,.01),CREAM)
	for i in 22: plate(stand,Vector3(-.56+i*.0533,-.21-.048*(i%2),.277),Vector3(.0533,.048,.005),PAPER)
	pendant(stand,Vector3(0,1.09,.1),1.36)
	# One print by the till, its twin on the little table by the window.
	counter_print=Album.easel(self,stand,Vector3(-.409,.001,.152),.18,.283)
	booth_print=Album.easel(self,self,meal.food[0].position+Vector3(.369,-.026,-.008),-.39,.224)
	var service=mount(stand,Vector3(-.398,0,-.097))
	disc(service,Vector3(0,.012,0),.065,.073,.024,INK)
	disc(service,Vector3(0,.05,0),.033,.059,.056,TRIM)
	disc(service,Vector3(0,.09,0),.009,.009,.022,INK)
	disc(service,Vector3(0,.103,0),.019,.019,.008,GOLD)
	bell=sound(service,BELL,Vector3.ZERO,-16.)
	var phone=mount(stand,Vector3(.429,0,-.119),-.21)
	plate(phone,Vector3(0,.022,0),Vector3(.21,.044,.188),INK)
	for z in [-.051,.051]:
		plate(phone,Vector3(-.054,.057,z),Vector3(.051,.03,.017),CAST)
	receiver.install(host,phone)
	for i in 12:
		plate(phone,Vector3(.007+.031*(i%3),.048,-.056+.029*int(i/3)),Vector3(.023,.009,.019),TRIM)
	call_led=lit(plate(phone,Vector3(.032,.047,.069),Vector3(.064,.007,.011),RED),Color("ff3514"))
	ring=sound(phone,RING,Vector3.ZERO,-19.)
	box=mount(stand,Vector3.ZERO,-.055); box.name="LastOrder"
	rustle=sound(stand,FOLD,Vector3.ZERO,-13.)
	# The last take-out box is folded kraft, not a second plate of food.
	plate(box,Vector3(0,.028,0),Vector3(.406,.056,.406),KRAFT)
	plate(box,Vector3(0,.057,0),Vector3(.413,.011,.413),Color("b27c46"))
	plate(box,Vector3(0,.064,0),Vector3(.413,.004,.413),Color("e5b778"))
	var paper=StandardMaterial3D.new()
	paper.albedo_texture=preload("res://assets/fieldwork/pizza_carton.png")
	paper.roughness=.94
	paper.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var lid=MeshInstance3D.new(); lid.name="KraftPrint"
	lid.mesh=QuadMesh.new(); lid.mesh.size=Vector2(.414,.414)
	lid.rotation.x=-PI/2; lid.position.y=.0668
	lid.material_override=paper; lid.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	box.add_child(lid)
	# A receipt tucked under the lip, two folded locking tabs and steam holes.
	for x in [-.171,.171]:
		plate(box,Vector3(x,.038,.204),Vector3(.043,.041,.004),Color("e5b778"))
		plate(box,Vector3(x,.035,.207),Vector3(.012,.042,.002),RED)
		var vent=disc(box,Vector3(x*.69,.033,.204),.005,.005,.003,INK)
		vent.rotation.x=PI/2
	plate(box,Vector3(0,.034,.205),Vector3(.167,.038,.003),Color("eee0b7"))
	print_on(box,Vector3(0,.035,.207),"趁 热 吃",.025,RED)
	visible=false

func sync(meal,s: Dictionary,delta: float):
	var here=not s.is_empty() and meal.c.public.five_day.event in ["D3-03","D3-04"]
	visible=here
	counter.collision_layer=1 if here else 0
	if not here:
		if last>=0:
			receiver.sync(0.)
			ring.stop()
			cue=-1
		last=-1
		return
	var keepsake=meal.drinks.keepsake(s)
	Album.expose(booth_print,keepsake)
	Album.expose(counter_print,keepsake if s.eaten else Album.NEXT_DOOR)
	var phase=3 if s.packed else 2 if s.eaten else 1 if s.active else 0
	if last!=phase:
		elapsed=10. if last<0 else 0.
		if last==1 and phase==2: bell.play()
		if last==2 and phase==3: rustle.play(); cue=0
		last=phase
	elapsed+=delta
	var pickup=smoothstep(0.,.37,elapsed) if phase==3 else 0.
	var serving=smoothstep(0.,.53,elapsed) if phase==2 else 1.
	box.visible=phase==2 or (phase==3 and pickup<1.)
	box.position=Vector3(0,.098*sin(PI*pickup),lerpf(-.065,.071,serving)+.485*pickup)
	box.rotation.x=.22*pickup
	if phase==3 and cue>=0:
		if cue==0 and elapsed>.54: ring.play(); cue=1
		if cue>0 and elapsed>1.+.26*cue:
			meal.c.game.sound.spatial("step",meal.c.targets.five_pizza_window.global_position+Vector3(2.4-.4*cue,-1.4,1.76),-16.)
			cue=cue+1 if cue<4 else -1
	var phone_on=phase==3 and elapsed>.54 and elapsed<6.
	call_led.emission_energy_multiplier=0. if not phone_on else (3.+2.9*cos(elapsed*24.) if elapsed<1.55 else 1.5)
	receiver.sync(minf(elapsed,maxf(0.,7.2-elapsed)) if phase==3 else 0.)
	if receiver.lift>.02 and ring.playing: ring.stop()
	var power=1. if meal.c.public.five_day.event=="D3-03" else .08
	spill.light_energy=1.55*power if s.eaten else 0.
	rim.light_energy=2.25 if s.eaten else 0.
	for i in lamps.size():
		var mains=power*(1.-.89*meal.drinks.pendant_dip(s,i))
		lamps[i][0].light_energy=lamps[i][1]*mains
		lenses[i].emission_energy_multiplier=1.2*mains
