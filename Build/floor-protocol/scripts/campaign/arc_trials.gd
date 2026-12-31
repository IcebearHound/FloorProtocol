extends RefCounted
## A demonstrator has a chassis, not a registration. Only the running room
## owns it. No token, garage row, patrol credit or checkpoint entry.
const Catalog=preload("res://scripts/campaign/arc_catalog.gd")
const PICKUP=90
const DRIVE=180
var leases={}

func for_driver(id: int) -> String:
	for key in leases:
		if leases[key].driver==id: return key
	return ""

func remaining(c,key: String) -> int:
	var data=c.model.data if c.game.authority else c.public
	return maxi(0,ceili(leases[key].until-float(data.total_time)))

func can_start(c,key: String,id: int) -> bool:
	var row=leases[key]
	return row.driver==id and not row.started and remaining(c,key)>0

func issue(rides,id: int,sku: String,paint: Dictionary,place: Dictionary):
	# Access, stock and the bay pose were checked together in ArcSales.
	rides.dispatch+=1
	var key=Catalog.model(sku)+"_demo"+str(rides.dispatch)
	var until=float(rides.c.model.data.total_time)+PICKUP
	leases[key]={"driver":id,"sku":sku,"paint":paint,"bay":place.bay,"started":false,"until":until}
	var v=rides.create(key,place.pose)
	v.generation=rides.dispatch
	v.locate_until=until

func start(c,key: String):
	leases[key].started=true
	leases[key].until=float(c.model.data.total_time)+DRIVE

# The pickup directions end at the assigned car. Leave every other
# waypoint alone, including a second delivery in the next space.
func finish_pickup(c,v):
	var book=c.handbook
	var row=leases.get(v.key)
	if row and c.notice_kind=="arc:trial":
		c.notice.text=""; c.notice_time=0.; c.notice_kind=""
	if not book.tracked_place.begins_with(Catalog.BAY): return
	var index=int(book.tracked_place.trim_prefix(Catalog.BAY))-1
	if index<0 or index>=Catalog.Corner.BAYS.size(): return
	if row:
		if row.bay!=index+1: return
	elif (v.frame.origin-c.ORIGIN).distance_squared_to(Catalog.Corner.bay_at(index))>1.: return
	book.tracked_place=""; book.tracked_event=""
	book.clear_approach_intent()

func update(rides):
	# Run outside both vehicle loops, including when nobody is riding.
	var c=rides.c
	for key in leases.keys():
		var row=leases[key]
		var v=rides.vehicles[key]
		var id=row.driver
		var expired=float(c.model.data.total_time)>=row.until
		if not c.game.players.has(id) or not c.member_tokens.has(id):
			rides.leave(id)
		elif not v.occupied():
			if not row.started and not expired: continue
			rides.retire(key)
			c.sync_state()
			c.send_message(id,"试驾结束，车已交还。选好的车漆在弧光 4S 里。" if row.started else "超过取车时间，林岚已收回试驾车。")
		elif expired and not v.parking:
			# Same braking, door animation and supported ground as a normal
			# stop. A blocked door may fall back to the safe pickup point.
			v.dismount[0]=true
			v.parking=true
			c.send_message(id,"试驾到时，正在靠停还车。")
			c.sync_state()
