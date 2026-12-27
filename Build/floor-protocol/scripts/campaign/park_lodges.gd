extends RefCounted
## Keep the service IDs, speakers and task areas on their original nodes.
## The packed buildings own the positions for both full and paged assembly.
const HOUSES="res://scenes/neighborhood/park_lodges.scn"
const Frame=preload("res://scripts/campaign/huaiyin_parcel_layout.gd")
const Pets=preload("res://scripts/campaign/companion_rules.gd")
# The bake and the street sheet share the two thresholds. The buildings
# face east: their local depth runs along the map's X axis.
const BOARDING=Vector3(-45.57,.155,18.07)
const NURSERY=Vector3(-48.04,.155,24.10)
const SITES=[
	{"id":"BoardingHouse","title":"宠物寄养","bounds_min":[BOARDING.x-3.56,BOARDING.y,BOARDING.z-2.28],"bounds_size":[5.65,4.23,4.56]},
	{"id":"PottingHouse","title":"园艺值班室","bounds_min":[NURSERY.x-3.72,NURSERY.y,NURSERY.z-2.54],"bounds_size":[5.64,3.76,5.26]},
]

static func align_to(map: Node3D,node: Node3D,pin: Node3D):
	# Layout also runs on detached scenes; global_transform is not available.
	node.transform=Frame.relative(map,node.get_parent()).affine_inverse()*Frame.relative(map,pin)

static func counter(map: Node3D,house: Node3D,marker: Marker3D,contact: Area3D):
	align_to(map,marker,house.get_node("Staff"))
	# The gardener's body capsule and the old talk box both ended 25 cm
	# in front of the pivot. Put the interaction face ahead of the capsule
	# so the host and the crosshair pick the same clerk, including head hits.
	contact.transform=marker.transform.translated_local(Vector3(0,1.35,.08))
	var queue=Frame.relative(map,house.get_node("Queue")).origin
	contact.set_meta("approach",Frame.relative(map,contact.get_parent()).affine_inverse()*queue)

static func install(map: Node3D):
	var buildings=map.get_node("Buildings")
	var lodges=load(HOUSES).instantiate()
	buildings.add_child(lodges)
	var pets=lodges.get_node("BoardingHouse")
	var nursery=lodges.get_node("PottingHouse")
	var office=map.get_node("District/PocketPark")
	counter(map,nursery,office.get_node("Gardener"),office.get_node("CivicContact"))
	office.get_node("园艺管理员").transform=office.get_node("Gardener").transform
	for i in 2:
		var bag=map.get_node("CivicJobs/park"+str(i))
		bag.position.y=NURSERY.y
	var boarding=map.get_node("PetBoarding")
	counter(map,pets,boarding.get_node("KeeperPosition"),boarding.get_node("Keeper"))
	for child in boarding.get_children():
		if child is Label3D and "社区宠物照护" in child.text: child.free()
	if not boarding.has_node("shepherd"):
		var pin=Marker3D.new()
		pin.name="shepherd"
		boarding.add_child(pin)
	for key in ["dog","hound","shepherd","Cat"]:
		align_to(map,boarding.get_node(key),pets.get_node(key))
	align_to(map,boarding.get_node("Butterflies"),nursery.get_node("Butterflies"))
	# The enamel bowls stay visible before the job. Keep the actual fill,
	# approach and action tied to the job, on the very same two markers.
	for i in 2:
		var station=map.get_node("NeighborhoodJobs/job_feeding_"+str(i))
		align_to(map,station,pets.get_node("Kibble" if i==0 else "Water"))
		station.get_node("Prop").hide()

# No second clock or frame loop: the two hands get the same minute as the
# sky and the phone. Only the meshes rotate, never the case or its dial.
static func set_time(map: Node3D,minute: int):
	var office=map.get_node_or_null("Buildings/ParkLodges/PottingHouse")
	if not office: return
	office.get_node("Minute").rotation.z=-TAU*(minute%60)/60.
	office.get_node("Hour").rotation.z=-TAU*(minute%720)/720.

static func chalk_message(job: Dictionary,open: bool) -> String:
	if not open: return "今日休息"
	if job.is_empty(): return "请帮忙收落叶"
	if job.paid: return "多谢帮忙"
	if job.step==2: return "收齐啦，来领工钱"
	return "已收 %d / 2 袋"%job.step

# The slate and photographs have no saved state of their own. Derive both
# from the public revision, including on restore or joining someone else's run.
static func notices(map: Node3D,view: Dictionary,job: Dictionary,open: bool):
	var park=map.get_node_or_null("Buildings/ParkLodges")
	if not park: return
	var chalk=park.get_node("PottingHouse/Chalk") as Label3D
	chalk.text=chalk_message(job,open)
	var desk=park.get_node("BoardingHouse")
	desk.get_node("KeeperName").text="寄养员  阿岚" if Pets.on_duty(view) else "暂停寄养"
	var owned=view.get("companions",{})
	for kind in Pets.KINDS:
		var slip=desk.get_node("Record_"+kind) as Label3D
		var home=owned.has(kind)
		var caption=Pets.NAMES[kind]+("已回家" if home else "")
		if slip.text==caption: continue
		slip.text=caption
		slip.modulate=Color("ffbc55") if home else Color("ffedc9")
		slip.pixel_size=(.047 if home else .055)/slip.font_size
