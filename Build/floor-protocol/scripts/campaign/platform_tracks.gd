extends "res://scripts/campaign/field_hardware.gd"
## The painted transfer route belongs to the original B10 platform.
## Desk fittings use the counter frame in either layout.
const Signs=preload("res://scripts/campaign/station_signs.gd")
var tiles: ShaderMaterial
var bays=[]
var shadow_light: OmniLight3D
var last_side=""
var print_behind_car: MeshInstance3D

func install(e,desk: Vector3):
	transform=e.counter.transform
	# Brackets use the existing posts, not a wall across the usable aisle.
	plate(self,Vector3(0,2.441,-.557),Vector3(4.13,.049,.887),CAST)
	plate(self,Vector3(0,2.466,-.126),Vector3(4.14,.084,.04),PAINT)
	for side in [-1,1]:
		var x=side*1.2
		plate(self,Vector3(x,.374,-.016),Vector3(1.29,.602,.049),INK)
		plate(self,Vector3(x,.377,.011),Vector3(1.24,.557,.018),TEAL)
		plate(self,Vector3(x,.173,.023),Vector3(1.23,.03,.009),GOLD)
		if e.Space.active(e.c):
			plate(self,Vector3(x-.413,.413,.024),Vector3(.29,.313,.015),PAPER)
			if side==1:
				for size in [Vector3(.204,.065,.009),Vector3(.065,.204,.009)]:
					plate(self,Vector3(x-.413,.413,.034),size,WIRE)
			else:
				print_on(self,Vector3(x-.413,.413,.035),"07",.182,INK)
			print_on(self,Vector3(x+.132,.428,.023),"医 务" if side==1 else "值 守",.16)
			plate(self,Vector3(x+.127,.28,.023),Vector3(.644,.011,.009),TRIM)
		else:
			Signs.fit(self,Signs.MEDICAL if side==1 else Signs.DUTY,Vector3(x,.408,.026),Vector2(1.075,.397))
		for xx in [-.574,.574]:
			for y in [.123,.601]:
				plate(self,Vector3(x+xx,y,.026),Vector3(.024,.024,.01),TRIM)
		var rail=Vector3(side*1.86,2.21,-.666)
		plate(self,rail,Vector3(.032,.041,.81),TRIM)
		plate(self,rail+Vector3(0,0,-.354),Vector3(.127,.387,.034),CAST)
		for y in [2.073,2.346]:
			plate(self,Vector3(side*1.86,y,-.219),Vector3(.067,.012,.019),TRIM)
	shadow_light=light(self,Vector3(-2.38,1.56,.89),Color("73cabc"),0.,2.6)
	if e.Space.active(e.c): return
	tiles=e.w.false_platform.architecture.deck
	tiles.set_shader_parameter("turn",e.entry.x)
	var aisle=e.Station.AISLE
	var carrier=mount(self,Vector3.ZERO,-rotation.y)
	for x in [25.67,38.82,e.entry.x]:
		var end=x==e.entry.x
		var beam=mount(carrier,Vector3(x-desk.x,2.948,aisle-desk.z),-PI*.5)
		for side in [-1,1]:
			plate(beam,Vector3(side*.879,.961,0),Vector3(.036,1.489,.036),CAST)
			plate(beam,Vector3(side*.879,1.665,0),Vector3(.158,.123,.181),CAST)
		plate(beam,Vector3.ZERO,Vector3(2.346,.589,.157),INK)
		for direction in [-1,1]:
			var face=mount(beam,Vector3(0,0,.081*direction),0. if direction==1 else PI)
			var key=Signs.RECEIVE if direction<0 else Signs.TURN if end else Signs.BOARD
			Signs.fit(face,key,Vector3(0,0,.004),Vector2(2.273,.538))
		var tube=lit(plate(beam,Vector3(0,-.308,0),Vector3(2.211,.027,.134),CAST),GOLD)
		var bulb=light(beam,Vector3(0,-.411,0),Color("ffd7a5"),.34,4.4)
		bays.append([tube,bulb])

func sync(e,f: Dictionary,s: Dictionary,now: float):
	# The same line that brings the shadow to the door leaves a handset
	# hanging in the print behind the car. No independent timer or save.
	if tiles and f.event=="E-02":
		if not print_behind_car: print_behind_car=e.c.map.get_node_or_null("B10Concourse/Handset")
		if print_behind_car: print_behind_car.visible=s.get("line",{}).get("invited",false)
	if f.event!="E-02" or s.get("boarded",false):
		shadow_light.light_energy=0.
		return
	var phase=e.Call.phase(f,now)
	var onward=f.done.has("medical")
	var invited=s.get("line",{}).get("invited",false)
	if tiles:
		tiles.set_shader_parameter("wet",float(not phase.is_empty()))
		tiles.set_shader_parameter("trail",float(invited))
		tiles.set_shader_parameter("onward",float(f.done.has("terminal")))
		tiles.set_shader_parameter("pulse",fmod(now*2.88,7.2))
		for bay in bays:
			bay[0].emission_energy_multiplier=1.54 if f.done.has("terminal") else .034
			bay[1].light_energy=.93 if f.done.has("terminal") else .05
	# One figure, never a new passenger. The phone hides his departure.
	var ghost=e.route.phantom
	var waiting=phase=="incoming" and not (e.c.modal_key=="five_evac_record" and e.c.panel.visible and e.record_key=="five_evac_phone")
	var ahead=invited and onward and not f.done.has("train") and tiles!=null
	var side="counter" if waiting else "train" if ahead else ""
	ghost.visible=not side.is_empty()
	ghost.moving=false
	shadow_light.light_energy=.73 if waiting else 0.
	if tiles: tiles.set_shader_parameter("caller",float(waiting))
	if side==last_side: return
	last_side=side
	if not ghost.visible: return
	ghost.position=e.entry+Vector3(1.59,-.091,.963) if ahead else transform*(Vector3(-2.31,-.044,-1.12) if e.Space.active(e.c) else Vector3(-2.32,0,.78))
	ghost.rotation=Vector3(0.,-.96 if ahead else .54+rotation.y,.08 if ahead else -.135)
	e.c.game.sound.spatial("step",ghost.global_position,-12)
