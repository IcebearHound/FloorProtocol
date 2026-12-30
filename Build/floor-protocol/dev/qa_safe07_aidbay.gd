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
		for tag in ["RegistryStation","PulseStation"]:
			var top=parts.keys().filter(func(node):return node.name==tag).front().position
			var eye=top+Vector3(.18,.608,1.39)
			if dawn:
				for j in 7:
					for y in [-.117,.09]:
						check(clear_line(eye,top+Vector3((j-3)*.135,(.52 if tag=="RegistryStation" else .227)+y,.244)),"off-duty lettering "+tag)
			else:
				for dx in [-.22,.22]:
					for z in [-.247,0.,.183,.36]:
						check(clear_line(eye,top+Vector3(dx,.047,z)),"hands, copy, chart or lettering")
					check(clear_line(eye,top+Vector3(.832+.73*dx,.166,.312)),"live status")
				check(clear_line(eye,top+Vector3(0,.18,.41)),"actual action target")

	func run(root):
		var ward=Ward.new(); root.add_child(ward)
		for i in 2: Bay.install(ward,Vector3(-12,1.024,1.498),Vector3(12.295,.956,-1.876))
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
