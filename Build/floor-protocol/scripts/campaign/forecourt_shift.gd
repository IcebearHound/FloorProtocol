extends RefCounted
## B02's street sheet. Ground is at y=0; the island top is at 0.119 m.
## The story, walk-up contacts and phone print share these survey points.
const CART=Vector3(-110,.01,28.8)
const DOCK=Vector3(-110,.01,17.7)
const REGISTER=Vector3(-110.8,.14,16.82)
const VERGE=Vector3(-105.5,.01,19.38)
const GATE=Vector3(-102,.1,22)
# Timings are in replicated event seconds, first from the glance, then
# from the first footfall close to the suspended taxi.
const CROSS=.39
const ARRIVED=1.36
const CALL_OUT=9.65
const BACK=10.62
const AWAKE=11.64
const WAKE_LINE="哎！醒醒！看我这儿！"
const BAY=Vector3(-101.06,1.57,19.4)
const DRIVER=3  # Waiting under the striped awning.
const CLAIM="five_fuel_owner"
const PLATE="槐A·57216"
const SWITCH_TIME=.85
const TICKET=Vector3(-114.92,1.245,16.743)
const OWNER=Vector3(-114.728,.127,16.052)
const WAIT=Vector3(-114.92,.01,18.07)
const CAB=Vector3(-102.55,.004,19.38)
const MILK=Vector3(-122.96,.004,30.61)
const FAMILY=Vector3(-117.12,.004,35.58)
const FILL=Vector3(-103.09,.004,35.54)
const BOTTLES=Vector3(-122.96,.004,33.52)
const AIR=Vector3(-99.5,.002,19.996)
const BIKE=Vector3(-122.42,.007,17.384)
const LOUNGE=Rect2(-118.89,15.76,5.16,1.06)
const REAR=16.85
const RAIL=1.71
const ISLAND_01=-119.959
const ISLAND_02=-105.941
const CLOCK=Vector3(ISLAND_01,0,26.35)
const CALL=Vector3(ISLAND_02,0,26.35)
const APPROACH=Vector3(ISLAND_02,.02,24.79)
const WALK_UP=Vector3(ISLAND_01,.02,24.79)
const PARK=Vector3(-103.5,.01,11.4)
const CLOCK_FACE="five_fuel_clock"
const CARDS=["five_fuel_card_17","five_fuel_card_24"]
const BADGES=["17","24"]
const DESK="five_fuel_call"
const KEYS=["five_fuel_line_l","five_fuel_line_r"]
const DECOY="101"
const WITNESSES={CLAIM:"fuel_owner",CLOCK_FACE:"fuel_clock",DESK:"fuel_call"}

# The desk faces north. Left from the reader's side is +X on the map.
static func button(index: int,on_clock:=false) -> Vector3:
	var front=CLOCK if on_clock else CALL
	return front+Vector3(.324 if index==0 else -.324,1.23,-.232)

static func panel(key: String) -> bool:
	return key==CLAIM or key==DESK or key==CLOCK_FACE or key in KEYS or key in CARDS

static func attendant(f: Dictionary) -> bool:
	return f.get("event","")=="D2-03" and f.get("done",{}).has("rollcall") and f.get("world",{}).get("fuel",{}).has("claim_at")

static func checked(f: Dictionary) -> Dictionary:
	return f.get("world",{}).get("fuel",{}).get("checked",{})

static func counted(f: Dictionary) -> bool:
	var tags=checked(f)
	return tags.has(BADGES[0]) and tags.has(BADGES[1])

# Never store a second number or lottery result. Late join, retry and the
# carbon copy all use the same repair seed. Keep clear of 110/119/120.
static func crew(f: Dictionary) -> String:
	return str(130+posmod(int(f.get("codes",{}).get("repair","0")),70))

static func crew_key(f: Dictionary) -> int:
	return posmod(int(f.get("codes",{}).get("order","0")),2)

static func dial(f: Dictionary,index: int) -> String:
	return crew(f) if index==crew_key(f) else DECOY

# Old mid-stroke saves already had clearance. Don't invent a phone call,
# remove the old gate height, or send a resident home with a new errand.
static func precleared(f: Dictionary) -> bool:
	if f.get("event","")!="D2-03" or f.done.has("rollcall"): return false
	return f.done.has("isolate") or f.done.has("power") or float(f.get("world",{}).get("fuel",{}).get("gate",0.))>0.

