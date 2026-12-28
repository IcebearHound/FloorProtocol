extends SceneTree
## Import-size, focus point, feet heading and quilt clearances in house metres.
const Settle=preload("res://scripts/campaign/furniture_interaction.gd")
const Fittings=preload("res://scripts/campaign/residential_finish.gd")
var failures=0
func _initialize(): call_deferred("run")

func expect(ok: bool,label: String):
	if not ok:
		push_error(label)
		failures+=1

func run():
	var house=load("res://huaiyin_v6/map/prefabs/house.tscn").instantiate()
	root.add_child(house)
	var chair=Settle.new()
	var originals={}
	for id in ["bed_02","bed_03"]:
		var bed=house.get_node(id)
		var a=bed.global_transform*bed.mesh.get_aabb()
		originals[id]=[a,chair.seat_facing(bed,a),bed.mesh]
	var main_bed=house.get_node("bed_01").mesh
	Fittings.fit_cots(house)
	Fittings.fit_cots(house)
	expect(main_bed==house.get_node("bed_01").mesh,"retain the west cover and the control on it")
	for id in originals:
		var bed=house.get_node(id)
		var cloth=bed.mesh
		var box=bed.global_transform*cloth.get_aabb()
		var face=chair.seat_facing(bed,box)
		var north=id=="bed_03"
		var before=originals[id]
		var delta=face.distance_to(before[1])
		var error=box.position.distance_to(before[0].position)+box.end.distance_to(before[0].end)
		print("SURVEY ",box," vs ",before[0])
		print("COT ",id," bounds=",error," turn=",delta," before=",before[1]," after=",face)
		expect(error<.0002 and delta<.001,id+" retains seat, target extents and foot direction")
		expect(cloth!=before[2] and cloth==bed.get_meta("home_receiver_mesh",null),"one mesh at each original bed, including thermal")
		var warp=cloth.surface_find_by_name("Eider")
		var oak=cloth.surface_find_by_name("Beech")
		expect(warp>=0 and oak>=0 and bed.get_active_material(warp).normal_enabled and bed.get_active_material(oak).albedo_texture==preload("res://scripts/campaign/residential_mesh.gd").OAK,"wood and needlework remain lit")
		var verts: PackedVector3Array=bed.global_transform*cloth.surface_get_arrays(warp)[Mesh.ARRAY_VERTEX]
		var indices=cloth.surface_get_arrays(warp)[Mesh.ARRAY_INDEX]
		var valid=true
		for i in range(0,indices.size(),3):
			var p=verts[indices[i]]
			if not p.is_finite() or (verts[indices[i+1]]-p).cross(verts[indices[i+2]]-p).length()<.000001: valid=false
		expect(valid,"no zero-area folds")
		var extent=AABB(verts[0],Vector3.ZERO)
		for v in verts: extent=extent.expand(v)
		print("QUILT ",extent)
		expect(extent.position.z<box.position.z+.027 and extent.end.z>box.end.z-.027 and extent.position.y>4. and extent.end.y<(4.54 if north else 4.596),"fold below both bedside tables and outside the upholstered sides")
		var crest=-.35 if north else 3.95
		expect(minf(absf(extent.position.x-crest),absf(extent.end.x-crest))>.34,"top roll stops under the pillows, not on the clock")
	house.queue_free()
	await process_frame
	print("COTTAGE_BEDS failures=",failures)
	quit(1 if failures else 0)
