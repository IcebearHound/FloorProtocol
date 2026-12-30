extends RefCounted
## HY-07. Origin on the finished floor of B1 (municipal benchmark −6.30 m).
## X east, Z south. A plan coordinate alone is never a position in this building.
const RISE=4.2
const HALF=2.1
const RUN=3.48
const MID=2.8
const EDGE=MID+RUN
const TREADS=12
const STRIDE=256
const LETTERS=["A","W","C","D","E","07-乙"]
const TITLES=["行政核验","监管隔离","机电运维","留置底联"]
# Origin on the centre of the back wall; the E well faces the other way.
# A and W are stacked: the same upper landing serves two DIFFERENT flights.
const WELLS=[
	{"x":39.,"z":-28.,"sign":1.,"first":1,"last":3,"tag":0},
	{"x":-39.,"z":-28.,"sign":1.,"first":1,"last":3,"tag":1},
	{"x":-3.,"z":-28.,"sign":1.,"first":2,"last":3,"tag":2},
	{"x":3.,"z":-28.,"sign":1.,"first":2,"last":3,"tag":3},
	{"x":39.,"z":11.,"sign":-1.,"first":2,"last":3,"tag":4},
	{"x":-27.,"z":-28.,"sign":1.,"first":3,"last":4,"tag":5}
]
const FREIGHT=Vector3(-33.,0.,-21.721)
const LIP=Vector3(-36.,-12.6,-21.72)
const SHAFT_SPAN=EDGE
const INTERVAL=Vector3(0.,-HALF,-SHAFT_SPAN)
const SHAFT=Rect2(-37.62,-28.,3.24,EDGE)
const LOWER=Rect2(-42.,-28.,42.,27.)
const QUEUE=Rect2(-42.,-1.,24.,6.)
const EXCHANGE=Vector3(-6.,-8.4,-10.)
const CORD=Vector3(60.,0.,0.)
const REDUCTION=.89
const EXTERIOR=6.36*REDUCTION
const CORE=3.6*REDUCTION
const LOBBY=Rect2(-7.13,-17.9,2.26,2.34)

static func on_site(s: Dictionary) -> bool:
	return s.get("terraced",false) and s.get("metro",{}).get("stage","floor")=="floor"

static func datum(floor_number: int) -> float:
	return -float(floor_number-1)*RISE

static func name_of(index: int) -> String:
	return "B%d · %s"%[index,TITLES[index-1]]

static func number(at: Vector3) -> int:
	return clampi(1+roundi(-at.y/RISE),1,4)

static func in_car(point: Vector2,margin:=.0) -> int:
	if absf(point.x-FREIGHT.x)<1.75+margin and absf(point.y-FREIGHT.z)<2.72+margin: return 0
	return -1

static func in_freight(at: Vector3,margin:=.0) -> bool:
	return at.y>=datum(3)-.45 and in_car(Vector2(at.x,at.z),margin)>=0

static func region(well: Dictionary) -> Rect2:
	return Rect2(well.x-3.,well.z,6.,9.*well.sign).abs()

static func local(well: Dictionary,at: Vector3) -> Vector2:
	return Vector2(at.x-well.x,at.z-well.z)*well.sign

static func corner(well: Dictionary,u: float,y: float,v: float) -> Vector3:
	return Vector3(well.x+u*well.sign,y,well.z+v*well.sign)

static func well_at(point: Vector2) -> Dictionary:
	for well in WELLS:
		var v=(point.y-well.z)*well.sign
		if absf(point.x-well.x)<3. and v>=.0 and v<9.: return well
	return {}

static func flight(at: Vector3) -> Dictionary:
	var well=well_at(Vector2(at.x,at.z))
	if well.is_empty() or number(at)<well.first or number(at)>well.last: return {}
	return well

static func drop(uv: Vector2) -> float:
	var pitch=HALF*clampf((uv.y-MID)/RUN,0.,1.)
	return HALF-pitch if uv.x>=0. else HALF+pitch

static func survey_level(at: Vector3,well: Dictionary) -> float:
	# Resolve stacked runs against their actual surfaces, not the nearest
	# storey. Otherwise every other ascent snaps to a floor 4.2 m away.
	var uv=local(well,at)
	if uv.y>=EDGE: return datum(number(at))
	var fall=drop(uv)
	var upper=clampi(1+roundi(-(at.y+fall)/RISE),well.first,well.last-1)
	return datum(upper)-fall

static func seated(at: Vector3) -> Vector3:
	var point=Vector2(at.x,at.z)
	var deck=number(at)
	if deck==4 and SHAFT.has_point(point):
		at.y=LIP.y-HALF*clampf((LIP.z-at.z)/RUN,0.,1.)
	else:
		var well=flight(at)
		at.y=datum(deck) if well.is_empty() else survey_level(at,well)
	return at

static func within_band(from: Vector3,to: Vector3,top: float) -> bool:
	if in_freight(to,.045):
		return to.y>=datum(3)-.42 and to.y<=top and absf(to.y-from.y)<=top
	var base=seated(to).y
	var incline=not flight(to).is_empty() or (number(to)==4 and SHAFT.has_point(Vector2(to.x,to.z)))
	# The swept body, speed and maximum rise from takeoff are also checked
	# by MotionGuard. Never let a fresh packet select another storey.
	return absf(from.y-to.y)<=top and to.y>=base-.49 and to.y<=base+top+(1.8 if incline else 0.)

static func switchroom(point: Vector2) -> int:
	if absf(point.y-EXCHANGE.z)>=EXTERIOR: return -1
	var x=point.x-EXCHANGE.x
	var i=roundi(x/CORD.x)
	if i<0 or i>2 or absf(x-i*CORD.x)>=EXTERIOR: return -1
	return i

static func off_hook(at: Vector3) -> bool:
	return number(at)==3 and switchroom(Vector2(at.x,at.z))>0

static func unlisted(at: Vector3) -> bool:
	return number(at)==4 or (number(at)==3 and flight(at).get("tag",-1)==5)

static func private_floor(at: Vector3) -> bool:
	return unlisted(at) or off_hook(at)

static func public_pin(at: Vector3) -> Vector3:
	if off_hook(at): return Vector3(-6.,-8.4,-17.5)
	return Vector3(-27.,-8.4,-17.5) if unlisted(at) else at

static func survey(at: Vector3) -> bool:
	if private_floor(at): return false
	var point=Vector2(at.x,at.z)
	if in_car(point,.07)!=-1: return false
	return number(at)!=3 or switchroom(point)<0

# A 2D half-metre address is convenient for neighbour queries. Its high X
# bits select the owning slab, NOT a world coordinate or a distance. The
# mid landing and both runs belong to the upper slab right up to the toe.
static func cell(at: Vector3) -> Vector2i:
	var floor_index=number(at)-1
	var well=flight(at)
	if not well.is_empty():
		var uv=local(well,at)
		if snappedf(uv.y,.5)<EDGE:
			floor_index=clampi(roundi(-(at.y+drop(uv))/RISE),well.first-1,well.last-2)
	return Vector2i(roundi(at.x*2.)+floor_index*STRIDE,roundi(at.z*2.))

static func point(cell_id: Vector2i) -> Vector3:
	var slab=(cell_id.x+128)>>8
	var at=Vector3(float(cell_id.x-slab*STRIDE)*.5,-slab*RISE,cell_id.y*.5)
	var well=well_at(Vector2(at.x,at.z))
	if not well.is_empty() and slab+1>=well.first and slab+1<well.last:
		var uv=local(well,at)
		if uv.y<EDGE: at.y-=drop(uv)
	return at