static func calling(f: Dictionary) -> bool:
	return f.get("event","")=="D2-03" and f.done.has("manager") and not f.done.has("rollcall") and not precleared(f)

# An older checkpoint may already have the cards out or the gate down.
# Retire only the superseded clues. Never revoke a clearance or a receipt.
static func restore_story(f: Dictionary):
	var state=f.world.get("fuel",{})
	if f.event!="D2-03" or state.get("road_version",false): return
	f.done.erase("tag")
	state.erase("echo_started")
	if f.done.has("rollcall") or precleared(f) or not checked(f).is_empty() or state.has("echo_at"):
		f.done["empty"]=true
		f.done["manager"]=true
	else:
		f.done.erase("empty")
	state["road_version"]=true
	f.world.get("actors",{}).erase("fuel_shadow")

static func valid_road(f: Dictionary) -> bool:
	var state=f.get("world",{}).get("fuel",{})
	if not state is Dictionary: return false
	if not state.has("road"): return true
	var road=state.road
	if not road is Dictionary or f.event!="D2-03" or not f.done.has("cart") or f.done.has("empty"): return false
	for key in ["opened","wave"]:
		var time=road.get(key)
		if not (time is float or time is int) or not is_finite(time) or time>f.event_seconds: return false
	if road.opened<0 or not road.get("called") is bool: return false
	if not road.get("witnesses",[]) is Array: return false
	for id in road.get("witnesses",[]):
		# Validation runs before JSON's integral floats become peer IDs again.
		if not (id is int or id is float) or not is_finite(id) or id!=floor(id) or id<1 or id>2147483647: return false
	if road.wave==-1: return not road.called
	return road.wave-road.opened>=ARRIVED-.001 and (not road.called or f.event_seconds-road.wave>=CALL_OUT-.001)

static func first_contact(f: Dictionary) -> String:
	if not checked(f).is_empty(): return CLOCK_FACE
	if f.get("world",{}).get("fuel",{}).has("echo_at"): return DESK
	return CLAIM

# Pins are personal. A partner can be reading the other card at 01
# while I am asking the driver, with neither replacing the other's lead.
static func inquiry(f: Dictionary,key: String) -> String:
	if key==CLAIM: return "去条纹篷下，问问等车的司机"
	if key==CLOCK_FACE:
		var tags=checked(f)
		if tags.is_empty(): return "到 01 岛抽看两张签退卡"
		return "在 01 岛再查 "+("24" if tags.has("17") else "17")+" 号工卡"
	if key==DESK:
		if f.get("world",{}).get("fuel",{}).has("echo_at"): return "照纸单拨 "+crew(f)+"，或回去问司机"
		return "到 02 岛，照派工单拨补胎铺内线"
	return ""

# The street mesh knows about the islands, not the new rail or trolley.
# These corners are in the public walk. A resident inside can still get
# out of the north gap; no path from outside uses the lane as a shortcut.
const KEEP_OUT=AABB(Vector3(-104.68,-1,16.4),Vector3(6.12,3,6.39))
const CORNERS=[Vector3(-104.91,0,15.95),Vector3(-98.41,0,16.324),
	Vector3(-98.26,0,23.59),Vector3(-104.91,0,23.48)]

static func in_lane(at: Vector3) -> bool:
	return absf(at.x-GATE.x)<RAIL and at.z>REAR and at.z<GATE.z-.32 and absf(at.y)<2.

static func lane_turns(start: Vector3,goal: Vector3,gate: float,closing:=false) -> Array:
	if KEEP_OUT.intersects_segment(start,goal)==null: return []
	var turns=[]
	if in_lane(start) or absf(start.x-GATE.x)<RAIL and absf(start.z-GATE.z)<=.32:
		# Never direct a player out under the motor while it is waiting
		# for them to leave. Someone already under the lip steps clear.
		if (not closing and gate<.16 and start.z>19.4) or start.z>=GATE.z-.32:
			turns.append(Vector3(maxf(start.x,BAY.x) if start.z<GATE.z-.32 else start.x,0,23.4))
		else:
			if start.x<-101.4: turns.append(Vector3(BAY.x,0,start.z))
			turns.append(Vector3(BAY.x,0,15.8))
	elif KEEP_OUT.has_point(start):
		# Flush against an outside rail, step away before following its edge.
		if start.z<=REAR: turns.append(Vector3(start.x,0,15.6))
		elif start.z>=GATE.z: turns.append(Vector3(start.x,0,23.6))
		else: turns.append(Vector3(-104.91 if start.x<GATE.x else -98.26,0,start.z))
	if not turns.is_empty(): start=turns.back()
	return turns+around(start,goal,KEEP_OUT,CORNERS)

