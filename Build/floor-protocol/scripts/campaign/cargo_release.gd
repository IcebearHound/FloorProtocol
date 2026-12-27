extends RefCounted
## Story props already have their own conservation / recovery rules. Never
## materialize a second box, tool or medical supply in the loose-item ledger.
const Physical=preload("res://scripts/campaign/physical_items.gd")
const CARGO={"parcel":"five_cargo","window_boards":"five_window_boards","contaminated_parcel":"five_night_cargo","evac_toolbox":"five_evac_route"}

static func carried(view: Dictionary,id: int) -> String:
	var held=Physical.owned(view,id)
	if held.get("water_cargo",0)>0: return "water_cargo"
	for item in CARGO:
		if int(held.get(item,0))>0: return item
	return "none"

static func release(c,p,item: String) -> bool:
	var id=p.peer_id
	if not c.five_day.enabled():
		if item not in ["parcel","water_cargo"]: return false
		c._perform_action(id,"home_drop","","")
		return true
	var w=c.five_day; var f=c.model.data.five_day
	if CARGO.has(item):
		w.transact(id,CARGO[item],"drop","")
		if p.inventory.equipped==item and not p.inventory.available(item,p):
			p.inventory.equipped="none"; c.remember_member(id); c.sync_state()
		return true
	# Tethered props have an existing numbered rack or supply position.
	# Release the original object there so the same task can be resumed.
	var where=""
	match item:
		"well_toolbox":
			w.underground.tools_line.reset_attempt(); where="工具索"
		"hatch_brace":
			f.world.hatch_brace={"mode":"ready","holder":0,"token":""}
			f.holds.erase("bar"); where="储备架"
		"hatch_bar":
			var s=f.world.hatch_struggle
			s.bar="stock"; s.holder=0; s.token=""; f.holds.erase("pin"); where="横杆架"
		"well_bypass":
			var s=f.world.well_repair
			s.selected=0; s.holder=0; s.token=""; f.holds.erase("module"); where="模块架"
		_:
			if item not in Physical.CARE.values(): return false
			var supplies=w.medical_care.supplies
			var key=Physical.CARE.find_key(item)
			if key=="medical_kit": supplies.release_case("stock")
			if key=="water": supplies.return_unused_water()
			supplies.state()[key]={"mode":"stock","holder":""}
			where="护理用品原位"
	if p.inventory.equipped==item: p.inventory.equipped="none"
	w.inputs.erase(id); c.remember_member(id,false); w.commit()
	c.send_message(id,"已放回"+where+"。","activity")
	return true
