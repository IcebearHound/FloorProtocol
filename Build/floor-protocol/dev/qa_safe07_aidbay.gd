extends SceneTree
## Headless. Intersect the actual triangles, not a single bounding box
## around a desk. The clear centre is used from both directions.
const Bay=preload("res://scripts/campaign/safe07_aidbay.gd")
class Ward extends Node3D:
	var vacant=Node3D.new()
	var serving=Node3D.new()
	func _ready():
		add_child(vacant); add_child(serving)

class Probe extends RefCounted:
	var checks=0
	var failures=0
	var faces=0
	var batches=0
	var parts={}

	func check(ok: bool,label: String):
		checks+=1
		if not ok:
			failures+=1
			print("MISS ",label)

	func clear_line(start: Vector3,end: Vector3) -> bool:
		for node in parts:
			if not node.is_visible_in_tree(): continue
			if not parts[node].intersect_segment(start-node.position,end-node.position).is_empty(): return false
		return true

	func measure(node: MeshInstance3D):
		var vertices=node.mesh.get_faces()
		var test=TriangleMesh.new()
		test.create_from_faces(vertices)
		parts[node]=test
		faces+=vertices.size()/3
		var local=node.mesh.get_aabb()
		var tag=str(node.name)
		check(AABB(Vector3(-1,-.956,-.62),Vector3(2,1.35,1.24)).encloses(local),tag+" inside existing workbench footprint")
		check(node.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and node.layers==1,tag+" existing light pass")
		batches+=node.mesh.get_surface_count()
		var bad=false
		for i in node.mesh.get_surface_count():
			var mat=node.get_active_material(i)
			if not mat is StandardMaterial3D or mat.emission_enabled or mat.shading_mode==BaseMaterial3D.SHADING_MODE_UNSHADED: bad=true
		check(not bad,tag+" lit materials")
		for i in range(0,vertices.size(),3):
			var box=AABB(vertices[i],Vector3.ZERO).expand(vertices[i+1]).expand(vertices[i+2])
			var blockers=[AABB(Vector3(-.32,-.84,-.58),Vector3(.64,.69,.66))]
			# Keep the staff-side chart and the full 371 mm slide of the
			# carbon copy free, including its starting rotation and clamp.
			if tag not in ["SealedKit","ReturnedFiles"]:
				blockers.append(AABB(Vector3(-.377,.001,-.56),Vector3(.702,.53,1.004)))
				blockers.append(AABB(Vector3(.58,.002,-.045),Vector3(.55,.406,.337)))
				blockers.append(AABB(Vector3(-.903,.002,-.224),Vector3(.412,.25,.275)) if node.position.x>0 else AABB(Vector3(-.975,.002,-.35),Vector3(.479,.27,.555)))
			else:
				blockers.append(AABB(Vector3(-.57,.025,.134),Vector3(1.14,.4,.124)))
			for reserved in blockers:
				if box.intersects(reserved):
					check(false,tag+" overlaps "+str(reserved)+" at "+str(box))
					return
		check(true,tag+" clears occupied work zone")

	func sight_lines(dawn: bool):
		for x in [-7.,7.]:
			if dawn:
				# The east shift board is seen obliquely from the door reader.
				var rear=Vector3(x-.9,1.64,-.72)
				for j in 7:
					for y in [1.055,1.11,1.212,1.28]:
						check(clear_line(rear,Vector3(x+(j-3)*.135,y,3.135)),"off-duty lettering "+str(x))
			else:
				var eye=Vector3(x,1.64,5.21)
				for dx in [-.22,.22]:
					for z in [2.76,3.02,3.194,3.36]:
						check(clear_line(eye,Vector3(x+dx,.969,z)),"hands, copy, chart or lettering")
					check(clear_line(eye,Vector3(x+.84+.73*dx,1.12,3.208)),"live status")
				check(clear_line(eye,Vector3(x,1.1,4.)),"original action target")

	func run(root):
		var ward=Ward.new(); root.add_child(ward)
		Bay.install(ward); Bay.install(ward)
		check(ward.find_children("*","CollisionObject3D",true,false).is_empty(),"no replacement target or solid")
		check(ward.find_children("*","Light3D",true,false).is_empty(),"no added lights")
		for node in ward.find_children("*","MeshInstance3D",true,false): measure(node)
		check(parts.size()==6 and batches<=16 and faces<19000,"six assemblies, bounded draw cost")
		for dawn in [true,false,true]:
			ward.serving.visible=not dawn; ward.vacant.visible=dawn
			check(ward.get_node("PulseStation").is_visible_in_tree() and ward.get_node("RegistryStation").is_visible_in_tree(),"counter equipment stays")
			for child in ward.vacant.get_children(): check(child.is_visible_in_tree()==dawn,"after hours")
			for child in ward.serving.get_children(): check(child.is_visible_in_tree()!=dawn,"in service")
			sight_lines(dawn)
		ward.free()
		print("AIDBAY ",faces," triangles ",batches," surfaces ",checks," checks ",failures," failures")
		return int(failures>0)

func _initialize(): call_deferred("run")
func run(): quit(Probe.new().run(root))