static func around(start: Vector3,goal: Vector3,box: AABB,corners: Array) -> Array:
	if box.intersects_segment(start,goal)==null: return []
	var bends=[]
	var best=INF
	for corner in corners:
		if box.intersects_segment(start,corner)!=null: continue
		for exit in corners:
			if corner!=exit and box.intersects_segment(corner,exit)!=null: continue
			if box.intersects_segment(exit,goal)!=null: continue
			var length=start.distance_to(corner)+corner.distance_to(exit)+exit.distance_to(goal)
			if length<best:
				best=length
				bends=[]
				if start.distance_to(corner)>.38: bends.append(corner)
				if exit!=corner and exit.distance_to(goal)>.28: bends.append(exit)
	return bends

static func trolley_turns(start: Vector3,goal: Vector3,cart: Vector3) -> Array:
	# From the bay to the clerk the diagonal clips the docked trolley. The
	# north pair of turns lies on the clear strip along the shop sill.
	var bounds=AABB(cart-Vector3(.69,1,.69),Vector3(1.38,3.,1.38))
	if bounds.intersects_segment(start,goal)==null: return []
	var turns=[]
	if bounds.has_point(start):
		var side=start-cart
		turns.append(cart+(Vector3(1.1*signf(side.x),0,0) if absf(side.x)>absf(side.z) else Vector3(0,0,-.96 if side.z<0. else 1.12)))
		start=turns.back()
	var corners=[]
	for x in [-1.13,1.13]:
		for z in [-.95,1.12]: corners.append(cart+Vector3(x,0,z))
	return turns+around(start,goal,bounds,corners)

# Only the margins outside the original baked paving need extra bends.
# Include the handcart behind the van and the hose up to the 02 kerb.
const OCCUPIED=[
	Rect2(BIKE.x-1.033,BIKE.z-.359,2.066,.718),LOUNGE,
	Rect2(MILK.x-.884,MILK.z-2.17,1.768,BOTTLES.z+.918+.274-MILK.z+2.17),
	Rect2(FAMILY.x-.82,FAMILY.z-2.17,1.64,4.34),
	# The hose joins the car to island 02. The west corners must be on
	# the paving beyond the kerb, not between the dispenser and its posts.
	Rect2(ISLAND_02-1.,FILL.z-2.17,FILL.x+.82-(ISLAND_02-1.),4.34)
]

static func apron_turns(start: Vector3,goal: Vector3) -> Array:
	if maxf(start.z,goal.z)<15.36 or minf(start.z,goal.z)>38.2: return []
	var route=[goal]
	for area in OCCUPIED:
		var rect=area.grow(.38)
		var box=AABB(Vector3(rect.position.x,-1,rect.position.y),Vector3(rect.size.x,3,rect.size.y))
		var last=start
		var path=[]
		for dest in route:
			if box.intersects_segment(last,dest)!=null and not box.has_point(dest):
				var rim=rect.grow(.163)
				var corners=[Vector3(rim.position.x,0,rim.position.y),Vector3(rim.end.x,0,rim.position.y),
					Vector3(rim.end.x,0,rim.end.y),Vector3(rim.position.x,0,rim.end.y)]
				if box.has_point(last):
					# A player can stand in the clearance margin. Step out
					# on that same side instead of going through the body.
					var side=Vector2(last.x,last.z)-area.get_center()
					var inset=side.abs()-area.size*.5
					if inset.x>inset.y: last.x=rim.end.x if side.x>0 else rim.position.x
					else: last.z=rim.end.y if side.y>0 else rim.position.y
					path.append(last)
				path.append_array(around(last,dest,box,corners))
			path.append(dest)
			last=dest
		route=path
	route.pop_back()
	return route
