extends RefCounted
## One shared meal clock. A vacant place answers late; an occupied place
## only moves if its own player raises a cup. No task, loot or timer bonus.
const Objects=preload("res://scripts/campaign/route_objects.gd")
const REST=Vector3(.286,.808,.512)
const DURATION=1.9
var cups=[]
var taps=[]
var cleared={}
var serving=false
var played={}

static func place(seat: int) -> Vector3:
	return Vector3(58.38 if seat%2==0 else 61.56,.05,-62.35-2.32*int(seat/4)-1.67*int(seat/2%2))

static func facing(seat: int) -> float:
	return PI if (seat&2)==0 else 0.

static func available(s: Dictionary,id: int,duration: float) -> bool:
	if not s.get("active",false) or not s.seats.has(str(id)): return false
	return float(s.elapsed)<=duration-DURATION and not s.get("toasts",{}).has(str(int(s.seats[str(id)])))

static func occupied(s: Dictionary,seat: int) -> bool:
	for n in s.seats.values():
		if int(n)==seat: return true
	return false

static func age(s: Dictionary,seat: int) -> float:
	var start=s.get("toasts",{}).get(str(seat))
	return float(s.elapsed)-float(start) if start!=null else -1.

static func served(s: Dictionary) -> Array:
	var places=[]
	for n in s.seats.values():
		var seat=int(n)
		places.append(seat)
		if not occupied(s,seat^2) and age(s,seat)>1.06: places.append(seat^2)
	return places

static func grasp(s: Dictionary,seat: int) -> float:
	var t=age(s,seat)
	return smoothstep(0.,.21,t)*(1.-smoothstep(1.38,1.62,t))

static func base(seat: int) -> Vector3:
	# The imported tabletops are 9 cm nearer the window than the bench midline.
	return REST+Vector3(0,0,.058 if (seat&2)!=0 else -.06)

static func motion(s: Dictionary,seat: int) -> Transform3D:
	var reply=not occupied(s,seat)
	var t=age(s,seat^2 if reply else seat)-(.43 if reply else 0.)
	var height=smoothstep(.21,.66,t)*(1.-smoothstep(1.0,1.39,t))
	var tilt=smoothstep(.46,.75,t)*(1.-smoothstep(.81,1.18,t))
	var at=base(seat).lerp(Vector3(.156,1.018,.542),height)
	if reply:
		# The other drink slides a little closer and stays there.
		at=base(seat).lerp(Vector3(.055,1.06,.636),height)+Vector3(-.031,0,.053)*smoothstep(.98,1.4,t)
	return Transform3D(Basis(Vector3.RIGHT,tilt*.16),at)

func build(meal):
	var shop=meal.c.map.get_node("Buildings/B06")
	for key in ["vessel_Soda_006","vessel_Soda_007","vessel_Soda_009","Dish_002","Dish_003","Dish_006","Money_002"]:
		var obj=shop.get_node_or_null(key)
		if obj: cleared[obj]=obj.visible
	var clip=ice()
	for seat in 8:
		var setting=meal.fittings.mount(meal.props,meal.Space.point(meal.c,"B06",place(seat)),facing(seat))
		var b=Objects.new()
		var color=b.CLAY if (seat&2)==0 else b.ENAMEL
		b.turn(Vector3.ZERO,[Vector2(0,0),Vector2(.036,0),Vector2(.048,.139),Vector2(.05,.144)],color)
		b.turn(Vector3.ZERO,[Vector2(.041,.045),Vector2(.044,.081)],b.IVORY)
		b.turn(Vector3.ZERO,[Vector2(.05,.139),Vector2(.051,.146),Vector2(.047,.148),Vector2(.044,.155),Vector2(0,.155)],b.PAPER)
		b.turn(Vector3.ZERO,[Vector2(.015,.155),Vector2(.014,.158),Vector2(0,.158)],b.IVORY)
		b.rod(Vector3.UP*.155,Vector3(.008,.223,0),.004,b.SAFFRON,b.PAINT)
		b.rod(Vector3(.008,.223,0),Vector3(.008,.224,0),.0027,b.INK,b.PAINT)
		var cup=b.mount(setting,"Soda")
		cups.append(cup)
		taps.append(meal.fittings.sound(cup,clip,Vector3.UP*.08,-14.))

func set_table(here: bool):
	if serving==here: return
	serving=here
	for obj in cleared:
		if is_instance_valid(obj): obj.visible=cleared[obj] and not here

func clear():
	set_table(false)
	cleared.clear(); played.clear(); cups.clear(); taps.clear()

func sync(s: Dictionary,here: bool):
	set_table(here)
	if not here: return
	if not s.active: played.clear()
	for seat in cups.size():
		var cup=cups[seat]
		cup.visible=not s.packed
		cup.transform=motion(s,seat) if s.active else Transform3D(Basis.IDENTITY,base(seat))
		if not s.active: continue
		var reply=not occupied(s,seat)
		var t=age(s,seat^2 if reply else seat)-(.43 if reply else 0.)
		if t<.56 or played.has(seat): continue
		played[seat]=true
		if t<.86:
			taps[seat].pitch_scale=.88 if reply else 1.
			taps[seat].play()

# Three short, inharmonic ice ticks with the soft knock of a paper wall.
func ice() -> AudioStreamWAV:
	var wav=AudioStreamWAV.new()
	wav.format=AudioStreamWAV.FORMAT_16_BITS; wav.mix_rate=22050
	var pcm=PackedByteArray(); pcm.resize(11024)
	for i in 5512:
		var t=float(i)/wav.mix_rate
		var v=.56*sin(TAU*287*t)*exp(-76.*t)
		for k in 3:
			var x=t-[.014,.052,.129][k]
			if x>0: v+=(.35-.072*k)*exp(-47.*x)*sin(TAU*(2234.+k*341)*x)*smoothstep(0.,.001,x)
		pcm.encode_s16(i*2,int(30000.*v))
	wav.data=pcm
	return wav
