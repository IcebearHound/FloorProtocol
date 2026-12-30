extends "res://scripts/campaign/safe07_joinery.gd"
## B3's public landing and two concealed sections. The collision on an
## unattended section stays in place even when the listener cannot see it.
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
	begin(map,"TelephoneExchange",{})
	var stock=world.checkpoint.stock
	for section in Line.SIDES.size():
		var hub=Node3D.new()
		hub.name=["Public","Held","Extra"][section]
		room.add_child(hub); decks.append(hub)
		var center=Line.centre(section)
		stock.piece("check_cordfloor",hub,center)
		locate(center)
		var d=L.EXTERIOR*2.
		solid(Vector3(0,-.095,0),Vector3(d,.19,d),"")
		solid(Vector3(0,2.946,0),Vector3(d,.18,d),"")
		solid(Vector3(0,1.43,0),Vector3(7.54,2.86,7.54),"")
		# Panels run all the way round. Only the public 01 has a door
		# opposite it; the rest have crown conduit over four cabinets.
		var offices=[]
		for edge in 4:
			var number=Line.SIDES[section][edge]
			var frame=Line.face(section,edge)
			pose=frame
			var bay=stock.piece("check_switchroom",hub)
			bay.transform=frame
			stock.piece("check_jack"+str(number),bay,Vector3(0,2.556,.089))
			var outside=frame*Vector3(0,0,L.EXTERIOR-L.CORE)
			var side=stock.piece("check_pilot",hub,outside)
			side.rotation.y=Line.ELBOW*edge+PI
			if section==0 and edge==0:
				portal(hub,stock,outside)
			else:
				stock.piece("check_relay",side)
				solid(Vector3(0,1.429,2.784),Vector3(d,2.858,.424),"")
				solid(Vector3(0,1.153,2.567),Vector3(2.662,2.306,.181),"")
			solid(Vector3(0,.766,.274),Vector3(2.015,1.532,.378),"")
			bulb(bay,Vector3(0,2.279,1.263),"ffd5b0" if number==5 else "fff0dc",1.64,3.71)
			bulb(bay,Vector3(0,2.283,-1.311),"ffdcac",1.07,2.471)
			bulb(bay,Vector3(4.896,2.424,1.336),"ffecd1",.98,3.24)
			world.depth.notices.pin("ring",frame*Vector3(1.611,1.644,.157),frame.basis.z)
			if number==5:
				desk(world,stock,bay)
				continue
			stock.piece("check_caller",bay)
			var handset=stock.piece("check_receiver",bay,Vector3(-.248,1.042,.229))
			var lenses=[]
			for name in BULBS:
				var lens=stock.piece(name,bay,INDICATOR)
				lens.hide(); lenses.append(lens)
			var lamp=bulb(bay,INDICATOR+Vector3.BACK*.166,"ffb551",0.,1.143)
			offices.append({"number":number,"signal_at":frame*INDICATOR,"handset":handset,"lamp":lamp,"lenses":lenses})
			if section==0 and edge==0:
				call_slip=stock.piece("check_patchlog",bay,TRAY)
				call_slip.hide()
		panels.append(offices)
		hub.visible=section==0

func portal(hub,stock,outside: Vector3):
	var collar=stock.piece("check_call_hall",hub,outside)
	bulb(collar,Vector3(0,2.36,1.266),"fff1cc",1.32,3.376)
	bulb(collar,Vector3(0,2.167,2.931),"fff0d6",.64,2.72)
	for side in [-1,1]:
		solid(Vector3(side*3.778,1.43,2.796),Vector3(5.117,2.86,.445),"")
		solid(Vector3(side*1.341,1.43,3.933),Vector3(.246,2.86,2.353),"")
	solid(Vector3(0,-.095,3.93),Vector3(2.821,.19,2.35),"")
	solid(Vector3(0,2.943,3.93),Vector3(2.821,.186,2.35),"")
	solid(Vector3(0,2.548,5.074),Vector3(2.901,.641,.437),"")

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
		world.targets[key]["front"]=bay.basis.z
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
	var visible_section=section if section>0 else 0 if here.distance_squared_to(L.EXCHANGE)<599. else -1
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
