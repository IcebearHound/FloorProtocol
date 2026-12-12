extends RefCounted
## Imported postal assets use different authoring units from the street.
## Keep mesh/collision descendants together and normalize around visible feet.
const TRUCK_LENGTH=4.8
const PACKAGE_FACTOR=.2
const MAILBOX_FACTOR=.34
const FLOOR_Y=-.158 # Surveyed paving top is -0.16 m, plus contact clearance.
static func apply(map: Node3D):
	if map.get_meta("layout_revision","")!="huaiyin-v6" or map.has_meta("parcel_scale_revision"): return
	var station=map.get_node_or_null("Buildings/B07")
	if not station: return
	var changed=[]
	for node in station.get_children():
		if not node is MeshInstance3D: continue
		var name=str(node.name)
		var truck=name in ["mailTruck","openMailTruck"]
		var parcel=name.begins_with("package-") or name.begins_with("woodPackage-")
		var mailbox=name.begins_with("mailBox-")
		if not truck and not parcel and not mailbox: continue
		if node.has_meta("postal_dimensions"): continue
		var original=node.transform*node.get_aabb()
		var foot=original.get_center(); foot.y=FLOOR_Y
		var factor=TRUCK_LENGTH/node.get_aabb().size.x if truck else PACKAGE_FACTOR if parcel else MAILBOX_FACTOR
		node.basis=node.basis.orthonormalized().scaled(Vector3.ONE*factor)
		# These two authored centers are 3.5 m apart. Park parallel across
		# that axis, leaving a walkable gap instead of overlapping their ends.
		if truck: node.rotate_y(PI*.5)
		var fitted=Transform3D(node.basis,Vector3.ZERO)*node.get_aabb()
		node.position=foot-Vector3(fitted.get_center().x,fitted.position.y,fitted.get_center().z)
		node.set_meta("postal_dimensions",fitted.size)
		changed.append(str(map.get_path_to(node)))
	map.set_meta("parcel_scale_revision",1)
	map.set_meta("parcel_scale_nodes",changed)
