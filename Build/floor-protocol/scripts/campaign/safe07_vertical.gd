extends RefCounted
## Section binding, hydraulic cars and durable grade migration. All
## dimensions are local metres. The visitor elevator is a separate system.
const Levels=preload("res://scripts/campaign/safe07_levels.gd")
const Car=preload("res://scripts/campaign/safe07_freight.gd")
const Stairs=preload("res://scripts/campaign/safe07_stairs.gd")
const Returns=preload("res://scripts/campaign/safe07_lost_property.gd")
const Plant=preload("res://scripts/campaign/safe07_plant.gd")
const Passage=preload("res://scripts/campaign/safe07_walk.gd")
var spans=preload("res://scripts/campaign/safe07_spans.gd").new()
var risers={}
var datums={}
var lamps={}
var cars=[]
var exchange=preload("res://scripts/campaign/safe07_switchroom.gd").new()
var chart=preload("res://scripts/campaign/safe07_cutaway.gd").new()
var notices=preload("res://scripts/campaign/safe07_notices.gd").new()
var folds=preload("res://scripts/campaign/safe07_folds.gd").new()
var contact=preload("res://scripts/campaign/safe07_contact.gd").new()
var sounding=preload("res://scripts/campaign/safe07_sounding.gd").new()
var refund=preload("res://scripts/campaign/safe07_refund.gd").new()
var records=preload("res://scripts/campaign/safe07_carbon.gd").new()
const File=preload("res://scripts/campaign/safe07_underprint.gd")

func fit(map: Node3D,world):
	preload("res://scripts/campaign/safe07_section.gd").new().settle(map,world)
	Stairs.fit(map,world)
	chart.fit(map.get_node("FacilityJoinery"),world)
	folds.fit(self)
	folds.manifold.mount(map,world)
	exchange.install(map,world)
	records.install(map,world)
	contact.install(map,world,records)
	refund.install(map,world)
	sounding.install(map,world)
	var metals={}
	for i in Levels.CARS.size(): cars.append(Car.make(map,world,i,metals))
	Plant.record_footprints(map,map.get_node("FacilityJoinery"))
	spans.fit(map,self)

func tick(game):
	var s=game.state
	if not s.has("shafts"): s["shafts"]=[Car.parked(),Car.parked()]
	for car in cars: car.tick(game)
	if not s.has("imprints"): return
	folds.tick(game)
	refund.tick(game)
	sounding.tick(game)
	records.tick(game)
	contact.tick(game)
	exchange.circuit.tick(game)
	if s.imprints.get("water",{}).has("restored") and not s.imprints.water.has("returned"):
		var id=s.imprints.water.leg
		var stop=Returns.case_stop(Vector3.ZERO,id)+Vector3.UP*.025
		Returns.collect(s,s.imprints.water,Rect2(),stop,1,id)
	if s.imprints.get("negative",{}).has("clear") and not s.imprints.negative.has("returned"):
		Returns.collect(s,s.imprints.negative,Rect2(),Passage.INLET+Vector3(-.61,.025,.98),3,Passage.PRINT)
	spans.release(game)
	spans.sync(game)
	File.October.tick(game)
	File.tick(game)
	notices.observe(game)

func enclosure(s: Dictionary,p) -> String:
	var b=s.get("imprints",{})
	var id=Passage.lane(s,p)
	if id>=0 and b.has(Passage.BOOKS[id]):
		if not Passage.finished(s,id) or not Passage.common(id,p.position): return Passage.TAGS[id]
		return ""
	if exchange.circuit.inside(b,p.position): return "ring"
	return ""

func caught(s: Dictionary,p) -> bool:
	return not enclosure(s,p).is_empty()

func reading(s: Dictionary,p) -> Array:
	var marks=s.get("imprints",{})
	var tag=enclosure(s,p)
	var id=Passage.lane(s,p)
	if id>=0 and not tag.is_empty():
		var guide=Passage.guide(id,p.position,Passage.finished(s,id))
		if not guide.is_empty(): return guide
	var row=[]
	match tag:
		"ring": row=exchange.circuit.reading(marks)
		"negative": row=contact.reading(marks)
		"sounding": row=sounding.reading(marks,p)
		"refund": row=refund.reading(marks)
		"valve": row=["中间平台  /  "+Levels.LETTERS[marks.water.leg],"回水联锁  ·  水位未齐" if marks.water.stage==0 else "回水联锁  ·  倒灌已止"]
		_: return []
	if marks.get("notices",{}).has(tag): row.append(true)
	return row

func isolated(game) -> bool:
	var held=false
	for p in game.players.values():
		if p.captured or p.downed or p.death_until>game.state.elapsed: continue
		if not caught(game.state,p): return false
		held=true
	return held

func hold(game,p,key: String,delta: float) -> bool:
	return folds.manifold.hold(game,p,key,delta) or refund.feed.hold(game,p,key,delta) or contact.hold(game,p,key,delta) or exchange.circuit.hold(game,p,key,delta) or File.October.hold(game,p,key,delta) or File.hold(game,p,key,delta)

func display(game):
	spans.display(game)
	chart.display(game)
	for car in cars: car.display(game)
	folds.display(game,self)
	refund.display(game)
	sounding.display(game)
	records.display(game)
	contact.display(game)
	exchange.display(game)

static func resume(s: Dictionary):
	# Never replay motion or connect a new occupant to an old peer ID.
	s.erase("shafts")
	var marks=s.get("imprints",{})
	if marks.has("extra") and not marks.has("water") and not marks.has("examined"): marks.erase("extra")
	marks.erase("seams")
	marks.erase("walks")
	if marks.has("refund"): marks.refund.erase("reels")
	if marks.has("water"): marks.water.erase("landings")
	if marks.has("negative"): marks.negative.erase("aisle")
	if marks.has("sounding"): marks.sounding["readers"]={}
	marks.erase("crossing"); marks.erase("revision")
	File.reset_transient(s)
	var moved=s.get("terraced",false)
	s["terraced"]=true
	if s.get("metro",{}).get("stage","floor")!="floor": return
	if moved:
		preload("res://scripts/campaign/safe07_lost_property.gd").settle_cars(s)
		return
	for actor in s.get("monsters",[]):
		actor.pos=Car.safe_landing(Levels.seated(actor.pos))
	for key in ["case_pos","noise_pos","mimic"]:
		if s.get(key) is Vector3: s[key]=Car.safe_landing(Levels.seated(s[key]))
	for row in s.get("ground",{}).values():
		if row.region!="facility": continue
		var xyz=row.at
		var at=Car.safe_landing(Levels.place(Vector3(xyz[0],xyz[1],xyz[2])))
		row.at=[at.x,at.y,at.z]
