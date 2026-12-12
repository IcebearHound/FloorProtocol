extends RefCounted
## Keep authored furniture, UVs and collisions; repair stale source bindings.
static func apply(map: Node3D):
	if map.get_meta("layout_revision","")!="huaiyin-v6" or map.has_meta("home_furniture_revision"): return
	var materials={}; var restored=0
	for key in ["A02","A03"]:
		for node in map.get_node("Buildings/"+key).find_children("*","MeshInstance3D",true,false):
			var title=str(node.name).to_lower()
			if not ["armchair","sofa","chair","table","flower","vase"].any(func(part):return title.contains(part)): continue
			node.show(); node.layers|=1
			# Small indoor assets must survive distance/occlusion optimizations
			# used for streets, including CCTV views into the same house.
			node.visibility_range_begin=0; node.visibility_range_end=0; node.ignore_occlusion_culling=true
			for i in node.mesh.get_surface_count():
				var source=node.get_active_material(i) as StandardMaterial3D
				if not source: continue
				if not materials.has(source):
					var material=source.duplicate()
					if source.resource_name=="Fabric_15" and not source.albedo_texture:
						material.albedo_texture=load("res://huaiyin_v6/assets/house/Fabric.jpg")
						material.vertex_color_use_as_albedo=false; material.albedo_color=Color.WHITE; material.roughness=.92
					if "flower" in source.resource_name.to_lower(): material.cull_mode=BaseMaterial3D.CULL_DISABLED
					materials[source]=material
				node.set_surface_override_material(i,materials[source])
			restored+=1
	map.set_meta("home_furniture_revision",1); map.set_meta("retained_home_furniture",restored)
