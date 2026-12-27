extends RefCounted
## Keep the service IDs, speakers and task areas on their original nodes.
## The packed buildings own the positions for both full and paged assembly.
const HOUSES="res://scenes/neighborhood/park_lodges.scn"
const Frame=preload("res://scripts/campaign/huaiyin_parcel_layout.gd")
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
