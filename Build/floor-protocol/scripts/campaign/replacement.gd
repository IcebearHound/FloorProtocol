extends RefCounted
## The admission book belongs to the host. Only a typed card crosses the
## counter: never a reconnect key, a patient file or a remembered peer ID.
const Cast=preload("res://scripts/cast.gd")
const FIRST=210
const COUNT=681

static func _serial(data: Dictionary,index: int=0) -> String:
	# 73 is coprime to the 681 spoken numbers. Never recycle the number of
	# someone who has left; a guest can return in another connection slot.
	var original=int(data.get("code",FIRST))
	return "S-"+str(original if index==0 else FIRST+posmod(original-FIRST+73*index,COUNT))

static func _patient(data: Dictionary) -> String:
	var injury=data.get("five_day",{}).get("injury",{})
	if injury.get("part","")!="前臂": return ""
	var patient=str(injury.get("token",""))
	return patient if patient.length()==64 else ""

static func _first(keys: Array) -> String:
	var ordered=keys.filter(func(k): return k is String and k.length()==64)
	ordered.sort()
	return "" if ordered.is_empty() else ordered.front()

static func _start(data: Dictionary,members: Dictionary):
	var patient=_patient(data)
	var owner=patient
	var profiles=data.get("safe07",{}).get("profiles",{})
	# Old morning saves have an assigned resident even when the original
	# party is offline. Don't use the saved actor id, bed or join order.
	if owner.is_empty():
		var diners=profiles.keys().filter(func(k): return profiles[k].get("meal",false))
		owner=_first(diners if not diners.is_empty() else profiles.keys())
	if owner.is_empty(): owner=_first(members.values())
	if owner.is_empty(): owner=_first(data.get("members",{}).keys())
	if owner.is_empty(): return
	data["band_book"]={"owner":owner,"rows":{}}
	_issue(data,owner,{},not patient.is_empty())
	var older=profiles.keys()
	older.sort()
	for stable in older:
		if stable!=owner: _issue(data,stable,{},false)

static func _issue(data: Dictionary,stable: String,identity: Dictionary,injured: bool):
	var rows=data.band_book.rows
	var profile=data.get("safe07",{}).get("profiles",{}).get(stable,{})
	var row=rows.get(stable,{})
	if row.is_empty():
		var portion=12 if rows.is_empty() else 1+(rows.size()-1)%11
		row={"serial":_serial(data,rows.size()),"name":"","appearance":"","bed":-1,"injured":injured,"portion":portion}
		rows[stable]=row
	var bed=int(profile.get("bed",-1))
	# The torn half left in the lift is a record of last night, not today's
	# bed allocation after somebody reconnects.
	if bed>=0 and (row.bed<0 or data.get("stage") in ["intake","safe_night"]): row.bed=bed
	if not row.name.is_empty() and not row.appearance.is_empty(): return
	if identity.is_empty(): identity=data.get("members",{}).get(stable,{}).get("identity",{})
	if row.name.is_empty():
		row.name=str(identity.get("name","")).replace("\n"," ").replace("\r"," ").replace("\t"," ").strip_edges().left(16)
	if row.appearance.is_empty():
		var skin=str(identity.get("skin",""))
		if not skin.is_empty() and Cast.allowed(skin): row.appearance=skin

static func _card(row: Dictionary,fallback: String) -> Dictionary:
	var title=str(row.get("name",""))
	return {"name":"住户" if title.is_empty() else title,"serial":str(row.get("serial",fallback)),
		"appearance":str(row.get("appearance","")),"bed":int(row.get("bed",-1)),"injured":bool(row.get("injured",false)),
		"portion":int(row.get("portion",12))}

static func public_card(data: Dictionary) -> Dictionary:
	var book=data.get("band_book",{})
	var target=book.get("rows",{}).get(book.get("owner",""),data.get("replacement",{}))
	return _card(target,_serial(data))

static func label(data: Dictionary) -> String:
	var card=public_card(data)
	return card.name+" · "+card.serial

# In pre-portrait saves all peers see the same uniform. Viewing-only
# scenes with no band at all still use their supplied stand-in.
static func likeness(view: Dictionary,fallback: String) -> String:
	if not view.has("replacement") and not view.has("band_book"): return fallback
	var face=public_card(view).appearance
	return Cast.uniform(0) if face.is_empty() else face

static func holder(view: Dictionary) -> int:
	var ticket=view.get("replacement",{}).get("serial","")
	if ticket.is_empty(): return 0
	for peer in view.get("wristbands",{}):
		if view.wristbands[peer].get("serial","")==ticket: return int(peer)
	return 0

static func personal(view: Dictionary,peer: int) -> Dictionary:
	var resident=view.get("wristbands",{}).get(str(peer),{})
	if resident.is_empty(): resident=view.get("safe07",{}).get("live",{}).get(str(peer),{})
	return _card(resident,_serial(view))

# Call on the host at intake and whenever the roster is restored or changed.
# The caller may publish the returned table; the table is never a save field.
static func project(data: Dictionary,members: Dictionary,roster: Dictionary={}) -> Dictionary:
	if not data.has("band_book"): _start(data,members)
	if not data.has("band_book"): return {}
	var book=data.band_book
	var result={}
	var peers=members.keys()
	# Issue the first batch in stable identity order, not connection order.
	# No sorting or reverse lookup on ordinary snapshot ticks.
	if peers.any(func(id): return not book.rows.has(members[id])):
		peers.sort_custom(func(a,b): return members[a]<members[b])
	for id in peers:
		var stable=members[id]
		if not stable is String or stable.length()!=64: continue
		_issue(data,stable,roster.get(id,{}),false)
		result[str(id)]=_card(book.rows[stable],"")
	return result

static func valid(data: Dictionary) -> bool:
	if not data.has("band_book"): return true
	var book=data.band_book
	if not book is Dictionary or not book.get("owner") is String or not book.get("rows") is Dictionary: return false
	if not book.rows.has(book.owner) or book.rows.size()>COUNT: return false
	if typeof(data.get("code")) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(data.code) or data.code!=floor(data.code): return false
	var patient=_patient(data)
	if not patient.is_empty() and book.owner!=patient: return false
	var numbers={}
	for stable in book.rows:
		var row=book.rows[stable]
		if not stable is String or stable.length()!=64 or not row is Dictionary: return false
		if not row.get("name") is String or row.name.length()>16 or not row.get("appearance") is String: return false
		if not row.appearance.is_empty() and not Cast.allowed(row.appearance): return false
		if not row.get("injured") is bool or row.injured and stable!=book.owner: return false
		if typeof(row.get("portion")) not in [TYPE_FLOAT,TYPE_INT] or row.portion!=floor(row.portion) or row.portion<1 or row.portion>12: return false
		if (stable==book.owner)!=(row.portion==12): return false
		if typeof(row.get("bed")) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(row.bed) or row.bed!=floor(row.bed) or row.bed< -1 or row.bed>7: return false
		if not row.get("serial") is String or numbers.has(row.serial): return false
		numbers[row.serial]=true
	if book.rows[book.owner].serial!=_serial(data): return false
	for i in book.rows.size():
		if not numbers.has(_serial(data,i)): return false
	return true
