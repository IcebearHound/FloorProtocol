extends RefCounted
## The public exchanger is furniture on the B3 sheet. Only the two
## concealed sections get new walls, with identical casing and clearances.
const Line=preload("res://scripts/campaign/safe07_circuit.gd")
const L=Line.L
const TONES=["b3_tap","b3_burr"]
const BULBS=["check_short","check_long"]
const TRAY=Vector3(.255,1.169,.372)
const INDICATOR=Vector3(-1.595,1.596,.242)
var circuit=Line.new()
var decks=[]
var panels=[]
var keys=[]
var strips=[]
var call_slip: Node3D
var headset: Node3D
var cue: OmniLight3D
var trouble: OmniLight3D
var lit=-2
var plant

static func bulb(parent: Node3D,at: Vector3,color: String,power: float,radius: float) -> OmniLight3D:
	var light=OmniLight3D.new()
	parent.add_child(light)
	light.position=at
	light.light_color=Color(color)
	light.light_energy=power
	light.omni_range=radius
	light.distance_fade_enabled=true
	light.distance_fade_begin=8.6; light.distance_fade_length=4.8
	return light

func install(map: Node3D,world):
	plant=world.layout.floors[2]
	var room=Node3D.new()
	room.name="TelephoneExchange"
	map.add_child(room)
	for section in Line.SIDES.size():
		var hub=Node3D.new()
		hub.name=["Public","Held","Extra"][section]
		room.add_child(hub)
		decks.append(hub)
		if section: shell(hub,section)
		var offices=[]
		for edge in 4:
			var number=Line.SIDES[section][edge]
			var frame=Line.face(section,edge)
			var bay: Node3D
			if section==0:
				# The four handsets and wires were placed by the prop sheet.
				bay=Node3D.new()
				hub.add_child(bay)
				bay.transform=plant.get_node("Details/cord_bay_%d"%edge).global_transform
				frame=bay.transform
			else:
				bay=plant.piece("check_switchroom",hub)
				bay.transform=frame
				plant.piece("check_jack"+str(number),bay,Vector3(0,2.556,.089))
				var outside=frame*Vector3(0,0,2.76)
				var side=plant.piece("check_pilot",hub,outside)
				side.basis=frame.basis.rotated(Vector3.UP,PI)
				plant.piece("check_relay",side)
				bulb(bay,Vector3(0,2.279,1.263),"ffd5b0" if number==5 else "ffebcc",1.327,3.614)
				bulb(bay,Vector3(0,2.283,-1.311),"ffdda7",.851,2.494)
				bulb(bay,Vector3(4.921,2.26,1.247),"ffefa6",.841,3.121)
			world.depth.notices.pin("ring",frame*Vector3(1.611,1.644,.157),frame.basis.z.normalized())
			if number==5:
				desk(world,plant,bay)
				continue
			var handset: Node3D
			if section==0:
				handset=plant.get_node("Details/cord_receiver_%d"%edge)
			else:
				plant.piece("check_caller",bay)
				handset=plant.piece("check_receiver",bay,Vector3(-.248,1.042,.229))
			var lenses=[]
			for name in BULBS:
				var lens=plant.piece(name,bay,INDICATOR)
				lens.hide(); lenses.append(lens)
			var lamp=bulb(bay,INDICATOR+Vector3.BACK*.166,"ffb551",0.,1.143)
			offices.append({"number":number,"signal_at":frame*INDICATOR,"handset":handset,"lamp":lamp,"lenses":lenses})
			if section==0 and edge==0:
				call_slip=plant.piece("check_patchlog",bay,TRAY)
				call_slip.hide()
		panels.append(offices)
		hub.visible=section==0

static func block(body: StaticBody3D,at: Vector3,span: Vector3):
	var shape=BoxShape3D.new()
	shape.size=span
	var collider=CollisionShape3D.new()
	collider.shape=shape
	collider.position=at
	body.add_child(collider)

func shell(hub: Node3D,section: int):
	var center=Line.centre(section)
	var floor_panel=plant.piece("check_cordfloor",hub,center+Vector3.UP*.022)
	floor_panel.rotation.y=PI
	floor_panel.scale=Vector3(L.REDUCTION,1.,L.REDUCTION)
	var body=StaticBody3D.new()
	hub.add_child(body)
	body.position=center
	var d=L.EXTERIOR*2.
	block(body,Vector3(0,-.095,0),Vector3(d,.19,d))
	block(body,Vector3(0,2.968,0),Vector3(d,.18,d))
	block(body,Vector3(0,1.453,0),Vector3(7.541*L.REDUCTION,2.861,7.541*L.REDUCTION))
	for sign_value in [-1.,1.]:
		# These are the same profiles as the 01–04 cores, with a strip
		# of relay cabinets in place of the entrance.
		var rail=sign_value*L.EXTERIOR
		var lip=sign_value*3.827*L.REDUCTION
		var jack=sign_value*6.296*L.REDUCTION
		block(body,Vector3(0,1.45,rail),Vector3(d,2.88,.347))
		block(body,Vector3(rail,1.45,0),Vector3(.347,2.88,d))
		block(body,Vector3(0,.682,lip),Vector3(1.76,1.331,.291))
		block(body,Vector3(lip,.682,0),Vector3(.291,1.331,1.76))
		block(body,Vector3(0,1.452,jack),Vector3(2.375,2.826,.375))
		block(body,Vector3(jack,1.452,0),Vector3(.375,2.826,2.375))

