extends "res://scripts/campaign/field_hardware.gd"
## The same ceramic cartridge as the player's hand and the two sockets.
## These are the two original searchable anchors, including the low one.
const Supply=preload("res://scripts/campaign/custody_tray.gd")
const Press=preload("res://scripts/campaign/safe07_print.gd")
var handle: Node3D
var tube: Node3D
var dogs=[]
var tell: StandardMaterial3D
var amount=0.
var channel=""
var loaded=false
var lens: Camera3D
var prior: Camera3D
var pilots=[]
var rods=[]
var snapped=false

func install(world,key: String):
	name="FuseRack_"+key
	channel=key
	world.add_child(self)
	position=world.targets[key].position-Vector3(0,.33,.05)
	if key=="supply_9": rotation.y=PI
	plate(self,Vector3(0,.055,0),Vector3(.46,.10,.313),CAST)
	plate(self,Vector3(0,.11,0),Vector3(.427,.023,.29),INK)
	for side in [-1,1]:
		plate(self,Vector3(.206*side,.069,0),Vector3(.025,.138,.326),PAINT)
		plate(self,Vector3(.149*side,.133,0),Vector3(.05,.024,.224),TEAL)
		for i in 4:
			var strip=plate(self,Vector3(.149*side,.146,-.066+i*.044),Vector3(.036,.005,.012),INK)
			pilots.append(lit(strip,GOLD))
		plate(self,Vector3(.068*side,.153,-.018),Vector3(.039,.087,.093),TRIM)
		plate(self,Vector3(.068*side,.2,-.018),Vector3(.03,.013,.062),WIRE)
		plate(self,Vector3(.068*side,.22,-.04),Vector3(.026,.059,.007),GOLD)
		var dog=mount(self,Vector3(.068*side,.196,.006))
		dogs.append(dog)
		plate(dog,Vector3(0,.029,0),Vector3(.026,.059,.007),TRIM)
		plate(dog,Vector3(0,.057,-.007),Vector3(.027,.008,.022),CAST)
	plate(self,Vector3(0,.056,.158),Vector3(.337,.073,.008),INK)
	var stock=Rect2i(1090,546,1078,173) if key=="supply_9" else Rect2i(4,546,1078,173)
	Press.face(self,Vector3(-.046,.056,.165),Vector2(.222,.066),"lift/plant",stock)
	tell=lit(plate(self,Vector3(.111,.059,.166),Vector3(.063,.018,.01),GOLD),GOLD)
	handle=mount(self,Vector3(0,.202,-.018))
	tube=Supply.new(); handle.add_child(tube)
	tube.cartridge()
	# The cradle stays under the ceramic throughout the stroke. Each
	# spring piston emerges from its own guide in the base.
	plate(handle,Vector3(0,-.006,0),Vector3(.102,.014,.048),CAST)
	for side in [-1,1]:
		plate(handle,Vector3(.038*side,.001,0),Vector3(.013,.007,.041),WIRE)
		plate(self,Vector3(.031*side,.152,-.018),Vector3(.027,.059,.035),INK)
		var rod=mount(self,Vector3(.031*side,.17,-.018))
		plate(rod,Vector3(0,.05,0),Vector3(.014,.1,.016),TRIM)
		rods.append(rod)
	plate(self,Vector3(0,.135,.082),Vector3(.166,.022,.061),TRIM)
	plate(self,Vector3(0,.147,.082),Vector3(.147,.004,.047),INK)
	# The lid records the receiving B-07 bus, not this rack's own stock code.
	Press.number(self,Vector3(0,.151,.082),Vector2(.137,.044),26,Basis(Vector3.RIGHT,-PI*.5))
	var lamp=light(self,Vector3(-.09,.54,.198),Color("ffe4b4"),.24,.98)
	lamp.light_specular=.35
	lens=Camera3D.new(); add_child(lens)
	lens.near=.26; lens.fov=42; lens.cull_mask=1
	lens.position=Vector3(.047,.647,.61)
	lens.look_at(to_global(Vector3(0,.182,0)))

func release():
	if is_instance_valid(prior) and lens.current and prior.is_inside_tree(): prior.make_current()
	prior=null

func inspect(g):
	var p=g.local_player
	# Only the player actually pulling this tube leans in. Movement and
	# mouse-look stay live; leaving the original aim ray aborts the pull.
	if not loaded or not is_instance_valid(p) or p.hold_key!=channel or p.hold_progress<.34 or not g.storage.sealed_fuse(channel) or not g.field_devices.available() or p.downed or p.aim_target()!=channel:
		release()
		return
	if p.camera.current:
		prior=p.camera; lens.make_current()
	if not lens.current: return
	if not snapped and amount>=.31:
		g.sound.spatial("switch",global_position,-14.)
		snapped=true

func sync(g,delta: float):
	var items=g.state.get("containers",{}).get(channel,{}).get("items",{})
	loaded=items.get("fuse",0)>0
	tube.visible=loaded
	var lift=0.
	if loaded:
		for p in g.players.values():
			if p.hold_key==channel: lift=maxf(lift,clampf(p.hold_progress/2.,0.,1.))
	amount=move_toward(amount,lift,delta*2.95)
	if amount<.05: snapped=false
	inspect(g)
	for i in pilots.size():
		var on=loaded and amount>=(i%4)*.24+.07
		pilots[i].albedo_color=GOLD if on else INK
		pilots[i].emission_energy_multiplier=1.25 if on else 0.
	for dog in dogs: dog.rotation.x=1.18 if not loaded else 1.18*smoothstep(.02,.31,amount)
	handle.position.y=.202+.164*smoothstep(.3,1.,amount)
	handle.rotation.z=-.075*smoothstep(.41,1.,amount)
	for i in 2:
		var seat=handle.transform*Vector3(.031*(2*i-1),-.009,0.)
		rods[i].scale.y=(seat.y-.17)*10.
	tell.emission=GREEN if not loaded else GOLD
	tell.emission_energy_multiplier=.32 if not loaded else 1.8+amount
	tell.albedo_color=TRIM if not loaded else PAINT
