extends RefCounted
## Energy and custody live on the airframe, never on the handset or its owner.
## The first packed serial is the one equipped, handed over or put on the ground.
const WARNING=20.
const RETURN=10.
const CRITICAL=3.
const CRUISE_SECONDS=1200.
const MAINS_SECONDS=30.
const BACKUP_SECONDS=60.
const BACKUP_LOAD=.2
const SITES={"door":"家门口","garage":"车库前"}
const FLIGHT=["manual","return","emergency"]
const STOPPED=["grounded","docked"]
# These verbs otherwise have no payload. The deck sends the displayed
# serial so a second click cannot operate a different selected airframe.
const UNIT_COMMANDS=["launch","place","pack","return","resume","unload"]

static func drain(speed: float,loaded: bool) -> float:
	# 25 min at hover, 20 at 11 m/s, 13:20 at 23 m/s, payload adds 20%.
	var draw=lerpf(.8,1.,clampf(speed/11.,0.,1.))+.5*clampf((speed-11.)/12.,0.,1.)
	return 100./CRUISE_SECONDS*draw*(1.2 if loaded else 1.)

static func percent(charge: float) -> int:
	if charge<=0.: return 0
	if charge>=99.9: return 100
	# An amber/red value must agree with the actual autopilot threshold.
	return clampi(ceili(charge),1,99)

static func duration(charge: float,speed: float,loaded: bool) -> int:
	return maxi(0,roundi(charge/drain(speed,loaded)))

static func clock(seconds: int) -> String:
	return "%02d:%02d"%[floori(seconds/60.),seconds%60]

static func rate(power,view: Dictionary) -> float:
	if power.mains(view): return 100./MAINS_SECONDS
	if power.chargers_powered(view): return 100./BACKUP_SECONDS
	return 0.

# The watch settles the shared reserve once, after the live camera and
# phone loads. Account for partial fills and share a short final pulse
# across all connected pads, independent of resident insertion order.
static func charge_backup(rows: Dictionary,reserve: Dictionary,delta: float):
	var available=float(reserve.get("backup_seconds",0.))
	if delta<=0. or available<=0. or rows.is_empty(): return
	var step=delta*100./BACKUP_SECONDS
	var requested=0.
	for row in rows.values():
		if row.phase=="docked": requested+=minf(100.-row.unit.charge,step)
	if requested<=0.: return
	var cost=requested*BACKUP_SECONDS*BACKUP_LOAD/100.
	var draw=minf(available,cost)
	var fraction=draw/cost
	reserve.backup_seconds=available-draw
	for row in rows.values():
		if row.phase!="docked": continue
		var gain=minf(100.-row.unit.charge,step)*fraction
		row.unit.charge=minf(100.,row.unit.charge+gain)

static func packed(ledger: Dictionary,token: String) -> Array:
	return ledger.get("hangars",{}).get(token,[])

static func selected(ledger: Dictionary,token: String) -> Dictionary:
	var row=ledger.get("airlift",{}).get(token,{})
	if not row.is_empty(): return row.get("unit",{})
	var bag=packed(ledger,token)
	return {} if bag.is_empty() else bag.front()

static func issue(ledger: Dictionary) -> Dictionary:
	ledger["air_serial"]=int(ledger.get("air_serial",0))+1
	return {"id":ledger.air_serial,"charge":100.,"site":"door"}

static func stow(ledger: Dictionary,token: String,unit: Dictionary):
	if not ledger.hangars.has(token): ledger.hangars[token]=[]
	ledger.hangars[token].push_front(unit)

static func take(ledger: Dictionary,token: String) -> Dictionary:
	var bag=packed(ledger,token)
	if bag.is_empty(): return {}
	var unit=bag.pop_front()
	if bag.is_empty(): ledger.hangars.erase(token)
	return unit

static func reconcile(ledger: Dictionary):
	# Pre-battery saves may have aircraft in three places. Migrate each once,
	# then only a newly granted bag count can issue another full unit.
	if not ledger.has("hangars"):
		ledger["hangars"]={}
		for row in ledger.get("airlift",{}).values():
			row["unit"]=issue(ledger)
			row["phase"]="manual"
		for row in ledger.get("ground",{}).values():
			if row.item=="drone": row["unit"]=issue(ledger)
	for token in ledger.bags:
		var count=int(ledger.bags[token].get("drone",0))
		if count<=0:
			ledger.hangars.erase(token)
			continue
		if not ledger.hangars.has(token): ledger.hangars[token]=[]
		var units=ledger.hangars[token]
		while units.size()<count: units.append(issue(ledger))
		if units.size()>count: units.resize(count)

static func record(unit: Variant,serial: int,seen: Dictionary) -> bool:
	if not unit is Dictionary or not SITES.has(unit.get("site")): return false
	var id=unit.get("id"); var level=unit.get("charge")
	if not (id is int or id is float) or not is_finite(id) or id<1 or id>serial or id!=floor(id) or seen.has(int(id)): return false
	if not (level is int or level is float) or not is_finite(level) or level<0. or level>100.: return false
	seen[int(id)]=true
	return true

static func valid(ledger: Dictionary) -> bool:
	var legacy=not ledger.has("hangars")
	var serial=ledger.get("air_serial",0)
	if not (serial is int or serial is float) or not is_finite(serial) or serial<0 or serial>1000000 or serial!=floor(serial): return false
	if legacy and serial!=0: return false
	var seen={}
	var hangars=ledger.get("hangars",{})
	if not hangars is Dictionary or hangars.size()>ledger.bags.size(): return false
	for token in hangars:
		if not ledger.bags.has(token) or not hangars[token] is Array: return false
		for unit in hangars[token]:
			if not record(unit,int(serial),seen): return false
	if not legacy:
		for token in ledger.bags:
			if int(ledger.bags[token].get("drone",0))!=packed(ledger,token).size(): return false
	for row in ledger.get("ground",{}).values():
		if row.item!="drone" or legacy:
			if row.has("unit"): return false
		elif not record(row.get("unit"),int(serial),seen): return false
	for row in ledger.get("airlift",{}).values():
		if legacy:
			if row.has("unit") or row.has("phase"): return false
		elif (row.get("phase") not in FLIGHT and row.get("phase") not in STOPPED) or not record(row.get("unit"),int(serial),seen): return false
	return true