func desk(world,stock,bay):
	stock.piece("check_respond",bay)
	headset=stock.piece("check_headset",bay,Vector3(.128,1.315,-.432),1.09)
	cue=bulb(bay,Vector3(.426,1.952,-.434),"ffbc68",.38,1.31)
	trouble=bulb(bay,Vector3(-1.61,1.62,.39),"ff5729",0.,1.801)
	# Two plungers, two real rays. The steel rim is behind both faces.
	for digit in 2:
		var pos=Vector3(-.45 if digit==0 else .45,1.117,.552)
		keys.append(stock.piece("check_dotkey" if digit==0 else "check_dashkey",bay,pos))
		var key=Line.KEYS[digit]
		world.target(key,bay.transform*pos,["回短铃","回长铃"][digit],Vector3(.123,.254,.768))
		world.targets[key]["front"]=bay.basis.z.normalized()
		world.targets[key]["reach"]=Line.REACH
	for i in 4:
		var row=[]
		for name in BULBS:
			var mark=stock.piece(name,bay,Vector3((i-1.5)*.422,1.364,.468),.632)
			row.append(mark); mark.hide()
		strips.append(row)

func ring_bell(game,office,at: float,digit: int,in_range: bool):
	var t=game.state.elapsed-at
	var now=smoothstep(.0,.058,t)-smoothstep(.152,.334,t) if digit==0 else smoothstep(.0,.058,t)-smoothstep(.735,.937,t)
	office.lamp.light_energy=now*.91
	for k in 2:
		var lens=office.lenses[k]
		lens.visible=k==digit
		if k==digit: lens.scale=Vector3.ONE*(.762+.238*now)
	office.handset.rotation.z=sin(t*156.)*.024*now if now>0. else .0
	if in_range: game.world.imprint.play(game,at,TONES[digit],office.signal_at,-8.4)

func relay(game,record: Dictionary):
	var audio=game.world.imprint
	var clock=game.state.elapsed
	var age=clock-record.get("strike",INF)
	var rejected=clock-record.get("wrong",INF)
	var reply=clock-record.get("reply",INF)
	var bad=rejected>=.0 and rejected<1.248
	var sequence=record.rejected if bad else record.sent
	# The lamps show only what was actually keyed, not the answer. All
	# four drop together on a bad call. The note from each window survives.
	for i in 4:
		for digit in 2:
			strips[i][digit].visible=i<sequence.length() and sequence[i]==str(digit)
	for k in 2:
		var key=keys[k]
		var depth=smoothstep(0.,.103,age)-smoothstep(.189,.323,age) if k==record.get("key",-1) else .0
		key.position.z=.552-depth*.063
		if k==record.get("key",-1):
			audio.play(game,record.strike+.046,TONES[k],key.global_position,-7.2)
			audio.play(game,record.strike+.012,"switch",key.global_position,-8.4)
	var click=smoothstep(.71,.898,rejected)-smoothstep(1.21,1.536,rejected)
	trouble.light_energy=click*2.7
	var received=record.sent.length()
	var lift=smoothstep(.0,.476,age)
	var rise=smoothstep(.17,.81,reply)
	var lean=smoothstep(.67,1.34,reply)
	if record.has("wrong"):
		audio.play(game,record.wrong+1.22,"drawer_catch",keys[0].global_position,-3.7)
		audio.play(game,record.wrong+1.379,"locker_tap",headset.global_position,-3.81)
	if record.has("reply"):
		audio.play(game,record.reply+.267,"desk_chair",headset.global_position,-4.38)
		audio.play(game,record.reply+1.295,"desk_knock",headset.global_position,-1.34)
	var length=maxf(.0,received-1.+lift) if received else 4.*(1.-smoothstep(.863,1.432,rejected)) if bad else .0
	headset.position.y=1.306+.128*length+.054*rise+.011*sin(clock*1.92)
	headset.position.z=-.552+.12*rise+.106*lean
	headset.rotation.y=-1.16+length*.227+.53*lean+.078*sin(clock*.54)
	headset.rotation.z=.173-.051*length-.125*lean
	cue.light_energy=.26+.142*length+.531*lean

func display(game):
	if not is_instance_valid(game.local_player): return
	var here=game.local_player.position
	var section=Line.room_index(here)
	# Keep the exterior in view on the whole approach from the stairs.
	var visible_section=section if section>0 else 0 if plant.visible and here.distance_squared_to(L.EXCHANGE)<599. else -1
	if lit!=visible_section:
		for k in 3: decks[k].visible=k==visible_section
		lit=visible_section
	if lit<0: return
	var s=game.state
	var record=s.get("imprints",{}).get("ring",{})
	var age=s.elapsed-record.get("closed",INF)
	if lit==0:
		# The same reservation slip as in the telephone journal, fed from
		# the first subscriber's machine, now directly opposite the door.
		call_slip.visible=age>.107
		if not call_slip.visible:
			var first=panels[0][0]
			var near=here.distance_squared_to(first.signal_at)<55.
			var start=4.89*floorf(s.elapsed/4.89)
			ring_bell(game,first,start,int(Line.code(s)[0]),near)
			return
		panels[0][0].lamp.light_energy=.0
		panels[0][0].handset.rotation.z=.0
		for lens in panels[0][0].lenses: lens.hide()
		var draw=smoothstep(.107,1.133,age)
		call_slip.scale=Vector3(1.,draw,draw)
		var slider=game.world.imprint
		slider.play(game,record.closed+.184,"spindle_return",call_slip.global_position,-5.1)
		slider.play(game,record.closed+.768,"desk_paper",call_slip.global_position,-3.8)
		slider.play(game,record.closed+1.458,"b3_burr",call_slip.global_position,-9.6)
		return
	if record.is_empty(): return
	var pattern=Line.code(s)
	for office in panels[lit]:
		var at=Line.bell_time(record,office.number,s.elapsed)
		var near=here.distance_squared_to(office.signal_at)<18.98
		ring_bell(game,office,at,int(pattern[office.number-1]),near and not record.has("reply"))
	if lit==2: relay(game,record)
