extends RefCounted
## B02's street sheet. Ground is at y=0; the island top is at 0.119 m.
## The story, walk-up contacts and phone print share these survey points.
const CART=Vector3(-110,.01,28.8)
const DOCK=Vector3(-110,.01,17.7)
const REGISTER=Vector3(-110.8,.14,16.82)
const RADIO=Vector3(-109.25,.14,16.82)
const LOOKOUT=Vector3(-112,.14,16.96)
const GATE=Vector3(-102,.1,22)
const BAY=Vector3(-102,1.3,19.4)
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

# The desk faces north. Left from the reader's side is +X on the map.
static func button(index: int,on_clock:=false) -> Vector3:
	var front=CLOCK if on_clock else CALL
	return front+Vector3(.324 if index==0 else -.324,1.23,-.232)

static func panel(key: String) -> bool:
	return key==DESK or key==CLOCK_FACE or key in KEYS or key in CARDS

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
	return f.get("event","")=="D2-03" and f.done.has("tag") and f.done.has("empty") and not f.done.has("rollcall") and not precleared(f)

# The street mesh knows about the islands, not the new rail or trolley.
# These corners are in the public walk. A resident inside can still get
# out of the north gap; no path from outside uses the lane as a shortcut.
const KEEP_OUT=AABB(Vector3(-104.16,-1,16.4),Vector3(4.32,3,6.13))
const CORNERS=[Vector3(-104.65,0,15.8),Vector3(-99.35,0,15.8),
	Vector3(-99.35,0,23.4),Vector3(-104.65,0,23.4)]

static func in_lane(at: Vector3) -> bool:
	return absf(at.x-GATE.x)<RAIL and at.z>REAR and at.z<GATE.z-.32 and absf(at.y)<2.

static func lane_turns(start: Vector3,goal: Vector3,gate: float) -> Array:
	if KEEP_OUT.intersects_segment(start,goal)==null: return []
	var turns=[]
	if in_lane(start) or absf(start.x-GATE.x)<RAIL and absf(start.z-GATE.z)<=.32:
		if gate<.16 and start.z>19.4:
			turns.append(Vector3(GATE.x,0,23.4))
		else:
			if start.x<-101.4: turns.append(Vector3(-101.06,0,17.8))
			turns.append(Vector3(-101.06,0,15.8))
	elif KEEP_OUT.has_point(start):
		# Flush against an outside rail, step away before following its edge.
		if start.z<=REAR: turns.append(Vector3(start.x,0,15.6))
		elif start.z>=GATE.z: turns.append(Vector3(start.x,0,23.6))
		else: turns.append(Vector3(GATE.x+3.*signf(start.x-GATE.x),0,start.z))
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
	# From the intercom to 01 the diagonal clips the docked trolley. The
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
