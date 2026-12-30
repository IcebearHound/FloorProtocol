extends SceneTree
## No map or graphics required for the geometry pass. With a display and
## FLOOR_PROTOCOL_QA_DIR, also frame the actual shift in the intake map.
const Batten=preload("res://scripts/campaign/ward_batten.gd")
var path=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")

class Resident extends Node3D:
	var camera=Camera3D.new()
	var dev_third_person=false
	var peer_id=1

func _initialize(): call_deferred("test")

func test():
	var audit=Probe.new()
	audit.run(root)
	if DisplayServer.get_name()!="headless" and not path.is_empty():
		await photograph(audit)
	print("WARD_BATTEN checks=",audit.tests," failures=",audit.bad," shared_triangles=",audit.faces," shared_surfaces=",audit.surfaces)
	quit(1 if audit.bad else 0)

class Probe extends RefCounted:
	var bad=0
	var tests=0
	var faces=0
	var surfaces=0

	func check(ok: bool,label: String):
		tests+=1
		if not ok:
			print("MISS ",label)
			bad+=1

	func inspect(mesh: ArrayMesh):
		var clean=true
		var winding=true
		surfaces=mesh.get_surface_count()
		faces=mesh.get_faces().size()/3
		for i in surfaces:
			var m=mesh.surface_get_material(i)
			if m.emission_enabled or m.shading_mode==BaseMaterial3D.SHADING_MODE_UNSHADED: clean=false
			var data=mesh.surface_get_arrays(i)
			var v=data[Mesh.ARRAY_VERTEX]
			var n=data[Mesh.ARRAY_NORMAL]
			var idx=data[Mesh.ARRAY_INDEX]
			for j in range(0,idx.size(),3):
				var a=idx[j]; var b=idx[j+1]; var c=idx[j+2]
				if (v[c]-v[a]).cross(v[b]-v[a]).normalized().dot(n[a])<.76: winding=false
		check(winding,"outward folds and ferrules")
		check(clean and surfaces<=3 and faces<=2200,"passive shared geometry budget")

	func run(root):
		var builder=Batten.new()
		var ward=Node3D.new()
		root.add_child(ward)
		var stock: ArrayMesh
		var rays=TriangleMesh.new()
		for x in [-8.,-5.4,6.,8.6]:
			var lamp=Vector3(x,1.997,-9.706)
			var casing=builder.fit(ward,lamp)
			if not stock:
				stock=casing.mesh
				inspect(stock)
				rays.create_from_faces(stock.get_faces())
			check(casing.mesh==stock and casing.position==lamp,"single die centred over original tube")
			check(not casing.get_child_count() and not casing.is_processing() and casing.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"no lights, interactions or updates")
			var span=casing.transform*casing.get_aabb()
			check(span.position.z>=-9.913 and span.position.z<=-9.91 and span.end.z< -9.59 and span.position.y>1.28,"rear wall contact and bed clearance")
			for y in [.043,-.25,-.577]:
				var anchor=rays.intersect_segment(Vector3(-.324,y,-.6),Vector3(-.324,y,0.))
				check(not anchor.is_empty() and absf(anchor.position.z+.204)<.002,"wall contact at "+str(y))
			# Preserve the narrow live face and the pool of light on the headboard.
			var aisle=Vector3(-7.08 if x<0 else 7.08,1.68,-2.85)-lamp
			for dx in [-.303,-.14,0.,.14,.303]:
				check(rays.intersect_segment(aisle,Vector3(dx,0,.084)).is_empty(),"unblocked diffuser from aisle")
			var off=rays.intersect_segment(Vector3(0,-.36,0),Vector3(0,.08,0))
			check(not off.is_empty() and absf(off.position.y+.0085)<.001,"opal liner behind the live slab")
			for dx in [-.36,0.,.36]:
				check(rays.intersect_segment(Vector3(0,-.035,.044),Vector3(dx,-.91,.24)).is_empty(),"existing downward spot")
			# Corners of the swaying crane's envelope from the rear sleep camera.
			var eye=Vector3(x,1.01,-9.45)-lamp
			for dx in [-.33,0.,.33]:
				for y in [2.12,2.55]:
					check(rays.intersect_segment(eye,Vector3(x+dx,y,-9.21)-lamp).is_empty(),"unobstructed fold from pillow")
		check(ward.get_child_count()==4,"four wall-mounted lights")
		ward.free()

func still(audit,camera: Camera3D,key: String,eye: Vector3,target: Vector3,fov: float):
	camera.position=eye
	camera.look_at(target)
	camera.fov=fov
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	var picture=root.get_texture().get_image()
	audit.check(picture.save_webp(path.path_join(key+".webp"),true,.96)==OK,"save "+key)

func photograph(audit):
	var c=load("res://scripts/campaign/chapter_director.gd").new()
	var guest=Resident.new()
	root.add_child(guest)
	guest.add_child(guest.camera)
	guest.camera.current=true
	guest.camera.near=.04
	c.game={"local_player":guest}
	c.map=load("res://scenes/safe07_intake.tscn").instantiate()
	c.map_kind="intake"
	root.add_child(c.map)
	c.public={"sleep_scene":{"safe07_points":{},"nightmare":false},"code":"511","stage":"intake"}
	c.ui=CanvasLayer.new()
	root.add_child(c.ui)
	c.safe07.c=c
	c.update_environment()
	var kit=load("res://scripts/campaign/safe07_fittings.gd").new()
	c.map.add_child(kit)
	var ward=load("res://scripts/campaign/safe07_shift.gd").new()
	kit.add_child(ward)
	c.safe07.hot=Node3D.new(); c.map.add_child(c.safe07.hot)
	c.safe07.hot.transform=c.safe07.Hall.pass_pose(c.map)
	ward.build(kit,c)
	ward.get_node("GoodNight").set_process(false)
	var installed=ward.find_children("Batten*","MeshInstance3D",false,false)
	audit.check(installed.size()==4,"four installed pairs")
	var plane=-20.895 # inside face of the north exterior wall
	for i in installed.size():
		var pair=installed[i]
		var gap=(pair.global_transform*pair.get_aabb()).position.z-plane
		audit.check(gap>=-.003 and gap<=0. and pair.mesh==installed[0].mesh,"on intake wall")
		audit.check(pair.position==ward.lamps_on[i+4].position and pair.visible,"same live tube")
	for stage in ["intake","morning","safe_night"]:
		c.public.stage=stage
		ward.set_shift(c)
		c.update_environment()
		for i in 8:
			audit.check(ward.lamps_on[i].visible==(stage!="safe_night") and (ward.morning_lamps[i].light_energy>0.)==ward.lamps_on[i].visible,"original light state "+stage)
		if stage=="intake":
			await still(audit,guest.camera,"bedhead-aisle",Vector3(-26,1.68,-12.66),Vector3(-27.82,1.49,-19.06),74.)
		if stage=="morning":
			await still(audit,guest.camera,"bedhead-ports",Vector3(-8.09,1.51,-20.01),Vector3(-8.28,1.43,-20.8),46.)
		await still(audit,guest.camera,"bedhead-"+stage,Vector3(-27.46,1.65,-19.29),Vector3(-27.98,1.717,-20.69),48.)
	c.ui.free(); c.map.free(); guest.free(); c.free()
	await process_frame
